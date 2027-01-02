import Foundation

// Narrow surface used only by the scope-filtering overload of the production
// access policy; the snapshot generator calls the resolved-evidence overload.
struct KnowledgeSnapshot {
  var evidence: [KnowledgeEvidence] = []
}
struct KnowledgeScope {
  func allows(_ item: KnowledgeItem) -> Bool { true }
}

// Minimal model surface for exercising the production BridgeMemorySnapshot
// generator against fixed fixtures without touching the app database. The
// privacy and Knowledge access policy files under test are the real app files.
struct TranscriptSegment {
  var timestamp: TimeInterval
  var speaker: String
  var text: String
}

enum MeetingSource: String { case recording }
enum RecordPrivacyTarget: Hashable {
  case meeting(UUID)
  case journal(UUID)
  case task(UUID)
  case person(UUID)
}
struct AIRecordReference: Hashable {
  var target: RecordPrivacyTarget
  var fingerprint: String
}
struct ArtifactProjectSourceReference: Hashable {
  var id: UUID
  var projectID: UUID?
  var fingerprint: String
}
struct ArtifactProvenance: Hashable {
  var records: [AIRecordReference] = []
  var projectSources: [ArtifactProjectSourceReference] = []
}
struct Meeting {
  var id: UUID
  var title: String
  var createdAt = Date(timeIntervalSince1970: 1_800_000_000)
  var duration: TimeInterval = 600
  var source: MeetingSource = .recording
  var summary: String
  var notes: String = ""
  var transcript: [TranscriptSegment] = []
  var spaceID: UUID?
  var additionalSpaceIDs: [UUID]?
  var privacy = RecordPrivacy()
  var participantIDs: [UUID]?
  var displayTitle: String { title }
  var effectivePrivacy: RecordPrivacy { privacy }
}

struct ProjectSource {
  enum Kind: String { case pdf, web, note, image }
  enum ProcessingStatus: String { case pending, processing, ready, unavailable, failed }
  enum TextCoverage: String { case complete, partial }
  var id: UUID
  var projectID: UUID?
  var additionalProjectIDs: [UUID]?
  var kind: Kind
  var title: String
  var originalURL: URL?
  var extractedTextReference: String?
  var processingStatus: ProcessingStatus = .ready
  var textCoverage: TextCoverage? = .complete
  var pageCount: Int?
  var privacy = RecordPrivacy()
  var summary: String?
  var updatedAt = Date(timeIntervalSince1970: 1_800_000_000)
}

struct MemoraDocument {
  enum Kind: String { case document, slides }
  struct DraftOrigin {
    var taskID: UUID
    var meetingID: UUID
  }
  var id: UUID
  var title: String
  var kind: Kind = .document
  var markdown: String = ""
  var plainText: String
  var spaceID: UUID?
  var additionalSpaceIDs: [UUID]?
  var sourceProjectFileIDs: [UUID]?
  var sourceRecordIDs: [UUID]?
  var provenance: ArtifactProvenance?
  var draftOrigin: DraftOrigin?
  var updatedAt = Date(timeIntervalSince1970: 1_800_000_000)
}

enum TaskProgress: String { case notStarted }
struct MemoraTask {
  var id: UUID
  var title: String
  var detail: String = ""
  var assignee: String?
  var dueDate: Date?
  var workDate: Date?
  var completedAt: Date?
  var isCompleted = false
  var progress: TaskProgress = .notStarted
  var meetingID: UUID?
  var privacy: RecordPrivacy?
}

struct Person {
  var id: UUID
  var name: String
  var note: String?
  var privacy = RecordPrivacy()
  var effectivePrivacy: RecordPrivacy {
    var value = privacy
    if value.classification == .unknown || value.classification == .general {
      value.classification = .personal
    }
    return value
  }
}

struct MemoraSpace {
  var id: UUID
  var name: String
  var parentFolderID: UUID?
}

final class MemoraModel {
  var meetings: [Meeting] = []
  var spaces: [MemoraSpace] = []
  var projectSources: [ProjectSource] = []
  var documents: [MemoraDocument] = []
  var tasks: [MemoraTask] = []
  var people: [Person] = []
  var knowledgeItems: [KnowledgeItem] = []
  var knowledgeEvidence: [KnowledgeEvidence] = []
  var knowledgeEvents: [KnowledgeEvent] = []
}

