import QuickLookThumbnailing
import SwiftUI
import UIKit

/// PowerPoint、Word、Excel、PDFなどのファイルに、純正のアイコンを出す。
/// iPhoneが持っているその形式のアイコンをそのまま使い、描き直さない。
///
/// 1. 配布元から受け取った画像を `FileTypes/<拡張子>` に入れてあれば、それ
/// 2. なければ、iPhoneがそのファイルに付けるアイコン
/// 3. ファイルが手元にない時と、取れなかった時は、今までの手描きのアイコン
struct MemoraFileIcon: View {
  /// The stored name of the original file, resolved by `ProjectSourceFiles`.
  var fileReference: String?
  var fallback: MemoraIcon
  var size: CGFloat = 28

  @Environment(\.displayScale) private var displayScale
  @State private var image: UIImage?

  var body: some View {
    Group {
      if let image {
        Image(uiImage: image)
          .renderingMode(.original)
          .resizable()
          .scaledToFit()
      } else {
        Image(icon: fallback, size: min(size, MemoraIconMetrics.glyph))
          .foregroundStyle(MemoraPalette.textSecondary)
      }
    }
    .frame(width: size, height: size)
    .accessibilityHidden(true)
    .task(id: fileReference) {
      image = await MemoraFileIconStore.shared.icon(for: fileReference, size: size, scale: displayScale)
    }
  }
}

/// One icon per file type and size, kept for this launch only.
@MainActor
final class MemoraFileIconStore {
  static let shared = MemoraFileIconStore()

  private let cache = NSCache<NSString, UIImage>()

  func icon(for fileReference: String?, size: CGFloat, scale: CGFloat) async -> UIImage? {
    guard let fileReference else { return nil }
    let type = (fileReference as NSString).pathExtension.lowercased()
    guard !type.isEmpty else { return nil }
    if let supplied = UIImage(named: "FileTypes/\(type)") { return supplied }
    let key = "\(type)@\(Int(size))x\(Int(scale))" as NSString
    if let cached = cache.object(forKey: key) { return cached }
    guard let url = ProjectSourceFiles.resolve(fileReference),
          FileManager.default.fileExists(atPath: url.path) else { return nil }
    let request = QLThumbnailGenerator.Request(
      fileAt: url, size: CGSize(width: size, height: size), scale: scale, representationTypes: .icon)
    request.iconMode = true
    let image: UIImage? = await withCheckedContinuation { continuation in
      QLThumbnailGenerator.shared.generateBestRepresentation(for: request) { representation, _ in
        continuation.resume(returning: representation?.uiImage)
      }
    }
    if let image { cache.setObject(image, forKey: key) }
    return image
  }
}
