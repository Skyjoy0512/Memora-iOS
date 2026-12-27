"""Release-configuration and test-fixture boundaries check.

This is a fast static gate for things that must not ship in a Release build:
DEBUG test/preview hooks, sample injection, placeholder credentials, mismatched
Apple Sign-In entitlements and App Group configuration. It does not replace the
leak scan or a device/Release UI verification.
"""
import json
from pathlib import Path
import plistlib
import re
import unittest

ROOT = Path(__file__).resolve().parents[2]
APP = ROOT / "App"
SHARED = ROOT / "Shared"
EXTENSION_ROOTS = (ROOT / "Widget Extension", ROOT / "Share Extension")
PROJECT = ROOT / "Project.json"
PRIVACY_MANIFESTS = (
    APP / "PrivacyInfo.xcprivacy",
    ROOT / "Widget Extension" / "PrivacyInfo.xcprivacy",
    ROOT / "Share Extension" / "PrivacyInfo.xcprivacy",
)

FORBIDDEN_RELEASE_TOKENS = {
    "debug preview fixture": re.compile(
        r"\b(DebugUIPreview|DesignReviewFixture|StateGalleryView|MotionLoadingGalleryView|"
        r"PerformanceLogView|SelfChecks)\b"),
    "debug sample injection": re.compile(
        r"\b(addScreenReviewSamples|loadSampleContent)\b|"
        r"\bScreenReviewSamples\.(meetings|tasks|documents|history|journal)\s*\("),
    "test environment hook": re.compile(
        r"MEMORA_(?:UI_PREVIEW|SPLASH_TIME|MOTION_LAB_|BRIDGE_|AUDIO_|"
        r"WORKSPACE_FILES_DIRECTORY|AUDIO_INBOX_DIRECTORY|HOST_CHECKS|SUMMARY_EVALUATION)"),
    "preview macro": re.compile(r"#Preview\b|PreviewProvider"),
}

SECRET_PATTERNS = [
    re.compile(r"\bsk-[A-Za-z0-9_-]{20,}"),
    re.compile(r"\bAIza[0-9A-Za-z_-]{30,}"),
    re.compile(r"\bghp_[A-Za-z0-9]{30,}"),
    re.compile(r"\bAKIA[0-9A-Z]{16}\b"),
    re.compile(r"-----BEGIN (?:RSA |EC |OPENSSH )?PRIVATE KEY-----"),
]

USAGE_KEYS = (
    "NSBluetoothAlwaysUsageDescription",
    "NSLocalNetworkUsageDescription",
    "NSCalendarsFullAccessUsageDescription",
    "NSCameraUsageDescription",
    "NSContactsUsageDescription",
    "NSFaceIDUsageDescription",
    "NSHealthShareUsageDescription",
    "NSLocationWhenInUseUsageDescription",
    "NSMicrophoneUsageDescription",
    "NSSpeechRecognitionUsageDescription",
)

UNCONFIGURED_SERVICE_KEYS = (
    "MemoraFirebaseAPIKey",
    "MemoraIntelligenceURL",
    "MemoraMarketplaceURL",
    "MemoraGoogleClientID",
)


def _split_top_level(expr: str, separator: str) -> list[str]:
    parts, depth, start = [], 0, 0
    for index, character in enumerate(expr):
        if character == "(":
            depth += 1
        elif character == ")":
            depth -= 1
        elif depth == 0 and expr.startswith(separator, index):
            parts.append(expr[start:index])
            start = index + len(separator)
    parts.append(expr[start:])
    return [part.strip() for part in parts if part.strip()]


def _strip_outer_parens(expr: str) -> str:
    while expr.startswith("(") and expr.endswith(")"):
        depth = 0
        balanced = True
        for index, character in enumerate(expr):
            if character == "(":
                depth += 1
            elif character == ")":
                depth -= 1
                if depth == 0 and index != len(expr) - 1:
                    balanced = False
                    break
        if not balanced or depth != 0:
            break
        expr = expr[1:-1].strip()
    return expr


def evaluate_release_condition(expression: str) -> bool:
    """Evaluate the subset of #if expressions used by App/Shared in Release."""
    expression = re.sub(r"//.*$", "", expression).strip()
    expression = _strip_outer_parens(expression)
    if not expression:
        return False
    or_parts = _split_top_level(expression, "||")
    if len(or_parts) > 1:
        return any(evaluate_release_condition(part) for part in or_parts)
    and_parts = _split_top_level(expression, "&&")
    if len(and_parts) > 1:
        return all(evaluate_release_condition(part) for part in and_parts)
    if expression.startswith("!"):
        return not evaluate_release_condition(expression[1:].strip())
    atom = _strip_outer_parens(expression)
    if atom in {"DEBUG", "MEMORA_HOST_CHECKS", "MEMORA_SUMMARY_EVALUATION"}:
        return False
    if atom.startswith("MEMORA_ENABLE_"):
        return False
    if atom in {"false", "targetEnvironment(simulator)"}:
        return False
    # os(iOS), canImport(...), compiler(...), true and other known platform
    # atoms describe the Release iOS target and are active.
    return True


