"""Exercise QA mode planning, artifact pruning and Bitrig output parsing."""
import importlib.util
import json
import os
from pathlib import Path
import shutil
import tempfile
import time
import unittest

SPEC = importlib.util.spec_from_file_location("qa_mode", Path(__file__).with_name("run-qa-mode.py"))
qa_mode = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(qa_mode)


class QaModeChecks(unittest.TestCase):
    def test_explicit_and_auto_modes_record_rationale(self):
        self.assertEqual(qa_mode.decide_mode("full", ["AGENTS.md"], 1)[0], "full")
        self.assertEqual(qa_mode.decide_mode("auto", ["AGENTS.md"], 0)[0], "quick")
        self.assertEqual(qa_mode.decide_mode("auto", ["App/Example.swift"], 12)[0], "quick")
        self.assertEqual(qa_mode.decide_mode("auto", ["App/A.swift", "App/B.swift"], 120)[0], "standard")
        self.assertEqual(qa_mode.decide_mode("auto", ["Project.json"], 1)[0], "full")
        self.assertEqual(qa_mode.decide_mode("auto", ["Shared/Foo.swift"], 1)[0], "full")
        mode, reason = qa_mode.decide_mode("auto", ["App/MeetingTranscriptContent.swift"], 12)
        self.assertEqual(mode, "quick")
        self.assertIn("small single-file", reason)

    def test_scope_classification_and_selector_mapping(self):
        self.assertEqual(qa_mode.classify_scope(["App/MeetingTranscriptContent.swift"]), ["transcript"])
        self.assertEqual(qa_mode.classify_scope(["App/AgentPromptSuggestionsView.swift"]), ["chat"])
        self.assertIn("docs", qa_mode.classify_scope(["docs/QUALITY_TESTING.md"]))
        selectors = qa_mode.scope_selectors(["transcript"])
        files = [path for path, _ in selectors]
        self.assertIn("tests/summary-reading-accessibility.e2e.ts", files)
        self.assertIn("tests/polish-accessibility.e2e.ts", files)
        self.assertEqual(qa_mode.scope_selectors([]), [("tests/design-accessibility.e2e.ts", None)])

    def test_bitrig_build_output_parser_ignores_warning_text(self):
        payload = {
            "builds": [{"apps": ["/tmp/Memora.app/123/Memora.app"], "result": "succeeded"}],
            "result": "success",
        }
        output = "Log: /tmp/log\n** BUILD SUCCEEDED ** 1 warning\n" + json.dumps(payload, indent=2)
        parsed = qa_mode.parse_bitrig_build_output(output)
        self.assertEqual(parsed, payload)
        # `bitrig build` also prints progress/log lines after the JSON block.
        trailing = json.dumps(payload, indent=2) + "\nLog: /tmp/log\n** BUILD SUCCEEDED ** 1 warning\n▸ Building Memora"
        self.assertEqual(qa_mode.parse_bitrig_build_output(trailing), payload)
        self.assertIsNone(qa_mode.parse_bitrig_build_output("no json here"))

    def test_artifact_retention_and_cap_prune_oldest_first(self):
        with tempfile.TemporaryDirectory(dir=os.environ.get("TMPDIR")) as folder:
            root = Path(folder)
            old = root / "run-old"
            old.mkdir()
            (old / "log").write_text("old")
            old_time = time.time() - 15 * 86400
            os.utime(old, (old_time, old_time))
            fresh = root / "run-fresh"
            fresh.mkdir()
            (fresh / "log").write_text("fresh")
            removed = qa_mode.prune_artifacts(root)
            self.assertIn("run-old", removed)
            self.assertFalse(old.exists())
            self.assertTrue(fresh.exists())
            shutil.rmtree(fresh)

            oldest = root / "run-a"
            oldest.mkdir()
            (oldest / "f").write_bytes(b"12345")
            os.utime(oldest, (time.time() - 300, time.time() - 300))
            newer = root / "run-b"
            newer.mkdir()
            (newer / "f").write_bytes(b"12345")
            os.utime(newer, (time.time() - 200, time.time() - 200))
            original = qa_mode.ARTIFACT_MAX_BYTES
            try:
                qa_mode.ARTIFACT_MAX_BYTES = 8
                removed = qa_mode.prune_artifacts(root)
            finally:
                qa_mode.ARTIFACT_MAX_BYTES = original
            self.assertIn("run-a", removed)
            self.assertFalse(oldest.exists())
            self.assertTrue(newer.exists())


if __name__ == "__main__":
    unittest.main()
