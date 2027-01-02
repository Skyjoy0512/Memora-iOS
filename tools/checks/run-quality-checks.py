"""Run independent production-code suites, retaining failures and their logs."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import signal
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[2]
# The next-generation suite already includes backup, person privacy/tasks/journal,
# cloud sessions and artifacts. Design refresh includes motion/loading checks.
SUITES = (
    ("live-feature", "python3", "run-live-feature-checks.py"),
    ("review-fixes", "python3", "check-review-fixes.py"),
    ("summary-planning", "bash", "run-summary-planning-checks.sh"),
    ("summary-evaluation", "python3", "run-summary-evaluation-checks.py"),
    ("next-generation", "bash", "run-next-generation-checks.sh"),
    ("design-refresh", "bash", "run-design-refresh-checks.sh"),
    ("liquid-glass", "python3", "test_liquid_glass.py"),
    ("brand-renewal", "python3", "test_brand_renewal.py", ("--strict",)),
    ("brand-addition", "python3", "test_brand_addition.py", ("--strict",)),
    ("background-summary", "bash", "run-background-summary-job-checks.sh"),
    ("task-intake", "bash", "run-task-intake-checks.sh"),
    ("speaker-voice", "bash", "run-speaker-voice-checks.sh"),
    ("summary-presentation", "bash", "run-summary-presentation-checks.sh"),
    ("summary-share", "bash", "run-summary-share-checks.sh"),
    ("person-page", "bash", "run-person-page-checks.sh"),
    ("ai-connection", "bash", "run-ai-connection-checks.sh"),
    ("bridge-job-runner", "bash", "run-bridge-job-runner-checks.sh"),
    ("summary-reliability", "bash", "run-summary-reliability-checks.sh"),
    ("adaptive-summary", "bash", "run-adaptive-summary-checks.sh"),
    ("adaptive-summary-quality", "bash", "run-adaptive-summary-quality.sh"),
    ("composer-layout", "bash", "run-composer-layout-checks.sh"),
    ("optimization", "python3", "run-optimization-checks.py"),
    # Signal math, the record archive and the voice activity model: the parts
    # whose cost or correctness the performance work changed.
    ("performance-contracts", "python3", "run-performance-contract-checks.py"),
    ("release-readiness", "python3", "test_release_readiness.py"),
    ("terminology", "python3", "test_terminology.py"),
    ("safety-controls", "python3", "test_safety_controls.py"),
    ("pre-release-dataset", "python3", "run-pre-release-dataset-checks.py"),
    # Recording/import/chat/draft/migration regressions that used to be
    # standalone checks now run in the same automatic release gate.
    ("recording-finalization", "python3", "run-recording-finalization-checks.py"),
    ("recording-start", "python3", "run-recording-start-checks.py"),
    ("recording-checkpoint-service", "python3", "run-recording-checkpoint-service-checks.py"),
    ("recording-chunk-writer", "bash", "run-recording-chunk-writer-checks.sh"),
    ("recording-run-coordinator", "bash", "run-recording-run-coordinator-checks.sh"),
    ("recording-microphone-input", "bash", "run-recording-microphone-input-checks.sh"),
    ("recording-input-switch", "python3", "run-recording-input-switch-checks.py"),
    ("recording-media", "python3", "run-recording-media-checks.py"),
    ("watch-recording", "bash", "run-watch-recording-checks.sh"),
    ("composer-request", "python3", "run-composer-request-checks.py"),
    ("audio-playback", "python3", "run-audio-playback-checks.py"),
    ("editor-recovery", "python3", "run-editor-recovery-checks.py"),
    ("navigation-engine-migration", "python3", "run-navigation-engine-checks.py"),
    ("attachment-partition-import", "python3", "run-attachment-partition-import-checks.py"),
    ("project-search-quality", "python3", "run-project-search-quality.py"),
    ("async-persistence", "python3", "run-async-persistence-checks.py"),
    ("record-ledger", "bash", "run-record-ledger-checks.sh"),
    ("record-collection-archive", "bash", "run-record-collection-archive-checks.sh"),
    ("protected-storage", "bash", "run-protected-storage-checks.sh"),
    ("speech-input", "bash", "run-speech-input-checks.sh"),
)


def source_snapshot():
    extensions = {".swift", ".py", ".sh", ".json", ".jsonl", ".ts", ".plist", ".entitlements",
                  ".txt", ".yml", ".yaml", ".toml", ".lock"}
    roots = ("App", "Shared", "tools/checks", "tools/evaluation", "tests")
    files = {path for name in roots for path in (ROOT / name).rglob("*")
             if path.suffix in extensions and path.is_file()}
    files.update(path for path in ROOT.iterdir() if path.is_file() and
                 (path.name in {"Project.json", "package.json", "package-lock.json"} or path.name.startswith("e2e.") and path.suffix == ".ts"))
    digest = hashlib.sha256()
    revisions = hashlib.sha256()
    for path in sorted(files):
        if path.is_symlink():
            raise ValueError("A code input is a symbolic link")
        before = path.stat()
        contents = path.read_bytes()
        after = path.stat()
        revision = lambda value: (value.st_ino, value.st_size, value.st_mtime_ns, value.st_ctime_ns)
        if revision(before) != revision(after):
            raise ValueError("A code input changed while reading")
        name = path.relative_to(ROOT).as_posix().encode() + b"\0"
        digest.update(name + hashlib.sha256(contents).digest())
        revisions.update(name + json.dumps(revision(after)).encode() + b"\0")
    return {"schemaVersion": 1, "sha256": digest.hexdigest(), "fileCount": len(files),
            "fileRevisionsSHA256": revisions.hexdigest(),
            "scope": list(roots), "extensions": sorted(extensions)}


def observed_snapshot():
    try:
        return source_snapshot()
    except (OSError, ValueError):
        return {"schemaVersion": 1, "sha256": None, "inputUnavailable": True}


def external_path(value):
    path = Path(value).expanduser().resolve()
    if path == ROOT or ROOT in path.parents:
        raise ValueError("Quality artifacts must be outside the repository")
    return path


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__, allow_abbrev=False)
    options = parser.add_mutually_exclusive_group()
    options.add_argument("--list", action="store_true")
    options.add_argument("--output-dir", type=external_path)
    args = parser.parse_args(argv)
    if args.list:
        print("\n".join(suite[0] for suite in SUITES))
        return 0

    try:
        if args.output_dir is not None:
            output = args.output_dir
            # Never truncate caller-owned files, logs, or symlink destinations.
            output.mkdir(mode=0o700, parents=True, exist_ok=False)
        else:
            root = external_path(os.environ.get("MEMORA_CHECK_ROOT") or os.environ.get("TMPDIR") or tempfile.gettempdir())
            root.mkdir(parents=True, exist_ok=True)
            output = Path(tempfile.mkdtemp(prefix="memora-quality-", dir=root))
        scratch = output / "scratch"
        scratch.mkdir(mode=0o700)
    except (OSError, ValueError) as error:
        parser.error(str(error))

    env = os.environ.copy()
    env.update(TMPDIR=str(scratch) + "/", MEMORA_CHECK_ROOT=str(scratch),
               MEMORA_CHECK_TMPDIR=str(scratch), SWIFT_BACKTRACE="enable=no", PYTHONDONTWRITEBYTECODE="1")
    results = []
    print("Quality artifacts: " + str(output), flush=True)
    baseline = observed_snapshot()
    (output / "source-snapshot.json").write_text(json.dumps(baseline, indent=2) + "\n")
    if baseline.get("inputUnavailable"):
        print("Code inputs are unavailable; no suites were started", flush=True)
        return 1
    for suite in SUITES:
        name, interpreter, filename, *extra = suite
        extra_args = list(extra[0]) if extra else []
        log = output / (name + ".log")
        result = {"suite": name, "status": "failed", "exitCode": None, "log": log.name,
                  "sourceSHA256": baseline["sha256"]}
        before = observed_snapshot()
        if before != baseline:
            result.update(status="sourceChanged", observedSnapshot=before)
            log.write_text("Code inputs changed before this suite; no process was started.\n")
            results.append(result)
            (output / "summary.json").write_text(json.dumps(results, indent=2) + "\n")
            print(name + ": sourceChanged (not started)", flush=True)
            return 1
        with log.open("x") as stream:
            try:
                with subprocess.Popen([interpreter, str(ROOT / "tools/checks" / filename), *extra_args],
                                      cwd=ROOT, env=env, stdout=stream, stderr=subprocess.STDOUT,
                                      start_new_session=True) as process:
                    try:
                        code = process.wait(timeout=1200)
                        result["exitCode"] = code
                        result["status"] = "passed" if code == 0 else "failed"
                    except (subprocess.TimeoutExpired, KeyboardInterrupt) as error:
                        os.killpg(process.pid, signal.SIGTERM)
                        try:
                            process.wait(timeout=5)
                        except subprocess.TimeoutExpired:
                            os.killpg(process.pid, signal.SIGKILL)
                            process.wait()
                        result["status"] = "interrupted" if isinstance(error, KeyboardInterrupt) else "timedOut"
            except OSError as error:
                result["status"] = "notRun"
                stream.write(str(error) + "\n")
        after = observed_snapshot()
        if after != baseline and result["status"] != "interrupted":
            result.update(status="sourceChanged", observedSnapshot=after)
        results.append(result)
        # An interrupted run retains only actual results, never placeholders marked passed.
        (output / "summary.json").write_text(json.dumps(results, indent=2) + "\n")
        print(name + ": " + result["status"] + " (exit " + str(result["exitCode"]) + ")", flush=True)
        if result["status"] == "interrupted":
            return 130
        if result["status"] == "sourceChanged":
            return 1
    return 0 if all(result["status"] == "passed" for result in results) else 1


if __name__ == "__main__":
    sys.exit(main())
