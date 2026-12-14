"""Exercise failure boundaries with real temporary Git repos and stub model/build calls."""
import contextlib
import io
import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch

import run as runner


class WorkflowTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory(dir='/Volumes/WorkspaceSSD/Development/Temp')
        self.root = Path(self.temp.name) / 'original'
        self.root.mkdir()
        for args in (['init', '-q', '-b', 'main'], ['config', 'user.name', 'Test'],
                     ['config', 'user.email', 'test@localhost']):
            subprocess.run(['git', *args], cwd=self.root, check=True)
        (self.root / 'docs').mkdir()
        (self.root / 'docs/base.md').write_text('baseline\n')
        subprocess.run(['git', 'add', '.'], cwd=self.root, check=True)
        subprocess.run(['git', 'commit', '-qm', 'base'], cwd=self.root, check=True)
        self.real_command = runner.command
        self.calls = 0
        self.sandbox_checked = False

    def tearDown(self):
        self.temp.cleanup()

    def execute(self, reviews, *, apply=False, outside=False, worker_error=False, build_fail=False,
                review_in_session=False):
        def model(prompt, shape, cwd, run, label):
            self.assertFalse(review_in_session, 'In-session mode must never launch a Codex CLI child')
            if label == 'plan':
                return {'implementation_tasks': ['Write bounded documentation'], 'acceptance': ['Document exists']}
            return reviews.pop(0)

        def command(args, cwd, log=None, **kwargs):
            if args[0] == runner.WORKER:
                self.assertEqual(kwargs['env']['PWD'], str(cwd))
                config = json.loads(kwargs['env']['OPENCODE_CONFIG_CONTENT'])
                self.assertEqual(config['permission']['edit']['docs/change.md'], 'allow')
                self.assertEqual(config['permission']['*'], 'deny')
                self.assertNotIn('grep', config['permission'])
                self.calls += 1
                (cwd / 'docs/change.md').write_text(f'change {self.calls}\n')
                if outside:
                    (cwd / 'docs/unrelated.md').write_text('forbidden\n')
                log.write_text(json.dumps({'type': 'tool_use', 'part': {'state': {'status': 'error'}}} if worker_error
                    else {'type': 'text', 'part': {'text': 'done'}}) + '\n')
                return ''
            if args[0] == 'git':
                return self.real_command(args, cwd, log, **kwargs)
            if args[0] == '/usr/bin/sandbox-exec' and not self.sandbox_checked:
                probe = '''
import os, socket
try:
    open('docs/change.md', 'w')
except PermissionError:
    pass
else:
    raise SystemExit('sandbox allowed modifying candidate source')
try:
    socket.create_connection(('127.0.0.1', 9), timeout=1)
except PermissionError:
    pass
else:
    raise SystemExit('sandbox allowed network access')
with open(os.path.join(os.environ['TMPDIR'], 'allowed-output'), 'w') as out:
    out.write('allowed')
'''
                self.real_command([*args[:3], sys.executable, '-B', '-c', probe], cwd, log, env=kwargs['env'])
                self.sandbox_checked = True
            if log:
                log.write_text('simulated validation\n')
            if build_fail and 'build.py' in ' '.join(args):
                raise RuntimeError('simulated build failure')
            return ''

        argv = ['run.py', '--task', 'Document change', '--allow-file', 'docs/change.md']
        if apply:
            argv.append('--apply')
        if review_in_session:
            argv.append('--review-in-session')
        with patch.object(runner, 'ROOT', self.root), patch.object(runner, 'SSD', Path(self.temp.name) / 'runs'), \
             patch.object(runner, 'codex', model), patch.object(runner, 'command', command), \
             patch.object(sys, 'argv', argv), contextlib.redirect_stdout(io.StringIO()):
            runner.main()

    def test_in_session_review_retains_validated_candidate_without_applying(self):
        self.execute([], review_in_session=True)
        run, = (Path(self.temp.name) / 'runs').glob('run-*')
        result = json.loads((run / 'result.json').read_text())
        self.assertEqual(result['status'], 'review_required')
        self.assertEqual(result['files'], ['docs/change.md'])
        self.assertFalse(result['applied'])
        self.assertTrue((run / 'build-0.log').is_file())
        self.assertFalse((self.root / 'docs/change.md').exists())

    def test_in_session_review_refuses_automatic_apply(self):
        with contextlib.redirect_stderr(io.StringIO()), self.assertRaises(SystemExit):
            self.execute([], review_in_session=True, apply=True)
        self.assertEqual(self.calls, 0)

    def test_two_repairs_then_apply(self):
        self.execute([{'passed': False, 'findings': ['fix']}, {'passed': False, 'findings': ['fix']},
                      {'passed': True, 'findings': []}], apply=True)
        self.assertEqual(self.calls, 3)
        self.assertEqual((self.root / 'docs/change.md').read_text(), 'change 3\n')

    def test_rejection_stops_at_three_and_preserves_original(self):
        with self.assertRaisesRegex(RuntimeError, 'two repairs'):
            self.execute([{'passed': False, 'findings': ['fix']} for _ in range(3)], apply=True)
        self.assertEqual(self.calls, 3)
        self.assertFalse((self.root / 'docs/change.md').exists())

    def test_outside_scope_stops_before_review(self):
        with self.assertRaisesRegex(RuntimeError, 'Out-of-scope'):
            self.execute([], outside=True)
        self.assertFalse((self.root / 'docs/unrelated.md').exists())

    def test_worker_event_error_is_not_success(self):
        with self.assertRaisesRegex(RuntimeError, 'Worker returned an error'):
            self.execute([], worker_error=True)

    def test_build_failure_overrides_passing_review(self):
        with self.assertRaisesRegex(RuntimeError, 'two repairs'):
            self.execute([{'passed': True, 'findings': []} for _ in range(3)], build_fail=True, apply=True)
        self.assertFalse((self.root / 'docs/change.md').exists())

    def test_dirty_original_untouched(self):
        (self.root / 'docs/base.md').write_text('user edit\n')
        with self.assertRaisesRegex(RuntimeError, 'dirty'):
            self.execute([])
        self.assertEqual((self.root / 'docs/base.md').read_text(), 'user edit\n')

    def test_control_and_ui_paths_blocked(self):
        for name in ('../outside', 'AGENTS.md', 'App/ProminentTabBar.swift', 'tools/supervisor/run.py', 'docs/*.md'):
            with self.assertRaises(RuntimeError):
                runner.valid_paths([name], False)

    def test_reported_binary_read_is_warning_but_edit_error_is_fatal(self):
        log = Path(self.temp.name) / 'events.jsonl'
        binary = {'type': 'tool_use', 'part': {'tool': 'read', 'state': {
            'status': 'error', 'error': 'Cannot read binary file: .git/index'}}}
        done = {'type': 'text', 'part': {'text': 'implemented'}}
        log.write_text('\n'.join(json.dumps(e) for e in [binary, done]))
        self.assertEqual(len(runner.worker_events(log)), 1)
        binary['part']['tool'] = 'edit'
        log.write_text('\n'.join(json.dumps(e) for e in [binary, done]))
        with self.assertRaisesRegex(RuntimeError, 'Worker returned an error'):
            runner.worker_events(log)

    def test_accepts_only_completed_final_step(self):
        log = Path(self.temp.name) / 'events.jsonl'
        for reason in ('stop', 'length', 'tool-calls'):
            events = [
                {'type': 'text', 'part': {'text': 'implemented'}},
                {'type': 'step_finish', 'part': {'reason': reason}},
            ]
            log.write_text('\n'.join(map(json.dumps, events)))
            if reason == 'stop':
                self.assertEqual(runner.worker_events(log), [])
            else:
                with self.assertRaisesRegex(RuntimeError, 'did not finish'):
                    runner.worker_events(log)

    def test_reuse_is_bound_to_request_base_and_incomplete_validation(self):
        runs = Path(self.temp.name) / 'runs'
        run = runs / 'run-resume'
        run.mkdir(parents=True)
        request = {'task': 'Document change', 'allow_file': ['docs/change.md'], 'allow_ui': False, 'apply': True}
        (run / 'request.json').write_text(json.dumps(request))
        (run / 'worker-0-0.jsonl').write_text(json.dumps({'type': 'text', 'part': {'text': 'done'}}))
        base = runner.git(self.root, 'rev-parse', 'HEAD').strip()
        candidate = run / 'candidate'
        runner.command(['git', 'clone', str(self.root), str(candidate)], self.root)
        runner.git(candidate, 'remote', 'remove', 'origin')
        with patch.object(runner, 'SSD', runs):
            self.assertEqual(runner.resume_run_path(run), run)
            runner.require_reusable_first_worker(run, request, base)
            with self.assertRaisesRegex(RuntimeError, 'same task'):
                runner.require_reusable_first_worker(run, {**request, 'apply': False}, base)
            with self.assertRaisesRegex(RuntimeError, 'current HEAD'):
                runner.require_reusable_first_worker(run, request, 'older')
            (run / 'candidate.patch').touch()
            with self.assertRaisesRegex(RuntimeError, 'not yet started'):
                runner.require_reusable_first_worker(run, request, base)

            (candidate / 'docs/change.md').write_text('first candidate\n')
            runner.git(candidate, 'add', '--', 'docs/change.md')
            runner.git(candidate, '-c', 'user.name=Test', '-c', 'user.email=test@localhost',
                       'commit', '-m', 'candidate')
            (run / 'worker-0-0.jsonl').write_text(json.dumps(
                {'type': 'text', 'sessionID': 'fixture-session', 'part': {'text': 'done'}}))
            patch_text = runner.git(candidate, 'diff', '--binary', base, 'HEAD')
            (run / 'candidate.patch').write_text(patch_text)
            review = {'passed': False, 'findings': ['Correct duplicate handling']}
            (run / 'review-resumed.json').write_text(json.dumps(review))
            self.assertEqual(runner.require_reusable_first_worker(run, request, base), review)
            self.assertEqual(runner.worker_session(run / 'worker-0-0.jsonl'), 'fixture-session')
            (run / 'candidate.patch').write_text(patch_text + 'unexpected')
            with self.assertRaisesRegex(RuntimeError, 'no longer matches'):
                runner.require_reusable_first_worker(run, request, base)


if __name__ == '__main__':
    unittest.main()
