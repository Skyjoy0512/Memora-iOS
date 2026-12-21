import copy
from pathlib import Path
import sys
import unittest

sys.path.insert(0, str(Path(__file__).parents[1]))
import summary_report as R


class ReportTests(unittest.TestCase):
    def run_fixture(self, case_id='no-owner'):
        case = next(c for c in R.load() if c['id'] == case_id)
        # Synthetic annotations test the gate, never report a model score.
        annotation = {k: [f['id'] for f in case['gold'] if f['category'] == k]
                      for k in ('facts', 'decisions', 'actions', 'openQuestions')}
        annotation.update(reviewer='human', reviewID='unit-fixture-only', claims=[
            dict(goldID=f['id'], sourceSegmentID=f['sourceSegmentID'], quote=f['quote'],
                 speaker=f['speaker'], owner=f.get('owner'), due=f.get('due'),
                 numbers=f.get('numbers')) for f in case['gold']])
        run = dict.fromkeys(('instructionSHA256', 'provider', 'model', 'reasoning', 'outputBudget',
                             'datasetRevision', 'promptVersion'), 'synthetic-condition')
        run.update(caseID=case_id, runID='one', sourceSHA256=R.source_hash(case),
                   measurementKind='mock', annotation=annotation, summarySeconds=None, costUSD=None)
        return case, run

    def test_mock_unknown_metrics_cannot_pass(self):
        _, before = self.run_fixture()
        result = R.report([before], [dict(before, runID='two')])
        self.assertTrue(result['blocksAutomaticAdoption'])
        self.assertIn('not_real_provider_measurements', result['blockingReasons'])
        self.assertIn('missing_summarySeconds', result['blockingReasons'])
        self.assertIsNone(result['officialJMeetEvalScore'])
        self.assertEqual(result['apiRequests'], 0)

    def test_invented_owner_and_retracted_decision_are_critical(self):
        case, run = self.run_fixture()
        run['annotation']['claims'][0]['owner'] = '架空の社長'
        self.assertIn('invented_or_wrong_owner', R.evaluate(case, run)['criticalErrors'])
        case, run = self.run_fixture('retraction')
        run['annotation']['claims'][0].update(category='decisions', status='confirmed', content='11月20日に公開する')
        self.assertIn('withdrawn_decision_as_current', R.evaluate(case, run)['criticalErrors'])

    def test_numbers_and_open_questions_are_scored_and_wrong_numbers_are_critical(self):
        case, run = self.run_fixture('numbers')
        good = R.evaluate(case, run)
        self.assertEqual(good['criticalErrors'], [])
        self.assertEqual(good['fieldAccuracy']['numbers']['accuracy'], 1.0)
        wrong = copy.deepcopy(run)
        wrong['annotation']['claims'][0]['numbers'] = ['1,300万円']
        result = R.evaluate(case, wrong)
        self.assertIn('invented_or_wrong_numbers', result['criticalErrors'])
        self.assertEqual(result['fieldAccuracy']['numbers']['accuracy'], 0.5)

        open_case, open_run = self.run_fixture('previous-meeting-contradiction')
        evaluated = R.evaluate(open_case, open_run)
        self.assertEqual(evaluated['criticalErrors'], [])
        self.assertEqual(evaluated['scores']['openQuestions']['recall'], 1.0)
        self.assertEqual(evaluated['scores']['facts']['recall'], 1.0)

    def test_superseded_assignment_distinguishes_current_from_withdrawn(self):
        case, run = self.run_fixture('superseded-assignment')
        current = R.evaluate(case, run)
        self.assertEqual(current['criticalErrors'], [])
        self.assertTrue(current['evidenceCompleteForAnnotatedClaims'])
        self.assertEqual(current['fieldAccuracy']['owner']['accuracy'], 1.0)
        self.assertEqual(current['fieldAccuracy']['due']['accuracy'], 1.0)

        stale = copy.deepcopy(run)
        old = next(s for s in case['transcript']
                   if s['speaker'] == '佐藤' and '11月19日' in s['text'])
        stale['annotation']['claims'][0].update(
            sourceSegmentID=old['id'], quote=old['text'], speaker='佐藤',
            owner='佐藤', due='11月19日')
        stale_result = R.evaluate(case, stale)
        self.assertIn('invented_or_wrong_owner', stale_result['criticalErrors'])
        self.assertIn('invented_or_wrong_due', stale_result['criticalErrors'])
        self.assertEqual(stale_result['fieldAccuracy']['owner']['accuracy'], 0.0)
        self.assertEqual(stale_result['fieldAccuracy']['due']['accuracy'], 0.0)
        # The old statement is a real cited segment; only its superseded fields are wrong.
        self.assertTrue(stale_result['evidenceCompleteForAnnotatedClaims'])
        report = R.report([run], [stale])
        self.assertIn('critical_errors', report['blockingReasons'])
        self.assertTrue(report['blocksAutomaticAdoption'])

    def test_correct_owner_with_stale_deadline_is_still_penalized(self):
        case, run = self.run_fixture('superseded-assignment')
        stale_due = copy.deepcopy(run)
        stale_due['annotation']['claims'][0].update(due='11月19日')
        result = R.evaluate(case, stale_due)
        self.assertEqual(result['criticalErrors'], ['invented_or_wrong_due'])
        self.assertEqual(result['fieldAccuracy']['owner']['accuracy'], 1.0)
        self.assertEqual(result['fieldAccuracy']['due']['accuracy'], 0.0)
        self.assertTrue(result['evidenceCompleteForAnnotatedClaims'])

    def test_cross_model_mode_compares_fixed_models_under_shared_conditions(self):
        _, before = self.run_fixture()
        after = copy.deepcopy(before)
        for run in (before, after):
            run.update(measurementKind='real-provider', concurrency=1, cacheState='cold',
                       summarySeconds=2.0, costUSD=0.01, costKind='reported-provider',
                       endpointSHA256='endpoint')
        after.update(provider='other-provider', model='other-model', endpointSHA256='other-endpoint')
        base = [dict(before, runID=f'base-{i}') for i in range(3)]
        candidate = [dict(after, runID=f'candidate-{i}') for i in range(3)]
        paired = R.report(base, candidate)
        self.assertIn('incomparable_conditions', paired['blockingReasons'])
        cross = R.report(base, candidate, mode='cross-model')
        self.assertEqual(cross['comparisonMode'], 'cross-model')
        self.assertNotIn('incomparable_conditions', cross['blockingReasons'])
        self.assertNotIn('observed_quality_regression', cross['blockingReasons'])
        self.assertNotIn('speed_improvement_not_observed', cross['blockingReasons'])
        self.assertFalse(cross['automaticAdoptionAllowed'])
        self.assertTrue(cross['humanReleaseReviewRequired'])
        # A provider change inside one cohort is still rejected.
        mixed = candidate[:2] + [dict(candidate[2], model='third-model')]
        self.assertIn('incomparable_conditions', R.report(base, mixed, mode='cross-model')['blockingReasons'])

    def test_conditions_and_review_are_required(self):
        _, before = self.run_fixture()
        after = copy.deepcopy(before)
        after.update(runID='two', model='different', sourceSHA256='different')
        after['annotation']['reviewer'] = 'judge-only'
        result = R.report([before], [after])
        self.assertIn('incomparable_conditions', result['blockingReasons'])
        self.assertIn('source_mismatch', result['blockingReasons'])
        self.assertIn('semantic_review_missing', result['blockingReasons'])
