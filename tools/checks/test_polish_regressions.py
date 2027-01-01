#!/usr/bin/env python3
"""Guards for Home notices, retry conditions and tab reselect behaviour."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[2]
APP = ROOT / "App"


def text(name):
    path = APP / name
    value = path.read_text()
    if "+" not in path.stem:
        for extra in sorted(APP.glob(path.stem + "+*.swift")):
            value += "\n" + extra.read_text()
    return value


class HomeNoticeWiringChecks(unittest.TestCase):
    def test_home_uses_one_notice_policy_and_real_today_events(self):
        home = text("HomeView.swift")
        self.assertIn("HomeNoticePolicy.select(", home)
        self.assertIn("let hasTodayEvent = upcoming.meetings.contains { Calendar.current.isDateInToday($0.start) }", home)
        self.assertIn("hasTodayEvent: hasTodayEvent,", home)
        self.assertIn("backupReminderDue: backupReminderDue,", home)
        self.assertIn("showsTopNotice, let notice", home)
        # The calendar grant alone never decides the notice slot.
        policy = text("HomeNoticePolicy.swift")
        self.assertIn("if calendarGranted, hasTodayEvent { return .nextEvent }", policy)
        self.assertIn("if offersBackup { return .backup }", policy)
        self.assertNotIn("noticeDismissedUntil = .distantFuture", home)
        self.assertIn("BackupPreferences.dismissHomeReminder(now: reminderNow)", home)

    def test_home_has_no_zero_height_list_anchor(self):
        home = text("HomeView.swift")
        self.assertNotIn("Color.clear.frame(height: 0)", home)
        self.assertNotIn("EmptyView().id(HomeView.HomeScrollAnchor.top)", home)
        self.assertIn("func homeTopAnchor(", home)
        self.assertIn("content.id(HomeView.HomeScrollAnchor.top)", home)
        self.assertEqual(home.count("HomeView.HomeScrollAnchor.top"), 1)

    def test_first_run_heading_and_new_note_chrome(self):
        self.assertIn('.accessibilityLabel("最初の会議を録ってみましょう")', text("MemoraFirstRunGuide.swift"))
        add = text("ProjectSourceAddSheet.swift")
        self.assertIn("Text(\"タイトル\")\n          .font(MemoraTypography.noteTitle)", add)
        self.assertIn("TextField(\"\", text: $title)\n        .font(MemoraTypography.noteTitle)", add)
        # A fixed destination is plain text, not a menu control.
        start = add.index("private var destinationControl")
        destination = add[start:add.index("private var sourceControl", start)]
        fixed = destination[destination.index("} else {"):]
        self.assertNotIn("Menu {", fixed)
        self.assertIn('bottomBarLabel(destinationName, icon: .folder)', fixed)



    def test_hand_built_headers_cover_the_text_scrolling_under_them(self):
        # With the system bar hidden, nothing else keeps the page from showing
        # through the title.
        for name in ("SearchView", "WebResearchDetailView", "JournalRecapView",
                     "JournalSettingsView", "AIHistoryDetailView",
                     "ResearchProgressView", "IntelligenceMotionLabConversation"):
            source = text(f"{name}.swift")
            header = source[source.index(".safeAreaInset(edge: .top, spacing: 0)"):]
            header = header[:header.index(".toolbar(.hidden, for: .navigationBar)")]
            self.assertRegex(header, r"\.background \{ MemoraHeaderCover\(\) \}|MemoraHandBarSurface\(tone:", name)
        cover = text("MemoraHeaderCover.swift")
        self.assertIn(".ignoresSafeArea(edges: .top)", cover)
        self.assertIn(".allowsHitTesting(false)", cover)

    def test_help_rows_have_one_line_between_them(self):
        # A drawn line inside the form's ForEach becomes an empty row.
        self.assertNotIn("Rectangle()\n              .fill", text("SettingsNotesView.swift"))

    def test_retry_finds_its_place_again_after_reading_an_attachment(self):
        source = text("MemoraModel+AI.swift")
        retry = source[source.index("func retryFailedAIAnswer"):source.index("func contextAvailableForRetry")]
        after = retry[retry.index("await AIAttachmentText.prepare"):]
        self.assertIn("aiConversationID == conversationID", after)
        self.assertLess(after.index("index = current"), after.index("aiMessages.remove(at: index)"))

    def test_polish_details(self):
        record = text("RecordAIEditSheet.swift")
        self.assertIn('MinutesConfirmButton("変更を保存")', record)
        self.assertIn("placement: .confirmationAction", record)
        self.assertNotIn('Section {\n            Button("変更を保存")', record)
        self.assertIn("func save()", record)
        revision = text("DocumentPageRevision.swift")
        self.assertIn('replacingOccurrences(of: "^#{1,6}', revision)
        self.assertIn('options: .regularExpression', revision)
        research = text("ResearchPlan.swift")
        progress = research[research.index("static func progress(for report"):research.index("static func recordCount")]
        self.assertIn("else if !foundRunning, report.status == .searching", progress)
        self.assertIn("else if report.status == .writing {\n      fourthState = .running", progress)
        self.assertNotIn("!isBusy && !report.sources.isEmpty", progress)
        self.assertEqual(progress.count("state = .running"), 1)
        self.assertEqual(progress.count("fourthState = .running"), 1)
        self.assertIn("detail = \"このあと\"", progress)
        paywall = text("PaywallView.swift")
        self.assertIn("if model.plan != nil {", paywall)
        skills = text("SkillsView.swift")
        self.assertNotIn('"有効"', skills)
        self.assertIn('Text("無効")', skills)
        live = text("MemoraLiveDrawing.swift")
        self.assertIn("let span = v[1] - v[0]", live)
        self.assertIn("let visibleLength = max(0, span) * motion.guideLength", live)
        self.assertIn("let fade = min(1, max(0, (visibleLength - 2) / 14))", live)
        self.assertIn("ink.opacity *= fade", live)
        self.assertIn("guideLength: Self.pathLength(guide.cgPath)", text("MemoraLiveDrawing+Store.swift"))
        space = text("SpaceDetailView.swift")
        self.assertIn("folderChatEmptyState(space)\n          .padding(.top, MemoraSpacing.xl)", space)


class RetryConditionChecks(unittest.TestCase):
    def test_turns_keep_original_send_conditions(self):
        message = text("AIChatMessage.swift")
        self.assertIn("var webSearchRequested = false", message)
        self.assertIn("var personScopeID: UUID?", message)
        snapshot = text("AIConversationSnapshot.swift")
        self.assertIn("webSearchRequested = message.webSearchRequested ? true : nil", snapshot)
        self.assertIn("personScopeID = message.personScopeID", snapshot)
        self.assertIn("message.webSearchRequested = webSearchRequested ?? false", snapshot)
        self.assertIn("message.personScopeID = personScopeID", snapshot)

    def test_retry_preserves_conditions_and_restores_on_refusal(self):
        ai = text("MemoraModel+AI.swift")
        block = ai[ai.index("func retryFailedAIAnswer"):ai.index("func contextAvailableForRetry")]
        for expected in (
            "let configuredPersonID = user.personScopeID",
            "webSearchRequested: user.webSearchRequested",
            "pluginIDs: user.pluginIDs",
            "attachment: user.attachment",
            "preparedAttachment: preparedAttachment",
            "sendPersonChat(user.text, personID: personID)",
            "clearMatchingComposerQuestion(for: user)",
            "aiMessages.insert(contentsOf: [user, failureMessage], at: min(index - 1, aiMessages.count))",
            "添付ファイルが見つからないため、もう一度送れません",
            "return prepared.failure ?? \"添付の本文を読み取れないため、もう一度送れません",
        ):
            self.assertIn(expected, block, expected)
        self.assertIn("composerAttachment == user.attachment", block)
        card = text("AIAnswerFailureCard.swift")
        self.assertIn("let reason = await model.retryFailedAIAnswer(message.id)", card)
        self.assertIn("retryFailure = reason", card)
        self.assertIn('accessibilityIdentifier("ai.failure.retryReason")', card)

    def test_cloud_consent_remains_before_retry_send(self):
        self.assertIn("CloudAIConsentGate.ensureConsent", text("CloudAIService.swift"))
        app = text("App.swift")
        self.assertIn("CloudAIConsentGate.presenter", app)
        self.assertIn("CloudAIConsentCoordinator.shared.ensureConsent", app)


class TabReselectChecks(unittest.TestCase):
    def test_reselect_pops_detail_without_scrolling_at_root(self):
        source = text("MemoraModel+Navigation.swift")
        block = source[source.index("func reselectTab"):source.index("/// The Library lists folders at its root")]
        for tab in ("homePath", "libraryPath", "journalPath"):
            self.assertIn(f"guard {tab}.isEmpty else {{ {tab}.removeAll(); return }}", block)
        self.assertEqual(block.count("tabReselectRequest = RootTabReselectRequest(tab: tab)"), 1)
        self.assertIn("tabReselectRequest = RootTabReselectRequest(tab: tab)\n  }\n", block)
        # Reselect request is assigned only after every path check, so popping a
        # detail never asks the list underneath to jump to the top.
        self.assertLess(block.rindex("removeAll(); return"), block.index("tabReselectRequest = RootTabReselectRequest"))

    def test_ask_ai_closes_local_detail_before_root_reselect(self):
        search = text("SearchView.swift")
        block = search[search.index(".onChange(of: model.tabReselectRequest)"):search.index(".onChange(of: model.aiMessages.last?.id)")]
        for marker in ("isSearchSheetPresented = false", "isHistoryPresented = false",
                       "isWorkFinishedPresented = false", "if historyEntry != nil { historyEntry = nil }",
                       "if wasAtConversationRoot { conversationReselectToken = request?.id }"):
            self.assertIn(marker, block)
        root = text("RootTabView.swift")
        self.assertIn("if tab == .askAI, isAskHistoryPresented {\n                    isAskHistoryPresented = false\n                    return\n                  }\n                  model.reselectTab(tab)", root)


if __name__ == "__main__":
    unittest.main()
