#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
check_dir=$(mktemp -d "${TMPDIR:-/tmp}/memora-bridge-job-runner.XXXXXX")
trap 'rm -rf "$check_dir"' EXIT
swiftc App/LocalStore.swift App/LocalSaveFailure.swift \
  App/AIAnswerResult.swift App/AIAnswerFailure.swift \
  App/MemoraIntelligence.swift App/LLMModelOption.swift App/LLMProvider.swift App/LLMSelection.swift \
  App/BridgeCancelReason.swift App/BridgeCancellationRegistry.swift App/BridgeJobState.swift \
  App/BridgeJobLifecycle.swift App/BridgeJobRecord.swift App/BridgeJobStore.swift \
  App/BridgeJobEventState.swift App/BridgeHTTPClient.swift App/BridgeTrustStore.swift \
  App/BridgeJobRunner.swift tools/checks/BridgeJobRunnerFixture.swift tools/checks/BridgeJobRunnerChecks.swift \
  -lsqlite3 -o "$check_dir/runner"
"$check_dir/runner"
