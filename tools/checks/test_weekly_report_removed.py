#!/usr/bin/env python3
"""Guards that the removed weekly-report feature never returns and old reports stay documents."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[2]
APP = ROOT / "App"


def text(relative):
    return (ROOT / relative).read_text()


class WeeklyReportRemovedChecks(unittest.TestCase):
    def test_no_weekly_report_copy_in_app_surfaces(self):
        offenders = []
        for path in sorted(APP.rglob("*.swift")):
            source = path.read_text()
            if "週報" in source:
                offenders.append(str(path.relative_to(ROOT)))
        self.assertEqual(offenders, [], "週報 returned to an app surface")

    def test_weekly_report_builders_and_commands_stay_removed(self):
        for relative in (
            "App/MemoraModel+WeeklyReview.swift",
            "App/WeeklyReviewBuilder.swift",
            "App/WeeklyReviewResult.swift",
            "tools/checks/WeeklyReviewPersistenceChecks.swift",
        ):
            self.assertFalse((ROOT / relative).exists(), relative)
        for path in sorted(APP.rglob("*.swift")):
            source = path.read_text()
            for symbol in ("WeeklyReviewBuilder", "WeeklyReviewResult", "generateWeeklyReview",
                           "weeklyReviewDocument", "週報"):
                self.assertNotIn(symbol, source, f"{symbol} in {path.relative_to(ROOT)}")

    def test_old_weekly_report_documents_still_decode_as_normal_documents(self):
        document = text("App/MemoraDocument.swift")
        for field in ("var weekStart: Date?", "var openedAt: Date?",
                      "var generatedReviewMarkdown: String?"):
            self.assertIn(field, document)
        self.assertIn("Kept only so documents saved by the removed weekly report", document)

    def test_preserved_non_report_features_remain(self):
        journal = text("App/JournalReviewView.swift")
        self.assertIn('weekly ? "週" : "日"', journal)
        self.assertIn("のふりかえりを資料に保存", journal)
        workflows = text("App/MemoraSkill+Workflows.swift")
        self.assertIn('("weekly-plan", "今週の作業プラン"', workflows)
        action = "".join(path.read_text() for path in APP.rglob("*.swift"))
        self.assertIn("今週の変化を成果物にする", action)
        backup = text("App/SettingsBackupView.swift")
        self.assertIn("毎週", backup)
        self.assertIn("自動で書き出す", backup)


if __name__ == "__main__":
    unittest.main()
