#!/usr/bin/env python3
"""Run Memora's autonomous QA loop at the selected execution mode.

Quick    affected static/logic checks, Debug simulator build and a targeted
         deterministic simulator smoke test.
Standard Quick plus scope-relevant E2E journeys and the reviewed visual
         regression comparison.
Full     all host quality suites, Debug/Release simulator builds, deterministic
         E2E journeys, three-width visual regression matrix, and leak scan.

Host, simulator and physical-device results are reported separately. A
physical device is never touched, discovered or polled by this script.
"""
from __future__ import annotations

import argparse
import datetime as dt
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
E2E_BIN = ROOT / "node_modules/.bin/e2e"
DEFAULT_ARTIFACT_ROOT_NAME = "memora-qa-artifacts"
ARTIFACT_RETENTION_DAYS = 14
ARTIFACT_MAX_BYTES = 2 * 1024 ** 3

API_KEY_ENV_NAMES = (
    "DEEPSEEK_API_KEY",
    "OPENAI_API_KEY",
    "ANTHROPIC_API_KEY",
    "AI_GATEWAY_API_KEY",
    "GEMINI_API_KEY",
)

FULL_TRIGGER_PATHS = (
    "Project.json",
    ".github/",
    "Shared/",
    "App/FeatureFlags.swift",
    "App/LocalStore.swift",
    "App/MediaFiles.swift",
    "App/Knowledge",
    "App/Backup",
    "App/Recording",
    "tools/checks/run-quality-checks.py",
    "tools/checks/run-qa-mode.py",
)

# A small edit under these production paths can still lose recordings, data,
# credentials or purchases. Promote them without waiting for the line threshold.
HIGH_RISK_PATH_KEYWORDS = (
    "recording", "microphone", "capturesession",
    "recordstore", "localstore", "draftstore", "migrat", "sqlite", "backup", "restore",
    "auth", "signin", "keychain", "credential", "oauth", "applock", "token",
    "paywall", "storekit", "purchase", "subscription", "billing", "credit",
    "trash", "delete", "deletion", "recentlydeleted", "remove", "removal",
    "projectsourcefiles", "mediafiles", "shareinbox", "cloudshare", "bridge",
)

STATE_DIRECTORY_ENV = "MEMORA_QA_STATE_DIR"
LAST_VERIFIED_FILE = "last-verified.json"

QUICK_SMOKE_FILE = "tests/agent-entry.e2e.ts"
QUICK_SMOKE_GREP = "suggestions stage an editable request"

SCOPE_E2E = {
    "transcript": [
        ("tests/summary-reading-accessibility.e2e.ts", None),
        ("tests/polish-accessibility.e2e.ts", None),
    ],
    "chat": [
        ("tests/agent-entry.e2e.ts", "suggestions stage an editable request"),
        ("tests/chat-surface.e2e.ts", None),
    ],
    "chrome": [
        ("tests/root-tab-navigation.e2e.ts", "bottom tabs keep four equally spaced destinations"),
        ("tests/design-accessibility.e2e.ts", None),
    ],
    "library": [
        ("tests/screen-review-samples.e2e.ts", None),
        ("tests/project-folder-management.e2e.ts", None),
    ],
    "ui": [
        ("tests/design-accessibility.e2e.ts", None),
    ],
}

# Full E2E runs the executable journey files on one simulator with per-file
# checkpoints; allow up to three hours for the batch and distinguish skips,
# timeouts and interrupted runs from real passes.
FULL_E2E_TIMEOUT_SECONDS = 10800
VISUAL_E2E_FILES = ["tests/visual-regression.e2e.ts", "tests/visual-regression-states.e2e.ts", "tests/visual-regression-added.e2e.ts"]

FULL_E2E_FILES = [
    "tests/review-fixes.e2e.ts",
    "tests/agent-approval.e2e.ts",
    "tests/chat-surface.e2e.ts",
    "tests/design-accessibility.e2e.ts",
    "tests/root-tab-navigation.e2e.ts",
    "tests/screen-review-samples.e2e.ts",
    "tests/summary-reading-accessibility.e2e.ts",
    "tests/polish-accessibility.e2e.ts",
    "tests/capture-menu-layout.e2e.ts",
    "tests/meeting-archive-protection.e2e.ts",
    "tests/meeting-archive-undo.e2e.ts",
    "tests/project-move-persistence.e2e.ts",
    "tests/screen-polish.e2e.ts",
    "tests/settings-polish.e2e.ts",
    "tests/people-management.e2e.ts",
    "tests/source-web-citation.e2e.ts",
    "tests/ia-folders.e2e.ts",
    "tests/project-folder-management.e2e.ts",
    "tests/project-source-note.e2e.ts",
    "tests/project-source-office.e2e.ts",
    "tests/knowledge-library-visibility.e2e.ts",
    "tests/knowledge-page-history.e2e.ts",
    "tests/knowledge-page-url-card.e2e.ts",
    "tests/knowledge-page-workspace-move.e2e.ts",
    "tests/knowledge-workspace-ai-import.e2e.ts",
    "tests/project-source-interruption.e2e.ts",
    "tests/project-source-note-attach-order.e2e.ts",
    "tests/project-source-recovery.e2e.ts",
    "tests/project-source-photo.e2e.ts",
    "tests/project-source-pickers.e2e.ts",
    "tests/source-ask-ai.e2e.ts",
    "tests/workspace-journal.e2e.ts",
    "tests/collection-polish.e2e.ts",
    "tests/recording-power.e2e.ts",
    "tests/memora.e2e.ts",
    "tests/native-header.e2e.ts",
    "tests/sidebar-glass.e2e.ts",
    "tests/uiux-review.e2e.ts",
    "tests/experience-polish.e2e.ts",
    "tests/workflow-polish.e2e.ts",
    "tests/minimal-polish.e2e.ts",
    "tests/skill-polish.e2e.ts",
    "tests/ui-polish.e2e.ts",
    "tests/design-refresh.e2e.ts",
    "tests/answer-actions.e2e.ts",
    "tests/calendar-context.e2e.ts",
    "tests/journal-calendar-approval.e2e.ts",
    "tests/talk-map-gestures.e2e.ts",
    "tests/connector-presets.e2e.ts",
    "tests/gmail-connection.e2e.ts",
    "tests/journal-failure.e2e.ts",
    "tests/marketplace-discovery.e2e.ts",
    "tests/mcp-connection.e2e.ts",
    "tests/notion-connection.e2e.ts",
    "tests/project-chat-citation.e2e.ts",
    "tests/answer-layout.e2e.ts",
    "tests/library-selection-layout.e2e.ts",
    "tests/draft-protection.e2e.ts",
    "tests/reading-text-motion.e2e.ts",
    "tests/source-audio-citation.e2e.ts",
    "tests/uiux-simplification.e2e.ts",
    "tests/waiting-transitions.e2e.ts",
    "tests/waiting-evidence.e2e.ts",
    "tests/library-photo-ocr.e2e.ts",
    "tests/markdown-replacement.e2e.ts",
    "tests/summary-one-tap.e2e.ts",
    "tests/recording-lifecycle.e2e.ts",
    "tests/summary-modes.e2e.ts",
    "tests/adaptive-structured-summary.e2e.ts",
    "tests/background-summary.e2e.ts",
    "tests/summary-sample.e2e.ts",
    "tests/agent-entry.e2e.ts",
    "tests/folder-ai-scope.e2e.ts",
    "tests/folder-bulk-filing.e2e.ts",
    "tests/folder-deletion-integrity.e2e.ts",
    "tests/folder-cache-refresh.e2e.ts",
    "tests/progress-refresh.e2e.ts",
    "tests/project-chat-save-failure.e2e.ts",
    "tests/folder-overview.e2e.ts",
    "tests/folder-icons-and-source-logos.e2e.ts",
    "tests/step5-accessibility.e2e.ts",
    "tests/edge-back-gesture.e2e.ts",
    "tests/video-transcript-youtube.e2e.ts",
    "tests/cloud-consent.e2e.ts",
    "tests/next-kit.e2e.ts",
]