struct ProjectSourceText {
  var text: String
  var page: Int?
  var time: TimeInterval?
}
enum ProjectSourceTextReader {
  static let blocks: [String: [ProjectSourceText]] = [
    "pdf.txt": [ProjectSourceText(text: "EXTRACTED_PDF_TEXT", page: 1, time: nil)],
    "note.txt": [ProjectSourceText(text: "NOTE_SOURCE_SECRET", page: nil, time: nil)]
  ]
  static func read(_ reference: String) throws -> [ProjectSourceText] {
    guard let value = blocks[reference] else { throw NSError(domain: "fixture", code: 1) }
    return value
  }
}

enum SampleContent {
  static let sampleMeetingID = UUID(uuidString: "AAAAAAAA-0000-0000-0000-000000000001")!
  static let sampleSpaceID = UUID(uuidString: "AAAAAAAA-0000-0000-0000-000000000002")!
  static let samplePersonID = UUID(uuidString: "AAAAAAAA-0000-0000-0000-000000000003")!
  static func isSample(meetingID: UUID) -> Bool { meetingID == sampleMeetingID }
  static func isSample(spaceID: UUID) -> Bool { spaceID == sampleSpaceID }
  static func isSample(personID: UUID) -> Bool { personID == samplePersonID }
  static func isSample(task: MemoraTask) -> Bool { task.id == sampleMeetingID }
}

@main
@MainActor
struct BridgeSnapshotChecks {
  static func uuid(_ suffix: String) -> UUID {
    let hex = suffix.utf8.map { String(format: "%02x", $0) }.joined()
    return UUID(uuidString: "10000000-0000-0000-0000-0000\(hex)")!
  }

  static func evidence(id: String, type: KnowledgeSourceType, source: UUID, excerpt: String) -> KnowledgeEvidence {
    KnowledgeEvidence(id: uuid(id), sourceType: type, sourceID: source, excerpt: excerpt, extractionVersion: 1)
  }

  static func knowledge(id: String, kind: KnowledgeKind, subject: String, value: String,
                        sources: [UUID], evidenceIDs: [UUID], review: KnowledgeReviewState = .confirmed) -> KnowledgeItem {
    KnowledgeItem(id: uuid(id), kind: kind, subject: subject, currentValue: value,
                  status: kind == .decision ? .active : .unresolved, reviewState: review,
                  origin: .summaryExtraction, effectiveAt: Date(timeIntervalSince1970: 1_800_000_000),
                  evidenceIDs: evidenceIDs, sourceIDs: sources)
  }

  static func cloudAllowed(_ classification: RecordPrivacy.Classification = .general) -> RecordPrivacy {
    var privacy = RecordPrivacy(classification: classification)
    privacy.allowsCloudAI = true
    return privacy
  }

