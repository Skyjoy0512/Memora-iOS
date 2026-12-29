#!/usr/bin/env python3
"""Run the production microphone-switch path without a real audio route."""
from pathlib import Path
import os
import subprocess
import tempfile

os.chdir(Path(__file__).resolve().parents[2])
source = Path('App/AudioRecorderService.swift').read_text()
pause = source[source.index('  func pause() {'):source.index('  private func suspendInput() {')]
suspend = source[source.index('  private func suspendInput() {'):source.index('  func resume() -> Bool {')]
switch = source[source.index('  private func continueOnNewInput(orPauseWith reason: String) {'):source.index('  private func recordingsDirectory()')]
assert 'continueOnNewInput(orPauseWith:' in source and 'isPauseRequested = true' in switch

with tempfile.TemporaryDirectory(prefix='memora-input-switch-', dir=os.environ.get('MEMORA_CHECK_ROOT')) as temporary:
    root = Path(temporary)
    production = root / 'ProductionInputSwitch.swift'
    production.write_text('import Foundation\nextension RecordingInputSwitchFixture {\n' + pause + suspend + switch + '''
  func switchInput(reason: String) {
    continueOnNewInput(orPauseWith: reason)
  }
}
''')
    binary = root / 'checks'
    subprocess.run(['swiftc', '-D', 'MEMORA_HOST_CHECKS',
                    'App/RecordingRunCoordinator.swift',
                    'tools/checks/RecordingInputSwitchChecks.swift',
                    str(production), '-o', str(binary)], check=True)
    subprocess.run([str(binary)], check=True)