def utc_now() -> str:
    return dt.datetime.now(dt.timezone.utc).replace(microsecond=0).isoformat().replace("+00:00", "Z")


def git_output(*args: str) -> str:
    result = subprocess.run(["git", *args], cwd=ROOT, capture_output=True, text=True, check=False)
    return result.stdout.strip()


def changed_files_from_git() -> list[str]:
    result = subprocess.run(
        ["git", "status", "--porcelain", "--untracked-files=all"],
        cwd=ROOT, capture_output=True, text=True, check=False,
    )
    files: list[str] = []
    for line in result.stdout.splitlines():
        if len(line) < 4:
            continue
        path = line[3:].strip()
        if " -> " in path:
            path = path.split(" -> ", 1)[1]
        path = path.strip('"')
        if path:
            files.append(path)
    return sorted(set(files))


def git_success(*args: str) -> tuple[bool, str]:
    result = subprocess.run(["git", *args], cwd=ROOT, capture_output=True, text=True, check=False)
    return result.returncode == 0, result.stdout.strip()


def resolve_commit(ref: str | None) -> str | None:
    if not ref:
        return None
    ok, output = git_success("rev-parse", "--verify", "--end-of-options", f"{ref}^{{commit}}")
    return output if ok and output else None


def is_ancestor(ancestor: str, descendant: str) -> bool:
    result = subprocess.run(
        ["git", "merge-base", "--is-ancestor", ancestor, descendant],
        cwd=ROOT, capture_output=True, text=True, check=False,
    )
    return result.returncode == 0


def diff_files_between(base: str, head: str = "HEAD") -> list[str] | None:
    ok, output = git_success("diff", "--name-only", f"{base}...{head}")
    if not ok:
        ok, output = git_success("diff", "--name-only", base, head)
    if not ok:
        return None
    return sorted(set(line for line in output.splitlines() if line.strip()))


def state_directory() -> Path:
    override = os.environ.get(STATE_DIRECTORY_ENV)
    if override:
        return Path(override).expanduser()
    return Path(tempfile.gettempdir()) / "memora-qa-state"


def read_last_verified() -> dict | None:
    path = state_directory() / LAST_VERIFIED_FILE
    try:
        payload = json.loads(path.read_text())
    except (OSError, json.JSONDecodeError):
        return None
    if not isinstance(payload, dict):
        return None
    head = payload.get("head")
    if not isinstance(head, str) or not re.fullmatch(r"[0-9a-f]{7,64}", head):
        return None
    return payload


def write_last_verified(head: str, mode: str) -> None:
    directory = state_directory()
    try:
        directory.mkdir(mode=0o700, parents=True, exist_ok=True)
        target = directory / LAST_VERIFIED_FILE
        temporary = directory / f".{LAST_VERIFIED_FILE}.{os.getpid()}"
        temporary.write_text(json.dumps({
            "head": head, "mode": mode, "verifiedAt": utc_now(),
        }, ensure_ascii=False, indent=2) + "\n")
        os.replace(temporary, target)
    except OSError:
        pass


def environment_base_ref() -> tuple[str | None, str]:
    for name in ("MEMORA_QA_BASE_REF", "GITHUB_BASE_SHA", "GITHUB_EVENT_BEFORE",
                 "CI_COMMIT_BEFORE_SHA"):
        value = os.environ.get(name, "").strip()
        if value and set(value) != {"0"}:
            return value, f"environment {name}"
    event_path = os.environ.get("GITHUB_EVENT_PATH")
    if event_path:
        try:
            event = json.loads(Path(event_path).read_text())
        except (OSError, json.JSONDecodeError):
            event = None
        if isinstance(event, dict):
            candidate = event.get("pull_request", {}).get("base", {}).get("sha") \
                if isinstance(event.get("pull_request"), dict) else None
            if not candidate:
                candidate = event.get("before")
            if isinstance(candidate, str) and candidate and set(candidate) != {"0"}:
                return candidate, "GitHub event base"
    return None, ""


