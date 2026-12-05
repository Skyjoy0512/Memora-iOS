import Foundation
import SwiftUI

/// A URL alone in a paragraph becomes a page card. Its metadata comes only from
/// the public page through `WebSourceFetcher`, so the card is useful without
/// changing the saved markdown or teaching markdown a new block type.
struct MarkdownURLCard: View {
  var url: URL

  @Environment(\.dynamicTypeSize) private var typeSize
  @State private var outcome: MarkdownURLMetadataOutcome?
  @State private var activeRequestID: UUID?

  var body: some View {
    let current = outcome ?? MarkdownURLMetadataLoader.shared.cachedOutcome(for: url)
    Group {
      switch current {
      case .some(.metadata(let metadata)):
        card(metadata)
      case .some(.unavailable):
        fallback
      case .some(.cancelled), .none:
        placeholder
      }
    }
    .task(id: url.absoluteString) {
      let requestID = UUID()
      activeRequestID = requestID
      outcome = nil
      let loaded = await MarkdownURLMetadataLoader.shared.load(url, requestID: requestID)
      guard !Task.isCancelled, activeRequestID == requestID else { return }
      switch loaded {
      case .cancelled:
        break
      default:
        outcome = loaded
      }
    }
    .onDisappear {
      guard let requestID = activeRequestID else { return }
      activeRequestID = nil
      MarkdownURLMetadataLoader.shared.cancel(url: url, requestID: requestID)
    }
  }

  /// A paragraph is a URL card only when it contains one http(s) URL and
  /// nothing else, either bare or as the whole of one markdown link.
  static func url(in paragraph: String) -> URL? {
    let text = paragraph.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !text.isEmpty, text.utf8.count <= 8_192 else { return nil }
    if let url = bareURL(in: text) { return url }
    if let url = autolinkURL(in: text) { return url }
    return markdownLinkURL(in: text)
  }

  private static func autolinkURL(in text: String) -> URL? {
    guard text.first == "<", text.last == ">", text.count > 2 else { return nil }
    let inner = String(text.dropFirst().dropLast())
    return bareURL(in: inner)
  }

  private static func bareURL(in text: String) -> URL? {
    let prefix = text.prefix(8).lowercased()
    guard prefix.hasPrefix("http://") || prefix.hasPrefix("https://") else { return nil }
    guard !text.unicodeScalars.contains(where: {
      CharacterSet.whitespacesAndNewlines.contains($0) || CharacterSet.controlCharacters.contains($0)
    }) else { return nil }
    guard let url = URL(string: text), isHTTP(url), url.host != nil else { return nil }
    return url
  }

  private static func markdownLinkURL(in text: String) -> URL? {
    let characters = Array(text)
    guard characters.first == "[" else { return nil }

    var bracketDepth = 0
    var index = 0
    var labelEnd: Int?
    while index < characters.count {
      let character = characters[index]
      if character == "\\" {
        index += 2
        continue
      }
      if character == "[" { bracketDepth += 1 }
      if character == "]" {
        bracketDepth -= 1
        if bracketDepth == 0 {
          labelEnd = index
          break
        }
      }
      index += 1
    }

    guard let labelEnd,
          characters.indices.contains(labelEnd + 1),
          characters[labelEnd + 1] == "(" else { return nil }

    var parenthesisDepth = 1
    let destinationStart = labelEnd + 2
    var destinationEnd: Int?
    var isInAngleBrackets = false
    index = destinationStart
    while index < characters.count {
      let character = characters[index]
      if character == "\\" {
        index += 2
        continue
      }
      if character == "<" { isInAngleBrackets = true }
      if character == ">" { isInAngleBrackets = false }
      if !isInAngleBrackets {
        if character == "(" { parenthesisDepth += 1 }
        if character == ")" {
          parenthesisDepth -= 1
          if parenthesisDepth == 0 {
            destinationEnd = index
            break
          }
        }
      }
      index += 1
    }

    guard let destinationEnd, destinationEnd == characters.count - 1 else { return nil }
    var destination = String(characters[destinationStart..<destinationEnd])
      .trimmingCharacters(in: .whitespacesAndNewlines)
    if destination.hasPrefix("<") {
      guard let close = destination.firstIndex(of: ">") else { return nil }
      destination = String(destination[destination.index(after: destination.startIndex)..<close])
    } else if let whitespace = destination.firstIndex(where: { $0.isWhitespace }) {
      destination = String(destination[..<whitespace])
    }
    guard !destination.isEmpty,
          let url = URL(string: destination),
          isHTTP(url), url.host != nil else { return nil }
    return url
  }

