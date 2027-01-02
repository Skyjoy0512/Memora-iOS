"""Guard the explicit Bridge snapshot allowlist and sharing-off policy."""
from pathlib import Path
import unittest

APP = Path(__file__).resolve().parents[2] / "App"
BRIDGE = Path(__file__).resolve().parents[2] / "bridge" / "src"


class BridgeSharingScopeChecks(unittest.TestCase):
    def test_settings_default_to_notes_off_and_keep_policy_revision(self):
        source = (APP / "BridgeShareSettings.swift").read_text()
        self.assertIn("var includeNotes = false", source)
        self.assertIn("var policyRevision = 1", source)
        self.assertIn("var pendingRemoval = false", source)
        self.assertIn("var pendingRevocation = false", source)
        self.assertIn("var pendingSync = false", source)
        self.assertIn("enum FolderSelection", source)
        self.assertIn("var folderSelection: FolderSelection = .none", source)
        self.assertIn("folderSelection.rawValue", source)
        self.assertIn("folderSelection != .none", source)
        self.assertIn("pendingRemoval = true", source)
        self.assertIn("policyRevision &+ 1", source)
        self.assertIn("policyFingerprint", source)

    def test_record_body_is_metadata_only(self):
        source = (APP / "BridgeMemorySnapshot.swift").read_text()
        self.assertNotIn("summaryPreview(meeting)", source)
        self.assertIn('title: meeting.displayTitle, body: ""', source)
        self.assertIn("if settings.includeSummaries", source)
        self.assertIn("if settings.includeTranscripts", source)
        self.assertIn("if settings.includeNotes", source)
        self.assertIn('kind: "note"', source)

    def test_knowledge_and_evidence_stay_inside_the_selected_sources(self):
        source = (APP / "BridgeMemorySnapshot.swift").read_text()
        self.assertIn("KnowledgeAccessPolicy.allows", source)
        self.assertIn("knowledge.sourceIDs.allSatisfy(allowedSourceIDs.contains)", source)
        self.assertIn("privacy(for: evidence) != nil", source)
        self.assertIn('case .decision: "decision"', source)
        self.assertIn('case .openQuestion: "open_question"', source)
        self.assertIn("settings.includeDocuments", source)
        self.assertIn("settings.includeTasks", source)
        self.assertIn("settings.includePeople", source)
        self.assertIn('kind: "source"', source)

    def test_tasks_are_scoped_and_sensitive_tasks_excluded(self):
        source = (APP / "BridgeMemorySnapshot.swift").read_text()
        self.assertIn("privacy.classification != .sensitive && RecordAccessPolicy.allows(privacy, purpose: .cloudAI)", source)
        self.assertIn("SampleContent.isSample(task: task)", source)
        self.assertIn("meetingIDs.contains(meetingID)", source)
        self.assertIn("allowedPerson(person)", source)
        self.assertIn("allowedMeeting(meeting)", source)
        self.assertIn("allowedSource(source)", source)
        self.assertIn("allowedDocument(document)", source)
        self.assertIn("documentEffectivePrivacy(document)", source)
        self.assertIn("case .none: return false", source)
        self.assertIn("case .all: return true", source)

    def test_snapshot_carries_the_share_policy(self):
        source = (APP / "BridgeMemorySnapshot.swift").read_text()
        self.assertIn('"sharePolicy": ["enabled": settings.isEnabled, "revision": settings.policyRevision]', source)

    def test_bridge_revokes_and_expires_mirrors(self):
        mirror = (BRIDGE / "mirror.js").read_text()
        self.assertIn("export function disableSharing", mirror)
        self.assertIn("export function workspaceIsActive", mirror)
        self.assertIn("sharing_enabled", mirror)
        self.assertIn("if (!workspaceIsActive(db, workspaceId)) return []", mirror)
        self.assertIn("if (!workspaceIsActive(db, workspaceId)) return null", mirror)
        server = (BRIDGE / "server.js").read_text()
        self.assertIn('pathname === "/v1/mirror/disable"', server)
        self.assertIn('pathname === "/v1/mirror/sync/start"', server)
        self.assertIn('pathname === "/v1/mirror/sync/finalize"', server)
        self.assertNotIn('pathname === "/v1/pairing/start"', server)
        self.assertIn("class PairingGuard", server)
        sync = (BRIDGE / "sync.js").read_text()
        self.assertIn("export function startSyncSession", sync)
        self.assertIn("sync-incomplete", sync)
        self.assertIn("deleteSession", sync)
        self.assertIn("syncSessionStatus", sync)
        self.assertNotIn("applySnapshot(db", sync)
        self.assertIn("INSERT INTO mirror_items", sync)

    def test_mcp_token_expiry_and_knowledge_tools(self):
        pairing = (BRIDGE / "pairing.js").read_text()
        self.assertIn("expires_at", pairing)
        self.assertIn("row.expires_at", pairing)
        mcp = (BRIDGE / "mcp" / "server.js").read_text()
        self.assertIn('"search_notes"', mcp)
        self.assertIn('"get_note"', mcp)
        self.assertIn("knowledgeItems", mcp)


if __name__ == "__main__":
    unittest.main()