def resolve_comparison(base_ref: str | None) -> dict:
    """Find changed files for a clean tree without assuming HEAD == verified."""
    working = changed_files_from_git()
    if working:
        return {
            "files": working,
            "source": "working-tree",
            "base": None,
            "baseAvailable": True,
            "clean": False,
            "note": f"working tree has {len(working)} changed file(s)",
        }

    ok, head = git_success("rev-parse", "--verify", "HEAD")
    if not ok or not head:
        return {
            "files": [], "source": "none", "base": None, "baseAvailable": False,
            "clean": True, "note": "repository has no HEAD commit yet",
        }

    if base_ref:
        resolved = resolve_commit(base_ref)
        if not resolved:
            return {
                "files": [], "source": "explicit-base", "base": None, "baseAvailable": False,
                "clean": True, "note": f"explicit comparison base {base_ref!r} could not be resolved",
            }
        files = diff_files_between(resolved, "HEAD")
        if files is None:
            return {
                "files": [], "source": "explicit-base", "base": resolved, "baseAvailable": False,
                "clean": True, "note": f"explicit comparison base {base_ref!r} could not be compared",
            }
        return {
            "files": files, "source": "explicit-base", "base": resolved, "baseAvailable": True,
            "clean": True, "note": f"changes from explicit base {base_ref} to HEAD",
        }

    verified = read_last_verified()
    verified_head = resolve_commit(verified.get("head")) if verified else None
    if verified_head and (verified_head == head or is_ancestor(verified_head, head)):
        if verified_head == head:
            return {
                "files": [], "source": "last-verified", "base": verified_head,
                "baseAvailable": True, "clean": True,
                "note": f"HEAD matches the last verified commit {verified_head[:12]}",
            }
        files = diff_files_between(verified_head, "HEAD") or []
        return {
            "files": files, "source": "last-verified", "base": verified_head,
            "baseAvailable": True, "clean": True,
            "note": f"changes since the last verified commit {verified_head[:12]}",
        }

    env_ref, env_label = environment_base_ref()
    if env_ref:
        resolved = resolve_commit(env_ref)
        if not resolved:
            return {
                "files": [], "source": "environment-base", "base": None, "baseAvailable": False,
                "clean": True, "note": f"{env_label} {env_ref!r} could not be resolved",
            }
        files = diff_files_between(resolved, "HEAD")
        if files is None:
            return {
                "files": [], "source": "environment-base", "base": resolved,
                "baseAvailable": False, "clean": True,
                "note": f"{env_label} {env_ref!r} could not be compared",
            }
        return {
            "files": files, "source": "environment-base", "base": resolved,
            "baseAvailable": True, "clean": True,
            "note": f"changes from {env_label} to HEAD",
        }

    ok, parent = git_success("rev-parse", "--verify", "HEAD~1")
    if ok and parent:
        files = diff_files_between(parent, "HEAD")
        if files is not None:
            return {
                "files": files, "source": "parent", "base": parent, "baseAvailable": True,
                "clean": True, "note": f"changes between the parent commit {parent[:12]} and HEAD",
            }

    return {
        "files": [], "source": "none", "base": None, "baseAvailable": False,
        "clean": True, "note": "clean tree and no comparison base is available (first commit)",
    }


def lines_changed_for(files: list[str], base: str | None = None) -> int:
    if not files:
        return 0
    total = 0
    if base:
        ok, output = git_success("diff", "--numstat", f"{base}...HEAD", "--", *files)
        if ok:
            for line in output.splitlines():
                parts = line.split("\t")
                for value in parts[:2]:
                    if value.isdigit():
                        total += int(value)
            return total
    numstat = subprocess.run(
        ["git", "diff", "--numstat", "HEAD", "--", *files],
        cwd=ROOT, capture_output=True, text=True, check=False,
    )
    for line in numstat.stdout.splitlines():
        parts = line.split("\t")
        if len(parts) >= 2:
            for value in parts[:2]:
                if value.isdigit():
                    total += int(value)
    tracked = set()
    for line in numstat.stdout.splitlines():
        parts = line.split("\t")
        if len(parts) >= 3:
            tracked.add(parts[2].strip())
    for name in files:
        if name in tracked:
            continue
        path = ROOT / name
        if path.is_file():
            try:
                total += len(path.read_text(errors="ignore").splitlines())
            except OSError:
                pass
    return total


def is_high_risk_path(path: str) -> bool:
    normalized = path.replace("\\", "/").lower()
    if normalized.startswith("app/"):
        name = normalized.rsplit("/", 1)[-1]
    elif normalized.startswith(("shared/", "bridge/")):
        name = normalized
    else:
        return False
    return any(keyword in name for keyword in HIGH_RISK_PATH_KEYWORDS)


def classify_scope(files: list[str]) -> list[str]:
    if not files:
        return []
    tags: set[str] = set()
    if files and all(name.endswith(".md") for name in files):
        tags.add("docs")
    for name in files:
        if any(key in name for key in (
            "Transcript", "MeetingTranscript", "TranscriptReadability",
        )):
            tags.add("transcript")
        if any(key in name for key in (
            "AgentPromptSuggestions", "SearchView", "AIComposer", "MemoraModel+Agent",
            "AgentRun", "AgentConversation", "Chat",
        )):
            tags.add("chat")
        if any(key in name for key in (
            "RootTab", "Sidebar", "Settings", "Toolbar", "MemoraPalette",
            "MemoraTypography", "MemoraMotion", "Capture", "Glass", "Onboarding",
        )):
            tags.add("chrome")
        if any(key in name for key in (
            "Library", "Folder", "Space", "Project", "Knowledge", "Document",
        )):
            tags.add("library")
        if name.startswith("App/") and not any(tag in tags for tag in ("transcript", "chat", "chrome", "library")):
            tags.add("ui")
        if name.startswith(("tools/checks/", "tests/", "e2e.")):
            tags.add("tooling")
        if name.startswith(("Project.json", "Shared/", ".github/", "bridge/")):
            tags.add("platform")
    return sorted(tags)


def decide_mode(requested: str, files: list[str], lines_changed: int) -> tuple[str, str]:
    if requested in {"quick", "standard", "full"}:
        return requested, f"explicit --mode {requested}"
    if any(any(trigger in name for trigger in FULL_TRIGGER_PATHS) for name in files):
        return "full", "full trigger path changed (project/build/shared/data/security/QA harness)"
    risky = [name for name in files if is_high_risk_path(name)]
    if risky:
        return "full", "high-risk production path changed (" + ", ".join(risky[:3]) + ")"
    if len(files) > 8 or lines_changed > 300:
        return "standard", f"wide change ({len(files)} files, {lines_changed} lines)"
    if not files:
        return "quick", "no uncommitted changes supplied; Quick is the low-cost baseline"
    if all(name.endswith(".md") for name in files):
        return "quick", "documentation-only change"
    if len(files) == 1 and lines_changed <= 80:
        return "quick", f"small single-file change ({lines_changed} lines)"
    return "standard", f"multi-file or moderate change ({len(files)} files, {lines_changed} lines)"


def directory_size(path: Path) -> int:
    total = 0
    for item in path.rglob("*"):
        if item.is_symlink() or not item.is_file():
            continue
        try:
            total += item.stat().st_size
        except OSError:
            pass
    return total


def prune_artifacts(root: Path, now: float | None = None) -> list[str]:
    """Apply the documented retention and 2 GiB cap to run-* directories."""
    if not root.is_dir():
        return []
    current = time.time() if now is None else now
    removed: list[str] = []
    runs = [item for item in root.iterdir()
            if item.is_dir() and not item.is_symlink() and item.name.startswith("run-")]
    for item in list(runs):
        try:
            age_days = (current - item.stat().st_mtime) / 86400
        except OSError:
            continue
        if age_days > ARTIFACT_RETENTION_DAYS:
            shutil.rmtree(item, ignore_errors=True)
            removed.append(item.name)
            runs.remove(item)
    total = sum(directory_size(item) for item in runs)
    if total > ARTIFACT_MAX_BYTES:
        for item in sorted(runs, key=lambda candidate: candidate.stat().st_mtime):
            if total <= ARTIFACT_MAX_BYTES:
                break
            size = directory_size(item)
            shutil.rmtree(item, ignore_errors=True)
            removed.append(item.name)
            total -= size
    return removed


