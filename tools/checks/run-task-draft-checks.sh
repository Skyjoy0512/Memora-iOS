#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
check_dir=$(mktemp -d "${MEMORA_CHECK_ROOT:-${TMPDIR:-/tmp}}/memora-task-draft.XXXXXX")
trap 'rm -rf "$check_dir"' EXIT
swiftc App/MemoraErrorMessage.swift App/RecordPrivacyTarget.swift App/AIRecordReference.swift App/ArtifactProvenance.swift \
  App/ArtifactProjectSourceReference.swift Shared/MemoraIcon.swift App/MemoraDocumentKind.swift \
  App/SlideArchetype.swift App/SlideContent.swift App/DocumentSlide.swift App/PresentationPlan.swift App/DocumentArtifactRevision.swift \
  App/LibraryVisibility.swift App/MemoraDocument.swift App/DocumentPageRevision.swift \
  App/PresentationTheme.swift App/TokenEstimate.swift App/PresentationEvidencePack.swift App/PresentationTypography.swift \
  App/PresentationElement.swift App/PresentationText.swift App/PresentationLayoutEngine.swift App/PresentationValidator.swift \
  App/SlidePage.swift App/SlidePageLayout.swift \
  App/TaskDraftPlanner.swift App/TaskDraftEnginePolicy.swift App/TaskDraftPrompt.swift App/TaskDraftParser.swift App/TaskDraftPreferences.swift \
  tools/checks/TaskDraftChecks.swift -o "$check_dir/task-draft"
"$check_dir/task-draft"
