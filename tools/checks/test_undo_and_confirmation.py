#!/usr/bin/env python3
"""Structural guards for the undo toast layer, placement-only undo and irreversible-delete confirmations."""
from pathlib import Path
import re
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


class UndoToastLayerChecks(unittest.TestCase):
    def test_toast_lives_in_a_passthrough_window_above_sheets_and_alerts(self):
        window = text("UndoToastWindow.swift")
        self.assertIn("final class UndoToastWindowController", window)
        self.assertIn("window.windowLevel = .alert - 1", window)
        self.assertIn("willResignActiveNotification", window)
        self.assertIn("protectedDataWillBecomeUnavailableNotification", window)
        self.assertIn("didBecomeActiveNotification", window)
        self.assertIn("setHiddenForPrivacy(true)", window)
        self.assertIn("keyboardWillChangeFrameNotification", window)
        self.assertIn("keyboardOverlap", window)
        self.assertIn("override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView?", window)
        self.assertIn("guard let region = UndoToastRegion.shared.frame, region.contains(point) else { return nil }", window)
        self.assertIn("let frame = view.convert(view.bounds, to: nil)", window)
        self.assertIn("window.frame = scene.effectiveGeometry.coordinateSpace.bounds", window)
        self.assertIn("UndoToastWindowController.shared.attach(model: model)", text("RootTabView.swift"))
        # The toast is no longer drawn inside the tab tree where sheets could cover it.
        root = text("RootTabView.swift")
        self.assertNotIn("UndoToast(action:", root)
        self.assertNotIn(".overlay(alignment: .bottom) {\n        if let undo = model.pendingUndo", root)

    def test_assistive_technologies_get_a_longer_undo_window(self):
        undo = text("MemoraModel+Undo.swift")
        self.assertIn("UIAccessibility.isVoiceOverRunning || UIAccessibility.isSwitchControlRunning", undo)
        self.assertIn("static var undoDisplaySeconds", undo)

    def test_toast_window_style_follows_the_selected_appearance(self):
        window = text("UndoToastWindow.swift")
        self.assertIn("window.overrideUserInterfaceStyle = AppearancePreference.stored.userInterfaceStyle", window)
        self.assertIn("UserDefaults.didChangeNotification", window)


class PlacementOnlyUndoChecks(unittest.TestCase):
    def test_folder_deletion_captures_placement_before_mutating(self):
        source = text("MemoraModel+Folders.swift")
        block = source[source.index("private func performFolderDeletion"):source.index("private func fallbackSpace")]
        self.assertLess(block.index("let previousMeetings = meetings"), block.index("spaces = plan.remainingSpaces"))
        self.assertLess(block.index("let previousDocuments = documents"), block.index("spaces = plan.remainingSpaces"))
        self.assertLess(block.index("let previousSources = projectSources"), block.index("spaces = plan.remainingSpaces"))
        self.assertNotIn("let undoMeetingFolders = Dictionary(uniqueKeysWithValues: meetings", block)
        # Undo copies only placement fields instead of replacing whole records.
        for field in ("folderReferences", "libraryVisibility"):
            self.assertIn(f"nextMeetings[index].{field} = old.{field}", block)
            self.assertIn(f"nextDocuments[index].{field} = old.{field}", block)
            self.assertIn(f"nextSources[index].{field} = old.{field}", block)
        for whole in ("nextMeetings[index] = old", "nextDocuments[index] = old", "nextSources[index] = old"):
            self.assertNotIn(whole, block)

    def test_meeting_move_undo_restores_only_placement(self):
        source = text("MemoraModel+Spaces.swift")
        block = source[source.index("scheduleUndo(UndoAction(message: message)"):]
        for field in ("spaceID", "additionalSpaceIDs", "libraryVisibility"):
            self.assertIn(f"restored[index].{field} = old.{field}", block)
        self.assertNotIn("restored[index] = old", block)

    def test_record_and_document_link_undo_restores_only_placement(self):
        source = text("MemoraModel+FolderMembership.swift")
        block = source[source.index("func restoreFolderFiling"):source.index("private func filingIDs")]
        for prefix in ("nextMeetings", "nextDocuments", "nextSources"):
            self.assertIn(f"{prefix}[index].folderReferences = old.folderReferences", block)
            self.assertIn(f"{prefix}[index].libraryVisibility = old.libraryVisibility", block)
            self.assertNotIn(f"{prefix}[index] = old", block)
        documents = text("MemoraModel+Documents.swift")
        move = documents[documents.index("func moveDocument("):documents.index("func deleteDocument(")]
        for field in ("spaceID", "additionalSpaceIDs", "libraryVisibility"):
            self.assertIn(f"restored[current].{field} = previous.{field}", move)
        self.assertNotIn("restored[current] = previous", move)
        self.assertIn("restoreSpaces([previous])", text("MemoraModel+Folders.swift"))


