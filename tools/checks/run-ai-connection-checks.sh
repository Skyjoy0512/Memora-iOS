#!/bin/bash
# Which company a pasted key belongs to, what the model lists say, and how an
# answer written with a ChatGPT sign-in is read. No key or network is used.
set -euo pipefail
cd "$(dirname "$0")/../.."
check_dir=$(mktemp -d "${TMPDIR:-/tmp}/memora-ai-connection.XXXXXX")
trap 'rm -rf "$check_dir"' EXIT

swiftc -swift-version 6 App/LLMProvider.swift App/LLMSelection.swift App/LLMModelOption.swift App/MemoraIntelligence.swift \
  App/RegisteredLLM.swift App/RegisteredLLMStore.swift tools/checks/RegisteredLLMStoreStubs.swift \
  tools/checks/RegisteredLLMStoreChecks.swift -o "$check_dir/models"
"$check_dir/models"

swiftc -swift-version 6 -enable-bare-slash-regex App/LLMProvider.swift App/LLMSelection.swift App/LLMModelOption.swift App/MemoraIntelligence.swift \
  App/ModelCapabilities.swift App/LLMModelCatalog.swift App/OpenCodeGoUsage.swift App/AIKeyDetector.swift \
  App/ChatGPTPlanProtocol.swift App/ChatGPTPlanRunner.swift App/ChatGPTModelCatalog.swift \
  App/CloudAIConsent.swift App/CloudAIConsent+Providers.swift \
  App/AIAnswerFailure.swift App/AIAnswerResult.swift App/CloudHTTPTransport.swift App/BridgeTrustStore.swift \
  App/SummaryRequestAdmission.swift App/SummaryRetryDelay.swift App/SummaryDiagnostics.swift App/CloudTokenUsage.swift \
  App/CloudSSEEventDecoder.swift App/CloudStreamAccumulator.swift App/CloudSummaryResponse.swift App/CloudAgentTurnDecoder.swift \
  App/AgentSessionBudget.swift App/AgentTurn.swift App/AgentToolCall.swift App/AgentRunEvent.swift \
  tools/checks/AIConnectionCheckStubs.swift tools/checks/AIConnectionChecks.swift -o "$check_dir/connection"
"$check_dir/connection"
