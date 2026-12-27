"""Design-consistency regression guards with a committed, ratcheting baseline.

Counts may never increase per file. Approved artwork and token definitions are
listed with reasons; remaining entries are migration debt that later steps
must reduce to zero (or into the documented exception list).
"""
from __future__ import annotations

import json
import re
import sys
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
APP = ROOT / "App"
BASELINE_PATH = Path(__file__).with_name("design_consistency_baseline.json")

EXCLUDED_FILE = re.compile(
    r"(Example|BrandLab|StateGallery|MotionLoadingGallery|PerformanceLog|"
    r"SummaryDiagnostics|DesignSystemReview|OperationCheck|EvidenceCheck|"
    r"DebugUIPreview|/Reference/)"
)

METRICS = {
    "secondary_style": (
        r"\.foregroundStyle\(\.(?:secondary|primary|tertiary|red)\)", set()
    ),
    "direct_color": (
        r"\bColor\.(?:black|white|red)\b|Color\(red:", set()
    ),
    "text_opacity": (
        r"foregroundStyle\([^\n]*\.opacity\(", set()
    ),
    "system_font": (
        r"\.system\(size:", set()
    ),
    "memora_font": (
        r"memoraFont\(", set()
    ),
    "raw_spacing": (
        r"\b(?:spacing|horizontalSpacing|verticalSpacing|minLength):\s*"
        r"(?!0\b)[0-9]+(?:\.[0-9]+)?", set()
    ),
    "raw_padding": (
        r"\.padding\([^\n\)]*\b[1-9][0-9]*(?:\.[0-9]+)?\b", set()
    ),
    "raw_radius": (
        r"cornerRadius:\s*(?!MemoraRadius\.)[0-9]+(?:\.[0-9]+)?", set()
    ),
    "bordered_button": (
        r"\.buttonStyle\(\.bordered(?:Prominent)?\)", set()
    ),
    "inset_grouped": (
        r"\.insetGrouped", {"App/MemoraGroupedList.swift"}
    ),
    "content_unavailable": (
        r"\bContentUnavailableView\b", set()
    ),
    "sheet_radius": (
        r"\.presentationCornerRadius\(", set()
    ),
    "chevron_right_direct": (
        r"Image\(icon: \.chevronRight(?:, size: [^)\n]+)?\)",
        {"App/MemoraDisclosureArrow.swift"},
    ),
    "legacy_text_tab_bar": (
        r"\bMemoraTextTabBar\b", set()
    ),
    "forbidden_copy": (r"__FORBIDDEN_COPY__", set()),
}

FORBIDDEN_COPY_TERMS = (
    "会議ノート", "参考資料", "ソース", "プロジェクト", "スペース",
    "コネクタ", "メモリ", "プロバイダー", "質問履歴", "エンジン",
)

