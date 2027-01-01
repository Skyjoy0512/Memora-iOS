"""Regression checks for the approved Japanese UI terminology.

Stored data names, AI prompts, legal text, parser compatibility labels and
internal self-check fixtures are intentionally out of scope. The check scans
every production string literal except those named exclusions, and separately
scans UI-bearing constructs inside the excluded prompt/legacy files.
"""
from __future__ import annotations

from pathlib import Path
import re
import unittest

ROOT = Path(__file__).resolve().parents[2]
APP = ROOT / "App"

BANNED = (
    "振り返り", "常駐エージェント", "エージェントを追加", "機能別AI", "マイツール",
    "ライフログを追加", "未決", "未解決", "機械検査", "声の特徴量", "キーチェーン",
    "Keychain", "BYOK", "このビルド", "プロジェクト", "ジョブ",
)

# Prompt bodies, legal copy, parser compatibility labels and internal check
# fixtures may keep old words because they are not interface copy.
FULL_SCAN_EXEMPT = {
    "LegalDocument.swift", "SelfChecks.swift", "OpenSourceNotice.swift",
    "AgentTaskOperationCheck.swift", "ProjectSourceOperationCheck.swift",
    "ProjectTaskOperationCheck.swift", "AudioSourceEvidenceCheck.swift",
    "WebSourceEvidenceCheck.swift", "MemoraModel+AgentTools.swift",
    "AgentTool.swift", "MemoraModel+ScopedAgent.swift", "MemoraModel+RecordAgent.swift",
    "MemoraModel+Agent.swift",
    "MemoraModel+PresentationContext.swift", "MemoraModel+AI.swift",
    "MemoraModel+AIAnswer.swift", "MemoraModel+AIContext.swift", "MemoraModel+AIHistory.swift",
    "MemoraModel+Knowledge.swift", "MemoraModel+KnowledgeExtraction.swift",
    "ReadabilityGuide.swift", "SummaryPrompt.swift", "OnDeviceSummarizer.swift",
    "SummarySceneClassifier.swift", "SummarySceneGuide.swift", "SummaryPresentationPrompt.swift",
    "VideoSummaryTemplate.swift", "KnowledgeLevel2Extractor.swift",
    "TokenBudgetManager.swift", "AIWebSearchIntent.swift",
    "GlossaryCandidateExtractor.swift", "AgentAttachmentContext.swift",
    "AskAIHandoffCard.swift", "PresentationEvidencePack.swift",
    "ProjectContextBuilder.swift", "IntegrationCatalog.swift",
    "SummaryMarketTemplate.swift", "MarkdownSummaryExtractor.swift",
    "SummaryBodyProjection.swift", "SummaryMarkdownBuilder.swift",
    "MemoraSkill.swift", "MemoraSkill+Business.swift", "MemoraSkill+Workflows.swift",
    "MemoraSkill+Breadth.swift", "MemoraSkillMarkdown.swift",
    "NativeAIInterfaceExampleView.swift", "AgentTaskDraftExampleView.swift",
    "AgentTaskOperationCheckView.swift", "AIMemoryEditingExampleView.swift",
    "PresentationEditingExampleView.swift", "StateGalleryView.swift",
    "MotionLoadingGalleryView.swift", "BrandLabCatalog.swift",
    "BrandLabPaletteSection.swift", "BrandLabTypeSection.swift",
}

TECHNICAL_SPECIALIST = {
    "MCPServersView.swift", "MCPSettingsView.swift", "MCPServerEditor.swift",
    "MCPServiceSettingsView.swift", "WebhookSettingsView.swift", "WebhookEditor.swift",
    "WebhookEndpoint.swift", "MCPClientError.swift", "MCPOAuthError.swift",
}

UI_CONSTRUCT = re.compile(
    r"\b(?:Text|Button|Label|Toggle|Picker|Section|NavigationLink|ShareLink|TextField|SecureField|"
    r"DisclosureGroup|SettingsLabel|SettingsValue|SettingsSectionTitle|MemoraEmptyState|"
    r"MemoraEmptyNote|MemoraSectionHeading|MemoraSetupHeader|ToolbarIconButton|ToolbarMenuGlyph|"
    r"MemoraMenuPicker|MemoraMenuLink|MemoraMenuValueLink)\s*\(|"
    r"\.(?:navigationTitle|alert|confirmationDialog|accessibilityLabel|accessibilityHint|"
    r"accessibilityValue)\s*\("
)


def strip_comments_and_collect_strings(source: str) -> tuple[str, list[str]]:
    """Remove Swift comments and return (code, string literal contents)."""
    code: list[str] = []
    strings: list[str] = []
    i = 0
    n = len(source)
    while i < n:
        ch = source[i]
        nxt = source[i + 1] if i + 1 < n else ""
        if ch == "/" and nxt == "/":
            while i < n and source[i] != "\n":
                i += 1
            continue
        if ch == "/" and nxt == "*":
            depth = 1
            i += 2
            while i < n and depth:
                if source.startswith("/*", i):
                    depth += 1
                    i += 2
                elif source.startswith("*/", i):
                    depth -= 1
                    i += 2
                else:
                    i += 1
            continue
        if source.startswith('"""', i):
            end = source.find('"""', i + 3)
            if end == -1:
                break
            strings.append(source[i + 3:end])
            code.append('""')
            i = end + 3
            continue
        if ch == '"':
            j = i + 1
            buf: list[str] = []
            while j < n:
                c = source[j]
                if c == "\\" and j + 1 < n:
                    buf.append(source[j:j + 2])
                    j += 2
                    continue
                if c == '"':
                    break
                if c == "\n":
                    break
                buf.append(c)
                j += 1
            if j < n and source[j] == '"':
                strings.append("".join(buf))
                code.append('""')
                i = j + 1
                continue
        code.append(ch)
        i += 1
    return "".join(code), strings


