"""Regression checks for undo, destructive confirmations and error copy paths."""
from pathlib import Path
import re
import unittest

ROOT = Path(__file__).resolve().parents[2]
APP = ROOT / "App"


def read(name: str) -> str:
    return (APP / name).read_text(encoding="utf-8")


class SafetyControlChecks(unittest.TestCase):
    def test_new_deletions_offer_undo(self):
        checks = {
            "MemoraModel+MailDrafts.swift": ["func deleteMailDraft", "scheduleUndo(", "UndoAction(", "restoreMailDraft"],
            "MemoraModel+Glossary.swift": ["func removeGlossaryTerm", "scheduleUndo(", "UndoAction("],
            "MemoraModel+Residents.swift": ["func deleteResident", "scheduleUndo(", "UndoAction("],
            "MemoraModel+RegisteredLLMs.swift": ["func deleteRegisteredLLM", "scheduleUndo(", "UndoAction(", "registeredLLMs.restore"],
            "MemoraModel+ResearchWatch.swift": ["func removeResearchWatch", "scheduleUndo(", "UndoAction("],
        }
        for name, needles in checks.items():
            source = read(name)
            for needle in needles:
                self.assertIn(needle, source, f"{name} lost {needle}")
        self.assertIn("元に戻す", read("UndoToast.swift"))
        self.assertIn("model.deleteRegisteredLLM(registered.id)", read("RegisteredLLMsView.swift"))

    def test_connection_deletes_confirm_and_remove_secrets_together(self):
        for name in ("MCPServersView.swift", "MCPServiceSettingsView.swift", "WebhookSettingsView.swift"):
            source = read(name)
            self.assertIn("pendingDeletion", source, name)
            self.assertIn(".confirmationDialog(", source, name)
            self.assertIn('role: .destructive', source, name)
        for name in ("MCPServersView.swift", "MCPServiceSettingsView.swift"):
            source = read(name)
            self.assertIn("model.deleteMCPServer(server.id)", source)
            self.assertIn("トークンや認証情報", source)
        self.assertIn("model.deleteWebhook(endpoint.id)", read("WebhookSettingsView.swift"))
        self.assertIn("保存した送り先のURL", read("WebhookSettingsView.swift"))
        mcp = read("MemoraModel+MCP.swift")
        delete = mcp[mcp.index("  func deleteMCPServer("):mcp.index("  /// Connects to a server")]
        self.assertIn("server.tokenAccount", delete)
        self.assertIn("server.oauthAccount", delete)
        hooks = read("MemoraModel+Webhooks.swift")
        delete_hook = hooks[hooks.index("  func deleteWebhook("):hooks.index("  /// Sends a finished summary")]
        self.assertIn("endpoint.keychainAccount", delete_hook)

    def test_ui_errors_use_the_shared_japanese_mapper(self):
        allowed = {"MemoraErrorMessage.swift", "ExternalToolFailure.swift", "ContentView.swift"}
        offenders = []
        for path in APP.rglob("*.swift"):
            if path.name in allowed:
                continue
            for index, line in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
                stripped = line.strip()
                if stripped.startswith("//"):
                    continue
                if ".localizedDescription" in line and "errorDescription" not in line:
                    offenders.append(f"{path.name}:{index}: {stripped[:120]}")
        self.assertEqual(offenders, [], "UI errors must go through MemoraErrorMessage")
        helper = read("MemoraErrorMessage.swift")
        for phrase in ("インターネットに接続されていません", "通信に時間がかかりすぎました",
                       "サーバーに接続できませんでした", "空き容量が足りません",
                       "ファイルを読み込めませんでした", "許可がありません",
                       "うまくいきませんでした。もう一度お試しください。"):
            self.assertIn(phrase, helper)
        self.assertTrue((ROOT / "tools/checks/UserFacingErrorChecks.swift").is_file())


if __name__ == "__main__":
    unittest.main()