# Approved visuals or token implementations that are allowed to retain an
# exception. Each reason is part of the review record.
EXCEPTIONS = {
    "App/HomeCalendarCards.swift": (
        "承認済みHome日付タイル: 英語月・赤・42pt固定タイルと8/18pt固定文字"
    ),
    "App/MemoraPalette.swift": (
        "パレット実装: Increase Contrastの動的色と一時スクリムだけが直接色を使う"
    ),
    "App/MemoraBrandColor.swift": "ブランド色定義（配布物の基準値）",
    "App/AvatarBackground.swift": "人物写真の背景生成色（コンテンツ由来）",
    "App/AIAnswerShareCard.swift": "共有画像の書き出し（承認済みの絵柄）",
    "App/MeetingSummaryPosterCanvas.swift": "要約ポスターの書き出し（承認済みの絵柄）",
    "App/MeetingSummaryPosterSectionView.swift": "要約ポスターの書き出し（承認済みの絵柄）",
    "App/MeetingSummaryPosterGroupView.swift": "要約ポスターの書き出し（承認済みの絵柄）",
    "App/MeetingInfographicCanvas.swift": "AI図解の書き出し（コンテンツの絵柄）",
    "App/MeetingInfographicPanelView.swift": "AI図解の書き出し（コンテンツの絵柄）",
    "App/SlideView.swift": "スライド書き出しの絵柄（承認済み）",
    "App/MeetingNotesContent.swift": (
        "写真の上に重ねる削除記号・暗幕、写真サムネイルの固定寸法"
    ),
    "App/MeetingHighlightsEditor.swift": "未移行の編集シート（Step 5で対応）",
    "App/LegalDocumentView.swift": "規約・プライバシーポリシーの本文組み（Step 5/7で確認）",
    "App/MemoraTypography.swift": "活字トークンのスケーリング実装",
    "App/AIResponseActionBar.swift": (
        "回答操作の20ptアイコン用フォント指定（既存テスト契約）"
    ),
    "App/HomeView.swift": "採番アンカーのColor.clear（高さ1pt）",
    "App/SearchView.swift": "会話追尾アンカーのColor.clear（高さ1pt）",
    "App/SidebarAccountFooter.swift": "アバター40ptと細線0.5pt",
    "App/RecordingElapsedLabel.swift": "録音中ドット7pt",
    "App/SpaceDetailView.swift": "ヘッダー表示中のVoiceOver用1pt principal",
    "App/FolderOverviewContent.swift": "セクション見出しの最小高28pt",
}

COPY_LITERAL = re.compile(r'"((?:[^"\\]|\\.)*)"')


def _files():
    return [
        str(path.relative_to(ROOT))
        for path in sorted(APP.rglob("*.swift"))
        if not EXCLUDED_FILE.search(str(path))
    ]


def _measure(metrics=METRICS):
    files = _files()
    result = {name: {} for name in metrics}
    for rel in files:
        source = (ROOT / rel).read_text(errors="ignore")
        for name, (pattern, ignored) in metrics.items():
            if rel in ignored:
                continue
            if name == "forbidden_copy":
                literals = COPY_LITERAL.findall(source)
                count = sum(
                    1 for literal in literals for term in FORBIDDEN_COPY_TERMS
                    if term in literal
                )
            else:
                count = len(re.findall(pattern, source))
            if count:
                result[name][rel] = count
    return result


def _baseline():
    return json.loads(BASELINE_PATH.read_text())