  static func makeFixture() -> MemoraModel {
    let a = uuid("A001"), child = uuid("A002"), b = uuid("B001")
    let meetingA = uuid("M001"), meetingChild = uuid("M002"), meetingB = uuid("M003")
    let sensitiveMeeting = uuid("M004"), sampleMeeting = SampleContent.sampleMeetingID, unfiled = uuid("M005")
    let deniedMeeting = uuid("M006"), unknownMeeting = uuid("M007")
    let pdf = uuid("S001"), note = uuid("S002"), sensitiveSource = uuid("S003"), webB = uuid("S004")
    let deniedSource = uuid("S005")
    let docA = uuid("D001"), docB = uuid("D002"), docDenied = uuid("D003")
    let docUnknownOrigin = uuid("D004"), docNoOrigin = uuid("D005")
    let taskA = uuid("T001"), taskSensitive = uuid("T002"), taskB = uuid("T003"), taskUnfiled = uuid("T004")
    let taskDenied = uuid("T005"), taskUnknown = uuid("T006")
    let personOne = uuid("P001"), personSensitive = uuid("P002"), personUnused = uuid("P003")
    let personDenied = uuid("P004")

    let model = MemoraModel()
    model.spaces = [
      MemoraSpace(id: a, name: "Folder A", parentFolderID: nil),
      MemoraSpace(id: child, name: "Child A", parentFolderID: a),
      MemoraSpace(id: b, name: "Folder B", parentFolderID: nil)
    ]
    model.meetings = [
      Meeting(id: meetingA, title: "Meeting A", summary: "SUMMARY_SECRET_A", notes: "NOTE_SECRET_A",
              transcript: [TranscriptSegment(timestamp: 1, speaker: "A", text: "TRANSCRIPT_SECRET_A")],
              spaceID: a, privacy: cloudAllowed(), participantIDs: [personOne, personSensitive, personDenied]),
      Meeting(id: meetingChild, title: "Meeting Child", summary: "SUMMARY_CHILD", notes: "NOTE_CHILD",
              transcript: [TranscriptSegment(timestamp: 2, speaker: "C", text: "TRANSCRIPT_CHILD")],
              spaceID: child, privacy: cloudAllowed()),
      Meeting(id: meetingB, title: "Meeting B", summary: "SUMMARY_B", notes: "NOTE_B",
              transcript: [TranscriptSegment(timestamp: 3, speaker: "B", text: "TRANSCRIPT_B")],
              spaceID: b, privacy: cloudAllowed()),
      Meeting(id: sensitiveMeeting, title: "SENSITIVE_MEETING", summary: "SENSITIVE_SUMMARY",
              transcript: [TranscriptSegment(timestamp: 4, speaker: "S", text: "SENSITIVE_TRANSCRIPT")],
              spaceID: a, privacy: cloudAllowed(.sensitive)),
      Meeting(id: sampleMeeting, title: "SAMPLE_MEETING", summary: "SAMPLE_SUMMARY",
              spaceID: SampleContent.sampleSpaceID, privacy: cloudAllowed()),
      Meeting(id: unfiled, title: "Unfiled Meeting", summary: "SUMMARY_UNFILED",
              privacy: cloudAllowed()),
      Meeting(id: deniedMeeting, title: "DENIED_MEETING", summary: "DENIED_SUMMARY",
              transcript: [TranscriptSegment(timestamp: 5, speaker: "D", text: "DENIED_TRANSCRIPT")],
              spaceID: a, privacy: RecordPrivacy(classification: .general)),
      Meeting(id: unknownMeeting, title: "UNKNOWN_MEETING", summary: "UNKNOWN_SUMMARY",
              spaceID: a, privacy: {
                var privacy = RecordPrivacy(classification: .unknown)
                privacy.allowsCloudAI = true
                return privacy
              }())
    ]
    model.projectSources = [
      ProjectSource(id: pdf, projectID: a, kind: .pdf, title: "PDF A",
                    originalURL: URL(string: "https://example.invalid/doc?token=SECRET_QUERY#frag"),
                    extractedTextReference: "pdf.txt", pageCount: 2,
                    privacy: cloudAllowed()),
      ProjectSource(id: note, projectID: a, kind: .note, title: "Note A",
                    extractedTextReference: "note.txt", privacy: cloudAllowed()),
      ProjectSource(id: sensitiveSource, projectID: a, kind: .pdf, title: "SENSITIVE_SOURCE",
                    privacy: cloudAllowed(.sensitive), summary: "SOURCE_SENSITIVE_TEXT"),
      ProjectSource(id: webB, projectID: b, kind: .web, title: "Web B",
                    privacy: cloudAllowed(), summary: "SOURCE_B_TEXT"),
      ProjectSource(id: deniedSource, projectID: a, kind: .pdf, title: "DENIED_SOURCE",
                    privacy: RecordPrivacy(classification: .general), summary: "DENIED_SOURCE_TEXT")
    ]
    model.documents = [
      MemoraDocument(id: docA, title: "Doc A", markdown: "DOC_A_BODY", plainText: "DOC_A_BODY", spaceID: a,
                     sourceRecordIDs: [meetingA]),
      MemoraDocument(id: docB, title: "Doc B", markdown: "DOC_B_BODY", plainText: "DOC_B_BODY", spaceID: b,
                     sourceRecordIDs: [meetingB]),
      MemoraDocument(id: docDenied, title: "DENIED_DOC", markdown: "DENIED_DOC_BODY",
                     plainText: "DENIED_DOC_BODY", spaceID: a, sourceRecordIDs: [deniedMeeting]),
      MemoraDocument(id: docUnknownOrigin, title: "UNKNOWN_ORIGIN_DOC", markdown: "UNKNOWN_ORIGIN_BODY",
                     plainText: "UNKNOWN_ORIGIN_BODY", spaceID: a, sourceRecordIDs: [uuid("M999")]),
      MemoraDocument(id: docNoOrigin, title: "NO_ORIGIN_DOC", markdown: "NO_ORIGIN_BODY",
                     plainText: "NO_ORIGIN_BODY", spaceID: a)
    ]
    model.tasks = [
      MemoraTask(id: taskA, title: "Task A", detail: "TASK_A_DETAIL", meetingID: meetingA,
                 privacy: cloudAllowed()),
      MemoraTask(id: taskSensitive, title: "SENSITIVE_TASK", detail: "TASK_SENSITIVE_DETAIL",
                 meetingID: meetingA, privacy: cloudAllowed(.sensitive)),
      MemoraTask(id: taskB, title: "Task B", detail: "TASK_B_DETAIL", meetingID: meetingB),
      MemoraTask(id: taskUnfiled, title: "Task Unfiled", detail: "TASK_UNFILED_DETAIL",
                 privacy: cloudAllowed()),
      MemoraTask(id: taskDenied, title: "DENIED_TASK", detail: "DENIED_TASK_DETAIL",
                 meetingID: meetingA, privacy: RecordPrivacy(classification: .general)),
      MemoraTask(id: taskUnknown, title: "UNKNOWN_TASK", detail: "UNKNOWN_TASK_DETAIL",
                 privacy: {
                   var privacy = RecordPrivacy(classification: .unknown)
                   privacy.allowsCloudAI = true
                   return privacy
                 }())
    ]
    model.people = [
      Person(id: personOne, name: "Person One", note: "PERSON_ONE_NOTE", privacy: cloudAllowed()),
      Person(id: personSensitive, name: "SENSITIVE_PERSON", note: "SENSITIVE_PERSON_NOTE",
             privacy: cloudAllowed(.sensitive)),
      Person(id: personUnused, name: "Unused Person", note: "UNUSED_PERSON_NOTE", privacy: cloudAllowed()),
      Person(id: personDenied, name: "DENIED_PERSON", note: "DENIED_PERSON_NOTE",
             privacy: RecordPrivacy(classification: .general))
    ]

    let evMeeting = evidence(id: "E001", type: .meeting, source: meetingA, excerpt: "TRANSCRIPT_SECRET_A")
    let evChild = evidence(id: "E002", type: .meeting, source: meetingChild, excerpt: "TRANSCRIPT_CHILD")
    let evB = evidence(id: "E003", type: .meeting, source: meetingB, excerpt: "TRANSCRIPT_B")
    let evPdf = evidence(id: "E004", type: .source, source: pdf, excerpt: "EXTRACTED_PDF_TEXT")
    let evNote = evidence(id: "E005", type: .source, source: note, excerpt: "NOTE_SOURCE_SECRET")
    let evDoc = evidence(id: "E006", type: .document, source: docA, excerpt: "DOC_A_BODY")
    let evSensitiveMeeting = evidence(id: "E007", type: .meeting, source: sensitiveMeeting, excerpt: "SENSITIVE_TRANSCRIPT")
    let evSensitiveSource = evidence(id: "E008", type: .source, source: sensitiveSource, excerpt: "SOURCE_SENSITIVE_TEXT")
    let evTask = evidence(id: "E009", type: .task, source: taskA, excerpt: "TASK_A_DETAIL")
    let evPerson = evidence(id: "E010", type: .person, source: personOne, excerpt: "PERSON_ONE_NOTE")
    model.knowledgeEvidence = [evMeeting, evChild, evB, evPdf, evNote, evDoc,
                               evSensitiveMeeting, evSensitiveSource, evTask, evPerson]
    let kA = knowledge(id: "K001", kind: .decision, subject: "Decision A", value: "VALUE_A",
                       sources: [meetingA], evidenceIDs: [evMeeting.id])
    let kChild = knowledge(id: "K002", kind: .openQuestion, subject: "Question Child", value: "VALUE_CHILD",
                           sources: [meetingChild], evidenceIDs: [evChild.id])
    let kSource = knowledge(id: "K003", kind: .decision, subject: "Decision Source", value: "VALUE_SOURCE",
                            sources: [pdf], evidenceIDs: [evPdf.id])
    let kNote = knowledge(id: "K004", kind: .decision, subject: "Decision Note", value: "VALUE_NOTE",
                          sources: [note], evidenceIDs: [evNote.id])
    let kDoc = knowledge(id: "K005", kind: .decision, subject: "Decision Doc", value: "VALUE_DOC",
                         sources: [docA], evidenceIDs: [evDoc.id])
    let kTask = knowledge(id: "K006", kind: .decision, subject: "Decision Task", value: "VALUE_TASK",
                          sources: [taskA], evidenceIDs: [evTask.id])
    let kPerson = knowledge(id: "K007", kind: .decision, subject: "Decision Person", value: "VALUE_PERSON",
                            sources: [personOne], evidenceIDs: [evPerson.id])
    let kMixed = knowledge(id: "K008", kind: .decision, subject: "Mixed Folders", value: "VALUE_MIXED",
                           sources: [meetingA, meetingB], evidenceIDs: [evMeeting.id, evB.id])
    let kSensitive = knowledge(id: "K009", kind: .decision, subject: "Sensitive Meeting", value: "VALUE_SENSITIVE",
                               sources: [sensitiveMeeting], evidenceIDs: [evSensitiveMeeting.id])
    let kSensitiveSource = knowledge(id: "K010", kind: .decision, subject: "Sensitive Source", value: "VALUE_SENSITIVE_SOURCE",
                                     sources: [sensitiveSource], evidenceIDs: [evSensitiveSource.id])
    let kRejected = knowledge(id: "K011", kind: .decision, subject: "Rejected", value: "VALUE_REJECTED",
                              sources: [meetingA], evidenceIDs: [evMeeting.id], review: .rejected)
    model.knowledgeItems = [kA, kChild, kSource, kNote, kDoc, kTask, kPerson, kMixed, kSensitive, kSensitiveSource, kRejected]
    model.knowledgeEvents = [
      KnowledgeEvent(id: uuid("V001"), knowledgeItemID: kA.id, eventType: .reaffirmed,
                     previousValue: "OLD_A", newValue: "VALUE_A",
                     effectiveAt: Date(timeIntervalSince1970: 1_800_000_000), evidenceIDs: [evMeeting.id],
                     origin: .summaryExtraction, reviewState: .confirmed),
      KnowledgeEvent(id: uuid("V002"), knowledgeItemID: kA.id, eventType: .updated,
                     previousValue: "OLD_SENSITIVE", newValue: "VALUE_A",
                     effectiveAt: Date(timeIntervalSince1970: 1_800_000_100), evidenceIDs: [evSensitiveMeeting.id],
                     origin: .summaryExtraction, reviewState: .confirmed)
    ]
    return model
  }