def external_directory(value: str, label: str, must_not_exist: bool) -> Path:
    path = Path(value).expanduser().resolve()
    if path == ROOT or ROOT in path.parents:
        raise SystemExit(f"{label} must be outside the repository")
    if must_not_exist:
        if path.exists():
            raise SystemExit(f"{label} already exists; choose a new external directory")
        path.mkdir(mode=0o700, parents=True)
    else:
        path.mkdir(mode=0o700, parents=True, exist_ok=True)
    return path


def prepare_run_directory(args: argparse.Namespace) -> tuple[Path, Path | None]:
    if args.output_dir:
        run_dir = external_directory(args.output_dir, "--output-dir", must_not_exist=True)
        return run_dir, None
    root_value = os.environ.get("MEMORA_QA_ARTIFACT_ROOT")
    if root_value:
        root = external_directory(root_value, "MEMORA_QA_ARTIFACT_ROOT", must_not_exist=False)
    else:
        temp = os.environ.get("TMPDIR") or tempfile.gettempdir()
        root = external_directory(str(Path(temp) / DEFAULT_ARTIFACT_ROOT_NAME),
                                  "artifact root", must_not_exist=False)
    removed = prune_artifacts(root)
    stamp = dt.datetime.now().strftime("%Y%m%d-%H%M%S")
    run_dir = root / f"run-{stamp}-{os.getpid()}"
    run_dir.mkdir(mode=0o700)
    return run_dir, root if removed else None


def clean_env(**updates: str) -> dict[str, str]:
    env = os.environ.copy()
    for key in API_KEY_ENV_NAMES:
        env.pop(key, None)
    env.update(updates)
    return env


def write_log(log_path: Path, text: str) -> None:
    log_path.parent.mkdir(parents=True, exist_ok=True)
    log_path.write_text(text)


def run_command(command: list[str], log_path: Path, env: dict[str, str] | None = None,
                timeout: int = 1800) -> tuple[int, str]:
    started = time.time()
    try:
        process = subprocess.run(
            command, cwd=ROOT, env=env or clean_env(), capture_output=True,
            text=True, timeout=timeout, check=False,
        )
        output = (process.stdout or "") + (process.stderr or "")
        code = process.returncode
    except subprocess.TimeoutExpired as error:
        output = f"TIMEOUT after {timeout}s\n{error.stdout or ''}{error.stderr or ''}"
        code = 124
    except OSError as error:
        output = f"FAILED TO START: {error}\n"
        code = 127
    elapsed = time.time() - started
    write_log(log_path, f"$ {' '.join(command)}\n# exit={code} elapsed={elapsed:.1f}s\n{output}")
    return code, output


def parse_bitrig_build_output(output: str) -> dict | None:
    # Bitrig prints the JSON result first and may append human-readable log
    # lines after it, so parse one object at each opening brace rather than
    # requiring the whole remaining string to be JSON.
    decoder = json.JSONDecoder()
    for match in re.finditer(r"\{", output):
        try:
            candidate, _ = decoder.raw_decode(output, match.start())
        except json.JSONDecodeError:
            continue
        if isinstance(candidate, dict) and "builds" in candidate:
            return candidate
    return None


def build_app(configuration: str, run_dir: Path, label: str) -> tuple[dict, str | None]:
    log_path = run_dir / "logs" / f"{label}.log"
    code, output = run_command([
        "bitrig", "build", "-destination", "generic/platform=iOS Simulator",
        "-configuration", configuration,
    ], log_path, timeout=1200)
    payload = parse_bitrig_build_output(output)
    step = {
        "name": f"bitrig build ({configuration}, iOS Simulator)",
        "level": "Host/Build",
        "status": "Verified" if code == 0 and payload and payload.get("result") == "success" else "Failed",
        "exitCode": code,
        "log": str(log_path),
    }
    app_path = None
    if payload:
        for build in payload.get("builds", []):
            step["diagnostics"] = build.get("diagnostics", [])
            for app in build.get("apps", []):
                if app.endswith(".app"):
                    app_path = app
                    step["appPath"] = app
                    break
            if app_path:
                break
    return step, app_path


def select_simulator_udid() -> tuple[str | None, str]:
    explicit = os.environ.get("MEMORA_E2E_SIMULATOR")
    listing = subprocess.run(
        ["xcrun", "simctl", "list", "devices", "available", "--json"],
        cwd=ROOT, capture_output=True, text=True, check=False,
    )
    if listing.returncode != 0:
        return None, "xcrun simctl unavailable: " + (listing.stderr or "").strip()[:240]
    try:
        data = json.loads(listing.stdout)
    except json.JSONDecodeError as error:
        return None, f"simctl JSON unreadable: {error}"
    devices = []
    for runtime_devices in data.get("devices", {}).values():
        for device in runtime_devices:
            if device.get("isAvailable", True):
                devices.append(device)
    selected = None
    if explicit:
        selected = next((d for d in devices if explicit in (d.get("udid"), d.get("name"))), None)
        if selected is None:
            return None, f"MEMORA_E2E_SIMULATOR {explicit!r} is not an available Xcode simulator"
    else:
        preferred = ["iPhone 18 Pro Max", "iPhone 18 Pro"]
        for name in preferred:
            matches = [d for d in devices if d.get("name") == name]
            if matches:
                selected = sorted(matches, key=lambda d: d.get("state") != "Booted")[0]
                break
        if selected is None:
            return None, "no dedicated Xcode simulator found (set MEMORA_E2E_SIMULATOR)"
    udid = selected["udid"]
    if selected.get("state") != "Booted":
        boot = subprocess.run(["xcrun", "simctl", "boot", udid],
                              cwd=ROOT, capture_output=True, text=True, check=False)
        if boot.returncode != 0:
            return None, f"could not boot simulator {udid}: {(boot.stdout + boot.stderr).strip()[:240]}"
        status = subprocess.run(["xcrun", "simctl", "bootstatus", udid, "-b"],
                                cwd=ROOT, capture_output=True, text=True, timeout=240, check=False)
        if status.returncode != 0:
            return None, f"simulator {udid} did not finish booting"
    return udid, "Xcode simulator (never a physical device)"


