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
    "forbidden_copy": (
        # Words people say in a recording, only compared with the transcript.
        r"__FORBIDDEN_COPY__", {"App/SummarySceneClassifier.swift"}
    ),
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
        self.assertIn(".memoraFormRow()", row)
        arrow = (APP / "MemoraDisclosureArrow.swift").read_text()
        self.assertIn("MemoraIconMetrics.accessory", arrow)
        self.assertIn(".memoraQuiet", arrow)
        for name in ("SettingsView.swift", "SettingsCategoryView.swift", "AIChatModelSheet.swift"):
            source = (APP / name).read_text()
            self.assertIn("MemoraMenu", source, name)
            self.assertNotIn("NavigationLink", source, name)
        for name in ("HomeView.swift", "LibraryView.swift"):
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
            ".checkmark", "20pt", "memoraBackButton()", "44ptの丸",
            "ToolbarMenuActionItem", "MemoraMenuPicker", "MemoraDisclosureGroupStyle",
        ):
            self.assertIn(required, section, f"DESIGN.md must keep rule: {required}")

        back = (APP / "BackButton.swift").read_text()
        for required in (
            "ToolbarIconGlyph(icon: .chevronLeft)", 'accessibilityIdentifier("BackButton")',
            ".navigationBarBackButtonHidden(true)", "interactivePopGestureRecognizer",
            "originalPopDelegate", "gesture.delegate === self",
            "navigation.topViewController === host", "navigation.transitionCoordinator == nil",
        ):
            self.assertIn(required, back)
        for retired in ("UIPanGestureRecognizer", "popViewController", "location.x <= 30"):
            self.assertNotIn(retired, back)
        for source_path in APP.rglob("*.swift"):
            self.assertNotIn("setBackIndicatorImage", source_path.read_text(errors="ignore"), source_path.name)

        for name in (
            "MarketplaceDetailSheet.swift", "CommunityPostDetailView.swift",
            "SkillDetailView.swift", "SummaryTemplateDetailView.swift",
            "KnowledgeItemDetailView.swift", "JournalWriteSheet.swift",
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
        self.assertIn("LazyVGrid(", people)
        self.assertIn(".memoraCard()", people)
        tasks = (APP / "TasksView.swift").read_text()
        self.assertIn("MemoraDisclosureArrow()", tasks)
        self.assertIn(".memoraCenteredInlineTitle()", tasks)
        self.assertIn("taskDisplayControls", tasks)

        for name in (
            "AIAdvancedSettingsView.swift", "FeatureAIModelSettingsView.swift",
            "SummaryGenerationSheet.swift",
            "OccupationSelectionView.swift", "TaskAssigneeFields.swift",
        ):
            source = (APP / name).read_text()
            self.assertIn("MemoraMenuPicker(", source, name)
            self.assertIsNone(re.search(r"(?<![A-Za-z])Picker\s*\(", source), name)
        addNote = (APP / "ProjectSourceAddSheet.swift").read_text()
        for contract in ('"保存先：', '"資料"', '"ライブラリ"', ".safeAreaInset(edge: .bottom"):
            self.assertIn(contract, addNote)
        self.assertNotIn("showsLinkDestinationPicker", addNote)

        self.assertIn(".disclosureGroupStyle(MemoraDisclosureGroupStyle())", (APP / "App.swift").read_text())
        web = (APP / "WebResearchDetailView.swift").read_text()
        self.assertNotIn("ResearchSourceDisclosureStyle", web)
        self.assertIn("MemoraDisclosureGroupStyle(trailingPadding: MemoraSpacing.lg)", web)
        style = (APP / "MemoraDisclosureGroupStyle.swift").read_text()
        self.assertIn("MemoraDisclosureArrow()", style)
        self.assertIn("configuration.isExpanded ? 90 : 0", style)
        self.assertIn("VStack(alignment: .leading, spacing: MemoraSpacing.md)", style)
        self.assertIn(".buttonStyle(.borderless)", style)
        self.assertIn(".padding(.top, MemoraSpacing.md)", style)
        for name in (
            "VideoTranscriptImportSheet.swift", "PresentationSlideEditor.swift",
            "SkillEditorView.swift", "CommunityPublishSheet.swift",
        ):
            self.assertIn("DisclosureGroup(", (APP / name).read_text(), name)
        for path in APP.rglob("*.swift"):
            source = path.read_text(errors="ignore")
            if ".disclosureGroupStyle(" in source:
                self.assertIn(path.name, {
                    "App.swift", "WebResearchDetailView.swift", "MemoraGroupedList.swift",
                    "MemoraPlainList.swift", "MemoraSheetConfiguration.swift",
                }, path.name)
        transcript = (APP / "VideoTranscriptImportSheet.swift").read_text()
        for contract in ('Button("字幕を再取得")', 'Button("YouTubeの接続を解除", role: .destructive)', "captions.disconnect()"):
            self.assertIn(contract, transcript)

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
            self.assertNotIn("ToolbarActionGap()", (APP / name).read_text(), name)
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


    def test_shared_back_buttons_and_sheet_roots(self):
        for name in (
            "AICreditsView.swift", "ModelCapabilitiesView.swift", "ShareInboxView.swift",
            "CompanyPresentationLayoutView.swift", "PresentationPlanFields.swift",
            "PresentationSlideEditor.swift", "CommunitySubmissionPicker.swift",
            "SummaryDiagnosticsView.swift", "AudioDiagnosticsView.swift",
            "SourceMediaPlayerView.swift", "PresentationRevisionView.swift",
            "LegalDocumentView.swift",
        ):
            source = (APP / name).read_text()
            self.assertIn(".memoraBackButton()", source, name)
        for name in ("LicenseActivationView.swift", "ComposerDraftRecoveryView.swift", "LocalSourceMediaPlayerView.swift"):
            source = (APP / name).read_text()
            self.assertIn("var isSheetRoot = false", source, name)
            self.assertIn(".memoraBackButton(!isSheetRoot)", source, name)
        self.assertIn("LicenseActivationView(isSheetRoot: true)", (APP / "PaywallView.swift").read_text())
        self.assertIn("ComposerDraftRecoveryView(isSheetRoot: true)", (APP / "ComposerDraftRecoveryPrompt.swift").read_text())
        self.assertIn("LocalSourceMediaPlayerView(url: url, title: source.title, start: start, isSheetRoot: true)",
                      (APP / "SourceMediaPlayerView.swift").read_text())
        legal = (APP / "LegalDocumentView.swift").read_text()
        self.assertNotIn('ToolbarIconButton("戻る"', legal)
        self.assertNotIn("navigationBarBackButtonHidden(true)", legal)
        revision = (APP / "PresentationRevisionView.swift").read_text()
        self.assertNotIn('Button("閉じる")', revision)
        self.assertNotIn("ToolbarItem(placement: .cancellationAction)", revision)
        conversation = (APP / "ConversationAttachmentView.swift").read_text()
        self.assertIn("var isSheetRoot = true", conversation)
        self.assertIn("if isSheetRoot {", conversation)
        self.assertIn(".memoraBackButton()", conversation)
        self.assertIn('ToolbarIconButton("閉じる", icon: .xmark)', conversation)
        self.assertIn("ConversationAttachmentView(file: file, isSheetRoot: false)",
                      (APP / "AIHistoryDetailView.swift").read_text())
        self.assertIn("ConversationAttachmentView(file: file, initialExcerpt: citation.excerpt, isSheetRoot: false)",
                      (APP / "AttachmentCitationList.swift").read_text())
        self.assertIn(".memoraBackButton()", (APP / "AttachmentCitationList.swift").read_text())

    def test_toolbar_controls_are_separate_circles(self):
        for path in APP.rglob("*.swift"):
            if path.name == "ToolbarActionItem.swift":
                continue
            source = path.read_text(errors="ignore")
            self.assertNotIn("usesSystemBackground: true", source, path.name)
            self.assertIsNone(re.search(r"ToolbarActionItem\s*\{", source), path.name)
            self.assertNotIn("ToolbarActionGap()", source, path.name)
        for name in ("CommunityCatalogView.swift", "SkillsView.swift", "AIQuestionView.swift", "ProjectSourceAddSheet.swift"):
            self.assertNotIn("ToolbarItem(", (APP / name).read_text(), name)
        header = (APP / "AskAIHeader.swift").read_text()
        self.assertNotIn("in: Capsule()", header)
        self.assertIn(".memoraGlass(in: Circle(), interactive: true, backed: false)", header)
        history = (APP / "AIHistoryDetailView.swift").read_text()
        self.assertNotIn("in: Capsule()", history)
        editor = (APP / "PresentationEditorView.swift").read_text()
        self.assertNotIn("in: Capsule()", editor)
        self.assertGreaterEqual(editor.count(".memoraGlass(in: Circle(), interactive: true, backed: false)"), 4)
        for name in ("WebResearchDetailView.swift", "PersonDetailView.swift"):
            source = (APP / name).read_text()
            start = source.index("private func topBar")
            end = source.index("private func ", start + 20)
            top = source[start:end]
            self.assertIn("padding(.horizontal, MemoraSpacing.lg)", top, name)
            self.assertNotIn("padding(.top", top, name)
        for name in ("AskAIHeader.swift", "AIHistoryDetailView.swift", "JournalRecapView.swift", "JournalSettingsView.swift"):
            source = (APP / name).read_text()
            self.assertIn(".padding(.horizontal, MemoraSpacing.lg)", source, name)
            self.assertNotIn(".padding(.horizontal, MemoraSpacing.screen)\n    .frame(minHeight: MemoraSpacing.touchTarget)", source, name)

    def test_form_rows_headers_and_card_dividers(self):
        form = (APP / "MemoraForm.swift").read_text()
        self.assertIn("top: MemoraSpacing.xs", form)
        self.assertIn("bottom: MemoraSpacing.xs", form)
        self.assertIn("leading: MemoraSpacing.xs", form)
        self.assertIn("trailing: MemoraSpacing.lg", form)
        self.assertIn("struct MemoraFormHeader", form)
        settings = (APP / "SettingsView.swift").read_text()
        self.assertIn(".memoraFormRow()", settings)
        shared_form = (APP / "MemoraForm.swift").read_text()
        self.assertIn("minHeight: MemoraSpacing.formDetailContentHeight", shared_form)
        skills = (APP / "SkillsView.swift").read_text()
        # SkillsView uses the shared menu row; MemoraMenuRowContent applies
        # .memoraFormRow() and the disclosure arrow instead of a native link.
        self.assertIn("MemoraMenuLink(dividerLeadingInset: 0)", skills)
        row_content_skills = (APP / "MemoraMenuRowContent.swift").read_text()
        self.assertIn(".memoraFormRow()", row_content_skills)
        self.assertIn("MemoraDisclosureArrow()", row_content_skills)
        self.assertNotIn('"有効"', skills)
        self.assertIn('Text("無効")', skills)
        spacer = (APP / "MemoraSpacing.swift").read_text()
        self.assertIn("formDetailContentHeight: CGFloat = 60", spacer)
        journal = (APP / "JournalSettingsView.swift").read_text()
        self.assertGreaterEqual(journal.count(".memoraFormRow()"), 2)
        row_content = (APP / "MemoraMenuRowContent.swift").read_text()
        self.assertIn(".memoraFormRow()", row_content)
        self.assertIn("MemoraDisclosureArrow()", row_content)
        self.assertIn(".memoraFormRow()", (APP / "MemoraMenuPicker.swift").read_text())
        divider = (APP / "MemoraRowDivider.swift").read_text()
        for contract in ("Rectangle()", ".fill(MemoraPalette.border)", ".frame(height: 1)",
                         "var trailingInset: CGFloat = 0", ".padding(.trailing, trailingInset)"):
            self.assertIn(contract, divider)
        for name in ("TaskEditView.swift", "SummaryGenerationSheet.swift", "SpeakerEditSheet.swift"):
            source = (APP / name).read_text()
            self.assertIn("trailingInset: MemoraSpacing.lg", source, name)
            self.assertNotIn("MemoraRowDivider(leadingInset: MemoraSpacing.lg)", source, name)
            self.assertNotIn("MemoraRowDivider(leadingInset: 48)", source, name)
        attachment = (APP / "AIChatAttachmentSheet.swift").read_text()
        self.assertIn("MemoraRowDivider()\n          .padding(.horizontal, MemoraSpacing.lg)", attachment)
        self.assertIn("MemoraRowDivider().padding(.horizontal, MemoraSpacing.lg)", attachment)

    def test_attachment_logos_composer_inset_overview_close_and_summary_copy(self):
        attachment = (APP / "AIChatAttachmentSheet.swift").read_text()
        self.assertIn('AIPluginIconView(icon: .resolve(pluginID: "service:calendar", name: "カレンダー"), size: 22)', attachment)
        self.assertIn('AIPluginIconView(icon: .resolve(pluginID: "service:gmail", name: "Gmail"), size: 22)', attachment)
        self.assertNotIn("Image(icon: .calendar", attachment)
        self.assertNotIn("Image(icon: .envelope", attachment)
        skills = attachment[attachment.index('sectionTitle("スキル")'):attachment.index("VStack(spacing: 0)", attachment.index('sectionTitle("スキル")'))]
        self.assertNotIn(".padding(.horizontal, MemoraSpacing.xs)", skills)
        bar = (APP / "AIComposerBar.swift").read_text()
        self.assertIn("var fieldLeadingInset: CGFloat? = nil", bar)
        self.assertIn(".padding(.leading, fieldLeadingInset ??", bar)
        self.assertIn("fieldLeadingInset: MemoraSpacing.xl", (APP / "WebResearchDetailView.swift").read_text())
        knowledge = (APP / "KnowledgeOverviewView.swift").read_text()
        toolbar = knowledge[knowledge.index(".toolbar {"):knowledge.index(".sheet(item: $selectedItem)")]
        self.assertIn("ToolbarActionItem(usesSystemBackground: false, placement: .topBarLeading)", toolbar)
        self.assertLess(toolbar.index('ToolbarIconButton("閉じる"'), toolbar.index("ToolbarMenuActionItem"))
        summary = (APP / "SummaryGenerationSheet.swift").read_text()
        self.assertIn('"今回は、内容に合わせてまとめます"', summary)
        self.assertIn('return "今回は、\\(resolvedChoice.title)でまとめます"', summary)
        self.assertNotIn("になりそうです", summary)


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
