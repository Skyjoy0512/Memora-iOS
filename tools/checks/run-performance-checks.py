#!/usr/bin/env python3
"""Compare ranking/grouping algorithms with a recoverable baseline and record measurements."""
import argparse
import os
from pathlib import Path
import subprocess
import tempfile

root = Path(__file__).resolve().parents[2]
os.chdir(root)
parser = argparse.ArgumentParser()
parser.add_argument('--baseline', default='18a65ec73fc94957c65e6289258f21ada4990c09')
parser.add_argument('--before', action='store_true')
parser.add_argument('--locale', choices=['en_US', 'ja_JP'])
args = parser.parse_args()

def original(name):
    return subprocess.check_output(['git', 'show', f'{args.baseline}:App/{name}'], text=True)

with tempfile.TemporaryDirectory(prefix='memora-perf-', dir=os.environ.get('MEMORA_CHECK_TMPDIR')) as folder:
    folder = Path(folder)
    source = original('MemoraModel+AI.swift')
    begin = source.index('  static func rank(')
    end = source.index('  /// The text a record is searched by', begin)
    legacy = folder / 'Legacy.swift'
    legacy.write_text('import Foundation\nenum LegacyRanking {\n' + source[begin:end] + '}\n')
    ranking = Path('App/MeetingRanking.swift')
    if args.before:
        ranking = folder / 'Ranking.swift'
        ranking.write_text('import Foundation\nenum MeetingRanking {\n' + source[begin:end] + '}\n')
    binary = folder / 'collections'
    subprocess.run(['swiftc', '-O', str(ranking), str(legacy),
                    'App/HomeMinutes.swift', 'App/MemoraFormat.swift',
                    'tools/checks/CollectionPerformanceChecks.swift', '-o', str(binary)], check=True)
    for locale in [args.locale] if args.locale else ['en_US', 'ja_JP']:
        subprocess.run([str(binary), '-AppleLocale', locale], check=True, timeout=180,
                       env={**os.environ, 'TZ': 'UTC'})
    paths = []
    for name in ['PerformanceLog.swift', 'RecordStore.swift']:
        path = Path('App') / name
        if args.before:
            path = folder / name
            text = original(name)
            if name == 'PerformanceLog.swift':
                text += '\nextension PerformanceLog { func flush() {}\nfunc flushNow() {} }\n'
            path.write_text(text)
        paths.append(str(path))
    if not args.before:
        paths.extend(str(Path('App') / name) for name in [
            'RecordKind.swift', 'RecordJSONArray.swift', 'RecordLedger.swift',
            'RecordRowArchive.swift', 'RecordStore+RecordArchives.swift',
            'TaskProgress.swift',
            'TaskRelationships.swift',
            'TaskTrail.swift',
            'MemoraTask.swift',
            'RecordPrivacy.swift',
            'SummarySensitivity.swift',
            'Person.swift',
            'LifeLogSource.swift',
            'LifeLogKind.swift',
            'LifeLogOrigin.swift',
            'LifeLogEntry.swift',
            'LibraryVisibility.swift',
            'MemoraSpace.swift',
            'ProjectSource.swift',
            'SummaryLength.swift',
            'SummaryProcessingMode.swift',
            'SummaryPreferences.swift',
            'SummaryKnowledge.swift',
            'SourceSummaryOptions.swift',
            'SummaryEngineChoice.swift',
            'TokenEstimate.swift',
            'MemoraDocumentKind.swift',
            'SlideArchetype.swift',
            'SlideContent.swift',
            'DocumentSlide.swift',
            'PresentationPlan.swift',
            'PresentationEvidencePack.swift',
            'RecordPrivacyTarget.swift',
            'AIRecordReference.swift',
            'ArtifactProjectSourceReference.swift',
            'ArtifactProvenance.swift',
            'DocumentArtifactRevision.swift',
            'DocumentPageRevision.swift',
            'MemoraDocument.swift',
            'ProjectCitation.swift',
            'ProjectChatTurn.swift',
            'ProjectChatThread.swift',
            'RecordPayloadEquivalence.swift',
        ])
        paths.append('Shared/MemoraIcon.swift')
    binary = folder / 'log'
    subprocess.run(['swiftc', '-O', '-DDEBUG', *(['-DBASELINE'] if args.before else []),
                    *paths, 'tools/checks/PerformanceLogChecks.swift', '-o', str(binary)], check=True)
    subprocess.run([str(binary)], check=True)
