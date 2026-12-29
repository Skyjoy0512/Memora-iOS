#!/usr/bin/env python3
"""Exercise actual Meeting/media-removal methods, file containment and SQLite transactions."""
from pathlib import Path
import os
import subprocess
import tempfile

os.chdir(Path(__file__).resolve().parents[2])
media = Path('App/MediaFiles.swift').read_text()
paths = media[media.index('  static func isPlainName('):media.index('  /// The folder photos')]
delete = media[media.index('  @discardableResult\n  static func delete(_ url:'):media.rindex('\n}')]
# Keep containment and deletion decisions intact; inject only the filesystem failure boundary.
delete = delete.replace('try FileManager.default.removeItem(at: target)', 'try removeFixtureFile(at: target)')
trash = Path('App/MemoraModel+Trash.swift').read_text()
methods = trash[trash.index('  func permanentlyDeleteTrashedRecord('):trash.rindex('\n}')]
journal = Path('App/MemoraModel+Journal.swift').read_text()
methods += '\n' + journal[journal.index('  func permanentlyDeleteTrashedLifeLogEntry('):journal.index('  /// Brings in journal records')]
capture = Path('App/MemoraModel+Capture.swift').read_text()
methods += '\n' + capture[capture.index('  func cancelCapture()'):capture.index('  /// Stops the microphone')]
undo = Path('App/MemoraModel+Undo.swift').read_text()
methods += '\n' + undo[undo.index('  func performPendingUndo()'):undo.index('  /// Passes over the offer')]
spaces = Path('App/MemoraModel+Spaces.swift').read_text()
folder_methods = spaces[spaces.index('  func addSpace('):spaces.rindex('\n}')]
# Source linking depends on the complete Library source store and is covered by
# ProjectSourceStorageChecks; keep the folder guards exercised by this fixture.
start = folder_methods.index('  /// Creates a project and links')
end = folder_methods.index('  @discardableResult\n  func renameSpace(')
folder_methods = folder_methods[:start] + folder_methods[end:]
methods += '\n  @discardableResult\n' + folder_methods
usage = Path('App/StorageUsageView.swift').read_text()
usage = usage[usage.index('private struct AudioUsage'):].replace('private struct AudioUsage', 'struct AudioUsage', 1)
with tempfile.TemporaryDirectory(prefix='memora-recording-media-', dir=os.environ.get('MEMORA_CHECK_ROOT')) as temporary:
    root = Path(temporary)
    generated = root / 'ProductionFilePaths.swift'
    generated.write_text('import Foundation\nextension MediaFiles {\n' + paths + delete + '}\nextension MemoraModel {\n' + methods + '}\n' + usage)
    binary = root / 'checks'
    subprocess.run(['swiftc', '-D', 'MEMORA_HOST_CHECKS', 'Shared/MemoraIcon.swift', 'App/LocalStore.swift', 'App/RecordingAudioPart.swift', 'App/RecordingAudioManifest.swift', 'App/AudioPlaybackInput.swift', 'App/LibraryVisibility.swift', 'App/Meeting.swift', 'App/Meeting+AudioFiles.swift',
                    'App/MeetingSource.swift', 'App/MeetingStatus.swift', 'App/TranscriptSegment.swift', 'App/SpeakerIdentificationStatus.swift', 'App/MemoraSpace.swift', 'App/FolderIcon.swift', 'App/ProjectFiling.swift',
                    'Shared/MemoraTone.swift', 'App/FolderToneAssigner.swift',
                    'App/RecordPrivacy.swift', 'App/SummarySensitivity.swift', 'App/RecordingMarker.swift', 'App/UndoAction.swift', 'App/StorageUsage.swift',
                    'App/MemoraModel+Media.swift', 'App/MemoraErrorMessage.swift', 'tools/checks/RecordingRecoveryStoreFixture.swift',
                    'tools/checks/RecordingMediaChecks.swift', str(generated), '-lsqlite3', '-o', str(binary)], check=True)
    subprocess.run([str(binary), str(root)], check=True, env=dict(os.environ,
      SWIFT_BACKTRACE='enable=no', MEMORA_RECORDING_DRAFT_DIRECTORY=str(root / 'RecordingDraft')))
