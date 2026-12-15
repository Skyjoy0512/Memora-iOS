from pathlib import Path
import sys
import unittest

sys.path.insert(0, str(Path(__file__).parents[1]))
import evaluation_modes as M


class EvaluationModeTests(unittest.TestCase):
    def test_all_five_modes_are_explicit_and_distinct(self):
        self.assertEqual(set(M.MODES), {
            'offline-fixture', 'live-model', 'cross-model', 'regression', 'performance'})
        for name, spec in M.MODES.items():
            self.assertTrue(spec['description'], name)
            self.assertTrue(spec['runner'], name)
            self.assertIsInstance(spec['usesNetwork'], bool)
            self.assertIsInstance(spec['spendsMoney'], bool)

    def test_offline_fixture_never_needs_network_or_credentials(self):
        plan = M.plan_mode('offline-fixture')
        self.assertTrue(plan['ready'])
        self.assertFalse(plan['usesNetwork'])
        self.assertFalse(plan['spendsMoney'])
        self.assertFalse(plan['readsUserCredentials'])
        self.assertFalse(plan['automaticAdoptionAllowed'])

    def test_live_and_cross_model_are_blocked_without_grant_and_independent_credential(self):
        for mode in ('live-model', 'cross-model'):
            blocked = M.plan_mode(mode)
            self.assertFalse(blocked['ready'])
            self.assertIn('grant_missing', blocked['blockingReasons'])
            self.assertIn('independent_evaluation_credential_missing', blocked['blockingReasons'])
            ready = M.plan_mode(mode, grant=True, independent_credential=True,
                                real_provider_artifacts=True)
            self.assertTrue(ready['ready'], mode)
            self.assertTrue(ready['spendsMoney'])
            self.assertFalse(ready['readsUserCredentials'])
            self.assertEqual(ready['apiRequests'], 0)

    def test_regression_and_performance_require_real_provider_artifacts(self):
        for mode in ('regression', 'performance'):
            self.assertEqual(M.plan_mode(mode)['blockingReasons'], ['real_provider_artifacts_missing'])
            plan = M.plan_mode(mode, real_provider_artifacts=True)
            self.assertTrue(plan['ready'])
            self.assertFalse(plan['usesNetwork'])
            self.assertFalse(plan['spendsMoney'])

    def test_unknown_mode_is_refused(self):
        with self.assertRaises(ValueError):
            M.plan_mode('free-form')


if __name__ == '__main__':
    unittest.main()