  private static func isHTTP(_ url: URL) -> Bool {
    guard let scheme = url.scheme?.lowercased() else { return false }
    return scheme == "https" || scheme == "http"
  }

  private func card(_ metadata: MarkdownURLMetadata) -> some View {
    Link(destination: url) {
      cardShell {
        Text(domain)
          .font(MemoraTypography.metadata)
          .foregroundStyle(MemoraPalette.textSecondary)
          .lineLimit(1)

        Text(metadata.title)
          .font(MemoraTypography.body.weight(.medium))
          .foregroundStyle(MemoraPalette.textPrimary)
          .lineLimit(titleLineLimit, reservesSpace: true)
          .fixedSize(horizontal: false, vertical: true)

        Text(metadata.description)
          .font(MemoraTypography.secondary)
          .foregroundStyle(MemoraPalette.textSecondary)
          .lineLimit(descriptionLineLimit, reservesSpace: true)
          .fixedSize(horizontal: false, vertical: true)
      }
    }
    .buttonStyle(.plain)
    .textSelection(.disabled)
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(Text("\(metadata.title)、\(domain)"))
    .accessibilityHint("ブラウザで開きます")
  }

  private var placeholder: some View {
    Link(destination: url) {
      cardShell {
        Text(domain)
          .font(MemoraTypography.metadata)
          .foregroundStyle(MemoraPalette.textSecondary)
          .lineLimit(1)

        placeholderLine(width: 180, font: MemoraTypography.body, lines: titleLineLimit)
        placeholderLine(width: 260, font: MemoraTypography.secondary, lines: descriptionLineLimit)
      }
    }
    .buttonStyle(.plain)
    .textSelection(.disabled)
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(Text("\(domain)、\(url.absoluteString)"))
    .accessibilityHint("ブラウザで開きます")
  }

  private var fallback: some View {
    Link(destination: url) {
      HStack(alignment: .top, spacing: MemoraSpacing.sm) {
        Image(icon: .link, size: 16)
          .foregroundStyle(MemoraPalette.textSecondary)
          .padding(.top, 1)
          .accessibilityHidden(true)

        VStack(alignment: .leading, spacing: MemoraSpacing.xxs) {
          Text(domain)
            .font(MemoraTypography.metadata)
            .foregroundStyle(MemoraPalette.textSecondary)
            .lineLimit(1)
          Text(url.absoluteString)
            .font(MemoraTypography.metadata)
            .foregroundStyle(MemoraPalette.focus)
            .lineLimit(typeSize.isAccessibilitySize ? 4 : 2)
            .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)

        Image(icon: .arrowUpRight, size: 14)
          .foregroundStyle(MemoraPalette.textSecondary)
          .padding(.top, 1)
          .accessibilityHidden(true)
      }
      .padding(.vertical, MemoraSpacing.sm)
      .frame(maxWidth: .infinity, minHeight: MemoraSpacing.touchTarget, alignment: .leading)
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .textSelection(.disabled)
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(Text("\(domain)、\(url.absoluteString)"))
    .accessibilityHint("ブラウザで開きます")
  }

  private func cardShell<Content: View>(@ViewBuilder content: () -> Content) -> some View {
    HStack(alignment: .top, spacing: MemoraSpacing.md) {
      VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
        content()
      }
      .frame(maxWidth: .infinity, alignment: .leading)

      Image(icon: .arrowUpRight, size: 16)
        .foregroundStyle(MemoraPalette.textSecondary)
        .padding(.top, 1)
        .accessibilityHidden(true)
    }
    .padding(MemoraSpacing.lg)
    .frame(maxWidth: .infinity, alignment: .leading)
    .memoraCard()
    .overlay {
      RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous)
        .stroke(MemoraPalette.border, lineWidth: 1)
    }
    .contentShape(RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
  }

