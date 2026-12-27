#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
check_dir=$(mktemp -d "${MEMORA_CHECK_ROOT:-${TMPDIR:-/tmp}}/memora-inline-links.XXXXXX")
swiftc App/MemoraErrorMessage.swift App/SummaryKnowledge.swift App/SummaryPreferences.swift App/SummaryProcessingMode.swift App/SourceSummaryOptions.swift App/SummaryLength.swift App/SummaryEngineChoice.swift App/MCPDNSLookup.swift App/MCPClientError.swift App/MCPPublicAddressPolicy.swift \
  App/RecordPrivacy.swift App/SummarySensitivity.swift App/LibraryVisibility.swift App/ProjectSource.swift App/ProjectSourceText.swift \
  App/ProjectSourceURL.swift App/WebSourceFailure.swift App/WebSourceRequest.swift App/WebSourceHTTPDecoder.swift \
  App/PinnedHTTPSConnection.swift App/WebSourceTextExtraction.swift App/WebSourceFetcher.swift \
  App/InlineURLDetector.swift App/InlineLinkSession.swift tools/checks/InlineLinkChecks.swift -o "$check_dir/checks"
"$check_dir/checks"