  static func settings(all: Bool = false, folders: [UUID] = [], allFolders: Bool = true,
                       summaries: Bool = true, transcripts: Bool = true,
                       notes: Bool = false, knowledge: Bool = false, tasks: Bool = false, documents: Bool = false,
                       people: Bool = false) -> BridgeShareSettings {
    var value = BridgeShareSettings()
    value.isEnabled = true
    value.includeSummaries = summaries
    value.includeTranscripts = transcripts
    value.includeNotes = notes
    value.includeKnowledge = knowledge
    value.includeTasks = tasks
    value.includeDocuments = documents
    value.includePeople = people
    value.folderIDs = folders
    value.folderSelection = !folders.isEmpty ? .selected : (allFolders ? .all : .none)
    if all {
      value.includeSummaries = true
      value.includeTranscripts = true
      value.includeNotes = true
      value.includeKnowledge = true
      value.includeTasks = true
      value.includeDocuments = true
      value.includePeople = true
    }
    return value
  }

  static func itemIDs(_ snapshot: [String: Any]) -> [String] {
    (snapshot["items"] as? [[String: Any]] ?? []).compactMap { $0["itemID"] as? String }
  }

  static func item(_ snapshot: [String: Any], id: String) -> [String: Any]? {
    (snapshot["items"] as? [[String: Any]] ?? []).first { ($0["itemID"] as? String) == id }
  }

