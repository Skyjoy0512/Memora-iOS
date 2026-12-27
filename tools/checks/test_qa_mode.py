"""Exercise QA mode planning, artifact pruning and Bitrig output parsing."""
import argparse
import importlib.util
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import time
import unittest
from unittest import mock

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

    def test_full_e2e_timeout_covers_expanded_suite(self):
        self.assertGreaterEqual(qa_mode.FULL_E2E_TIMEOUT_SECONDS, 3 * 3600)
        self.assertEqual(len(qa_mode.FULL_E2E_FILES), len(set(qa_mode.FULL_E2E_FILES)))
        self.assertIn("tests/project-folder-management.e2e.ts", qa_mode.FULL_E2E_FILES)
        self.assertEqual(qa_mode.VISUAL_E2E_FILES, ["tests/visual-regression.e2e.ts",
                                                    "tests/visual-regression-states.e2e.ts",
                                                    "tests/visual-regression-added.e2e.ts"])
        for name in ("tests/folder-ai-scope.e2e.ts", "tests/folder-bulk-filing.e2e.ts",
                     "tests/folder-deletion-integrity.e2e.ts"):
            self.assertIn(name, qa_mode.FULL_E2E_FILES)
        self.assertIn("tests/project-folder-management.e2e.ts",
                      [path for path, _ in qa_mode.scope_selectors(["library"])])

    def test_e2e_summary_rejects_skips_timeouts_and_incomplete_runs(self):
        passed = {"selected": 1, "executed": 1, "passed": 1, "failed": 0,
                  "skipped": 0, "interrupted": 0}
        self.assertIsNone(qa_mode.e2e_failure_kind(0, passed, "ok"))
        self.assertEqual(qa_mode.e2e_failure_kind(124, None, "TIMEOUT after 3s"), "timeout")
        self.assertEqual(qa_mode.e2e_failure_kind(0, dict(passed, skipped=1, passed=0), ""), "skipped")
        self.assertEqual(qa_mode.e2e_failure_kind(0, dict(passed, interrupted=1, passed=0), ""), "interrupted")
        self.assertEqual(qa_mode.e2e_failure_kind(1, dict(passed, failed=1, passed=0), ""), "failed")
        self.assertEqual(qa_mode.e2e_failure_kind(0, dict(passed, executed=0, passed=0), ""), "incomplete")
        self.assertEqual(qa_mode.e2e_failure_kind(0, dict(passed, selected=0, executed=0, passed=0), ""), "no_tests")
        self.assertEqual(qa_mode.e2e_failure_kind(0, None, ""), "missing_report")

    def test_e2e_selection_count_is_collected_without_running(self):
        output = json.dumps({"pairs": [
            {"file": "tests/a.e2e.ts", "kind": "test", "disposition": "run"},
            {"file": "tests/a.e2e.ts", "kind": "test", "disposition": "run"},
            {"file": "tests/b.e2e.ts", "kind": "test", "disposition": "skip"},
            {"file": "tests/a.e2e.ts", "kind": "describe", "disposition": "run"},
        ]})
        with tempfile.TemporaryDirectory() as folder, \
                mock.patch.object(qa_mode, "run_command", return_value=(0, output)):
            result = qa_mode.collect_e2e_selection(["tests/a.e2e.ts", "tests/b.e2e.ts"],
                                                  Path(folder) / "list.log")
        self.assertEqual(result["tests"], 3)
        self.assertEqual(result["run"], 2)
        self.assertEqual(result["skip"], 1)
        self.assertEqual(result["byFile"], {"tests/a.e2e.ts": 2, "tests/b.e2e.ts": 1})
        with tempfile.TemporaryDirectory() as folder, \
                mock.patch.object(qa_mode, "run_command", return_value=(2, "error")):
            failed = qa_mode.collect_e2e_selection(["tests/a.e2e.ts"], Path(folder) / "list.log")
        self.assertIn("error", failed)

    def test_full_e2e_checkpoint_resume_keeps_first_failure_and_final_pass(self):
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            app = root / "Memora.app"
            app.mkdir()
            run_dir = root / "run"
            (run_dir / "logs").mkdir(parents=True)
            calls = []

            def fake_run_e2e(label, files, grep, app_path, udid, output_dir, timeout=1200):
                calls.append((label, files))
                passed = len(calls) >= 2
                summary = {"selected": 1, "executed": 1, "passed": 1 if passed else 0,
                           "failed": 0 if passed else 1, "skipped": 0, "interrupted": 0}
                step = {"name": label, "level": "Simulator", "status": "Verified" if passed else "Failed",
                        "exitCode": 0 if passed else 1, "attempts": 1,
                        "log": str(output_dir / "logs" / f"{label}.log"),
                        "e2eOutput": str(output_dir / "e2e" / label), "summary": summary}
                if not passed:
                    step["failureKind"] = "failed"
                return step

            with mock.patch.object(qa_mode, "git_output", return_value="same-revision"), \
                    mock.patch.object(qa_mode, "run_e2e", side_effect=fake_run_e2e):
                first = qa_mode.run_full_e2e_checkpointed(
                    ["tests/a.e2e.ts"], str(app), "simulator-id", run_dir, 100,
                    selection={"files": 1, "tests": 1, "run": 1, "skip": 0,
                               "byFile": {"tests/a.e2e.ts": 1}})
                self.assertEqual(first["status"], "Failed")
                self.assertEqual(first["failedFiles"][0]["file"], "tests/a.e2e.ts")
                resumed = qa_mode.run_full_e2e_checkpointed(
                    ["tests/a.e2e.ts"], str(app), "simulator-id", run_dir, 100, resume=True)
                self.assertEqual(resumed["status"], "Verified")
                self.assertEqual(resumed["plannedTests"], 1)
                self.assertEqual(len(resumed["initialFailures"]), 1)
                self.assertEqual(resumed["initialFailures"][0]["file"], "tests/a.e2e.ts")
                self.assertEqual(calls[-1][0], "full-e2e-a-attempt2")
                progress = json.loads((run_dir / "full-e2e-progress.json").read_text())
                self.assertEqual(len(progress["files"]["tests/a.e2e.ts"]["attempts"]), 2)
                self.assertEqual(progress["finalStep"]["status"], "Verified")

    def test_scope_classification_and_selector_mapping(self):
        self.assertEqual(qa_mode.classify_scope(["App/MeetingTranscriptContent.swift"]), ["transcript"])
        self.assertEqual(qa_mode.classify_scope(["App/AgentPromptSuggestionsView.swift"]), ["chat"])
        self.assertIn("docs", qa_mode.classify_scope(["docs/QUALITY_TESTING.md"]))
        selectors = qa_mode.scope_selectors(["transcript"])
        files = [path for path, _ in selectors]
        self.assertIn("tests/summary-reading-accessibility.e2e.ts", files)
        self.assertIn("tests/polish-accessibility.e2e.ts", files)
        self.assertEqual(qa_mode.scope_selectors([]), [("tests/design-accessibility.e2e.ts", None)])

    def test_only_runner_preparation_timeouts_are_retryable(self):
        self.assertTrue(qa_mode.is_runner_preparation_failure(
            "automation runner not prepared (prepare ios-runner failed: timed out)"))
        self.assertFalse(qa_mode.is_runner_preparation_failure(
            "ASSERTION_FAILED: expect.toBeVisible failed"))
        self.assertFalse(qa_mode.is_runner_preparation_failure(""))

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

    def test_high_risk_production_changes_promote_to_full(self):
        for path in ("App/DraftStore.swift", "App/AuthView.swift",
                     "App/PaywallView.swift", "App/RecentlyDeletedView.swift",
                     "bridge/server.mjs", "Shared/MemoraWidgetSnapshot.swift"):
            mode, _ = qa_mode.decide_mode("auto", [path], 3)
            self.assertEqual(mode, "full", path)
        _, high_risk_reason = qa_mode.decide_mode("auto", ["App/DraftStore.swift"], 3)
        self.assertIn("high-risk", high_risk_reason)
        self.assertEqual(qa_mode.decide_mode("auto", ["tests/recording-lifecycle.e2e.ts"], 4)[0], "quick")

    def _run(self, root: Path, *args: str):
        return subprocess.run(["git", *args], cwd=root, capture_output=True, text=True, check=True)

    def _init_repo(self, root: Path):
        self._run(root, "init", "-q")
        self._run(root, "config", "user.name", "QA Fixture")
        self._run(root, "config", "user.email", "qa-fixture@example.invalid")
        self._run(root, "config", "commit.gpgsign", "false")

    def _commit(self, root: Path, message: str) -> str:
        self._run(root, "add", "-A")
        self._run(root, "commit", "-q", "-m", message)
        return self._run(root, "rev-parse", "HEAD").stdout.strip()

    def _plan(self, args: argparse.Namespace):
        return qa_mode.baseline_plan(args)[0]

    def test_auto_mode_resolves_clean_tree_from_parent_and_explicit_base(self):
        with tempfile.TemporaryDirectory(dir=os.environ.get("TMPDIR")) as repo, \
                tempfile.TemporaryDirectory(dir=os.environ.get("TMPDIR")) as state:
            root = Path(repo)
            self._init_repo(root)
            (root / "docs").mkdir()
            (root / "docs/guide.md").write_text("one\n")
            initial = self._commit(root, "initial")
            clean_env = {
                "MEMORA_QA_STATE_DIR": state, "MEMORA_QA_BASE_REF": "",
                "GITHUB_BASE_SHA": "", "GITHUB_EVENT_BEFORE": "", "CI_COMMIT_BEFORE_SHA": "",
                "GITHUB_EVENT_PATH": "",
            }
            with mock.patch.object(qa_mode, "ROOT", root), mock.patch.dict(os.environ, clean_env):
                args = argparse.Namespace(files=[], mode="auto", base_ref=None)
                first = self._plan(args)
                self.assertEqual(first["mode"], "full", "a first commit without a base needs full verification")
                self.assertFalse(first["comparison"]["baseAvailable"])

                (root / "docs/guide.md").write_text("one\ntwo\n")
                self._commit(root, "docs")
                docs_plan = self._plan(args)
                self.assertEqual(docs_plan["mode"], "quick")
                self.assertEqual(docs_plan["modeRationale"], "documentation-only change")
                self.assertEqual(docs_plan["comparison"]["source"], "parent")

                (root / "App").mkdir()
                (root / "App/DraftStore.swift").write_text("let value = 1\n")
                self._commit(root, "draft store")
                risky = self._plan(args)
                self.assertEqual(risky["mode"], "full")
                self.assertIn("high-risk", risky["modeRationale"])

                explicit_args = argparse.Namespace(files=[], mode="auto", base_ref=initial)
                explicit = self._plan(explicit_args)
                self.assertEqual(explicit["comparison"]["source"], "explicit-base")
                self.assertEqual(explicit["mode"], "full")
                self.assertEqual(sorted(explicit["git"]["changedFiles"]),
                                 ["App/DraftStore.swift", "docs/guide.md"])

                missing_args = argparse.Namespace(files=[], mode="auto", base_ref="does-not-exist")
                missing = self._plan(missing_args)
                self.assertEqual(missing["mode"], "full")
                self.assertIn("could not be resolved", missing["modeRationale"])

    def test_auto_mode_uses_last_verified_commit_and_ci_base(self):
        with tempfile.TemporaryDirectory(dir=os.environ.get("TMPDIR")) as repo, \
                tempfile.TemporaryDirectory(dir=os.environ.get("TMPDIR")) as state:
            root = Path(repo)
            self._init_repo(root)
            (root / "docs").mkdir()
            (root / "docs/guide.md").write_text("one\n")
            self._commit(root, "initial")
            base_env = {
                "MEMORA_QA_STATE_DIR": state, "MEMORA_QA_BASE_REF": "",
                "GITHUB_BASE_SHA": "", "GITHUB_EVENT_BEFORE": "", "CI_COMMIT_BEFORE_SHA": "",
                "GITHUB_EVENT_PATH": "",
            }
            with mock.patch.object(qa_mode, "ROOT", root), mock.patch.dict(os.environ, base_env):
                verified_head = self._run(root, "rev-parse", "HEAD").stdout.strip()
                qa_mode.write_last_verified(verified_head, "full")
                args = argparse.Namespace(files=[], mode="auto", base_ref=None)
                same = self._plan(args)
                self.assertEqual(same["mode"], "quick")
                self.assertEqual(same["comparison"]["source"], "last-verified")
                self.assertIn("matches the last verified commit", same["modeRationale"])

                (root / "docs/guide.md").write_text("one\ntwo\n")
                self._commit(root, "docs after verification")
                after = self._plan(args)
                self.assertEqual(after["mode"], "quick")
                self.assertEqual(after["git"]["changedFiles"], ["docs/guide.md"])
                self.assertEqual(after["comparison"]["source"], "last-verified")

                # A CI comparison base is used when no verified marker exists.
                (Path(state) / qa_mode.LAST_VERIFIED_FILE).unlink()
                with mock.patch.dict(os.environ, {"GITHUB_BASE_SHA": verified_head}):
                    ci = self._plan(args)
                self.assertEqual(ci["comparison"]["source"], "environment-base")
                self.assertEqual(ci["mode"], "quick")
                self.assertEqual(ci["git"]["changedFiles"], ["docs/guide.md"])

                # An unresolvable CI base does not silently fall back to Quick.
                with mock.patch.dict(os.environ, {"GITHUB_BASE_SHA": "0000000000000000000000000000000000000000"}):
                    with mock.patch.object(qa_mode, "environment_base_ref", return_value=("deadbeef", "environment GITHUB_BASE_SHA")):
                        broken = self._plan(args)
                self.assertEqual(broken["mode"], "full")
                self.assertIn("could not be resolved", broken["modeRationale"])

    def test_working_tree_staged_and_untracked_files_are_included(self):
        with tempfile.TemporaryDirectory(dir=os.environ.get("TMPDIR")) as repo, \
                tempfile.TemporaryDirectory(dir=os.environ.get("TMPDIR")) as state:
            root = Path(repo)
            self._init_repo(root)
            (root / "App").mkdir()
            (root / "App/MeetingTranscriptContent.swift").write_text("let a = 1\n")
            self._commit(root, "initial")
            (root / "App/MeetingTranscriptContent.swift").write_text("let a = 1\nlet b = 2\n")
            (root / "App/StagedNote.swift").write_text("let staged = true\n")
            self._run(root, "add", "App/StagedNote.swift")
            (root / "untracked-notes.md").write_text("line\n")
            env = {
                "MEMORA_QA_STATE_DIR": state, "MEMORA_QA_BASE_REF": "",
                "GITHUB_BASE_SHA": "", "GITHUB_EVENT_BEFORE": "", "CI_COMMIT_BEFORE_SHA": "",
                "GITHUB_EVENT_PATH": "",
            }
            with mock.patch.object(qa_mode, "ROOT", root), mock.patch.dict(os.environ, env):
                plan = self._plan(argparse.Namespace(files=[], mode="auto", base_ref=None))
            self.assertEqual(plan["comparison"]["source"], "working-tree")
            self.assertFalse(plan["comparison"]["clean"])
            self.assertEqual(sorted(plan["git"]["changedFiles"]),
                             ["App/MeetingTranscriptContent.swift", "App/StagedNote.swift", "untracked-notes.md"])
            self.assertGreaterEqual(plan["git"]["linesChanged"], 3)
            self.assertEqual(plan["mode"], "standard")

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
