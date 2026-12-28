#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
check_dir=$(mktemp -d "${MEMORA_CHECK_ROOT:-${TMPDIR:-/tmp}}/memora-source-import.XXXXXX")
trap 'rm -rf "$check_dir"' EXIT
export MEMORA_WORKSPACE_FILES_DIRECTORY="$check_dir/workspace"
export SWIFT_BACKTRACE=enable=no
swiftc App/SummaryKnowledge.swift App/SummaryPreferences.swift App/SummaryProcessingMode.swift App/SourceSummaryOptions.swift App/SummaryLength.swift App/SummaryEngineChoice.swift -D MEMORA_HOST_CHECKS -D MEMORA_WEB_SOURCE_CHECKS -D MEMORA_SOURCE_IMPORT_CHECKS \
  App/CaptureIntent.swift App/CaptureOutcome.swift App/MemoraModel+CaptureCoordinator.swift App/MemoraModel+SourceIntake.swift App/ProjectSourcePreparationContext.swift \
  Shared/MemoraIcon.swift App/LocalStore.swift App/MemoraSpace.swift App/RecordPrivacy.swift App/SummarySensitivity.swift \
  App/LibraryVisibility.swift App/ProjectSource.swift App/FolderReferences.swift App/FolderReferences+Sources.swift App/ProjectSourceText.swift App/ProjectSourceFiles.swift App/ProjectSourceTextReader.swift \
  App/IdentifiableIndex.swift App/ProjectCitation.swift App/PersistenceFailurePresentation.swift \
  App/UndoAction.swift App/MemoraModel+ProjectSourceStorage.swift App/SourceIntake.swift App/LocalImportContext.swift App/MemoraModel+ProjectSourceImport.swift App/MemoraModel+SourceContinuation.swift \
  App/MemoraModel+ProjectSourceMutations.swift App/MCPDNSLookup.swift App/MCPClientError.swift App/MCPPublicAddressPolicy.swift \
  App/ProjectSourceURL.swift App/WebSourceFailure.swift App/WebSourceRequest.swift App/WebSourceHTTPDecoder.swift \
  App/PinnedHTTPSConnection.swift App/WebSourceTextExtraction.swift App/WebSourceFetcher.swift \
  tools/checks/ProjectSourceKnowledgeHookStub.swift tools/checks/ProjectSourceStorageFixture.swift tools/checks/ProjectSourceImportChecks.swift -lsqlite3 -o "$check_dir/checks"
"$check_dir/checks" "$check_dir"
