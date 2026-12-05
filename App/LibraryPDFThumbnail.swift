import Foundation
import PDFKit
import QuickLookThumbnailing
import SwiftUI
import UIKit

/// The first page of a PDF already saved in the local workspace. The preview is
/// read from `ProjectSourceFiles` in the background, never while the grid is
/// drawing. The placeholder keeps the same preview area while it loads or when
/// the file cannot be read, so a cell never changes height or jumps to a glyph.
struct LibraryPDFThumbnail: View {
  private static let previewSize = CGSize(width: 60, height: 80)

  var source: ProjectSource

  @Environment(MemoraModel.self) private var model
  @Environment(\.scenePhase) private var scenePhase

  @State private var image: UIImage?
  @State private var loadedRequest: Request?

  var body: some View {
    Group {
      if let image, let request, request.isUsable, !model.isStoreProtected,
         loadedRequest == request {
        Image(uiImage: image)
          .resizable()
          .interpolation(.medium)
          .scaledToFit()
          .frame(width: Self.previewSize.width, height: Self.previewSize.height)
          .background(Color.white)
      } else {
        Image(icon: source.icon, size: 24)
          .foregroundStyle(MemoraPalette.textSecondary)
          .frame(width: Self.previewSize.width, height: Self.previewSize.height)
          .background(MemoraPalette.selection)
      }
    }
    .clipShape(RoundedRectangle(cornerRadius: MemoraRadius.small))
    .overlay {
      RoundedRectangle(cornerRadius: MemoraRadius.small)
        .stroke(MemoraPalette.border, lineWidth: 1)
    }
    .accessibilityHidden(true)
    .task(id: request) {
      image = nil
      loadedRequest = nil
      guard let request, request.isUsable, !model.isStoreProtected else { return }

      let isCurrent: @MainActor () -> Bool = {
        request == self.request && request.isUsable && !model.isStoreProtected
      }
      while !Task.isCancelled {
        let result = await Cache.shared.image(reference: request.reference,
          fingerprint: request.fingerprint, scope: request.scope, isCurrent: isCurrent)
        guard !Task.isCancelled, request == self.request else { return }
        switch result {
        case .image(let loaded):
          guard await isCurrent() else { return }
          image = loaded
          loadedRequest = request
          return
        case .unavailable:
          return
        case .busy:
          do {
            try await Task.sleep(for: .milliseconds(250))
          } catch {
            return
          }
        }
      }
    }
  }

  /// Everything the view must still match after an asynchronous read. The
  /// observable restore, workspace and scene values scope the preview to this
  /// local lifecycle. The protected flag is not observable, so it is checked
  /// live instead of being frozen into the request.
  private var request: Request? {
    guard let reference = source.localFileReference else { return nil }
    return Request(
      reference: reference,
      fingerprint: source.contentFingerprint,
      isRestoring: model.isRestoring,
      isSceneActive: scenePhase == .active,
      workspace: model.currentTeamID ?? "personal",
      workspaceGeneration: model.aiWorkspaceGeneration
    )
  }

  private struct Request: Equatable {
    var reference: String
    var fingerprint: String?
    var isRestoring: Bool
    var isSceneActive: Bool
    var workspace: String
    var workspaceGeneration: UUID

    var isUsable: Bool {
      !isRestoring && isSceneActive
    }

    var scope: String {
      "\(workspace):\(workspaceGeneration.uuidString)"
    }
  }

