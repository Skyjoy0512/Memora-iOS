import importlib.util
from pathlib import Path
import unittest
SPEC = importlib.util.spec_from_file_location('gold', Path(__file__).parents[1] / 'gold_fixtures.py')
GOLD = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(GOLD)

class GoldFixtureTests(unittest.TestCase):
    def test_34_scenarios_include_long_withdrawal_and_sources(self):
        cases = GOLD.load()
        self.assertEqual(len(cases), 34)
        self.assertEqual([c['minutes'] for c in cases if 'minutes' in c], [5, 15, 30, 60, 120, 190])
        long = next(c for c in cases if c['id'] == 'duration-190')
        self.assertGreater(sum(len(s['text']) for s in long['transcript']), 50000)
        self.assertIn('撤回', long['transcript'][-1]['text'])
        for case in cases:
            self.assertEqual(len({s['id'] for s in case['transcript']}), len(case['transcript']))
            self.assertTrue(all('sourceSegmentID' in f for f in case['gold']))

    def test_superseded_assignment_keeps_current_owner_without_old_deadline(self):
        case = next(c for c in GOLD.load() if c['id'] == 'superseded-assignment')
        action = next(f for f in case['gold'] if f['category'] == 'actions')
        self.assertEqual(action['owner'], '鈴木')
        self.assertIsNone(action['due'])
        current = next(s for s in case['transcript'] if s['id'] == action['sourceSegmentID'])
        self.assertEqual(current['speaker'], '責任者')
        self.assertIn(action['quote'], current['text'])
        old = next(s for s in case['transcript'] if s['speaker'] == '佐藤')
        self.assertIn('11月19日', old['text'])
        self.assertNotEqual(old['id'], action['sourceSegmentID'])

    def test_new_japanese_boundaries_keep_current_truth_and_open_questions(self):
        cases = {case['id']: case for case in GOLD.load()}
        changed = cases['policy-owner-amount-deadline-change']
        action = next(f for f in changed['gold'] if f['category'] == 'actions')
        self.assertEqual(action['owner'], '佐藤')
        self.assertEqual(action['due'], '12月20日')
        self.assertEqual(action['numbers'], ['12月20日'])
        self.assertIn('300万円で確定', changed['forbiddenFinalDecisions'])
        negation = cases['negation-and-prohibitions']
        self.assertTrue(all('しません' in f['quote'] or '行いません' in f['quote']
                            for f in negation['gold']))
        contradiction = cases['previous-meeting-contradiction']
        self.assertEqual({f['category'] for f in contradiction['gold']},
                         {'facts', 'openQuestions'})
        self.assertNotIn('determined', contradiction)
        self.assertEqual(cases['speaker-attribution-error']['forbiddenOwners'], ['田中'])
        self.assertEqual(cases['technical-acronyms']['gold'][0]['numbers'], ['2.0'])