class DesignConsistencyChecks(unittest.TestCase):
    def test_counts_never_exceed_baseline(self):
        baseline = _baseline()
        current = _measure()
        for metric in METRICS:
            allowed = baseline.get(metric, {})
            self.assertLessEqual(
                sum(current[metric].values()), sum(allowed.values()),
                f"{metric}: total grew; update implementation, never the baseline upward",
            )
            for rel, count in current[metric].items():
                limit = allowed.get(rel, 0)
                self.assertLessEqual(
                    count, limit,
                    f"{metric}: {rel} grew from {limit} to {count}",
                )

    def test_baseline_component_exceptions_have_reasons(self):
        for rel, reason in EXCEPTIONS.items():
            self.assertTrue(reason.strip(), rel)
        # Every file-specific permanent exception must be a real screen file.
        files = set(_files())
        for rel in EXCEPTIONS:
            self.assertIn(rel, files)

    def test_removed_legacy_pieces_stay_removed(self):
        self.assertFalse((APP / "MemoraTextTabBar.swift").exists())
        current = _measure({"legacy_text_tab_bar": METRICS["legacy_text_tab_bar"]})
        self.assertEqual(current["legacy_text_tab_bar"], {})

    def test_shared_arrow_and_menu_row_contract(self):
        menu = (APP / "MemoraMenuLink.swift").read_text()
        value_menu = (APP / "MemoraMenuValueLink.swift").read_text()
        row = (APP / "MemoraMenuRowContent.swift").read_text()
        self.assertIn(".navigationLinkIndicatorVisibility(.hidden)", menu)
        self.assertIn(".navigationLinkIndicatorVisibility(.hidden)", value_menu)
        self.assertIn("MemoraDisclosureArrow()", row)
        self.assertIn("minHeight: MemoraIconMetrics.touchTarget", row)
        arrow = (APP / "MemoraDisclosureArrow.swift").read_text()
        self.assertIn("MemoraIconMetrics.accessory", arrow)
        self.assertIn("MemoraPalette.textSecondary", arrow)
        for name in ("SettingsView.swift", "SettingsCategoryView.swift", "AIChatModelSheet.swift"):
            source = (APP / name).read_text()
            self.assertIn("MemoraMenu", source, name)
            self.assertNotIn("NavigationLink", source, name)
        for name in ("HomeView.swift", "LibraryView.swift", "CaptureMenuSheet.swift"):
            self.assertIn("MemoraRowDivider", (APP / name).read_text(), name)
        for name in (
            "HomeView.swift", "LibraryView.swift", "SpaceDetailView.swift",
            "MeetingDetailView.swift", "FileSidebarView.swift", "CaptureMenuSheet.swift",
        ):
            self.assertNotIn("chevronRight", (APP / name).read_text(), name)
        self.assertIn("MemoraDisclosureArrow()", (APP / "FileSidebarView.swift").read_text())

    def test_daily_sheets_share_background_drag_and_detents(self):
        config = (APP / "MemoraSheetConfiguration.swift").read_text()
        self.assertNotIn("cornerRadius", config)
        self.assertNotIn("presentationCornerRadius", config)
        self.assertIn("MemoraPalette.background", config)
        self.assertIn(".presentationDragIndicator", config)
        for name in (
            "HomeView.swift", "CaptureSessionView.swift", "RecordSearchSheet.swift",
            "AIHistoryView.swift", "AIChatModelSheet.swift", "SettingsView.swift",
        ):
            self.assertIn("memoraSheet(MemoraSheetConfiguration", (APP / name).read_text(), name)
        menu = (APP / "CaptureMenuSheet.swift").read_text()
        self.assertIn(".presentationDragIndicator(.visible)", menu)
        self.assertIn(".presentationBackground(MemoraPalette.background)", menu)
        self.assertNotIn("presentationCornerRadius", menu)

    def test_daily_top_bars_and_record_toolbar_limit(self):
        for name in ("HomeView.swift", "LibraryView.swift"):
            source = (APP / name).read_text()
            self.assertIn(".memoraCenteredInlineTitle()", source, name)
        detail = (APP / "MeetingDetailView.swift").read_text()
        self.assertIn('.navigationTitle("記録")', detail)
        self.assertIn(".navigationBarTitleDisplayMode(.inline)", detail)
        toolbar = detail[detail.index(".toolbar {"):detail.index(".sheet(isPresented: $isRenaming)")]
        self.assertEqual(toolbar.count("ToolbarMenuActionItem {"), 1)
        self.assertNotIn("ToolbarActionItem(usesSystemBackground: true)", toolbar)
        header = (APP / "AskAIHeader.swift").read_text()
        self.assertLess(header.index('icon: .magnifyingglass'), header.index("headerButton(\"新しいチャット\""))
        self.assertLess(header.index("headerButton(\"新しいチャット\""), header.index("headerButton(\"履歴\""))

    def test_daily_screen_regression_contracts(self):
        home = (APP / "HomeCalendarCards.swift").read_text()
        self.assertIn("MemoraFormat.meetingTime", home)
        self.assertIn('Text(month)', home)
        self.assertIn("MemoraPalette.calendarMonth", home)
        capture = (APP / "CaptureSessionView.swift").read_text()
        self.assertIn("MemoraSpacing.touchTarget", capture)
        self.assertNotIn("cornerRadius: 33", capture)
        self.assertIn("MemoraDisclosureArrow()", (APP / "FileSidebarView.swift").read_text())
        self.assertIn(".navigationLinkIndicatorVisibility(.hidden)", (APP / "HomeView.swift").read_text())
        search_field = (APP / "ToolbarSearchField.swift").read_text()
        self.assertIn("MemoraPalette.textSecondary", search_field)
        self.assertNotIn("foregroundStyle(.secondary)", search_field)
        self.assertIn("MemoraSectionPicker(", (APP / "SpaceDetailView.swift").read_text())
        self.assertIn("MemoraSectionPicker(", detail := (APP / "MeetingDetailView.swift").read_text())
        self.assertIn("MemoraSectionPicker(", (APP / "CaptureSessionDetails.swift").read_text())
        self.assertNotIn("presentationCornerRadius", (APP / "CaptureMenuSheet.swift").read_text())

    def test_sheet_row_and_arrow_contract(self):
        design = (ROOT / "DESIGN.md").read_text()
        start = design.index("### シート・行・矢印")
        end = design.index("## 画面", start)
        section = design[start:end]
        for required in (
            "閉じる・やめるは左端", "MinutesConfirmButton", "MemoraForm",
            ".checkmark", "20pt", "memoraBackButton()", "ToolbarActionGap()",
            "MemoraMenuPicker", "MemoraDisclosureGroupStyle",
        ):
            self.assertIn(required, section, f"DESIGN.md must keep rule: {required}")

        back = (APP / "BackButton.swift").read_text()
        for required in (
            "ToolbarIconGlyph(icon: .chevronLeft)", 'accessibilityIdentifier("BackButton")',
            ".navigationBarBackButtonHidden(true)", "interactivePopGestureRecognizer",
            "UIPanGestureRecognizer", "location.x <= 30", "popViewController",
        ):
            self.assertIn(required, back)
        for source_path in APP.rglob("*.swift"):
            self.assertNotIn("setBackIndicatorImage", source_path.read_text(errors="ignore"), source_path.name)

        for name in (
            "MarketplaceDetailSheet.swift", "CommunityPostDetailView.swift",
            "SkillDetailView.swift", "SummaryTemplateDetailView.swift",
            "KnowledgeItemDetailView.swift", "JournalSummaryView.swift",
        ):
            source = (APP / name).read_text()
            self.assertIn("placement: .cancellationAction", source, name)
            self.assertIn('icon: .xmark', source, name)
            self.assertNotIn('ToolbarIconButton("閉じる", icon: .chevronLeft)', source, name)
        poster = (APP / "MeetingSummaryPosterSheet.swift").read_text()
        self.assertIn('ToolbarIconButton("閉じる", icon: .xmark)', poster)
        self.assertIn('icon: .squareAndArrowUp', poster)
        self.assertIn("placement: .confirmationAction", poster)

        for name in (
            "AutoFilingSeriesPickerSheet.swift", "TaskMeetingPicker.swift",
            "ProjectNoteAttachSheet.swift", "JobsStatusView.swift",
            "KnowledgeItemDetailView.swift", "ConnectorHubView.swift",
            "KnowledgeCorrectionSheet.swift", "MeetingInfographicGenerationSheet.swift",
            "RecordAIEditSheet.swift",
        ):
            source = (APP / name).read_text()
            self.assertIn("MemoraForm {", source, name)
            self.assertIsNone(re.search(r"(?<![A-Za-z])Form\s*\{", source), name)
            self.assertIsNone(re.search(r"(?m)^\s*List\s*\{", source), name)

        for name in (
            "AgentDocumentCard.swift", "AutoFilingSeriesPickerSheet.swift",
            "AIInterfaceSourceList.swift", "MarketplaceInstalledStrip.swift",
            "MarketplaceShelf.swift", "OmiDeviceDetailView.swift",
            "ConnectorHubView.swift", "FavoriteFoldersView.swift",
            "JournalArchiveView.swift", "KnowledgeOverviewRow.swift",
            "MeetingBriefSection.swift", "MeetingKnowledgeDiffSection.swift",
        ):
            self.assertNotIn("chevronRight", (APP / name).read_text(), name)
        people = (APP / "PeopleView.swift").read_text()
        self.assertIn("MemoraDisclosureArrow()", people)
        self.assertIn(".navigationLinkIndicatorVisibility(.hidden)", people)
        tasks = (APP / "TasksView.swift").read_text()
        self.assertIn("MemoraDisclosureArrow()", tasks)
        self.assertIn(".memoraCenteredInlineTitle()", tasks)
        self.assertIn("taskDisplayControls", tasks)

        for name in (
            "AISettingsView.swift", "FeatureAIModelSettingsView.swift",
            "SummaryGenerationSheet.swift", "ProjectSourceAddSheet.swift",
            "OccupationSelectionView.swift", "TaskAssigneeFields.swift",
        ):
            source = (APP / name).read_text()
            self.assertIn("MemoraMenuPicker(", source, name)
            self.assertIsNone(re.search(r"(?<![A-Za-z])Picker\s*\(", source), name)

        self.assertIn(".disclosureGroupStyle(MemoraDisclosureGroupStyle())", (APP / "App.swift").read_text())
        web = (APP / "WebResearchDetailView.swift").read_text()
        self.assertNotIn("ResearchSourceDisclosureStyle", web)
        self.assertIn("MemoraDisclosureGroupStyle(trailingPadding: MemoraSpacing.lg)", web)
        style = (APP / "MemoraDisclosureGroupStyle.swift").read_text()
        self.assertIn("MemoraDisclosureArrow()", style)
        self.assertIn("configuration.isExpanded ? 90 : 0", style)

        for name in (
            "GlossaryMailSuggestionsView.swift", "ProjectFilePickerSheet.swift",
            "WorkspaceLibrarySourcePicker.swift",
        ):
            source = (APP / name).read_text()
            self.assertIn("Image(icon: .checkmark, size: 20)", source, name)
            self.assertNotIn("checkmarkCircleFill", source, name)
            self.assertIn("件", source, name)

        for name in (
            "DocumentsView.swift", "TasksView.swift", "KnowledgeOverviewView.swift",
            "LibraryCollectionView.swift", "ProjectSourceDetailView.swift",
            "ProjectSourcesView.swift", "ProjectChatView.swift", "ProjectChatsView.swift",
            "SkillDetailView.swift", "SummaryTemplateDetailView.swift",
        ):
            self.assertIn("ToolbarActionGap()", (APP / name).read_text(), name)
        self.assertIn("RecorderStatusMenuButton()", (APP / "LibraryView.swift").read_text())
        self.assertIn("RecorderStatusToolbarButton(", (APP / "HomeView.swift").read_text())
        composer = (APP / "AIComposerBar.swift").read_text()
        self.assertIn("hasLeadingControl", composer)
        self.assertIn("if !usesStackedLayout, hasLeadingControl", composer)
        quick = (APP / "QuickAIComposer.swift").read_text()
        self.assertIn("AIComposerBar(", quick)
        for obsolete in ("askAIAddButton", "ai.composer.addMenu", "CaptureMenuSheet",
                         "isAddMenuPresented", "isAudioImporterPresented", "pendingAddAction"):
            self.assertNotIn(obsolete, quick)


def write_baseline():
    payload = _measure()
    payload = {
        metric: dict(sorted(values.items()))
        for metric, values in payload.items()
        if values
    }
    BASELINE_PATH.write_text(json.dumps(payload, ensure_ascii=False, indent=2) + "\n")
    totals = {metric: sum(values.values()) for metric, values in payload.items()}
    print(json.dumps(totals, ensure_ascii=False, indent=2))


if __name__ == "__main__":
    if "--write-baseline" in sys.argv:
        write_baseline()
    else:
        unittest.main()
