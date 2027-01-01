"""Structural checks for the folder Overview, its cached source and navigation."""
from pathlib import Path
import unittest

APP = Path(__file__).resolve().parents[2] / "App"


def read_app(name):
    path = APP / name
    value = path.read_text()
    if "+" not in path.stem:
        for extra in sorted(APP.glob(path.stem + "+*.swift")):
            value += "\n" + extra.read_text()
    return value


class FolderOverviewPresentationChecks(unittest.TestCase):
    def test_workspace_tab_order_preserves_stored_values(self):
        tab = read_app("ProjectWorkspaceTab.swift")
        self.assertIn("case overview", tab)
        for legacy in ("case files", "case documents", "case sources", "case chat", "case images"):
            self.assertIn(legacy, tab)
        self.assertIn("static let visibleOrder: [ProjectWorkspaceTab] = [.overview, .files, .chat, .documents]", tab)
        self.assertIn('case .overview: "概要"', tab)

    def test_folder_opens_on_overview_and_search_selection_use_files(self):
        space = read_app("SpaceDetailView.swift")
        self.assertIn("@State var selectedTab = ProjectWorkspaceTab.overview", space)
        self.assertIn("selectedTab = .files", space)
        self.assertIn("else if selectedTab == .overview", space)
        # Search from the overview shows file results, and starting selection
        # moves to the Files section.
        self.assertIn("if isSearching && CollectionSearch.hasQuery(query) {\n        filesContent(space, request: request)", space)
        selection = space[space.index("func beginSelectionMode"):space.index("func toggleSelection")]
        self.assertIn("selectedTab = .files", selection)
        self.assertIn("isSelectionMode = true", selection)
        self.assertIn("model.isFileSelectionActive = true", selection)
        # Opening a folder does not scan every record in the view body.
        self.assertNotIn("model.meetings", space)
        body = space[space.index("func workspaceBody"):space.index("func refreshOverviewCalendar")]
        for collection in ("model.tasks", "model.meetings", "model.knowledgeItems", "model.projectSources",
                           "model.entries(", "model.projectChats"):
            self.assertNotIn(collection, body)
        self.assertIn("model.folderOverview(", space)
        self.assertIn("onCompleteTask: { model.toggleTask($0) }", space)
        self.assertIn("model.push(.projectTasks(spaceID))", space)
        self.assertIn("onOpenSubfolder: { id in model.push(.space(id)) }", space)
        self.assertIn("selectedTab = .files", space[space.index("onOpenFiles: {"):space.index("onOpenFiles: {") + 120])

    def test_header_hides_navigation_title_until_scrolled_away(self):
        header = read_app("FolderWorkspaceHeader.swift")
        for contract in ("MemoraFolderGlyph(symbol: symbol", ".memoraCover(tone)", "onCoverHeightChange", "space.name",
                         ".lineLimit(2)", "summary.countSummary", ".accessibilityAddTraits(.isHeader)",
                         "onGeometryChange", "onNameVisibilityChange"):
            self.assertIn(contract, header)
        space = read_app("SpaceDetailView.swift")
        self.assertIn("ToolbarItem(placement: .principal)", space)
        self.assertIn("if isHeaderNameVisible && isCoverVisible", space)
        # A lazy list drops the header, so the bar follows the distance scrolled.
        self.assertIn(".memoraTracksCover(height: $coverHeight, isVisible: $isCoverVisible)", space)
        self.assertIn('accessibilityIdentifier("folder.workspace.navTitle")', space)
        self.assertIn(".accessibilityLabel(space.name)", space)
        self.assertIn("onNameVisibilityChange: { visible in", space)

    def test_toolbar_add_actions_live_under_more_without_duplicates(self):
        space = read_app("SpaceDetailView.swift")
        self.assertNotIn('ToolbarActionLabel("追加"', space)
        toolbar = space[space.index("func toolbar(_ space: MemoraSpace)"):space.index("  // MARK: - Content")]
        self.assertIn('Label("追加", icon: .plus)', toolbar)
        self.assertIn("サブフォルダを作成", toolbar)
        self.assertIn("ファイル・リンク・写真", toolbar)
        self.assertIn("Ask AIの履歴から追加", toolbar)
        for duplicated in ('Button("録音", icon: .waveform)', 'Button("ノート", icon: .squareAndPencil)'):
            self.assertNotIn(duplicated, toolbar)

    def test_overview_layout_order_and_limited_sections(self):
        content = read_app("FolderOverviewContent.swift")
        markers = [
            "nextMeetingSection(next)",
            "tasksSection",
            "openQuestions.isEmpty",
            "decisions.isEmpty",
            "subfoldersSection",
            "filesSection",
            "showsBuildKnowledgeRow",
        ]
        positions = [content.index(marker) for marker in markers]
        self.assertEqual(positions, sorted(positions))
        self.assertIn("ProjectWorkspaceTab.files.emptyTitle", content)
        self.assertIn("onCompleteTask(task.id)", content)
        self.assertIn("残っているタスク", content)
        self.assertIn("まだ決まっていないこと", content)
        self.assertIn("最近決まったこと", content)
        self.assertIn("最近のファイル", content)
        self.assertIn("サブフォルダ", content)
        self.assertIn("すべてのタスクを開く", content)
        self.assertIn("ファイルを開く", content)
        self.assertIn("すべてのサブフォルダを開く", content)
        self.assertNotIn("最近のファイル \\(overview.recentFiles.count)件", content)
        self.assertIn("detail: \"\\(overview.remainingTaskCount)件\"", content)
        self.assertIn("detail: \"\\(overview.openQuestionCount)件\"", content)
        self.assertIn("detail: \"\\(overview.decisionCount)件\"", content)
        # Section headings use the 20pt sectionHeading role, with subdued
        # metadata counts; recent files are plain two-line text rows.
        self.assertIn("MemoraTypography.sectionHeading", content)
        self.assertNotIn("MemoraTypography.body.weight(.semibold)", content)
        self.assertIn("MemoraPalette.textPrimary", content)
        self.assertIn("MemoraPalette.textSecondary", content)
        files_section = content[content.index("private var filesSection"):content.index("func taskMetadata")]
        self.assertNotIn("ProjectSourceThumbnail", files_section)
        self.assertNotIn("serviceAssetName", content)
        self.assertIn("onOpenSubfolder(folder.id)", content)
        model = read_app("FolderOverview.swift")
        self.assertIn("static let sectionLimit = 3", model)
        self.assertIn("leftOverdue != rightOverdue", model)
        self.assertIn("lhs.effectiveAt > rhs.effectiveAt", model)
        self.assertIn("item.isCurrent", model)
        self.assertIn("item.isEffectiveDecision", model)
        self.assertIn("item.isOpenQuestion", model)
        for contract in ("struct Subfolder", "var subfolders: [Subfolder]", "remainingTaskCount",
                         "openQuestionCount", "decisionCount", "taskSection(", "knowledgeSection(",
                         "struct SourceThumbnail", "var sourceThumbnail: SourceThumbnail?",
                         "!subfolders.isEmpty"):
            self.assertIn(contract, model)

    def test_overview_is_computed_once_per_revision(self):
        extension = read_app("MemoraModel+FolderOverview.swift")
        self.assertIn("folderOverviewCache[folderID], cached.key == key", extension)
        key = extension[extension.index("FolderOverview.CacheKey("):extension.index("if let cached = folderOverviewCache")]
        for field in ("collectionRevision: collectionSearchRevision", "tasksRevision: tasksRevision",
                      "knowledgeRevision: knowledgeContentRevision", "workspaceGeneration: aiWorkspaceGeneration",
                      "teamID: currentTeamID", "dayStart: dayStart", "calendarAllowed: calendarAllowed",
                      "upcomingSignature: upcomingSignature"):
            self.assertIn(field, key)
        self.assertIn("knowledgeScope(forFolder: folderID)", extension)
        self.assertIn("readableKnowledge(knowledgeItems, scope: scope, purpose: .onDeviceAI)", extension)
        self.assertIn("canBuildKnowledge(forFolder: folderID)", extension)
        self.assertIn("descendantFolderIDs(of: folderID)", extension)
        self.assertIn("meetingBrief(for: event, folderID: folderID)", extension)
        self.assertIn("calendarAllowed", extension)
        model = read_app("MemoraModel.swift")
        self.assertIn("private(set) var tasksRevision = 0", model)
        self.assertIn("folderOverviewCache: [UUID: FolderOverview.CacheEntry]", model)
        tasks = model[model.index("var tasks: [MemoraTask] {"):model.index("var lifeLogEntries")]
        self.assertIn("tasksRevision &+= 1", tasks)

    def test_overview_empty_state_and_top_knowledge_line_do_not_repeat(self):
        space = read_app("SpaceDetailView.swift")
        intro = space[space.index("func workspaceIntro"):space.index("func workspaceBody")]
        self.assertIn("FolderWorkspaceHeader", intro)
        self.assertNotIn("KnowledgeOverviewRow", intro)
        body_start = space.index("func workspaceBody")
        body = space[body_start:space.index("if isSearching && !CollectionSearch.hasQuery(query)", body_start)]
        self.assertNotIn("showsWorkspaceKnowledgeRow", body)
        self.assertNotIn("KnowledgeOverviewRow", body)
        self.assertIn("} else if selectedTab == .overview {", space)
        self.assertIn("FolderOverviewContent(", space)
        self.assertNotIn("showsWorkspaceKnowledgeRow", space)
        content = read_app("FolderOverviewContent.swift")
        self.assertIn("if !overview.hasContent", content)
        self.assertIn("if isEmptyFolder", content)


if __name__ == "__main__":
    unittest.main()