  static func scenario(_ name: String, model: MemoraModel, settings: BridgeShareSettings,
                       required: [String], forbidden: [String], forbiddenStrings: [String]) throws -> [String: Any] {
    let snapshot = try BridgeMemorySnapshot.make(model: model, settings: settings)
    let ids = itemIDs(snapshot)
    let data = try JSONSerialization.data(withJSONObject: snapshot, options: [.sortedKeys])
    let text = String(decoding: data, as: UTF8.self)
    for id in required {
      precondition(ids.contains(id), "\(name): missing required \(id); got \(ids)")
    }
    for id in forbidden {
      precondition(!ids.contains(id), "\(name): included forbidden \(id)")
      precondition(!text.contains(id), "\(name): forbidden id leaked in payload \(id)")
    }
    for value in forbiddenStrings {
      precondition(!text.contains(value), "\(name): forbidden string leaked: \(value)")
    }
    if name == "folder_a_all" {
      precondition(ids.contains("record:\(uuid("M002"))"), "subfolder meeting not included")
      precondition(!ids.contains("record:\(uuid("M003"))"), "unrelated folder leaked")
    }
    if name == "folder_b_all" {
      precondition(ids.contains("record:\(uuid("M003"))"))
      precondition(!ids.contains("record:\(uuid("M001"))"))
    }
    if name == "documents_only" {
      precondition(ids == ["document:\(uuid("D001"))", "project:\(uuid("A001"))"] || ids == ["document:\(uuid("D001"))"],
                   "unexpected document-only ids \(ids)")
    }
    if name == "empty" {
      precondition(ids.isEmpty, "empty snapshot has items: \(ids)")
    }
    let requiredItems: [[String: Any]] = ids.filter { required.contains($0) || required.isEmpty }.compactMap { id in
      guard let item = item(snapshot, id: id) else { return nil }
      return ["itemID": id, "kind": item["kind"] as? String ?? "", "recordID": item["recordID"] as? String ?? ""]
    }
    return [
      "name": name,
      "snapshot": snapshot,
      "required": required,
      "forbidden": forbidden,
      "forbiddenStrings": forbiddenStrings,
      "requiredItems": requiredItems.filter { required.contains($0["itemID"] as? String ?? "") }
    ]
  }