  /// The reserved height follows the same font and line count as the loaded
  /// card, so metadata arriving does not move the document below it.
  private func placeholderLine(width: CGFloat, font: Font, lines: Int) -> some View {
    Text(" ")
      .font(font)
      .lineLimit(lines, reservesSpace: true)
      .foregroundStyle(.clear)
      .frame(maxWidth: .infinity, alignment: .leading)
      .overlay(alignment: .topLeading) {
        RoundedRectangle(cornerRadius: 3)
          .fill(MemoraPalette.border)
          .frame(width: width, height: 12)
      }
      .accessibilityHidden(true)
  }

  private var titleLineLimit: Int {
    typeSize.isAccessibilitySize ? 3 : 2
  }

  private var descriptionLineLimit: Int {
    typeSize.isAccessibilitySize ? 4 : 2
  }

  private var domain: String {
    guard let host = url.host?.lowercased(), !host.isEmpty else { return url.absoluteString }
    return host.hasPrefix("www.") ? String(host.dropFirst(4)) : host
  }
}

struct MarkdownURLMetadata: Sendable {
  var title: String
  var description: String
}

enum MarkdownURLMetadataOutcome: Sendable {
  case metadata(MarkdownURLMetadata)
  case unavailable
  case cancelled
}

/// Metadata is cached and requested in one place so every card drawing the same
/// URL shares one fetch. The view itself never waits for the network to draw a
/// same-height placeholder.
@MainActor
final class MarkdownURLMetadataLoader {
  static let shared = MarkdownURLMetadataLoader()

  private let maximumConcurrentFetches = 2
  private let maximumCacheEntries = 100
  private var cache: [String: MarkdownURLMetadataOutcome] = [:]
  private var cacheOrder: [String] = []
  private var jobs: [String: Job] = [:]
  private var pending: [String] = []
  private var running = 0

  private struct Job {
    var id = UUID()
    var url: URL
    var waiters: [UUID: CheckedContinuation<MarkdownURLMetadataOutcome, Never>] = [:]
    var task: Task<Void, Never>?
    var isRunning = false
  }

  private init() {}

  func load(_ url: URL, requestID: UUID) async -> MarkdownURLMetadataOutcome {
    guard let fetchURL = Self.fetchURL(for: url) else { return .unavailable }
    let key = fetchURL.absoluteString
    if let cached = cache[key] { return cached }

    return await withTaskCancellationHandler {
      await withCheckedContinuation { continuation in
        let isCancelled = withUnsafeCurrentTask { $0?.isCancelled ?? false }
        if isCancelled {
          continuation.resume(returning: .cancelled)
        } else {
          register(fetchURL, key: key, requestID: requestID, continuation: continuation)
        }
      }
    } onCancel: {
      Task { @MainActor [weak self] in
        self?.cancel(key: key, requestID: requestID)
      }
    }
  }

  func cachedOutcome(for url: URL) -> MarkdownURLMetadataOutcome? {
    guard let fetchURL = Self.fetchURL(for: url) else { return .unavailable }
    return cache[fetchURL.absoluteString]
  }

  func cancel(url: URL, requestID: UUID) {
    guard let fetchURL = Self.fetchURL(for: url) else { return }
    cancel(key: fetchURL.absoluteString, requestID: requestID)
  }

  private func register(_ url: URL, key: String, requestID: UUID,
    continuation: CheckedContinuation<MarkdownURLMetadataOutcome, Never>
  ) {
    if var job = jobs[key] {
      job.waiters[requestID] = continuation
      jobs[key] = job
      return
    }
    var job = Job(url: url)
    job.waiters[requestID] = continuation
    jobs[key] = job
    pending.append(key)
    startNext()
  }

