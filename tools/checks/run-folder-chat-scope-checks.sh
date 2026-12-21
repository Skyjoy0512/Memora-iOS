#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
check_dir=$(mktemp -d "${MEMORA_CHECK_ROOT:-${TMPDIR:-/tmp}}/memora-folder-chat-scope.XXXXXX")
trap 'rm -rf "$check_dir"' EXIT
python3 - "$check_dir" <<'PY'
from pathlib import Path
import sys
out = Path(sys.argv[1])
source = Path('App/MemoraModel+Folders.swift').read_text()
start = source.index('  func folderChatScopeCounts(')
end = source.index('  // MARK: - Reading the tree', start)
methods = source[start:end]
fixture = '''import Foundation

@MainActor
final class MemoraModel {
  var spaces: [MemoraSpace] = []
  var meetings: [Meeting] = []
  var projectSources: [ProjectSource] = []
  var documents: [MemoraDocument] = []
  var tasks: [MemoraTask] = []
  var knowledgeItems: [Int] = []
  var knowledgeEvidence: [Int] = []
  var knowledgeEvents: [Int] = []
  var knowledgeContentRevision = 0
  var folderChatScopeCache: [FolderChatScopeCacheKey: FolderChatScopeCounts] = [:]
  var currentTeamID: String?
  var aiWorkspaceGeneration = UUID()
  var isRestoring = false
  var isStoreProtected = false
  var evidenceScope: Set<UUID> = []

  func access<Value>(keyPath: KeyPath<MemoraModel, Value>) {}
  func space(id: UUID) -> MemoraSpace? { spaces.first { $0.id == id } }
  func aiEvidenceFolderIDs(for folderID: UUID) -> Set<UUID> { evidenceScope }
  func projectEvidenceAllowed(_ target: EvidenceTarget, projectID: UUID, cloud: Bool) -> Bool { true }
  func knowledgeProjection(forFolder folderID: UUID) -> KnowledgeProjection { KnowledgeProjection() }
}

enum EvidenceTarget { case meeting(UUID), source(UUID), document(UUID), task(UUID) }

struct MemoraSpace { var id: UUID }
struct KnowledgeProjection { var decisionCount = 0; var openQuestionCount = 0 }

struct Meeting {
  enum Status { case ready, failed, importing, transcribing, waitingForTranscription, waitingForSummary }
  var id: UUID
  var folderIDs: [UUID]
  var transcript: [String] = []
  var summaryKnowledgeText = ""
  var summary = "要約"
  var status: Status = .ready
}

struct ProjectSource {
  var id: UUID
  var folderIDs: [UUID]
  var canProvideText = false
}

struct MemoraDocument {
  enum Kind { case document, slides }
  var id: UUID
  var folderIDs: [UUID]
  var kind: Kind = .document
  var markdown = ""
  var slides: [String] = []
}

struct MemoraTask {
  var id: UUID
  var isCompleted = false
  var meetingID: UUID?
  var dueDate: Date?
}

extension MemoraModel {
''' + methods + '''}
'''
(out / 'Fixture.swift').write_text(fixture)
test = '''import Foundation

@main
@MainActor
struct FolderChatScopeDateChecks {
  static func main() {
    let root = UUID(), child = UUID()
    let model = MemoraModel()
    model.spaces = [MemoraSpace(id: root), MemoraSpace(id: child)]
    model.evidenceScope = [root, child]
    let meeting = Meeting(id: UUID(), folderIDs: [root, child], transcript: ["予算を承認"], summary: "要約", status: .ready)
    let another = Meeting(id: UUID(), folderIDs: [child], transcript: ["次回の確認"], summary: "要約", status: .ready)
    model.meetings = [meeting, another]

    var utc = Calendar(identifier: .gregorian)
    utc.timeZone = TimeZone(secondsFromGMT: 0)!
    var tokyo = Calendar(identifier: .gregorian)
    tokyo.timeZone = TimeZone(identifier: "Asia/Tokyo")!

    func date(_ iso: String) -> Date { ISO8601DateFormatter().date(from: iso)! }
    let day1 = date("2026-12-21T02:00:00Z")
    let day2 = date("2026-12-22T02:00:00Z")
    let due = date("2026-12-21T10:00:00Z")
    let task = MemoraTask(id: UUID(), meetingID: meeting.id, dueDate: due)
    model.tasks = [task]

    let day1Counts = model.folderChatScopeCounts(for: root, cloud: false, now: day1, calendar: utc)
    precondition(day1Counts.openTaskCount == 1 && day1Counts.overdueTaskCount == 0,
                 "a task due today must not be overdue yet")
    precondition(!FolderChatSuggestions.make(
      meetingCount: day1Counts.meetingCount, sourceCount: day1Counts.sourceCount,
      documentCount: day1Counts.documentCount, openTaskCount: day1Counts.openTaskCount,
      overdueTaskCount: day1Counts.overdueTaskCount, decisionCount: day1Counts.decisionCount,
      openQuestionCount: day1Counts.openQuestionCount).map(\\.text).contains("期限を過ぎているタスクを確認して"))

    // Cache hit on the same day keeps the answer.
    let sameDay = model.folderChatScopeCounts(for: root, cloud: false, now: day1, calendar: utc)
    precondition(sameDay == day1Counts)

    // Crossing midnight without clearing the cache must recount the now-overdue task.
    let day2Counts = model.folderChatScopeCounts(for: root, cloud: false, now: day2, calendar: utc)
    precondition(day2Counts.overdueTaskCount == 1,
                 "yesterday's due task must become an overdue candidate after the date changes")
    precondition(FolderChatSuggestions.make(
      meetingCount: day2Counts.meetingCount, sourceCount: day2Counts.sourceCount,
      documentCount: day2Counts.documentCount, openTaskCount: day2Counts.openTaskCount,
      overdueTaskCount: day2Counts.overdueTaskCount, decisionCount: day2Counts.decisionCount,
      openQuestionCount: day2Counts.openQuestionCount).map(\\.text).contains("期限を過ぎているタスクを確認して"))

    // The same instant in another time zone has different day boundaries; the
    // cache key includes both the start of day and the zone so it cannot reuse
    // the UTC count for Tokyo (or vice versa).
    let zoneModel = MemoraModel()
    zoneModel.spaces = [MemoraSpace(id: root)]
    zoneModel.evidenceScope = [root]
    let zoneMeeting = Meeting(id: UUID(), folderIDs: [root], transcript: ["確認"], summary: "要約", status: .ready)
    zoneModel.meetings = [zoneMeeting]
    zoneModel.tasks = [MemoraTask(id: UUID(), meetingID: zoneMeeting.id, dueDate: date("2026-12-21T20:00:00Z"))]
    let instant = date("2026-12-22T02:00:00Z")
    let utcCounts = zoneModel.folderChatScopeCounts(for: root, cloud: false, now: instant, calendar: utc)
    precondition(utcCounts.overdueTaskCount == 1, "20:00 UTC is before the UTC day boundary")
    let tokyoCounts = zoneModel.folderChatScopeCounts(for: root, cloud: false, now: instant, calendar: tokyo)
    precondition(tokyoCounts.overdueTaskCount == 0, "20:00 UTC is still 05:00 on the 22nd in Tokyo")
    let utcAgain = zoneModel.folderChatScopeCounts(for: root, cloud: false, now: instant, calendar: utc)
    precondition(utcAgain == utcCounts)

    // A key without date or zone would collide for the two calls above.
    let a = FolderChatScopeCacheKey(folderID: root, workspaceID: nil, generation: UUID(), cloud: false,
      knowledgeRevision: 0, startOfDay: utc.startOfDay(for: instant), timeZoneID: utc.timeZone.identifier)
    let b = FolderChatScopeCacheKey(folderID: root, workspaceID: nil, generation: a.generation, cloud: false,
      knowledgeRevision: 0, startOfDay: tokyo.startOfDay(for: instant), timeZoneID: tokyo.timeZone.identifier)
    precondition(a != b)
    print("FolderChatScopeDateChecks: passed (production folderChatScopeCounts cache key covers date and time zone; fixed UTC/Tokyo date fixtures check overdue rollover and cached zone separation)")
  }
}
'''
(out / 'Checks.swift').write_text(test)
PY
swiftc App/FolderChatSuggestions.swift "$check_dir/Fixture.swift" "$check_dir/Checks.swift" -o "$check_dir/checks"
"$check_dir/checks"
