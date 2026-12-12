import Foundation

/// A durable extraction request. Its key is derived from the original, its
/// revision and the extraction version, so a retry, a relaunch or a second
/// caller can never produce a second job for the same input.
struct KnowledgeExtractionJob: Identifiable, Hashable, Codable, Sendable {
  var id: UUID
  var sourceType: KnowledgeSourceType
  var sourceID: UUID
  var sourceRevision: String
  var extractionVersion: Int
  var state: KnowledgeExtractionState
  var retryCount: Int
  var requestedAt: Date
  var attemptID: UUID?
  var startedAt: Date?
  var completedAt: Date?
  var failureCategory: KnowledgeFailureCategory?
  /// The semantic pass that ran after the local one, when it ran.
  var level2: KnowledgeLevel2Usage?

  static let maximumRetries = 2
  /// How long a running job may stay without a result before a relaunch treats
  /// it as interrupted. One value is used by the resume path and by the normal
  /// start path, so a job can never be considered both alive and abandoned.
  static let lease: TimeInterval = 15 * 60

  init(id: UUID = UUID(), sourceType: KnowledgeSourceType, sourceID: UUID,
       sourceRevision: String, extractionVersion: Int,
       state: KnowledgeExtractionState = .pending, retryCount: Int = 0,
       requestedAt: Date = .now, attemptID: UUID? = nil, startedAt: Date? = nil,
       completedAt: Date? = nil, failureCategory: KnowledgeFailureCategory? = nil,
       level2: KnowledgeLevel2Usage? = nil) {
    self.id = id
    self.sourceType = sourceType
    self.sourceID = sourceID
    self.sourceRevision = sourceRevision
    self.extractionVersion = extractionVersion
    self.state = state
    self.retryCount = retryCount
    self.requestedAt = requestedAt
    self.attemptID = attemptID
    self.startedAt = startedAt
    self.completedAt = completedAt
    self.failureCategory = failureCategory
    self.level2 = level2
  }

  /// The stable storage key. Hashing keeps the key bounded and means a revision
  /// identifier never becomes part of the file namespace.
  var key: String {
    KnowledgeHash.digest([
      sourceType.rawValue, sourceID.uuidString, sourceRevision, String(extractionVersion)
    ])
  }

  /// A finished job for the same input is never run again; a failed one only
  /// after its retries. A running job older than the lease is considered
  /// interrupted, so a relaunch can recover it without duplicating work.
  func canStart(at now: Date, lease: TimeInterval = Self.lease) -> Bool {
    switch state {
    case .pending: return true
    case .running:
      guard let startedAt else { return true }
      return now.timeIntervalSince(startedAt) > lease
    case .failed: return retryCount < Self.maximumRetries
    case .succeeded, .skipped, .cancelled: return false
    }
  }

  /// A job that will not move again without a new request.
  var isTerminal: Bool {
    switch state {
    case .succeeded, .skipped, .cancelled: true
    case .pending, .running, .failed: false
    }
  }

  /// True when this job was recorded for exactly the input being processed.
  func matches(sourceType: KnowledgeSourceType, sourceID: UUID,
               sourceRevision: String, extractionVersion: Int) -> Bool {
    self.sourceType == sourceType && self.sourceID == sourceID
      && self.sourceRevision == sourceRevision
      && self.extractionVersion == extractionVersion
  }

  mutating func start(attemptID: UUID = UUID(), at now: Date = .now) -> Bool {
    guard canStart(at: now) else { return false }
    state = .running
    self.attemptID = attemptID
    startedAt = now
    completedAt = nil
    failureCategory = nil
    retryCount += 1
    return true
  }

  mutating func succeed(at now: Date = .now) {
    state = .succeeded
    completedAt = now
    attemptID = nil
  }

  mutating func fail(_ category: KnowledgeFailureCategory, at now: Date = .now) {
    state = .failed
    completedAt = now
    failureCategory = category
    attemptID = nil
  }

  mutating func skip(at now: Date = .now) {
    state = .skipped
    completedAt = now
    attemptID = nil
  }

  /// The original disappeared, or a newer revision replaced this request while
  /// it was queued. Neither is a failure and neither may be retried.
  mutating func cancel(_ category: KnowledgeFailureCategory = .cancelled, at now: Date = .now) {
    state = .cancelled
    completedAt = now
    failureCategory = category
    attemptID = nil
  }

  /// The job this revision supersedes. A new revision gets a new key; the old
  /// job stays as history rather than being overwritten.
  func supersedes(_ other: KnowledgeExtractionJob) -> Bool {
    sourceType == other.sourceType && sourceID == other.sourceID && sourceRevision != other.sourceRevision
  }
}

enum KnowledgeExtractionState: String, Codable, Sendable {
  case pending
  case running
  case succeeded
  case failed
  case skipped
  case cancelled

  var label: String {
    switch self {
    case .pending: "待機中"
    case .running: "処理中"
    case .succeeded: "完了"
    case .failed: "失敗"
    case .skipped: "対象なし"
    case .cancelled: "中止"
    }
  }
}

enum KnowledgeFailureCategory: String, Codable, Sendable {
  case invalidOutput
  case sourceMissing
  case sourceChanged
  case storage
  case cancelled
  case unknown
}