class IrreversibleDeleteConfirmationChecks(unittest.TestCase):
    def assert_guarded(self, filename, action, variable, expect_calls=1):
        source = text(filename)
        calls = [match.start() for match in re.finditer(re.escape(action), source)]
        self.assertEqual(len(calls), expect_calls,
                         f"{filename}: {action} should appear once inside its confirmation")
        call = calls[0]
        before = source[max(0, call - 900):call]
        dialog = max(before.rfind("confirmationDialog("), before.rfind(".alert("))
        self.assertGreaterEqual(dialog, 0, f"{filename}: {action} is not inside a confirmation/alert")
        dialog_text = before[dialog:]
        self.assertIn('role: .destructive', dialog_text, f"{filename}: missing destructive role")
        self.assertIn(variable, source[:call], f"{filename}: {variable} not set before confirmation")
        # The destructive button must not run the action from the trigger that opens the dialog.
        opening = source[:call]
        opens = [m.start() for m in re.finditer(re.escape(variable), opening)]
        self.assertTrue(opens, f"{filename}: {variable} trigger missing")
        first_trigger = opening[opens[0]:opens[0] + 180]
        self.assertNotIn(action, first_trigger, f"{filename}: delete fires before confirmation")

    def test_old_audio_deletes_ask_first(self):
        self.assert_guarded("StorageUsageView.swift", "model.removeMeetingAudio", "audioToRemove")
        self.assert_guarded("StorageUsageView.swift", "model.removeAudio(olderThanDays: 90)", "isBulkDeletePresented")
        self.assert_guarded("SettingsBackupView.swift", "model.removeAudio(olderThanDays: 90)", "isBulkDeletePresented")

    def test_meeting_audio_delete_asks_first(self):
        self.assert_guarded("MeetingDetailView.swift", "model.removeMeetingAudio", "isRemovingAudio")

    def test_delete_all_memories_asks_first(self):
        self.assert_guarded("AIMemoryListView.swift", "model.deleteAllAIMemories", "isConfirmingDeleteAll")

    def test_source_delete_asks_first(self):
        self.assert_guarded("ProjectSourceDetailView.swift", "model.deleteProjectSource", "isDeleting")

    def test_document_delete_asks_first(self):
        source = text("DocumentsView.swift")
        trigger = source.index('Button("削除", icon: .trash, role: .destructive) { pendingDeletion = document }')
        dialog = source.index("confirmationDialog(", trigger)
        confirm = source.index('Button("削除", role: .destructive)', dialog)
        self.assertIn("deleteDocument(document)", source[confirm:confirm + 200])
        self.assertNotIn("deleteDocument(document)", source[trigger:dialog])
        self.assertIn("model.deleteDocument(document.id)", source[source.index("private func deleteDocument"):])
        self.assert_guarded("DocumentDetailView.swift", "model.deleteDocument", "isDeleteConfirmationPresented")

    def test_chat_delete_asks_first(self):
        self.assert_guarded("ProjectChatView.swift", "model.deleteProjectChat", "isDeleting")
        self.assert_guarded("SpaceDetailView.swift", "deletePendingChat(in: spaceID)", "isChatDeletionPresented")

    def test_person_delete_asks_first(self):
        source = text("PeopleManagerSheet.swift")
        self.assertNotIn("model.deletePerson(person.id)", source[:source.index(".alert(\"この人物を削除しますか？\"")])
        alert = source[source.index(".alert(\"この人物を削除しますか？\""):]
        self.assertIn('Button("削除", role: .destructive)', alert)
        self.assertIn("model.deletePerson(person.id)", alert[:alert.index("Button(\"やめる\"")])

    def test_skill_and_template_deletes_ask_first(self):
        self.assert_guarded("SkillDetailView.swift", "model.deleteCustomSkill", "deleting")
        self.assert_guarded("SummaryTemplateDetailView.swift", "model.deleteCustomTemplate", "isConfirmingDelete")


if __name__ == "__main__":
    unittest.main()