  /// Previews and the bounded work that produces them. The key is the local
  /// workspace scope plus the copied file's reference and recorded fingerprint,
  /// so a replaced original or a changed workspace never reuses an older page.
  /// At most two pages render at once and only four callers may wait; a skipped
  /// cell shows its placeholder and retries while it remains visible. A caller
  /// that is cancelled while waiting leaves the queue without starting a read.
  /// `NSCache` bounds both the count and the bytes.
  private actor Cache {
    static let shared = Cache()
    private static let maximumPixelSize: CGFloat = 256
    private static let maximumConcurrentLoads = 2
    private static let maximumQueuedLoads = 4

    enum Result {
      case image(UIImage)
      case unavailable
      case busy
    }

    /// A queued caller's continuation. Cancellation settles it outside the
    /// actor, so a scrolled-away cell never has to wait for the next free slot.
    private final class Waiter: @unchecked Sendable {
      private let lock = NSLock()
      private var continuation: CheckedContinuation<Bool, Never>?
      private var settled = false

      func install(_ continuation: CheckedContinuation<Bool, Never>) {
        lock.lock()
        if settled {
          lock.unlock()
          continuation.resume(returning: false)
        } else {
          self.continuation = continuation
          lock.unlock()
        }
      }

      @discardableResult
      func resume(_ value: Bool) -> Bool {
        lock.lock()
        guard !settled, let continuation else {
          lock.unlock()
          return false
        }
        settled = true
        self.continuation = nil
        lock.unlock()
        continuation.resume(returning: value)
        return true
      }

      func cancel() {
        resume(false)
      }

      var isSettled: Bool {
        lock.lock()
        defer { lock.unlock() }
        return settled
      }
    }

    private let images: NSCache<NSString, UIImage> = {
      let cache = NSCache<NSString, UIImage>()
      cache.countLimit = 48
      cache.totalCostLimit = 8 * 1024 * 1024
      return cache
    }()
    private var availableSlots: Int
    private var waiters: [Waiter] = []

    init() {
      availableSlots = Self.maximumConcurrentLoads
    }

    func image(reference: String, fingerprint: String?, scope: String,
      isCurrent: @escaping @MainActor () -> Bool) async -> Result {
      guard !Task.isCancelled, await isCurrent() else { return .unavailable }
      guard let initialURL = ProjectSourceFiles.resolve(reference),
            Self.isReadableFile(initialURL) else { return .unavailable }

      let key = "\(scope)#\(reference)#\(fingerprint ?? "")@\(Int(Self.maximumPixelSize))"
      if let cached = images.object(forKey: key as NSString) { return .image(cached) }

      guard await acquireSlot() else { return .busy }
      defer { releaseSlot() }

      // A cancelled cell must not start the queued read. Recheck the live
      // lifecycle at the last moment because protection is not observable.
      guard !Task.isCancelled, await isCurrent() else { return .unavailable }
      guard let url = ProjectSourceFiles.resolve(reference),
            Self.isReadableFile(url) else { return .unavailable }
      guard !Task.isCancelled, await isCurrent() else { return .unavailable }

      let image = await Self.render(url: url)
      guard !Task.isCancelled, await isCurrent(), let image else { return .unavailable }
      images.setObject(image, forKey: key as NSString, cost: Self.cost(of: image))
      return .image(image)
    }

    private func acquireSlot() async -> Bool {
      guard !Task.isCancelled else { return false }
      if availableSlots > 0 {
        availableSlots -= 1
        return true
      }
      waiters.removeAll { $0.isSettled }
      guard waiters.count < Self.maximumQueuedLoads else { return false }

      let waiter = Waiter()
      let acquired = await withTaskCancellationHandler {
        await withCheckedContinuation { continuation in
          waiter.install(continuation)
          if Task.isCancelled {
            waiter.cancel()
          } else {
            waiters.append(waiter)
          }
        }
      } onCancel: {
        waiter.cancel()
      }

      if acquired, Task.isCancelled {
        releaseSlot()
        return false
      }
      return acquired
    }

    private func releaseSlot() {
      while !waiters.isEmpty {
        let waiter = waiters.removeFirst()
        if waiter.resume(true) { return }
      }
      availableSlots += 1
    }

    private static func isReadableFile(_ url: URL) -> Bool {
      let values = try? url.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey])
      return values?.isRegularFile == true && values?.isSymbolicLink != true
    }

    private static func cost(of image: UIImage) -> Int {
      if let cgImage = image.cgImage { return cgImage.bytesPerRow * cgImage.height }
      return Int(image.size.width * image.size.height * image.scale * image.scale * 4)
    }

    private static func render(url: URL) async -> UIImage? {
      guard !Task.isCancelled else { return nil }
      if let image = await quickLook(url: url) { return image }
      guard !Task.isCancelled else { return nil }

      let task = Task.detached(priority: .utility) { pdfKit(url: url) }
      return await withTaskCancellationHandler {
        await task.value
      } onCancel: {
        task.cancel()
      }
    }

    private static func quickLook(url: URL) async -> UIImage? {
      guard !Task.isCancelled else { return nil }
      let size = CGSize(width: maximumPixelSize, height: maximumPixelSize)
      let request = QLThumbnailGenerator.Request(fileAt: url, size: size, scale: 1,
        representationTypes: .thumbnail)
      let box = ContinuationBox()

      return await withTaskCancellationHandler {
        await withCheckedContinuation { continuation in
          box.install(continuation)
          QLThumbnailGenerator.shared.generateBestRepresentation(for: request) { representation, _ in
            box.finish(representation?.uiImage)
          }
        }
      } onCancel: {
        // Resume the waiting render even if Quick Look cancels without a
        // callback, so a cancelled cell cannot leave a load slot occupied.
        QLThumbnailGenerator.shared.cancel(request)
        box.finish(nil)
      }
    }

    private static func pdfKit(url: URL) -> UIImage? {
      guard !Task.isCancelled,
            let document = PDFDocument(url: url), !document.isLocked,
            let page = document.page(at: 0),
            !Task.isCancelled else { return nil }
      return page.thumbnail(of: CGSize(width: maximumPixelSize, height: maximumPixelSize),
        for: .cropBox)
    }

    private final class ContinuationBox: @unchecked Sendable {
      private let lock = NSLock()
      private var continuation: CheckedContinuation<UIImage?, Never>?
      private var finished = false

      func install(_ continuation: CheckedContinuation<UIImage?, Never>) {
        lock.lock()
        if finished {
          lock.unlock()
          continuation.resume(returning: nil)
        } else {
          self.continuation = continuation
          lock.unlock()
        }
      }

      func finish(_ image: UIImage?) {
        lock.lock()
        guard !finished else {
          lock.unlock()
          return
        }
        finished = true
        let continuation = self.continuation
        self.continuation = nil
        lock.unlock()
        continuation?.resume(returning: image)
      }
    }
  }
}