def is_runner_preparation_failure(output: str) -> bool:
    """The XCTest runner failed to start before the test's own assertions."""
    return ("automation runner not prepared" in output
            or "prepare ios-runner failed" in output)


def e2e_failure_kind(code: int, summary: dict | None, output: str) -> str | None:
    if code == 124 or "TIMEOUT after " in output:
        return "timeout"
    if summary is None:
        return "missing_report"
    if summary.get("interrupted", 0) > 0:
        return "interrupted"
    if summary.get("skipped", 0) > 0:
        return "skipped"
    if summary.get("failed", 0) > 0:
        return "failed"
    selected = summary.get("selected", 0)
    executed = summary.get("executed", 0)
    passed = summary.get("passed", 0)
    if selected <= 0:
        return "no_tests"
    if executed != selected or passed != selected:
        return "incomplete"
    if code != 0:
        return "nonzero_exit"
    return None


def run_e2e(label: str, files: list[str], grep: str | None, app_path: str,
            simulator_udid: str, run_dir: Path, timeout: int = 1200) -> dict:
    log_path = run_dir / "logs" / f"{label}.log"
    state_dir = ROOT / ".e2e" / run_dir.name / label
    if state_dir.exists():
        shutil.rmtree(state_dir)
    state_dir.parent.mkdir(parents=True, exist_ok=True)
    relative_output = str(state_dir.relative_to(ROOT))
    command = [str(E2E_BIN), "run", *files, "--output", relative_output,
               "--workers", "1", "--retries", "0"]
    if grep:
        command += ["--grep", grep]
    env = clean_env(
        MEMORA_E2E_SIMULATOR=simulator_udid,
        MEMORA_E2E_APP_PATH=app_path,
    )
    code, output = run_command(command, log_path, env=env, timeout=timeout)
    attempts = 1
    first_attempt_log = None
    if code != 0 and is_runner_preparation_failure(output):
        # One retry after the driver's own runner preparation timeout. The
        # first log is kept and the retry is recorded; assertion failures are
        # never retried here.
        attempts = 2
        first_attempt_log = run_dir / "logs" / f"{label}-attempt1.log"
        if log_path.exists():
            shutil.copyfile(log_path, first_attempt_log)
        if state_dir.exists():
            shutil.rmtree(state_dir)
        code, output = run_command(command, log_path, env=env, timeout=timeout)
    summary = None
    report_path = state_dir / "report.json"
    if report_path.is_file():
        try:
            report = json.loads(report_path.read_text()).get("run", {})
            summary = report.get("summary")
        except (OSError, json.JSONDecodeError):
            summary = None
    destination = run_dir / "e2e" / label
    if state_dir.exists():
        destination.parent.mkdir(parents=True, exist_ok=True)
        shutil.move(str(state_dir), str(destination))
        try:
            parent = state_dir.parent
            if parent.exists() and not any(parent.iterdir()):
                parent.rmdir()
        except OSError:
            pass
    failure = e2e_failure_kind(code, summary, output)
    passed = failure is None
    step = {
        "name": label,
        "level": "Simulator",
        "command": command,
        "status": "Verified" if passed else "Failed",
        "exitCode": code,
        "attempts": attempts,
        "log": str(log_path),
        "e2eOutput": str(destination),
        "summary": summary,
    }
    if first_attempt_log:
        step["firstAttemptLog"] = str(first_attempt_log)
        step["firstAttemptFailed"] = True
        if passed:
            step["attemptOutcome"] = "passed-after-runner-retry"
    if failure:
        step["failureKind"] = failure
    return step


def collect_e2e_selection(files: list[str], log_path: Path) -> dict:
    """Count the exact selected tests from the runner without starting one."""
    command = [str(E2E_BIN), "list", *files, "--reporter", "json"]
    code, output = run_command(command, log_path, timeout=180)
    if code != 0:
        return {"error": f"e2e list failed with exit {code}", "apiRequests": 0}
    try:
        found = None
        decoder = json.JSONDecoder()
        for match in re.finditer(r"\{", output):
            try:
                candidate, _ = decoder.raw_decode(output, match.start())
            except json.JSONDecodeError:
                continue
            if isinstance(candidate, dict) and isinstance(candidate.get("pairs"), list):
                found = candidate
                break
        if found is None:
            raise ValueError("missing pairs")
        pairs = [pair for pair in found["pairs"] if pair.get("kind") == "test"]
        by_file: dict[str, int] = {}
        skipped = 0
        for pair in pairs:
            source_file = pair.get("file")
            if not isinstance(source_file, str):
                continue
            by_file[source_file] = by_file.get(source_file, 0) + 1
            if pair.get("disposition") != "run":
                skipped += 1
        return {
            "files": len(files),
            "tests": len(pairs),
            "run": len(pairs) - skipped,
            "skip": skipped,
            "byFile": dict(sorted(by_file.items())),
            "apiRequests": 0,
        }
    except (ValueError, KeyError, TypeError, json.JSONDecodeError) as error:
        return {"error": f"unreadable e2e list output: {error}", "apiRequests": 0}


def write_json_atomic(path: Path, value: dict) -> None:
    temporary = path.with_name("." + path.name + f".{os.getpid()}.tmp")
    temporary.write_text(json.dumps(value, ensure_ascii=False, indent=2) + "\n")
    os.replace(temporary, path)


