"""Settings presentation contracts; UI tests separately exercise navigation and storage."""
from pathlib import Path
import re
import unittest

APP = Path(__file__).resolve().parents[2] / "App"


def read_source(name):
    path = APP / name
    value = path.read_text()
    if "+" not in path.stem:
        for extra in sorted(APP.glob(path.stem + "+*.swift")):
            value += "\n" + extra.read_text()
    return value


class SettingsPresentationChecks(unittest.TestCase):
    def test_root_contains_topics_not_leaf_preferences(self):
        root = (APP / "SettingsView.swift").read_text()
        self.assertIn("MemoraMenuValueLink(value: SettingsRoute.category(category))", root)
        self.assertIn(".listRowBackground(MemoraToneFill(tone: .suna))", root)
        self.assertIn("ProfileEditorView()", root)
        self.assertIn('accessibilityIdentifier("settings.profile")', root)
        self.assertNotIn("Toggle(", root)
        self.assertNotIn("SettingsPlanCard", root)
        self.assertNotIn("GmailSettingsView", root)
        self.assertFalse((APP / "SettingsPlanCard.swift").exists())

    def test_existing_preference_keys_and_permission_guards_remain(self):
        leaf = (APP / "SettingsCategoryView.swift").read_text()
        root = (APP / "SettingsView.swift").read_text()
        profile = (APP / "ProfileEditorView.swift").read_text()
        keys = set(re.findall(r'@AppStorage\("([^"]+)"\)', leaf + root))
        self.assertTrue({
            "memora.transcriptionLanguage", "memora.appLock",
            "memora.appearance", "memora.haptics.enabled",
        } <= keys)
        combined = leaf + profile
        for guard in ("AppLockService.availabilityMessage()", "discardPendingEnable()",
                      "model.deleteSampleContent()",
                      "model.signOut()", "model.deleteAccount()", "model.hasTeamPlan"):
            self.assertIn(guard, combined)
        self.assertIn("課金されません", profile)

    def test_service_routes_and_honest_availability_remain(self):
        services = (APP / "IntegrationsView.swift").read_text()
        detail = (APP / "IntegrationDetailView.swift").read_text()
        self.assertIn("IntegrationDetailView(service: service)", services)
        self.assertIn('service.isImplemented ? status(service.id) : "未対応"', services)
        for destination in ("GmailSettingsView()", "NotionSettingsView()", "MCPServersView()"):
            self.assertIn(destination, detail)
        self.assertIn("SkillsView()", (APP / "SettingsCategoryView.swift").read_text())
        self.assertNotIn("SkillsView()", services)

    def test_interface_icons_have_one_renderer_and_real_touch_labels(self):
        for name in ("SettingsIcon.swift", "ToolbarIconGlyph.swift"):
            source = (APP / name).read_text()
            for obsolete in ("ArtworkIcon", "glyphScale", "ScaledMetric", "searchIconSize"):
                self.assertNotIn(obsolete, source)
        self.assertIn("MemoraInterfaceIcon", (APP / "SettingsIcon.swift").read_text())
        self.assertIn("MemoraIconMetrics.glyph", (APP / "ToolbarIconGlyph.swift").read_text())
        self.assertIn(".memoraFormRow()", (APP / "SettingsLabel.swift").read_text())
        self.assertNotIn("Image(icon:", (APP / "FileSidebarView.swift").read_text())

    def test_pushed_diagnostics_keep_the_settings_navigation_stack(self):
        diagnostics = (APP / "PerformanceLogView.swift").read_text()
        self.assertNotIn("NavigationStack {", diagnostics)
        self.assertIn("PerformanceLogView()", (APP / "SettingsCategoryView.swift").read_text())
        self.assertIn("SelfChecks.results", diagnostics)

    def test_workspace_and_sidebar_content_can_wrap_and_scroll(self):
        workspace = (APP / "WorkspaceSwitcher.swift").read_text()
        self.assertNotIn("lineLimit(1)", workspace)
        sidebar = (APP / "FileSidebarView.swift").read_text()
        self.assertNotIn("WorkspaceSwitcher(", sidebar)
        self.assertIn("WorkspaceSettingsView()", (APP / "SettingsCategoryView.swift").read_text())
        self.assertIn("WorkspaceSwitcher(", (APP / "WorkspaceSettingsView.swift").read_text())
        self.assertIn("TeamSharesView()", (APP / "WorkspaceSettingsView.swift").read_text())
        self.assertLess(sidebar.index("SidebarHeaderView("), sidebar.index('SidebarRow(title: "マーケットプレイス"'))
        self.assertIn("SidebarAccountFooter {", sidebar)
        footer = (APP / "SidebarAccountFooter.swift").read_text()
        self.assertIn('accessibilityIdentifier("sidebar.settings")', footer)
        self.assertIn(".frame(width: MemoraSpacing.touchTarget, height: MemoraSpacing.touchTarget)", footer)
        self.assertIn(".fixedSize(horizontal: false, vertical: true)", sidebar)
        self.assertIn("ScrollView {", sidebar)
        header = (APP / "SidebarHeaderView.swift").read_text()
        self.assertNotIn("Menu {", header)
        for action in ("onOpenTasks", "onOpenDocuments", "onOpenPeople"):
            self.assertIn(f"action: {action}", sidebar)

    def test_grouped_rows_and_conditional_journal_row(self):
        leaf = (APP / "SettingsCategoryView.swift").read_text()
        root = (APP / "SettingsView.swift").read_text()
        self.assertIn("SpeechRecognitionSettingsView()", leaf)
        self.assertIn("ExternalRecorderSettingsView()", leaf)
        self.assertIn("AISettingsView()", leaf)
        self.assertIn("RecentlyDeletedView()", leaf)
        self.assertIn("PrivacyStorageView()", leaf)
        help_view = (APP / "SettingsNotesView.swift").read_text()
        self.assertIn('"iPhoneの外に送るもの"', help_view)
        self.assertIn("SettingsCategoryView(category: topic.settings.category)", help_view)
        self.assertNotIn("NavigationLink(value: SettingsRoute.category(topic.settings.category))", help_view)
        self.assertIn("(.privacy, \"ロックと外部送信を開く\")", help_view)
        about = leaf[leaf.index("private var aboutSections"):leaf.index("private var diagnosticsSections")]
        self.assertNotIn("PrivacyStorageView()", about)
        self.assertIn("OpenSourceLicensesView()", about)
        self.assertIn('accessibilityIdentifier("settings.openSourceLicenses.open")', about)
        data = leaf[leaf.index("private var dataSections"):leaf.index("private var aboutSections")]
        self.assertIn("if !model.lifeLogEntries.isEmpty", data)
        self.assertIn("JournalArchiveView()", data)
        self.assertNotIn("RecentlyDeletedView()", data)
        for removed in (".account", ".plan", ".recording", ".journal"):
            self.assertNotIn(f"case {removed}", (APP / "SettingsCategory.swift").read_text())
        self.assertNotIn("StorageUsage.current()", root)

    def test_ai_and_workspace_actions_use_semantic_icons(self):
        settings = (APP / "SettingsCategory.swift").read_text()
        self.assertIn("case .aiModel: .cpu", settings)
        self.assertNotIn("case .aiModel: .sparkles", settings)
        sidebar = (APP / "FileSidebarView.swift").read_text()
        self.assertIn('SidebarRow(title: "Ask AI", isSelected: isAskAI', sidebar)
        self.assertIn('SidebarRow(title: "ホーム", isSelected: isHome', sidebar)
        self.assertNotIn("SidebarChatRowView(icon:", sidebar)
        space = read_source("SpaceDetailView.swift")
        self.assertIn('Button("AIに作ってもらう", icon: .docText)', space)
        self.assertIn('Button("決まっていないことを質問", icon: .chatBubble)', space)
        self.assertNotIn('Button("AIに作ってもらう", icon: .sparkles)', space)
        self.assertNotIn('Button("未決事項を質問", icon: .sparkles)', space)

    def test_accessibility_values_wrap_below_titles(self):
        value = (APP / "SettingsValue.swift").read_text()
        self.assertIn("typeSize.isAccessibilitySize", value)
        self.assertIn("VStack(alignment: .leading", value)
        self.assertIn(".fixedSize(horizontal: false, vertical: true)", value)


if __name__ == "__main__":
    unittest.main()
