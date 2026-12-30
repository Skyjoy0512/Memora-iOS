import Foundation

struct MemoraTask: Identifiable, Hashable, Codable {
  var id: UUID
  var title: String
  var ownedByMe: Bool?
  /// Set when a verified voice left the action's owner open: the person decides
  /// before the name rule counts it as theirs.
  var ownerNeedsConfirmation: Bool?
  var relationships = TaskRelationships()
  var detail: String = ""
  var workDate: Date?
  var progress: TaskProgress = .notStarted
  var meetingID: UUID?
  var assignee: String?
  var dueDate: Date?
  /// Non-date deadline wording from the meeting, e.g. 「来週の金曜」。
  var dueDatePhrase: String?
  /// A deterministic date candidate derived from the meeting date. Never set
  /// as the due date until the person taps to apply it.
  var suggestedDueDate: Date?
  var isCompleted: Bool
  /// When it was completed, so the completed list can be ordered by it.
  var completedAt: Date?
  /// Whether a reminder is wanted on the due date.
  var remindsAtDue: Bool
  /// The time of day the reminder fires. nil means the default, 9:00.
  var reminderTime: Date?
  var privacy: RecordPrivacy?
  var trail: TaskTrail?

  var statusLabel: String { isCompleted ? "完了" : progress.label }

  init(
    id: UUID,
    title: String,
    meetingID: UUID? = nil,
    assignee: String? = nil,
    dueDate: Date? = nil,
    dueDatePhrase: String? = nil,
    suggestedDueDate: Date? = nil,
    isCompleted: Bool,
    detail: String = "",
    workDate: Date? = nil,
    progress: TaskProgress = .notStarted,
    completedAt: Date? = nil,
    remindsAtDue: Bool = false,
    reminderTime: Date? = nil,
    ownedByMe: Bool? = nil,
    relationships: TaskRelationships = TaskRelationships(),
    ownerNeedsConfirmation: Bool? = nil,
    privacy: RecordPrivacy? = nil,
    trail: TaskTrail? = nil
  ) {
    self.id = id
    self.title = title
    self.ownedByMe = ownedByMe
    self.ownerNeedsConfirmation = ownerNeedsConfirmation
    self.relationships = relationships
    self.detail = detail
    self.workDate = workDate
    self.progress = progress
    self.meetingID = meetingID
    self.assignee = assignee
    self.dueDate = dueDate
    self.dueDatePhrase = dueDatePhrase
    self.suggestedDueDate = suggestedDueDate
    self.isCompleted = isCompleted
    self.completedAt = completedAt
    self.remindsAtDue = remindsAtDue
    self.reminderTime = reminderTime
    self.privacy = privacy
    self.trail = trail
  }

  private enum CodingKeys: String, CodingKey {
    case id, title, detail, workDate, progress, meetingID, assignee, dueDate, dueDatePhrase, suggestedDueDate, isCompleted, completedAt, remindsAtDue, reminderTime, ownedByMe, ownerNeedsConfirmation, relationships, privacy, trail
  }

  init(from decoder: Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    id = try container.decode(UUID.self, forKey: .id)
    title = try container.decode(String.self, forKey: .title)
    ownedByMe = try container.decodeIfPresent(Bool.self, forKey: .ownedByMe)
    ownerNeedsConfirmation = try container.decodeIfPresent(Bool.self, forKey: .ownerNeedsConfirmation)
    relationships = try container.decodeIfPresent(TaskRelationships.self, forKey: .relationships) ?? TaskRelationships()
    detail = try container.decodeIfPresent(String.self, forKey: .detail) ?? ""
    workDate = try container.decodeIfPresent(Date.self, forKey: .workDate)
    progress = try container.decodeIfPresent(TaskProgress.self, forKey: .progress) ?? .notStarted
    meetingID = try container.decodeIfPresent(UUID.self, forKey: .meetingID)
    assignee = try container.decodeIfPresent(String.self, forKey: .assignee)
    dueDate = try container.decodeIfPresent(Date.self, forKey: .dueDate)
    dueDatePhrase = try container.decodeIfPresent(String.self, forKey: .dueDatePhrase)
    suggestedDueDate = try container.decodeIfPresent(Date.self, forKey: .suggestedDueDate)
    isCompleted = try container.decode(Bool.self, forKey: .isCompleted)
    completedAt = try container.decodeIfPresent(Date.self, forKey: .completedAt)
    remindsAtDue = try container.decodeIfPresent(Bool.self, forKey: .remindsAtDue) ?? false
    reminderTime = try container.decodeIfPresent(Date.self, forKey: .reminderTime)
    privacy = try container.decodeIfPresent(RecordPrivacy.self, forKey: .privacy)
    trail = try? container.decodeIfPresent(TaskTrail.self, forKey: .trail)
  }

  func encode(to encoder: Encoder) throws {
    var container = encoder.container(keyedBy: CodingKeys.self)
    try container.encode(id, forKey: .id)
    try container.encode(title, forKey: .title)
    try container.encodeIfPresent(ownedByMe, forKey: .ownedByMe)
    try container.encodeIfPresent(ownerNeedsConfirmation, forKey: .ownerNeedsConfirmation)
    try container.encode(relationships, forKey: .relationships)
    try container.encode(detail, forKey: .detail)
    try container.encodeIfPresent(workDate, forKey: .workDate)
    try container.encode(progress, forKey: .progress)
    try container.encodeIfPresent(meetingID, forKey: .meetingID)
    try container.encodeIfPresent(assignee, forKey: .assignee)
    try container.encodeIfPresent(dueDate, forKey: .dueDate)
    try container.encodeIfPresent(dueDatePhrase, forKey: .dueDatePhrase)
    try container.encodeIfPresent(suggestedDueDate, forKey: .suggestedDueDate)
    try container.encode(isCompleted, forKey: .isCompleted)
    try container.encodeIfPresent(completedAt, forKey: .completedAt)
    try container.encode(remindsAtDue, forKey: .remindsAtDue)
    try container.encodeIfPresent(reminderTime, forKey: .reminderTime)
    try container.encodeIfPresent(privacy, forKey: .privacy)
    try container.encodeIfPresent(trail, forKey: .trail)
  }
}