def run_full_e2e_checkpointed(files: list[str], app_path: str, simulator_udid: str,
                              run_dir: Path, timeout: int, selection: dict | None = None,
                              resume: bool = False, retry_files: list[str] | None = None) -> dict:
    """Run Full E2E per file with a durable checkpoint for resume and retries."""
    progress_path = run_dir / "full-e2e-progress.json"
    head = git_output("rev-parse", "HEAD")
    status = git_output("status", "--porcelain", "--untracked-files=all")
    if resume:
        progress = json.loads(progress_path.read_text())
        if progress.get("appPath") != app_path or not Path(app_path).is_dir():
            raise SystemExit("Resume requires the exact existing built app path")
        if progress.get("gitHead") != head or progress.get("gitStatus") != status:
            raise SystemExit("Resume requires the same source revision and working tree")
        if progress.get("simulator") != simulator_udid:
            raise SystemExit("Resume requires the same simulator")
    else:
        planned = selection or collect_e2e_selection(files, run_dir / "logs" / "full-e2e-list.log")
        progress = {
            "schemaVersion": 1,
            "createdAt": utc_now(),
            "updatedAt": utc_now(),
            "appPath": app_path,
            "gitHead": head,
            "gitStatus": status,
            "simulator": simulator_udid,
            "plannedTests": planned,
            "files": {name: {"status": "Pending", "attempts": []} for name in files},
        }
        write_json_atomic(progress_path, progress)
    if retry_files:
        unknown = [name for name in retry_files if name not in progress["files"]]
        if unknown:
            raise SystemExit("Unknown Full E2E retry file: " + ", ".join(unknown))
    targets = list(retry_files) if retry_files else [
        name for name in progress["files"]
        if progress["files"][name].get("status") != "Verified"
    ]
    overall_started = time.monotonic()
    for name in targets:
        if time.monotonic() - overall_started > timeout:
            break
        entry = progress["files"][name]
        attempt_number = len(entry.get("attempts", [])) + 1
        label = f"full-e2e-{Path(name).stem.removesuffix('.e2e').replace('.', '-')}-attempt{attempt_number}"
        step = run_e2e(label, [name], None, app_path, simulator_udid, run_dir,
                       timeout=min(1800, max(60, timeout)))
        entry["status"] = step["status"]
        entry["failureKind"] = step.get("failureKind")
        entry["attempts"].append({
            "attempt": attempt_number,
            "status": step["status"],
            "failureKind": step.get("failureKind"),
            "summary": step.get("summary"),
            "log": step["log"],
            "e2eOutput": step.get("e2eOutput"),
            "exitCode": step.get("exitCode"),
            "runnerRetries": step.get("attempts", 1),
            "firstAttemptLog": step.get("firstAttemptLog"),
        })
        progress["updatedAt"] = utc_now()
        write_json_atomic(progress_path, progress)
    by_file = progress.get("plannedTests", {}).get("byFile", {})
    aggregate = {key: 0 for key in ("selected", "executed", "passed", "failed", "interrupted", "flaky", "skipped")}
    failed_files = []
    initial_failures = []
    for name, entry in progress["files"].items():
        attempts = entry.get("attempts", [])
        final = attempts[-1] if attempts else None
        summary = final.get("summary") if final else None
        if summary:
            for key in aggregate:
                aggregate[key] += int(summary.get(key, 0) or 0)
        elif entry.get("status") != "Pending":
            aggregate["selected"] += int(by_file.get(name, 1))
            aggregate["failed"] += int(by_file.get(name, 1))
        if entry.get("status") != "Verified":
            failed_files.append({"file": name, "status": entry.get("status"),
                                 "failureKind": entry.get("failureKind")})
        for attempt in attempts[:-1]:
            if attempt.get("status") != "Verified":
                initial_failures.append({
                    "file": name, "attempt": attempt.get("attempt"),
                    "status": attempt.get("status"),
                    "failureKind": attempt.get("failureKind"),
                    "log": attempt.get("log"),
                })
        if final and final.get("runnerRetries", 1) > 1 and final.get("status") == "Verified":
            initial_failures.append({
                "file": name, "attempt": final.get("attempt"),
                "status": "runner-preparation-failed",
                "log": final.get("firstAttemptLog"),
            })
        if final and final.get("status") == "Verified" and final.get("summary"):
            pass
    planned_tests = progress.get("plannedTests", {}).get("tests")
    complete = (not failed_files
                and aggregate["selected"] == planned_tests
                and aggregate["executed"] == planned_tests
                and aggregate["passed"] == planned_tests
                and aggregate["skipped"] == 0
                and aggregate["interrupted"] == 0
                and aggregate["failed"] == 0)
    final_step = {
        "name": "full-e2e",
        "level": "Simulator",
        "status": "Verified" if complete else "Failed",
        "checkpoint": str(progress_path),
        "plannedTests": planned_tests,
        "summary": {**aggregate, "discovered": planned_tests},
        "failedFiles": failed_files,
        "initialFailures": initial_failures,
        "fileResults": {
            name: {"status": entry.get("status"),
                   "attempts": len(entry.get("attempts", [])),
                   "failureKind": entry.get("failureKind")}
            for name, entry in progress["files"].items()
        },
        "resumed": resume,
        "retryFiles": retry_files or [],
    }
    if not complete and failed_files:
        kinds = sorted({item.get("failureKind") or "failed" for item in failed_files})
        final_step["failureKind"] = kinds[0] if len(kinds) == 1 else "mixed"
    progress["finalStep"] = final_step
    progress["updatedAt"] = utc_now()
    write_json_atomic(progress_path, progress)
    return final_step


def visual_compare(capture_widths: dict[str, Path], run_dir: Path, label: str) -> dict:
    log_path = run_dir / "logs" / f"{label}.log"
    report_path = run_dir / "visual" / f"{label}.json"
    diff_dir = run_dir / "visual" / f"{label}-diffs"
    command = [
        sys.executable, str(ROOT / "tools/checks/visual_regression.py"), "compare",
        "--report", str(report_path), "--diff-dir", str(diff_dir),
    ]
    for width, directory in capture_widths.items():
        command += ["--capture", f"{width}={directory}"]
    code, output = run_command(command, log_path, timeout=600)
    return {
        "name": label,
        "level": "Simulator/Visual",
        "status": "Verified" if code == 0 else "Failed",
        "exitCode": code,
        "log": str(log_path),
        "report": str(report_path) if report_path.exists() else None,
    }


def simulator_device_udid(name: str, env_name: str | None = None) -> str | None:
    if env_name and os.environ.get(env_name):
        return os.environ[env_name]
    listing = subprocess.run(
        ["xcrun", "simctl", "list", "devices", "available", "--json"],
        cwd=ROOT, capture_output=True, text=True, check=False,
    )
    if listing.returncode != 0:
        return None
    try:
        data = json.loads(listing.stdout)
    except json.JSONDecodeError:
        return None
    for runtime_devices in data.get("devices", {}).values():
        for device in runtime_devices:
            if device.get("name") == name and device.get("isAvailable", True):
                return device.get("udid")
    return None


def ensure_device_booted(udid: str) -> bool:
    boot = subprocess.run(["xcrun", "simctl", "boot", udid],
                          cwd=ROOT, capture_output=True, text=True, check=False)
    if boot.returncode != 0 and "Unable to boot device in current state: Booted" not in (boot.stdout + boot.stderr):
        return False
    status = subprocess.run(["xcrun", "simctl", "bootstatus", udid, "-b"],
                            cwd=ROOT, capture_output=True, text=True, timeout=240, check=False)
    return status.returncode == 0


