"""Structural guards complement native iOS interaction and screenshot checks."""
from pathlib import Path
import unittest

APP = Path(__file__).resolve().parents[2] / "App"


def read_source(name):
    path = APP / name
    value = path.read_text()
    if "+" not in path.stem:
        for extra in sorted(APP.glob(path.stem + "+*.swift")):
            value += "\n" + extra.read_text()
    return value


class ChatSurfacePresentationChecks(unittest.TestCase):
    def test_native_field_keeps_identity_and_navigation_follows_interaction(self):
        bar = read_source("AIComposerBar.swift")
        self.assertEqual(bar.count("TextField("), 1)
        self.assertIn("prompt: Text(placeholder)", bar)
        self.assertIn("selection: $textSelection", bar)
        self.assertIn("var usesStackedLayout: Bool { isExpanded }", bar)
        self.assertIn("isFieldFocused || speechInput.isListening", bar)
        self.assertIn(".onChange(of: isInteracting, initial: true)", bar)
        self.assertIn("interactionChanged?(interacting)", bar)
        self.assertIn("ComposerInputObserver", bar)
        quick = (APP / "QuickAIComposer.swift").read_text()
        self.assertIn("isConversation: model.selectedTab == .askAI && scope == .global", quick)
        self.assertIn("isComposing = interacting", quick)
        self.assertIn("!snapshot.hasMarkedText", quick)

    def test_header_reserves_glass_for_controls_without_removing_actions(self):
        header = (APP / "AskAIHeader.swift").read_text()
        self.assertEqual(header.count(".memoraGlass("), 1)
        self.assertIn(".memoraGlass(in: Circle(), interactive: true, backed: false)", header)
        self.assertNotIn("in: Capsule()", header)
        self.assertIn(".buttonStyle(.plain)", header)
        for action in ("onOpenSidebar", "onNewChat", "onHistory", "onSearch"):
            self.assertIn(action, header)
        self.assertIn("headerGlyph(.magnifyingglass)", header)
        self.assertIn("accessibilityLabel(searchLabel)", header)
        self.assertIn("ToolbarIconGlyph(icon: icon)", header)
        self.assertIn('.accessibilityIdentifier("ai.header.scope")', header)
        self.assertIn("if !model.aiMessages.isEmpty", header)
        self.assertNotIn(".disabled(model.aiMessages.isEmpty)", header)

    def test_response_actions_have_consistent_glyphs_and_reflow(self):
        bar = (APP / "AIResponseActionBar.swift").read_text()
        self.assertIn(".system(size: MemoraIconMetrics.glyph, weight: .regular)", bar)
        row = (APP / "AIReplyActionsRow.swift").read_text()
        self.assertIn("AnyLayout(VStackLayout", row)
        self.assertIn("minHeight: MemoraSpacing.touchTarget", row)
        self.assertIn("if excerptCount > 0", row)
        self.assertIn("AIAnswerActions(message: message)", row)
        self.assertIn("toggleSources", row)

    def test_composer_keeps_identity_while_capture_controls_yield_to_input(self):
        root = (APP / "RootTabView.swift").read_text()
        self.assertIn(".frame(maxWidth: MemoraSpacing.readingWidth)", root)
        # The capture control floats at the composer's trailing edge with its
        # reserve fixed while collapsing; offset/opacity/scale animate the
        # chrome without glass merging or materialize.
        self.assertNotIn("MemoraGlassContainer", root)
        self.assertIn("RootTabCollapseChrome(state: rootTabScroll, role: .tabs, travel: tabBarTravel)", root)
        self.assertIn("RootTabCollapseChrome(state: rootTabScroll, role: .composer, travel: tabBarTravel)", root)
        self.assertIn("RootTabCollapseChrome(state: rootTabScroll, role: .capture,", root)
        self.assertIn("ZStack(alignment: .trailing)", root)
        self.assertIn(".frame(width: showsCaptureButtons ? CaptureFloatingButtons.controlSize : 0,", root)
        self.assertIn(".padding(.trailing, showsCaptureButtons", root)
        self.assertIn("compactIdle: true", root)
        self.assertIn("collapseState: rootTabScroll", root)
        self.assertIn("collapseBackgroundExtension:", root)
        self.assertIn("collapseBackgroundExtension: showsCaptureButtons", root)
        self.assertIn("? CaptureFloatingButtons.controlSize + MemoraSpacing.sm : 0", root)
        self.assertNotIn("collapseBackgroundExtension: MemoraSpacing.screen", root)
        self.assertNotIn("glassNamespace", root)
        self.assertNotIn(".id(composerScope)\n", root)
        bar = read_source("AIComposerBar.swift")
        self.assertIn("ComposerTrailingActionOffset(", bar)
        self.assertIn("content.offset(x: extensionWidth * progress)", bar)
        self.assertIn("ComposerBackgroundShape(cornerRadius: cornerRadius)",
                      (APP / "ComposerChromeBackground.swift").read_text())
        capture_start = root.index("CaptureFloatingButtons(spaceID: model.visibleProjectID")
        capture_block = root[capture_start:capture_start + 800]
        self.assertNotIn(".clipped()", capture_block)
        native = (APP / "CaptureFloatingButtons.swift").read_text()
        self.assertIn("static let controlSize: CGFloat", native)
        self.assertIn(".frame(width: Self.controlSize, height: Self.controlSize)", native)
        for contract in ("Button(action: onOpenCaptureMenu)", ".fileImporter(", ".transition(reduceMotion ? .identity : .opacity)", ".animation(nil, value: isVisible)", ".confirmationDialog(", "importInformationFile"):
            self.assertIn(contract, native)
        sheet = (APP / "CaptureMenuSheet.swift").read_text()
        self.assertIn("[.recording, .importAudio, .onlineMeeting, .newNote]", sheet)

    def test_sidebar_footer_keeps_settings_tap_target(self):
        footer = (APP / "SidebarAccountFooter.swift").read_text()
        self.assertNotIn("Divider()", footer)
        header = (APP / "SidebarHeaderView.swift").read_text()
        self.assertNotIn("Menu {", header)
        settings_root = (APP / "SettingsCategory.swift").read_text()
        self.assertIn("case transcription", settings_root)
        self.assertIn('case .integrations: "連携サービス"', settings_root)
        settings = footer.split("Button(action: onSettings) {")[1]
        self.assertIn(".frame(width: MemoraSpacing.touchTarget, height: MemoraSpacing.touchTarget)", settings)
        self.assertIn(".contentShape(Rectangle())", settings)
        self.assertIn("PersonAvatar(name: name", footer)

    def test_attachment_plus_is_plain_without_changing_its_presentation(self):
        attachment = (APP / "AIComposerAttachmentButton.swift").read_text()
        self.assertNotIn(".glass", attachment)
        self.assertNotIn(".background(MemoraPalette.card", attachment)
        self.assertIn(".foregroundStyle(MemoraPalette.textPrimary)", attachment)
        self.assertIn(".buttonStyle(.plain)", attachment)
        for contract in ("MemoraSpacing.touchTarget", "Menu {", "onSelect(action)"):
            self.assertIn(contract, attachment)
        for obsolete in ("navigationTransition", "matchedTransitionSource", "Task.sleep", ".popover("):
            self.assertNotIn(obsolete, attachment)

    def test_agent_suggestions_stage_only_revalidated_requests(self):
        source = (APP / "MemoraModel+AgentSuggestions.swift").read_text()
        for contract in ("currentTeamID == nil", "aiPersonScopeID == nil", "!isRestoring", "!isStoreProtected",
                         "allowsRecordAccess($0.id, purpose: .cloudAI)", "allowsTaskAccess($0, purpose: .cloudAI)",
                         "!SampleContent.isSample", "agentPromptSuggestions.contains(suggestion)", "composerDraft.isEmpty",
                         "composerAttachment == nil", "composerFocusRequest = UUID()"):
            self.assertIn(contract, source)
        # A task-candidate suggestion that asks to run at once sends only after
        # the same revalidation the staged path uses; nothing is deferred.
        self.assertIn("if suggestion.sendsOnSelection { return sendAIChat(suggestion.prompt) }", source)
        self.assertLess(source.index("agentPromptSuggestions.contains(suggestion)"),
                        source.index("sendAIChat(suggestion.prompt)"))
        self.assertNotIn("Task {", source)

    def test_empty_chat_suggestions_reveal_from_bottom_with_reduce_motion(self):
        view = (APP / "AgentPromptSuggestionsView.swift").read_text()
        self.assertIn("@Environment(\\.accessibilityReduceMotion)", view)
        self.assertIn("for id in ids.reversed()", view)
        self.assertIn("withAnimation(animation) { _ = revealedSuggestionIDs.insert(id) }", view)
        self.assertIn("let animation: Animation? = reduceMotion ? nil : .easeOut(duration: 0.28)", view)
        self.assertIn(".opacity(isRevealed ? 1 : 0)", view)
        self.assertIn(".offset(y: isRevealed ? 0 : 10)", view)
        # A row that is still transparent must not take taps or VoiceOver focus.
        self.assertIn(".allowsHitTesting(isRevealed)", view)
        self.assertIn(".accessibilityHidden(!isRevealed)", view)
        self.assertIn("Task.sleep(for: .milliseconds(95))", view)
        self.assertIn("if reduceMotion {\n      revealedSuggestionIDs = Set(ids)", view)
        self.assertNotIn("memoraEmptyStateAppear", view)
        search = (APP / "SearchView.swift").read_text()
        empty = search[search.index("private var chatEmptyState"):search.index("private var assistantHeader")]
        self.assertNotIn("memoraEmptyStateAppear", empty)

    def test_collapsed_footer_state_display_link_and_accessibility_contracts(self):
        state = (APP / "RootTabScrollState.swift").read_text()
        for contract in ("CADisplayLink", "weak var owner", "MainActor.assumeIsolated",
                         "func setVisible", "stopDisplayLink()", "shouldRestore",
                         "RootTabScrollCollapse.settleDuration"):
            self.assertIn(contract, state)
        self.assertNotIn("Task.sleep", state)
        self.assertNotIn("settleTask", state)
        chrome = (APP / "RootTabCollapseChrome.swift").read_text()
        self.assertIn("allowsHitTesting(!collapsed && isPresented)", chrome)
        self.assertIn("accessibilityHidden(collapsed || !isPresented)", chrome)
        capture = (APP / "CaptureFloatingButtons.swift").read_text()
        for contract in ("collapseState: RootTabScrollState?",
                         "allowsHitTesting(!isAccessibilityHidden)",
                         "accessibilityHidden(isAccessibilityHidden)",
                         'accessibilityLabel(Text(isAccessibilityHidden ? "" : "追加メニュー"))'):
            self.assertIn(contract, capture)
        tab_bar = (APP / "RootTabBar.swift").read_text()
        for contract in ("var collapseState: RootTabScrollState? = nil",
                         "let interactive = isInteractive && !(collapseState?.isCollapsed ?? false)",
                         "accessibilityHidden(!interactive)", "allowsHitTesting(interactive)"):
            self.assertIn(contract, tab_bar)
        reference = (APP / "Reference/ReferenceTabBar.swift").read_text()
        for contract in ("var collapseState: RootTabScrollState? = nil",
                         "isAccessibilityHidden: !interactive"):
            self.assertIn(contract, reference)
        tabs = (APP / "Reference/TabsBar.swift").read_text()
        for contract in ("applyAccessibilityVisibility()", "segment.isAccessibilityElement = !hidden",
                         "segment.accessibilityElementsHidden = hidden"):
            self.assertIn(contract, tabs)

    def test_workspace_selection_and_recorder_paths_are_direct_and_honest(self):
        workspace = (APP / "WorkspaceSwitcher.swift").read_text()
        self.assertNotIn("Menu {", workspace)
        self.assertIn("model.selectWorkspace(workspace)", workspace)
        row = (APP / "WorkspaceSwitcher.swift").read_text()
        for contract in (".checkmark", ".isSelected", "MemoraSpacing.touchTarget"):
            self.assertIn(contract, row)
        self.assertIn("ExternalRecorderSettingsView()", (APP / "SettingsCategoryView.swift").read_text())
        importer = (APP / "RecorderAudioImportView.swift").read_text()
        for contract in ("LocalImportContext(in: model)",
                         "importInformationSources(url, context: context, presentsErrorsLocally: true)",
                         "context.isCurrent(in: model)", "showsFailure = true"):
            self.assertIn(contract, importer)


if __name__ == "__main__":
    unittest.main()
