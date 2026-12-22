import Foundation
import Synchronization

enum SourceContentSearch {
  private struct CacheKey: Hashable, Sendable {
    var sourceID: UUID
    var title: String
    var reference: String
    var fingerprint: String
    var sourceUpdatedAt: Date
    var fileModified: Date?
    var fileSize: Int?
    var question: String
    var budget: Int
  }

  private struct CacheEntry: Sendable {
    var context: ProjectContextBuilder.Context
    var bytes: Int
  }

  private struct CacheState: Sendable {
    var entries: [CacheKey: CacheEntry] = [:]
    var totalBytes = 0
  }

  // Repeated searches and incremental prefixes read the same source bodies.
  // Keep a bounded cache keyed by the source's readable identity and file
  // metadata; a changed source record or file misses instead of serving stale
  // passages. Access control is checked by callers against the current source.
  private static let cache = Mutex(CacheState())
  private static let cacheLimit = 16_384
  private static let cacheByteLimit = 24 * 1_024 * 1_024

  private static func fileState(_ reference: String) -> (modified: Date?, size: Int?)? {
    guard let url = ProjectSourceFiles.resolve(reference),
          let values = try? url.resourceValues(forKeys: [.contentModificationDateKey, .fileSizeKey,
                                                          .isRegularFileKey, .isSymbolicLinkKey]),
          values.isRegularFile == true, values.isSymbolicLink != true, let size = values.fileSize else {
      return nil
    }
    return (values.contentModificationDate, size)
  }

  private static func cacheKey(source: ProjectSource, reference: String, question: String,
                               budget: Int) -> CacheKey? {
    guard let fingerprint = source.contentFingerprint, !fingerprint.isEmpty,
          let file = fileState(reference) else { return nil }
    return CacheKey(sourceID: source.id, title: source.title, reference: reference,
                    fingerprint: fingerprint, sourceUpdatedAt: source.updatedAt,
                    fileModified: file.modified, fileSize: file.size,
                    question: question, budget: budget)
  }

  static func context(source: ProjectSource, question: String, budget: Int,
    index: ProjectSearchIndex = .shared
  ) async throws -> ProjectContextBuilder.Context {
    guard let reference = source.extractedTextReference else {
      return .init(text: "", used: [], matchedCount: 0)
    }
    let key = cacheKey(source: source, reference: reference, question: question, budget: budget)
    if let key, let cached = cache.withLock({ $0.entries[key]?.context }) { return cached }
    let blocks = try await ProjectSourceTextReader.readAsync(reference)
    try Task.checkCancellation()
    let input = ProjectEvidenceInput(target: .source(source.id), title: source.title, blocks: blocks)
    // Per-source namespaces avoid replacing an actual project's shared index.
    let indexed = try await index.retrieve(question: question, projectID: source.id, inputs: [input],
      maximumCharacters: ProjectSourceTextReader.maximumBytes)
    var context = await Task.detached(priority: .utility) {
      ProjectContextBuilder.build(question: question, projectID: source.id, chunks: indexed,
        allowed: [.source(source.id)], characterBudget: budget,
        selectedTarget: question.isEmpty ? .source(source.id) : nil)
    }.value
    // Bind each citation to the exact extracted evidence, so a later edit or
    // re-import cannot leave an inline citation pointing at different text.
    let evidenceReference = source.extractedTextReference, fingerprint = source.contentFingerprint
    context.used = context.used.map { citation in
      var stamped = citation
      stamped.evidenceReference = evidenceReference
      stamped.evidenceFingerprint = fingerprint
      return stamped
    }
    if let key {
      let bytes = context.text.utf8.count + context.used.reduce(0) { $0 + $1.excerpt.utf8.count } + 64
      cache.withLock { state in
        guard bytes <= cacheByteLimit else { return }
        if state.entries.count >= cacheLimit || state.totalBytes + bytes > cacheByteLimit {
          state.entries.removeAll(keepingCapacity: true)
          state.totalBytes = 0
        }
        if let previous = state.entries[key] { state.totalBytes -= previous.bytes }
        state.entries[key] = CacheEntry(context: context, bytes: bytes)
        state.totalBytes += bytes
      }
    }
    return context
  }

  static func rendered(_ context: ProjectContextBuilder.Context) -> String {
    context.used.map { citation in
      let safeTime = citation.time.flatMap { $0.isFinite && $0 >= 0 && $0 < Double(Int.max) ? $0 : nil }
      let location = citation.page.map { "ページ\($0)" } ?? safeTime.map { "\(Int($0))秒" } ?? "原文"
      return "[\(location)] \(citation.excerpt)"
    }.joined(separator: "\n")
  }
}