def run_visual_matrix(app_path: str, run_dir: Path, standard_udid: str,
                      widths: list[str]) -> list[dict]:
    steps: list[dict] = []
    captures: dict[str, Path] = {}
    for width in widths:
        if width == "440":
            udid = standard_udid
            label = "visual-440"
        elif width == "393":
            udid = simulator_device_udid("Memora QA 393", "MEMORA_QA_SIMULATOR_393")
            label = "visual-393"
        elif width == "375":
            udid = simulator_device_udid("Memora QA 375", "MEMORA_QA_SIMULATOR_375")
            label = "visual-375"
        else:
            continue
        if not udid:
            steps.append({
                "name": f"visual capture {width}pt", "level": "Simulator/Visual",
                "status": "Blocked",
                "reason": f"No dedicated {width}pt simulator device is available",
            })
            continue
        if not ensure_device_booted(udid):
            steps.append({
                "name": f"visual capture {width}pt", "level": "Simulator/Visual",
                "status": "Blocked", "reason": f"Could not boot simulator {udid}",
            })
            continue
        step = run_e2e(label, VISUAL_E2E_FILES, None, app_path, udid, run_dir, timeout=1800)
        steps.append(step)
        if step["status"] == "Verified":
            captures[width] = Path(step["e2eOutput"])
    expected = [width for width in widths if width in {"440", "393", "375"}]
    if captures and len(captures) == len(expected):
        steps.append(visual_compare(captures, run_dir, "visual-regression"))
    elif expected:
        missing = [width for width in expected if width not in captures]
        steps.append({
            "name": "visual regression", "level": "Simulator/Visual",
            "status": "Failed",
            "reason": "Missing visual captures for widths: " + ", ".join(missing),
        })
    else:
        steps.append({
            "name": "visual regression", "level": "Simulator/Visual",
            "status": "Not Run", "reason": "No visual captures were requested",
        })
    return steps


def run_quick_static(run_dir: Path) -> list[dict]:
    steps = []
    for label, script in (
        ("design-refresh-checks", "bash tools/checks/run-design-refresh-checks.sh"),
        ("native-polish-checks", "bash tools/checks/run-native-polish-checks.sh"),
    ):
        log_path = run_dir / "logs" / f"{label}.log"
        code, _ = run_command(script.split(), log_path, timeout=1200)
        steps.append({
            "name": label, "level": "Host/Static",
            "status": "Verified" if code == 0 else "Failed",
            "exitCode": code, "log": str(log_path),
        })
    return steps


def add_physical_device_status(steps: list[dict], note: str) -> None:
    steps.append({
        "name": "Physical device checks",
        "level": "Physical Device",
        "status": "Device Pending",
        "reason": note,
    })


def baseline_plan(args: argparse.Namespace) -> tuple[dict, Path | None]:
    explicit_files = list(args.files or [])
    if explicit_files:
        comparison = {
            "files": explicit_files,
            "source": "explicit-files",
            "base": None,
            "baseAvailable": True,
            "clean": not changed_files_from_git(),
            "note": "explicit --files list",
        }
        files = explicit_files
        base_for_lines = None
    else:
        comparison = resolve_comparison(getattr(args, "base_ref", None))
        files = list(comparison["files"])
        base_for_lines = comparison["base"] if comparison.get("clean") else None
    lines = lines_changed_for(files, base_for_lines) if files else 0
    mode, rationale = decide_mode(args.mode, files, lines)
    if args.mode == "auto":
        if comparison.get("clean") and not comparison.get("baseAvailable"):
            mode = "full"
            rationale = f"{comparison['note']}; full verification is the safe default"
        elif comparison.get("clean") and not files:
            mode = "quick"
            rationale = f"{comparison['note']}; no changed files, Quick smoke is the low-cost baseline"
        elif comparison.get("source") == "working-tree":
            rationale = f"{rationale}; {comparison['note']}"
    scope = classify_scope(files)
    return {
        "schemaVersion": 1,
        "createdAt": utc_now(),
        "git": {
            "head": git_output("rev-parse", "HEAD"),
            "branch": git_output("rev-parse", "--abbrev-ref", "HEAD"),
            "changedFiles": files,
            "linesChanged": lines,
        },
        "comparison": comparison,
        "mode": mode,
        "modeRationale": rationale,
        "scope": scope,
        "steps": [],
        "device": {
            "status": "Device Pending",
            "note": "Physical devices are never accessed or polled automatically; run device checks only with explicit permission.",
        },
    }, None