def swift_files() -> list[Path]:
    return sorted(
        list(APP.rglob("*.swift"))
        + list((ROOT / "Shared").rglob("*.swift"))
        + list((ROOT / "Widget Extension").rglob("*.swift"))
    )


def banned_hits(text: str) -> list[str]:
    return [term for term in BANNED if term in text]


class TerminologyChecks(unittest.TestCase):
    def test_no_banned_terms_in_interface_copy(self):
        failures: list[str] = []
        for path in swift_files():
            if path.name.startswith("LegalDocument"):
                continue
            source = path.read_text(encoding="utf-8")
            code, strings = strip_comments_and_collect_strings(source)
            if path.name not in FULL_SCAN_EXEMPT and not path.name.endswith("ExampleView.swift"):
                for literal in strings:
                    hits = banned_hits(literal)
                    if hits:
                        failures.append(f"{path.relative_to(ROOT)}: {hits} in {literal[:100]!r}")
            # Always scan UI-bearing lines, even inside prompt/legacy files.
            for line in code.splitlines():
                if not UI_CONSTRUCT.search(line):
                    continue
                for literal in re.findall(r'"((?:[^"\\]|\\.)*)"', line):
                    hits = banned_hits(literal)
                    if hits:
                        failures.append(f"{path.relative_to(ROOT)} UI line: {hits} in {literal[:100]!r}")
        self.assertFalse(failures, "\n".join(sorted(set(failures))[:80]))

    def test_technical_terms_stay_on_specialist_screens(self):
        failures: list[str] = []
        term = re.compile(r"\b(?:MCP|Webhook|OAuth|JSON)\b")
        for path in swift_files():
            if path.name in TECHNICAL_SPECIALIST or path.name in FULL_SCAN_EXEMPT:
                continue
            if path.name.endswith("ExampleView.swift") or path.name.startswith("LegalDocument"):
                continue
            source = path.read_text(encoding="utf-8")
            code, _ = strip_comments_and_collect_strings(source)
            if path.name not in {
                "MCPOAuthClient.swift", "MCPOAuthBrowser.swift", "MCPOAuthSettings.swift",
                "MCPDNSLookup.swift", "MCPPublicAddressPolicy.swift", "MCPClient.swift",
                "MCPIntegration.swift", "MCPBoundedHTTPTransport.swift", "MCPTool.swift",
                "MCPServerConfig.swift", "MCPResultAuthorization.swift", "MCPConnectionPolicy.swift",
                "MCPOAuthClient.swift", "WebhookDelivery.swift", "WebhookSettingsStore.swift",
            }:
                for line in code.splitlines():
                    if not UI_CONSTRUCT.search(line):
                        continue
                    for literal in re.findall(r'"((?:[^"\\]|\\.)*)"', line):
                        if term.search(literal):
                            failures.append(f"{path.relative_to(ROOT)}: technical term in UI copy {literal[:100]!r}")
        self.assertFalse(failures, "\n".join(failures[:40]))

    def test_specialist_screens_lead_with_plain_language(self):
        checks = {
            "MCPServersView.swift": [
                "ほかのサービスの道具を、Ask AIから使えるようにします。MCP（Model Context Protocol）",
            ],
            "MCPSettingsView.swift": [
                "ほかのAIからMemoraの記録を読むには、公開用のサーバーとトークンが必要です。",
            ],
            "MCPServerEditor.swift": [
                "接続用のトークンはiPhoneの安全な場所に保存し、画面には再表示しません。",
                "ブラウザーでサービスにサインインして接続します。",
            ],
            "MCPServiceSettingsView.swift": [
                "読み取り専用です。接続確認は外部サービスへ通信します。",
            ],
            "WebhookSettingsView.swift": [
                "要約ができるたびに、タイトル・要約・決まったこと・タスクを選んだ送り先へ自動で送ります。",
                "URLを呼び出して通知を受け取る仕組み（Webhook）",
            ],
            "WebhookEditor.swift": ["送り先のサービスで発行したURLを貼り付けます。"],
        }
        for name, phrases in checks.items():
            source = (APP / name).read_text(encoding="utf-8")
            for phrase in phrases:
                self.assertIn(phrase, source, f"{name} lost plain-language explanation")

    def test_voice_and_speaker_long_notes_collapse_behind_kuwashiku(self):
        component = (APP / "MemoraExpandableNote.swift").read_text(encoding="utf-8")
        for required in ('"くわしく"', "lineLimit(isExpanded ? nil : 2)", "isExpanded.toggle()"):
            self.assertIn(required, component)
        speaker = (APP / "SpeakerIdentificationSettingsView.swift").read_text(encoding="utf-8")
        voice = (APP / "VoiceProfileView.swift").read_text(encoding="utf-8")
        self.assertGreaterEqual(speaker.count("MemoraExpandableNote("), 2)
        self.assertIn('Text("分けたあと、名前を付ける画面を1回だけ出します。似た声でも、勝手に名前は決めません。声の情報は、このiPhoneの中だけに置きます。バックアップやチームの共有にも入りません。")', speaker)
        self.assertGreaterEqual(voice.count("MemoraExpandableNote("), 1)
        # The explanations still exist in full; collapsing must not delete them.
        for phrase in (
            "声の特徴の登録・照合計算は利用できます。",
            "pyannote・WeSpeaker・BUT Speech@FIT・Fluid Inference",
            "声の登録と録音後の話者分離に同じモデルを使います。",
        ):
            self.assertIn(phrase, speaker)
        self.assertIn("特徴・登録用音声はバックアップやチーム共有の対象外です。", voice)


if __name__ == "__main__":
    unittest.main()