def release_active_lines(source: str) -> list[tuple[int, str]]:
    """Return lines a Release build compiles, resolving #if branches."""
    active = True
    frames: list[list[bool]] = []  # [parent_active, any_branch_taken, current_active]
    result: list[tuple[int, str]] = []
    for number, raw in enumerate(source.splitlines(), 1):
        stripped = raw.strip()
        if stripped.startswith("#if "):
            parent = active
            value = parent and evaluate_release_condition(stripped[4:])
            frames.append([parent, value, value])
            active = value
        elif stripped.startswith("#elseif "):
            if not frames:
                raise ValueError(f"#elseif without #if at line {number}")
            frame = frames[-1]
            value = frame[0] and not frame[1] and evaluate_release_condition(stripped[8:])
            frame[2] = value
            frame[1] = frame[1] or value
            active = value
        elif stripped == "#else":
            if not frames:
                raise ValueError(f"#else without #if at line {number}")
            frame = frames[-1]
            value = frame[0] and not frame[1]
            frame[2] = value
            frame[1] = frame[1] or value
            active = value
        elif stripped == "#endif":
            if not frames:
                raise ValueError(f"#endif without #if at line {number}")
            frame = frames.pop()
            active = frame[0]
        elif active:
            result.append((number, raw))
    if frames:
        raise ValueError("unterminated #if block")
    return result


def source_files() -> list[Path]:
    return sorted(
        path for root in (APP, SHARED, *EXTENSION_ROOTS) for path in root.rglob("*.swift")
        if path.is_file()
    )


def release_scan_problems() -> list[str]:
    problems: list[str] = []
    for path in source_files():
        text = path.read_text()
        relative = path.relative_to(ROOT).as_posix()
        for label, pattern in FORBIDDEN_RELEASE_TOKENS.items():
            if label == "preview macro":
                for match in pattern.finditer(text):
                    line = text.count("\n", 0, match.start()) + 1
                    problems.append(f"{relative}:{line}: {label}: {match.group(0)}")
                continue
            try:
                active = release_active_lines(text)
            except ValueError as error:
                problems.append(f"{relative}: preprocessor parse error: {error}")
                continue
            for number, line in active:
                match = pattern.search(line)
                if match:
                    problems.append(f"{relative}:{number}: {label}: {match.group(0)}")
    return problems