def scope_selectors(scope: list[str]) -> list[tuple[str, str | None]]:
    selected: list[tuple[str, str | None]] = []
    for tag in scope:
        for item in SCOPE_E2E.get(tag, []):
            if item not in selected:
                selected.append(item)
    if not selected:
        selected = [("tests/design-accessibility.e2e.ts", None)]
    return selected


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__, allow_abbrev=False)
    parser.add_argument("--mode", choices=["auto", "quick", "standard", "full"], default="auto")
    parser.add_argument("--files", action="append", default=[],
                        help="changed path(s) for scope/mode selection; repeatable; defaults to git comparison")
    parser.add_argument("--base-ref", default=None,
                        help="commit/ref to compare a clean tree against in auto mode; "
                             "otherwise uses the last verified commit, CI base or HEAD parent")
    parser.add_argument("--output-dir", default=None,
                        help="new external directory for this run's logs/plans")
    parser.add_argument("--plan-only", action="store_true",
                        help="print the selected mode, scope and planned steps without running")
    parser.add_argument("--no-simulator", action="store_true",
                        help="run host checks/build planning only; simulator steps are Not Run")
    parser.add_argument("--resume-full-e2e", default=None,
                        help="resume/retry Full E2E checkpoints in an existing external run directory")
    parser.add_argument("--retry-file", action="append", default=[],
                        help="with --resume-full-e2e, rerun only this failed/unrun test file; repeatable")
    args = parser.parse_args(argv)

    if args.resume_full_e2e:
        if args.mode != "full":
            parser.error("--resume-full-e2e requires --mode full")
        run_dir = external_directory(args.resume_full_e2e, "--resume-full-e2e", must_not_exist=False)
        progress_path = run_dir / "full-e2e-progress.json"
        if not progress_path.is_file():
            parser.error("No full-e2e-progress.json checkpoint in the resume directory")
        progress = json.loads(progress_path.read_text())
        step = run_full_e2e_checkpointed(list(progress.get("files", {})), progress["appPath"],
                                         progress["simulator"], run_dir,
                                         FULL_E2E_TIMEOUT_SECONDS, resume=True,
                                         retry_files=args.retry_file or None)
        plan_path = run_dir / "plan.json"
        if plan_path.is_file():
            existing = json.loads(plan_path.read_text())
            existing["fullE2EResume"] = step
            write_json_atomic(plan_path, existing)
        print(json.dumps({key: step[key] for key in
              ("status", "plannedTests", "summary", "failedFiles", "initialFailures")}, ensure_ascii=False))
        return 0 if step["status"] == "Verified" else 1

    plan, _ = baseline_plan(args)
    selectors = scope_selectors(plan["scope"])
    if plan["mode"] == "full":
        plan["plannedSteps"] = [
            "run-native-polish-checks.sh",
            "run-quality-checks.sh (all host suites)",
            "bitrig build Debug iOS Simulator",
            "bitrig build Release iOS Simulator",
            "deterministic E2E journeys on dedicated simulator",
            "visual regression matrix 375/393/440 pt with reviewed baselines",
            "run-leak-scan.sh",
            "physical device checks: Device Pending",
        ]
    elif plan["mode"] == "standard":
        plan["plannedSteps"] = [
            "Quick static checks",
            "bitrig build Debug iOS Simulator",
            "Quick smoke E2E",
            "scope-related E2E journeys: " + ", ".join(path for path, _ in selectors),
            "visual regression comparison (440 pt reviewed baselines)",
            "physical device checks: Device Pending",
        ]
    else:
        plan["plannedSteps"] = [
            "affected static/logic checks",
            "bitrig build Debug iOS Simulator",
            "targeted smoke E2E",
            "physical device checks: Device Pending",
        ]
    if args.plan_only:
        print(json.dumps(plan, ensure_ascii=False, indent=2))
        return 0

    run_dir, _ = prepare_run_directory(args)
    plan_path = run_dir / "plan.json"
    plan_path.write_text(json.dumps(plan, ensure_ascii=False, indent=2) + "\n")
    print(f"QA artifacts: {run_dir}", flush=True)
    print(f"Mode: {plan['mode']} ({plan['modeRationale']}); scope: {plan['scope']}", flush=True)
    steps: list[dict] = []

    # Host/static gates.
    if plan["mode"] in {"quick", "standard"}:
        steps.extend(run_quick_static(run_dir))
    else:
        polish_log = run_dir / "logs" / "native-polish-checks.log"
        polish_code, _ = run_command(["bash", "tools/checks/run-native-polish-checks.sh"],
                                     polish_log, timeout=1200)
        steps.append({
            "name": "run-native-polish-checks.sh", "level": "Host/Static",
            "status": "Verified" if polish_code == 0 else "Failed",
            "exitCode": polish_code, "log": str(polish_log),
        })
        host_log = run_dir / "logs" / "run-quality-checks.log"
        host_output = run_dir / "host-quality"
        code, _ = run_command([
            "bash", "tools/checks/run-quality-checks.sh", "--output-dir", str(host_output),
        ], host_log, timeout=7200)
        steps.append({
            "name": "run-quality-checks.sh (all host suites)", "level": "Host/Full",
            "status": "Verified" if code == 0 else "Failed",
            "exitCode": code, "log": str(host_log), "summary": str(host_output / "summary.json"),
        })
        leak_log = run_dir / "logs" / "leak-scan.log"
        leak_code, leak_output = run_command(["bash", "tools/checks/run-leak-scan.sh"], leak_log, timeout=600)
        steps.append({
            "name": "run-leak-scan.sh", "level": "Host/Security",
            "status": "Verified" if leak_code == 0 else "Failed",
            "exitCode": leak_code, "log": str(leak_log),
            "note": "gitleaks is skipped with exit 0 when not installed" if "skipped: gitleaks" in leak_output else "",
        })

    # Builds.
    build_step, app_path = build_app("Debug", run_dir, "build-Debug")
    steps.append(build_step)
    if plan["mode"] == "full":
        release_step, _ = build_app("Release", run_dir, "build-Release")
        steps.append(release_step)

    # Simulator UI verification.
    if args.no_simulator:
        steps.append({
            "name": "Simulator verification", "level": "Simulator",
            "status": "Not Run", "reason": "--no-simulator was requested",
        })
    elif not app_path:
        steps.append({
            "name": "Simulator UI verification", "level": "Simulator",
            "status": "Blocked", "reason": "Debug simulator build produced no app path",
        })
    else:
        udid, reason = select_simulator_udid()
        if not udid:
            steps.append({
                "name": "Simulator UI verification", "level": "Simulator",
                "status": "Blocked", "reason": reason,
            })
        else:
            print(f"Simulator: {udid}", flush=True)
            if plan["mode"] == "quick":
                steps.append(run_e2e("quick-smoke", [QUICK_SMOKE_FILE],
                                     QUICK_SMOKE_GREP, app_path, udid, run_dir))
            elif plan["mode"] == "standard":
                steps.append(run_e2e("quick-smoke", [QUICK_SMOKE_FILE],
                                     QUICK_SMOKE_GREP, app_path, udid, run_dir))
                for index, (test_file, grep) in enumerate(selectors):
                    if test_file == QUICK_SMOKE_FILE and grep == QUICK_SMOKE_GREP:
                        continue
                    label = f"scope-e2e-{index + 1}-{Path(test_file).stem}"
                    steps.append(run_e2e(label, [test_file], grep, app_path, udid, run_dir))
                steps.extend(run_visual_matrix(app_path, run_dir, udid, ["440"]))
            else:
                steps.append(run_e2e("quick-smoke", [QUICK_SMOKE_FILE],
                                     QUICK_SMOKE_GREP, app_path, udid, run_dir))
                selection = collect_e2e_selection(FULL_E2E_FILES, run_dir / "logs" / "full-e2e-list.log")
                plan["fullE2E"] = selection
                steps.append(run_full_e2e_checkpointed(
                    FULL_E2E_FILES, app_path, udid, run_dir,
                    FULL_E2E_TIMEOUT_SECONDS, selection=selection))
                steps.extend(run_visual_matrix(app_path, run_dir, udid, ["440", "393", "375"]))

    add_physical_device_status(steps, plan["device"]["note"])

    plan["steps"] = steps
    plan["summary"] = {
        "verified": sum(1 for step in steps if step["status"] == "Verified"),
        "failed": sum(1 for step in steps if step["status"] == "Failed"),
        "blocked": sum(1 for step in steps if step["status"] == "Blocked"),
        "devicePending": sum(1 for step in steps if step["status"] == "Device Pending"),
        "notRun": sum(1 for step in steps if step["status"] == "Not Run"),
    }
    plan["artifactDirectory"] = str(run_dir)
    plan_path.write_text(json.dumps(plan, ensure_ascii=False, indent=2) + "\n")
    print(json.dumps(plan["summary"], ensure_ascii=False))
    failed = plan["summary"]["failed"]
    blocked = plan["summary"]["blocked"]
    if failed == 0 and blocked == 0 and not args.no_simulator:
        ok, head = git_success("rev-parse", "--verify", "HEAD")
        if ok and head and not changed_files_from_git():
            write_last_verified(head, plan["mode"])
    return 0 if failed == 0 and blocked == 0 else 1


if __name__ == "__main__":
    sys.exit(main())