  static func main() throws {
    let model = makeFixture()
    let a = uuid("A001"), b = uuid("B001")
    let meetingA = "record:\(uuid("M001"))", meetingB = "record:\(uuid("M003"))"
    let child = "record:\(uuid("M002"))", sensitive = "record:\(uuid("M004"))"
    let sample = "record:\(SampleContent.sampleMeetingID.uuidString)"
    let pdf = "source:\(uuid("S001"))", note = "note:\(uuid("S002"))", sensitiveSource = "source:\(uuid("S003"))"
    let docA = "document:\(uuid("D001"))", docB = "document:\(uuid("D002"))"
    let taskA = "task:\(uuid("T001"))", taskSensitive = "task:\(uuid("T002"))", taskB = "task:\(uuid("T003"))"
    let taskUnfiled = "task:\(uuid("T004"))"
    let personOne = "person:\(uuid("P001"))", personSensitive = "person:\(uuid("P002"))", personUnused = "person:\(uuid("P003"))"
    let kA = "knowledge:\(uuid("K001"))", kChild = "knowledge:\(uuid("K002"))"
    let kSource = "knowledge:\(uuid("K003"))", kNote = "knowledge:\(uuid("K004"))"
    let kDoc = "knowledge:\(uuid("K005"))", kMixed = "knowledge:\(uuid("K008"))"
    let kTask = "knowledge:\(uuid("K006"))", kPerson = "knowledge:\(uuid("K007"))"
    let kSensitive = "knowledge:\(uuid("K009"))", kSensitiveSource = "knowledge:\(uuid("K010"))"
    let kRejected = "knowledge:\(uuid("K011"))"
    let evMeeting = "evidence:\(uuid("E001"))", eventA = "knowledge_event:\(uuid("V001"))"
    let eventSensitive = "knowledge_event:\(uuid("V002"))"

    var scenarios: [[String: Any]] = []
    scenarios.append(try scenario("all_default", model: model, settings: settings(),
      required: [meetingA, "summary:\(uuid("M001"))", "transcript:\(uuid("M001"))", meetingB, child,
                 "project:\(uuid("A001"))"],
      forbidden: ["note:\(uuid("M001"))", sensitive, sample, pdf, docA, taskA, personOne, kA],
      forbiddenStrings: ["SENSITIVE_SUMMARY", "SENSITIVE_TRANSCRIPT", "SAMPLE_SUMMARY", "NOTE_SECRET_A"]))
    scenarios.append(try scenario("all_enabled_all_folders", model: model, settings: settings(all: true),
      required: [meetingA, "note:\(uuid("M001"))", child, "note:\(uuid("M002"))", pdf, note, docA, taskA, personOne,
                 kA, evMeeting, eventA, kSource, kNote, kDoc, kTask, kPerson, kMixed, taskUnfiled],
      forbidden: [sensitive, sample, sensitiveSource, taskSensitive, personSensitive, personUnused,
                  kSensitive, kSensitiveSource, kRejected, eventSensitive],
      forbiddenStrings: ["SENSITIVE_MEETING", "SENSITIVE_SUMMARY", "SENSITIVE_TRANSCRIPT", "SENSITIVE_SOURCE",
                        "SOURCE_SENSITIVE_TEXT", "SENSITIVE_PERSON", "SENSITIVE_PERSON_NOTE", "SENSITIVE_TASK",
                        "TASK_SENSITIVE_DETAIL", "VALUE_SENSITIVE", "VALUE_REJECTED", "OLD_SENSITIVE", "SECRET_QUERY"]))
    scenarios.append(try scenario("folder_a_all", model: model, settings: settings(all: true, folders: [a]),
      required: [meetingA, child, pdf, note, docA, taskA, personOne, kA, kChild, kSource, kNote, kDoc, kTask, kPerson],
      forbidden: [meetingB, docB, taskB, taskUnfiled, kMixed, sensitive, "record:\(uuid("M005"))"],
      forbiddenStrings: ["SUMMARY_B", "TRANSCRIPT_B", "DOC_B_BODY", "TASK_B_DETAIL", "SOURCE_B_TEXT", "VALUE_MIXED"]))
    scenarios.append(try scenario("folder_b_all", model: model, settings: settings(all: true, folders: [b]),
      required: [meetingB, "source:\(uuid("S004"))", docB, taskB],
      forbidden: [meetingA, child, pdf, note, docA, taskA, personOne, kA, kMixed],
      forbiddenStrings: ["SUMMARY_SECRET_A", "TRANSCRIPT_SECRET_A", "EXTRACTED_PDF_TEXT", "NOTE_SOURCE_SECRET",
                        "DOC_A_BODY", "TASK_A_DETAIL", "PERSON_ONE_NOTE", "VALUE_A"]))
    scenarios.append(try scenario("summaries_off", model: model,
      settings: settings(summaries: false, transcripts: true, knowledge: true, documents: true),
      required: [meetingA, "transcript:\(uuid("M001"))", pdf, docA, kA, evMeeting, eventA, kSource, kDoc],
      forbidden: ["summary:\(uuid("M001"))", kNote, note],
      forbiddenStrings: ["SUMMARY_SECRET_A", "NOTE_SOURCE_SECRET"]))
    scenarios.append(try scenario("transcript_off_knowledge_on", model: model,
      settings: settings(summaries: true, transcripts: false, notes: true, knowledge: true, documents: true),
      required: [meetingA, "summary:\(uuid("M001"))", "note:\(uuid("M001"))", note, pdf, docA, kSource, kDoc, kNote],
      forbidden: ["transcript:\(uuid("M001"))", kA, evMeeting, eventA, kChild, kMixed],
      forbiddenStrings: ["TRANSCRIPT_SECRET_A", "TRANSCRIPT_CHILD", "VALUE_A", "OLD_A"]))
    scenarios.append(try scenario("notes_off_documents_off", model: model,
      settings: settings(notes: false, knowledge: true, tasks: false, documents: false, people: false),
      required: [meetingA, kA, evMeeting, eventA],
      forbidden: ["note:\(uuid("M001"))", note, pdf, docA, kSource, kNote, kDoc, taskA, personOne],
      forbiddenStrings: ["NOTE_SECRET_A", "NOTE_SOURCE_SECRET", "EXTRACTED_PDF_TEXT", "DOC_A_BODY"]))
    scenarios.append(try scenario("notes_on_documents_off", model: model,
      settings: settings(notes: true, knowledge: true, documents: false),
      required: ["note:\(uuid("M001"))", note, kNote],
      forbidden: [pdf, docA, kSource, kDoc],
      forbiddenStrings: ["EXTRACTED_PDF_TEXT", "DOC_A_BODY"]))
    scenarios.append(try scenario("documents_only", model: {
      let value = MemoraModel()
      value.spaces = model.spaces
      var origin = model.meetings[0]
      origin.spaceID = b
      value.meetings = [origin]
      value.documents = [model.documents[0]]
      return value
    }(), settings: settings(folders: [a], summaries: false, transcripts: false, documents: true),
      required: [docA], forbidden: [pdf, note, meetingA], forbiddenStrings: ["TRANSCRIPT_SECRET_A"]))
    scenarios.append(try scenario("empty", model: {
      let value = MemoraModel()
      value.spaces = model.spaces
      value.tasks = [MemoraTask(id: uuid("T900"), title: "No share")]
      return value
    }(), settings: settings(summaries: false, transcripts: false, documents: true),
      required: [], forbidden: [taskUnfiled], forbiddenStrings: ["No share"]))
    scenarios.append(try scenario("people_and_tasks", model: model,
      settings: settings(all: true, folders: [a]),
      required: [taskA, personOne, kPerson],
      forbidden: [taskSensitive, personSensitive, personUnused, taskB, taskUnfiled],
      forbiddenStrings: ["SENSITIVE_PERSON", "TASK_SENSITIVE_DETAIL", "UNUSED_PERSON_NOTE", "TASK_UNFILED_DETAIL"]))
    scenarios.append(try scenario("folder_all_with_unfiled", model: model, settings: settings(all: true),
      required: ["record:\(uuid("M005"))", taskUnfiled],
      forbidden: [sensitive, sample, taskSensitive, personSensitive],
      forbiddenStrings: ["SENSITIVE_SUMMARY", "SAMPLE_SUMMARY"]))

    let deniedMeeting = "record:\(uuid("M006"))", unknownMeeting = "record:\(uuid("M007"))"
    let deniedSource = "source:\(uuid("S005"))"
    let docDenied = "document:\(uuid("D003"))", docUnknownOrigin = "document:\(uuid("D004"))"
    let docNoOrigin = "document:\(uuid("D005"))"
    let taskDenied = "task:\(uuid("T005"))", taskUnknown = "task:\(uuid("T006"))"
    let personDenied = "person:\(uuid("P004"))"
    scenarios.append(try scenario("unselected_sends_nothing", model: model,
      settings: settings(all: true, allFolders: false),
      required: [],
      forbidden: [meetingA, meetingB, child, "record:\(uuid("M005"))", pdf, note, docA, docB, taskA,
                  taskUnfiled, personOne, kA, kSource, kDoc, kTask, kPerson, eventA, evMeeting],
      forbiddenStrings: ["SUMMARY_SECRET_A", "TRANSCRIPT_SECRET_A", "DOC_A_BODY", "TASK_A_DETAIL",
                        "PERSON_ONE_NOTE", "EXTRACTED_PDF_TEXT", "VALUE_A"]))
    scenarios.append(try scenario("permission_and_origin_excluded", model: model,
      settings: settings(all: true),
      required: [meetingA, pdf, note, docA, taskA, personOne, kA, evMeeting, eventA],
      forbidden: [deniedMeeting, unknownMeeting, sensitive, sample, deniedSource, sensitiveSource,
                  docDenied, docUnknownOrigin, docNoOrigin, taskDenied, taskUnknown, taskSensitive,
                  personDenied, personSensitive, personUnused, kSensitive, kSensitiveSource, kRejected],
      forbiddenStrings: ["DENIED_SUMMARY", "DENIED_TRANSCRIPT", "UNKNOWN_SUMMARY", "DENIED_SOURCE_TEXT",
                        "DENIED_DOC_BODY", "UNKNOWN_ORIGIN_BODY", "NO_ORIGIN_BODY", "DENIED_TASK_DETAIL",
                        "UNKNOWN_TASK_DETAIL", "DENIED_PERSON_NOTE", "SENSITIVE_SUMMARY",
                        "SENSITIVE_TRANSCRIPT", "SENSITIVE_PERSON_NOTE", "VALUE_SENSITIVE"]))

    let output = URL(fileURLWithPath: CommandLine.arguments[1])
    let data = try JSONSerialization.data(withJSONObject: scenarios, options: [.prettyPrinted, .sortedKeys])
    try data.write(to: output)
    print("BridgeSnapshotChecks: generated \(scenarios.count) production snapshots")
  }
}