class ReleaseReadinessChecks(unittest.TestCase):
    def test_no_preview_providers_or_release_active_debug_hooks(self):
        problems = release_scan_problems()
        self.assertEqual(problems, [], "\n".join(problems[:40]))

    def test_project_configuration_and_bundle_boundaries(self):
        project = json.loads(PROJECT.read_text())
        targets = project["targets"]
        main = targets["Memora"]
        properties = main["info"]["properties"]
        for key in USAGE_KEYS:
            value = properties.get(key)
            self.assertIsInstance(value, str, key)
            self.assertTrue(value.strip(), key)
        for key in UNCONFIGURED_SERVICE_KEYS:
            self.assertEqual(properties.get(key, ""), "", key)
        self.assertTrue(str(properties.get("MemoraLicensePublicKey", "")).strip())

        main_groups = main["entitlements"]["properties"]["com.apple.security.application-groups"]
        self.assertEqual(len(main_groups), 1)
        group = main_groups[0]
        for name, target in targets.items():
            info = (target.get("info") or {}).get("properties") or {}
            groups = (target.get("entitlements") or {}).get("properties", {}).get(
                "com.apple.security.application-groups")
            if groups is not None:
                self.assertEqual(groups, main_groups, name)
            for key in ("MemoraShareAppGroup", "MemoraWidgetAppGroup"):
                if key in info:
                    self.assertEqual(info[key], group, f"{name} {key}")

        main_bundle = main["settings"]["PRODUCT_BUNDLE_IDENTIFIER"]
        self.assertEqual(properties["CFBundleURLTypes"][0]["CFBundleURLName"], main_bundle)
        for name in ("Memora Widget Extension", "Memora Share Extension"):
            bundle = targets[name]["settings"]["PRODUCT_BUNDLE_IDENTIFIER"]
            self.assertTrue(bundle.startswith(main_bundle + "."), name)

    def test_apple_sign_in_and_disabled_feature_contracts(self):
        flags = (APP / "FeatureFlags.swift").read_text()
        project = json.loads(PROJECT.read_text())
        apple_flag = re.search(r"static let isAppleSignInEnabled\s*=\s*(true|false)", flags)
        self.assertIsNotNone(apple_flag)
        apple_entitlement = "com.apple.developer.applesignin" in \
            project["targets"]["Memora"]["entitlements"]["properties"]
        self.assertEqual(apple_flag.group(1) == "true", apple_entitlement,
                         "Apple Sign-In must be restored with its entitlement together")
        for name in ("isCallingEnabled", "isOnlineMeetingCaptureEnabled", "isKnowledgeLevel2Enabled"):
            self.assertRegex(flags, rf"static let {name}\s*=\s*false\b")
        for name, macro in (("isLiveConversationEnabled", "MEMORA_ENABLE_LIVE_CONVERSATION"),
                            ("isChatGPTSignInEnabled", "MEMORA_ENABLE_CHATGPT_SIGN_IN")):
            self.assertRegex(
                flags,
                rf"#if DEBUG && {macro}\s+static let {name} = true\s+#else\s+"
                rf"static let {name} = false\s+#endif",
                f"{name} must require DEBUG plus {macro}",
            )

    def test_all_targets_declare_japanese_development_region(self):
        project = json.loads(PROJECT.read_text())
        for name, target in project["targets"].items():
            info = (target.get("info") or {}).get("properties") or {}
            self.assertEqual(info.get("CFBundleDevelopmentRegion"), "ja", name)

    def test_all_targets_limit_localizations_to_japanese(self):
        project = json.loads(PROJECT.read_text())
        for name, target in project["targets"].items():
            info = (target.get("info") or {}).get("properties") or {}
            self.assertEqual(info.get("CFBundleLocalizations"), ["ja"], name)

    def test_widget_identifiers_are_centralized_for_identity_migration(self):
        identity = (SHARED / "MemoraAppIdentity.swift").read_text()
        for contract in ("todayWidgetKind", "askAIWidgetKind", "projectWidgetKind",
                         "captureWidgetKind", "recordControlKind", "sharingContainerID",
                         "fallbackBundleIdentifier", "appGroupFallback"):
            self.assertIn(contract, identity)
        widget_sources = list((ROOT / "Widget Extension").glob("*.swift"))
        widget_sources.append(APP / "WidgetSnapshotPublisher.swift")
        for path in widget_sources:
            text = path.read_text()
            for literal in ('"app.bitrig.memora.today"', '"app.bitrig.memora.ask-ai"',
                            '"app.bitrig.memora.project"', '"app.bitrig.memora.capture"',
                            '"app.bitrig.memora.record-control"'):
                self.assertNotIn(literal, text, path.name)
        self.assertIn("MemoraAppIdentity.sharingContainerID",
                      (APP / "CloudSharingService.swift").read_text())
        for name in ("MemoraTodayWidget.swift", "MemoraAskAIWidget.swift",
                     "MemoraProjectWidget.swift", "MemoraCaptureWidget.swift",
                     "MemoraRecordControl.swift"):
            self.assertIn("MemoraAppIdentity.", (ROOT / "Widget Extension" / name).read_text(), name)

    def test_privacy_manifests_are_valid_across_targets(self):
        expected_types = {
            "NSPrivacyAccessedAPICategoryUserDefaults",
            "NSPrivacyAccessedAPICategoryFileTimestamp",
            "NSPrivacyAccessedAPICategoryDiskSpace",
        }
        for path in PRIVACY_MANIFESTS:
            self.assertTrue(path.is_file(), f"missing {path.relative_to(ROOT)}")
            payload = plistlib.loads(path.read_bytes())
            self.assertIs(payload.get("NSPrivacyTracking"), False, path.name)
            self.assertEqual(payload.get("NSPrivacyTrackingDomains"), [], path.name)
            self.assertEqual(payload.get("NSPrivacyCollectedDataTypes"), [], path.name)
            accessed = payload.get("NSPrivacyAccessedAPITypes")
            self.assertIsInstance(accessed, list, path.name)
            seen: set[str] = set()
            for entry in accessed:
                kind = entry.get("NSPrivacyAccessedAPIType")
                reasons = entry.get("NSPrivacyAccessedAPITypeReasons")
                self.assertIn(kind, expected_types, f"{path.parent.name}: {kind}")
                self.assertNotIn(kind, seen, f"{path.parent.name}: duplicate {kind}")
                seen.add(kind)
                self.assertIsInstance(reasons, list, kind)
                self.assertTrue(reasons and all(isinstance(r, str) and r for r in reasons), kind)
            self.assertEqual(seen, expected_types, path.parent.name)

    def test_no_embedded_secrets_in_app_sources_or_project(self):
        candidates = [PROJECT, *source_files()]
        for path in candidates:
            try:
                text = path.read_text()
            except UnicodeDecodeError:
                continue
            for pattern in SECRET_PATTERNS:
                match = pattern.search(text)
                if match:
                    self.fail(f"{path.relative_to(ROOT)} contains a credential-like pattern")
        # The tracked configuration names must not carry a live service value.
        project_text = PROJECT.read_text()
        for key in UNCONFIGURED_SERVICE_KEYS:
            match = re.search(rf'"{key}"\s*:\s*"([^"]*)"', project_text)
            self.assertIsNotNone(match, key)
            self.assertEqual(match.group(1), "", key)


def inventory() -> dict:
    files = source_files()
    compiled = 0
    for path in files:
        compiled += len(release_active_lines(path.read_text()))
    return {"swiftFiles": len(files), "releaseActiveLines": compiled}


if __name__ == "__main__":
    summary = inventory()
    print(f"release-readiness: {summary['swiftFiles']} Swift files, "
          f"{summary['releaseActiveLines']} Release-active lines scanned")
    unittest.main(verbosity=1)