  private func cancel(key: String, requestID: UUID) {
    guard var job = jobs[key],
          let continuation = job.waiters.removeValue(forKey: requestID) else { return }
    continuation.resume(returning: .cancelled)
    guard job.waiters.isEmpty else {
      jobs[key] = job
      return
    }
    jobs.removeValue(forKey: key)
    pending.removeAll { $0 == key }
    if job.isRunning {
      job.task?.cancel()
    }
  }

  private func startNext() {
    while running < maximumConcurrentFetches, !pending.isEmpty {
      let key = pending.removeFirst()
      guard var job = jobs[key], !job.isRunning else { continue }
      job.isRunning = true
      jobs[key] = job
      running += 1
      let jobID = job.id
      let url = job.url
      job.task = Task { @MainActor [weak self] in
        let outcome = await Self.fetch(url)
        guard let self else { return }
        self.running = max(0, self.running - 1)
        self.deliver(key: key, jobID: jobID, outcome: outcome)
        self.startNext()
      }
      jobs[key] = job
    }
  }

  private func deliver(key: String, jobID: UUID, outcome: MarkdownURLMetadataOutcome) {
    guard let job = jobs[key], job.id == jobID else { return }
    jobs.removeValue(forKey: key)
    switch outcome {
    case .metadata, .unavailable:
      store(outcome, for: key)
    case .cancelled:
      break
    }
    for waiter in job.waiters.values {
      waiter.resume(returning: outcome)
    }
  }

  private func store(_ outcome: MarkdownURLMetadataOutcome, for key: String) {
    if cache[key] == nil { cacheOrder.append(key) }
    cache[key] = outcome
    while cacheOrder.count > maximumCacheEntries {
      cache.removeValue(forKey: cacheOrder.removeFirst())
    }
  }

  /// The fetcher refuses unsafe hosts itself, and this check keeps an http or
  /// local URL from even starting a job.
  private static func fetchURL(for url: URL) -> URL? {
    guard url.scheme?.lowercased() == "https",
          let normalized = try? ProjectSourceURL.normalized(url.absoluteString).url,
          (try? WebSourceRequest.checkedURL(normalized)) != nil else { return nil }
    return normalized
  }

  private static func fetch(_ url: URL) async -> MarkdownURLMetadataOutcome {
    do {
      let result = try await WebSourceFetcher().fetch(url)
      try Task.checkCancellation()
      guard let title = normalized(result.content.title),
            let description = description(from: result.content.blocks, title: title) else {
        return .unavailable
      }
      return .metadata(MarkdownURLMetadata(title: title, description: description))
    } catch is CancellationError {
      return .cancelled
    } catch {
      return .unavailable
    }
  }

  /// WebSourceTextExtraction does not expose a meta description, so the first
  /// real line of the extracted public page is used as its short description.
  /// Nothing is generated when the page gives no text.
  private static func description(from blocks: [ProjectSourceText], title: String) -> String? {
    let text = blocks.map(\.text).joined(separator: "\n")
    for line in text.components(separatedBy: .newlines) {
      guard let value = normalized(line) else { continue }
      guard value.compare(title, options: [.caseInsensitive, .diacriticInsensitive]) != .orderedSame,
            !value.hasPrefix("http://"), !value.hasPrefix("https://") else { continue }
      return String(value.prefix(300))
    }
    return nil
  }

  private static func normalized(_ value: String?) -> String? {
    guard let value else { return nil }
    let collapsed = value.split(whereSeparator: \.isWhitespace)
      .joined(separator: " ")
      .trimmingCharacters(in: .whitespacesAndNewlines)
    guard !collapsed.isEmpty,
          !collapsed.unicodeScalars.contains(where: { CharacterSet.controlCharacters.contains($0) }) else {
      return nil
    }
    return collapsed
  }
}
