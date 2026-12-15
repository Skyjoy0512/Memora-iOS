"""Evaluation mode contracts for Memora's development-only evaluators.

This module describes which inputs each mode needs and whether it can spend
money. It never reads credentials, opens a socket, or runs a model. A live or
cross-model run additionally goes through the existing manifest/grant/external
spend-guard checks in model_runner.py and native_runner.py, using only the
dedicated MEMORA_EVALUATION_API_KEY.
"""
import argparse
import json

MODES = {
    'offline-fixture': {
        'description': 'Fixture/policy checks and mocked orchestration. No model quality claim.',
        'usesNetwork': False,
        'spendsMoney': False,
        'requiresGrant': False,
        'requiresIndependentCredential': False,
        'requiresRealProviderArtifacts': False,
        'runner': 'tools/checks/run-generation-quality-checks.sh; tools/evaluation/native_runner.py (mock tests)',
    },
    'live-model': {
        'description': 'One explicitly configured model through the reviewed grant and hard spend cap.',
        'usesNetwork': True,
        'spendsMoney': True,
        'requiresGrant': True,
        'requiresIndependentCredential': True,
        'requiresRealProviderArtifacts': False,
        'runner': 'tools/evaluation/model_runner.py --execute --grant; tools/evaluation/native_runner.py --execute --grant',
    },
    'cross-model': {
        'description': 'Two fixed providers/models on shared source and instruction conditions, compared offline from saved real-provider runs.',
        'usesNetwork': True,
        'spendsMoney': True,
        'requiresGrant': True,
        'requiresIndependentCredential': True,
        'requiresRealProviderArtifacts': True,
        'runner': 'paired manifests; tools/evaluation/summary_report.py --mode cross-model',
    },
    'regression': {
        'description': 'Paired before/after comparison of one fixed model/model-settings cohort from saved real-provider runs.',
        'usesNetwork': False,
        'spendsMoney': False,
        'requiresGrant': False,
        'requiresIndependentCredential': False,
        'requiresRealProviderArtifacts': True,
        'runner': 'tools/evaluation/summary_report.py --mode paired-regression',
    },
    'performance': {
        'description': 'Latency, token usage, estimated cost and host persistence/timing extracted from saved runs and native host checks; no device or provider claim for mock data.',
        'usesNetwork': False,
        'spendsMoney': False,
        'requiresGrant': False,
        'requiresIndependentCredential': False,
        'requiresRealProviderArtifacts': True,
        'runner': 'tools/evaluation/summary_report.py; tools/evaluation/native_runner.py; tools/checks/run-performance-checks.py',
    },
}


def plan_mode(mode, *, grant=False, independent_credential=False, real_provider_artifacts=False):
    if mode not in MODES:
        raise ValueError('Unknown evaluation mode: ' + str(mode))
    spec = MODES[mode]
    blockers = []
    if spec['requiresGrant'] and not grant:
        blockers.append('grant_missing')
    if spec['requiresIndependentCredential'] and not independent_credential:
        blockers.append('independent_evaluation_credential_missing')
    if spec['requiresRealProviderArtifacts'] and not real_provider_artifacts:
        blockers.append('real_provider_artifacts_missing')
    return {
        'mode': mode,
        'ready': not blockers,
        'blockingReasons': sorted(blockers),
        **spec,
        'apiRequests': 0,
        'readsUserCredentials': False,
        'automaticAdoptionAllowed': False,
    }


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--mode', choices=sorted(MODES))
    args = parser.parse_args(argv)
    if args.mode:
        print(json.dumps(plan_mode(args.mode), ensure_ascii=False, indent=2))
    else:
        print(json.dumps({name: plan_mode(name) for name in sorted(MODES)}, ensure_ascii=False, indent=2))
    return 0


if __name__ == '__main__':
    raise SystemExit(main())
