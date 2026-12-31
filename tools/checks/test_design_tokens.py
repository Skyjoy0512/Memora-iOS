"""Static token contracts and WCAG math, not a full-screen accessibility audit."""
import json
from pathlib import Path
import re
import unittest

ROOT = Path(__file__).resolve().parents[2]
APP = ROOT / "App"


def luminance(value):
    channels = [(value >> shift & 255) / 255 for shift in (16, 8, 0)]
    channels = [v / 12.92 if v <= .04045 else ((v + .055) / 1.055) ** 2.4 for v in channels]
    return sum(a * b for a, b in zip(channels, (.2126, .7152, .0722)))


class DesignTokenChecks(unittest.TestCase):
    def test_text_and_status_contrast(self):
        palette = (APP / "MemoraPalette.swift").read_text()
        colors = {
            name: (int(light, 16), int(dark, 16))
            for name, light, dark in re.findall(
                r"static let (\w+) = adaptive\(light: 0x([A-F0-9]+), dark: 0x([A-F0-9]+)", palette)
        }
        for role in ("textPrimary", "textSecondary", "danger", "warning", "success"):
            for surface in ("background", "secondaryBackground", "card", "selection", "elevated"):
                for appearance in (0, 1):
                    a, b = sorted((luminance(colors[role][appearance]), luminance(colors[surface][appearance])))
                    self.assertGreaterEqual((b + .05) / (a + .05), 4.5, (role, surface, appearance))
        sidebar = (APP / "FileSidebarView.swift").read_text()
        self.assertNotIn("Color(red:", sidebar)
        # Disclosure arrows share MemoraDisclosureArrow's textSecondary colour.
        secondary_uses = sidebar.count("MemoraPalette.textSecondary") + sidebar.count("MemoraDisclosureArrow()")
        self.assertGreaterEqual(secondary_uses, 2)
        self.assertIn(".background(MemoraPalette.secondaryBackground.ignoresSafeArea())", sidebar)
        selected_row = sidebar[sidebar.index("private struct SidebarRow"):sidebar.index("private struct SidebarSectionTitle")]
        # Destinations are words: the tab bar already carries the icons.
        self.assertNotIn("Image(", selected_row)
        self.assertIn("isSelected ? MemoraPalette.selection : Color.clear", selected_row)
        history = sidebar[sidebar.index("private struct SidebarChatRowView"):sidebar.index("private enum SidebarChatRow")]
        self.assertNotIn("Image(", history)
        self.assertIn("Text(title)", history)

    def test_typography_scales_with_native_roles(self):
        typography = (APP / "MemoraTypography.swift").read_text()
        for role in ("display", "screenTitle", "sectionHeading", "rowTitle",
                     "body", "readingBody", "secondary", "caption", "metadata"):
            self.assertRegex(typography, rf"static (?:let|var) {role}: Font")
        self.assertNotRegex(typography, r"\.system\(size:\s*[0-9]")
        self.assertIn("@ScaledMetric", typography)
        self.assertIn("func memoraFont", typography)
        for line in (
            'static let display: Font = .largeTitle.weight(.semibold).leading(.tight)',
            'static let screenTitle: Font = .title.weight(.semibold).leading(.tight)',
            'static let sectionHeading: Font = .title3.weight(.semibold)',
            'static let rowTitle: Font = .headline',
            'case 1: .title2.weight(.semibold).leading(.tight)',
            'case 2: sectionHeading',
            'default: rowTitle',
            'static var editorialTitle: Font { heading(1) }',
            'static var editorialBody: Font { readingBody }',
        ):
            self.assertIn(line, typography)
        self.assertNotIn(".serif", typography)
        self.assertIn("MemoraTypography.readingBody", (APP / "JournalRecapView.swift").read_text())
        self.assertIn("@ScaledMetric", (APP / "MarkdownBlockView.swift").read_text())
        self.assertIn("@ScaledMetric", (APP / "InlineMarkdownEditor.swift").read_text())

        # Heading roles already carry their weight; a screen never adds its own.
        for path in sorted(APP.rglob("*.swift")):
            source = path.read_text()
            with self.subTest(path=path.relative_to(ROOT)):
                self.assertNotIn("KiwiMaru", source)
                self.assertNotRegex(
                    source,
                    r"MemoraTypography\.(?:display|screenTitle|sectionHeading|rowTitle|editorialTitle|heading\([^)]*\))\s*\.weight\(",
                )

    def test_shared_reading_renderer(self):
        response = (APP / "AIResponseMarkdownBlock.swift").read_text()
        self.assertIn("MarkdownBlockView(block: block)", response)
        editor = (APP / "EditableMarkdownDocument.swift").read_text()
        self.assertIn("MarkdownTableView", editor)
        self.assertIn("MarkdownTableView", (ROOT / "App/MarkdownBlockView.swift").read_text())
        self.assertIn("MarkdownBlockView", editor)

    def test_retired_implementations_are_not_second_theme(self):
        for retired in ("GlassSegmentedPicker.swift", "GlassSegmentedControl.swift", "SettingsIconStyle.swift"):
            self.assertFalse((APP / retired).exists(), retired)
        config = json.loads((ROOT / "Project.json").read_text())
        self.assertNotIn("LucideSwift", config["packages"])
        self.assertFalse((ROOT / "Shared/MemoraIcon+Lucide.swift").exists())
        self.assertIn('Image(icon:', (APP / "MemoraInterfaceIcon.swift").read_text())

    def test_root_navigation_and_native_capture_contracts(self):
        root = (APP / "RootTabView.swift").read_text()
        for contract in ('rootTab(.library)', 'rootTab(.home)', 'rootTab(.askAI)', 'RootTabBar(', 'selection: $model.selectedTab'):
            self.assertIn(contract, root)
        tab_bar = (APP / "RootTabBar.swift").read_text()
        glass = (APP / "RootTabGlassOverlay.swift").read_text()
        self.assertIn('MemoraHandGlyphs.table[key]', glass)
        self.assertIn('FillStyle(eoFill: true)', glass)
        self.assertNotIn('lucideName', glass)
        tabs = (APP / "RootTab.swift").read_text()
        for key in ('"house"', '"folder"', '"message-circle"'):
            self.assertIn(key, tabs)
        self.assertIn('.accessibilityLabel(Text(interactive ? tab.title : ""))', tab_bar)
        self.assertIn('GlassEffectContainer(', glass)
        self.assertIn('.glassEffect(', glass)
        self.assertIn('accessibilityReduceTransparency', glass)
        self.assertNotIn('.accessibilityActions', tab_bar)
        self.assertNotIn('RootTabQuickAction', tab_bar)
        self.assertFalse((APP / "RootTabQuickMenu.swift").exists())
        self.assertFalse((APP / "RootTabQuickAction.swift").exists())
        sidebar = (APP / "FileSidebarView.swift").read_text()
        for title in ("マーケットプレイス", "タスク", "成果物"):
            self.assertIn(f'SidebarRow(title: "{title}"', sidebar)
        self.assertIn('SidebarSectionButton(title: "人物", action: onOpenPeople)', sidebar)
        self.assertFalse((APP / "MemoraProjectCover.swift").exists())
        self.assertFalse((APP / "FolderCoverSheet.swift").exists())
        for name in ("LibraryFolderRow.swift", "LibraryFolderCard.swift",
                     "FolderWorkspaceHeader.swift", "FavoriteFoldersView.swift"):
            self.assertNotIn("MemoraProjectCover", (APP / name).read_text(), name)
        self.assertFalse((APP / "ProjectCard.swift").exists())
        self.assertFalse((APP / "ProjectListRow.swift").exists())

        source_list = (APP / "AIInterfaceSourceList.swift").read_text()
        for contract in ("accessibilityReduceMotion", "highlightedID",
                         "Task.sleep(for: .milliseconds(180))"):
            self.assertIn(contract, source_list)

        widget_brand = (ROOT / "Widget Extension/MemoraWidgetBrand.swift").read_text()
        self.assertIn("MemoraWidgetSymbol", widget_brand)
        self.assertIn("0xF2", widget_brand)
        for name in ("MemoraTodayWidget.swift", "MemoraAskAIWidget.swift",
                     "MemoraProjectWidget.swift"):
            widget = (ROOT / "Widget Extension" / name).read_text()
            self.assertRegex(widget, r"MemoraWidgetMark|MemoraFolderGlyph\(symbol:")
            self.assertRegex(widget, r"MemoraWidgetBrand\.background|MemoraWidgetToneFill\(tone:")
        held = (ROOT / "Widget Extension/MemoraCaptureWidget.swift").read_text()
        self.assertNotIn("MemoraWidgetMark", held)
        live = (ROOT / "Widget Extension/MemoraRecordingLiveActivity.swift").read_text()
        self.assertIn("MemoraWidgetMark", live)
        self.assertIn("MemoraWidgetVoiceLine", live)
        self.assertIn("MemoraWidgetRecordingDot", live)
        self.assertRegex(live, r"\.activityBackgroundTint\(")
        widget_symbol = (
            ROOT / "Widget Extension/Assets.xcassets/MemoraWidgetSymbol.imageset/memora-widget-symbol.svg"
        ).read_text()
        self.assertIn('viewBox="0 0 246.95 110.48"', widget_symbol)
        self.assertIn('fill-rule="evenodd"', widget_symbol)
        self.assertIn('fill="#000000"', widget_symbol)
        self.assertNotIn('<circle cx="204"', widget_symbol)

        frost = (APP / "RootTabFrost.swift").read_text()
        for contract in ("UIVisualEffectView", "UIBlurEffect", "accessibilityReduceTransparency",
                         "tintGradient", "registerForTraitChanges"):
            self.assertIn(contract, frost)
        self.assertIn("RootTabCollapsingFrost(state: rootTabScroll, travel: tabBarTravel,", root)
        self.assertIn("lettingColorThrough: isAuroraActive", root)
        self.assertIn("private var isAuroraActive: Bool {", root)
        self.assertIn("model.selectedTab == .askAI\n      && intelligenceMotion.isEffectRunning", root)
        self.assertIn("style.tint = colorScheme == .dark ? .white : UIColor(white: 0.1, alpha: 1)", root)
        self.assertIn("else if shouldShowComposer {", root)
        self.assertIn(".ignoresSafeArea(edges: isKeyboardVisible ? [] : .bottom)", root)
        collapsing = (APP / "RootTabCollapsingFrost.swift").read_text()
        self.assertIn(".frame(height: 148)", collapsing)
        self.assertIn("displayProgress(reduceMotion: reduceMotion)", collapsing)
        self.assertNotIn("tabBarSlotPlaceholder", root)
        self.assertNotIn("collapseProgress", root)

        capture = (APP / "CaptureFloatingButtons.swift").read_text()
        for contract in ("Button(action: onOpenCaptureMenu)", ".fileImporter(", ".transition(reduceMotion ? .identity : .opacity)", ".animation(nil, value: isVisible)", ".memoraGlass(in: Circle()"):
            self.assertIn(contract, capture)
        self.assertNotIn("glassNamespace", capture)
        self.assertNotIn("memoraGlassID", capture)
        self.assertNotIn("materialize", capture)
        chrome = (APP / "RootTabCollapseChrome.swift").read_text()
        for contract in (".offset(y:", ".opacity(", ".scaleEffect(", ".allowsHitTesting(!collapsed)",
                         ".accessibilityHidden(collapsed)", "displayProgress(reduceMotion: reduceMotion)",
                         "state.isCollapsed"):
            self.assertIn(contract, chrome)
        composer_background = (APP / "ComposerChromeBackground.swift").read_text()
        self.assertIn("animatableData: CGFloat", composer_background)
        self.assertIn("let trailing = leading", composer_background)
        self.assertNotIn("1 - progress", composer_background)
        self.assertIn("displayProgress(reduceMotion: reduceMotion)", composer_background)
        self.assertIn("extensionWidth * progress", composer_background)
        sheet = (APP / "CaptureMenuSheet.swift").read_text()
        self.assertNotIn("shortcuts", sheet)
        self.assertIn("[.recording, .importAudio, .onlineMeeting, .newNote]", sheet)
        self.assertNotIn("ScrollView(.horizontal)", sheet)
        self.assertNotIn(".xmarkCircle", sheet)
        self.assertIn(".presentationDragIndicator(.visible)", sheet)
        self.assertNotIn(".navigationTitle(", sheet)
        source = (APP / "QuickAIComposer.swift").read_text()
        self.assertIn("ComposerMentionToken.parse", source)
        self.assertIn("!snapshot.hasMarkedText", source)
        bar = (APP / "AIComposerBar.swift").read_text()
        self.assertIn("prompt: Text(placeholder)", bar)
        self.assertIn("selection: $textSelection", bar)


if __name__ == "__main__":
    unittest.main()
