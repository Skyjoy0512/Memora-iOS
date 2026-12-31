#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
python3 - <<'PY'
import json
project = json.load(open('Project.json'))
info = project['targets']['Memora']['info']['properties']
assert 'app.memora.summaries.processing' in info['BGTaskSchedulerPermittedIdentifiers']
assert 'processing' in info['UIBackgroundModes']
assert '$(PRODUCT_BUNDLE_IDENTIFIER).summaries.continued.*' in info['BGTaskSchedulerPermittedIdentifiers']
PY
check_dir=$(mktemp -d "${TMPDIR:-/tmp}/memora-background-summary.XXXXXX")
trap 'rm -rf "$check_dir"' EXIT
swiftc App/MemoraErrorMessage.swift Shared/MemoraIcon.swift App/AIEngine.swift App/MemoraIntelligence.swift App/LLMSelection.swift \
  App/LLMProvider.swift App/LLMModelOption.swift App/SummaryTemplate.swift App/SummaryMarketTemplate.swift \
  App/SummaryProcessingMode.swift App/SummaryTemplateCategory.swift App/SummaryTemplateChoice.swift App/SummaryPreferences.swift \
  App/SummaryLength.swift App/SummarySensitivity.swift App/PendingSummaryJob.swift App/SummarySubmissionIntent.swift \
  tools/checks/BackgroundSummaryJobChecks.swift -o "$check_dir/check"
"$check_dir/check"
swiftc App/MemoraErrorMessage.swift App/SummaryKnowledge.swift \
  Shared/MemoraIcon.swift App/AIEngine.swift App/MemoraIntelligence.swift App/LLMSelection.swift \
  App/LLMProvider.swift App/LLMModelOption.swift App/SummaryTemplate.swift App/SummaryMarketTemplate.swift \
  App/SummaryProcessingMode.swift App/SummaryTemplateCategory.swift App/SummaryTemplateChoice.swift App/SummaryPreferences.swift \
  App/SummaryLength.swift App/SummarySensitivity.swift App/PendingSummaryJob.swift App/SummarySubmissionIntent.swift \
  App/MarkdownPlainText.swift App/TranscriptSegment.swift App/RecordingMarker.swift App/SpeakerIdentificationStatus.swift \
  App/MeetingStatus.swift App/RecordPrivacy.swift App/RecordAccessPolicy.swift App/AIAnswerFailure.swift \
  App/MeetingSummary.swift App/SummaryPresentation.swift App/SummaryView.swift App/SummaryViewKind.swift App/SummaryArtifactScope.swift App/MeetingSummaryInput.swift App/SummaryPresentationRequest.swift App/SummarySourceSegmentID.swift App/GeneratedSummaryEvidence.swift \
  App/SummaryActionItem.swift App/SummaryResponseParser.swift App/MarkdownSummaryExtractor.swift \
  App/MemoraTask.swift App/TaskTrail.swift App/TaskRelationships.swift App/TaskProgress.swift App/TaskOwnership.swift \
  App/ActionSpeakerMatch.swift App/TaskIntake.swift App/TaskIntakePlan.swift \
  App/SourceMediaFailure.swift App/SpeakerProcessingFailure.swift App/SpeakerEmbeddingMath.swift App/VoiceQualityMetadata.swift \
  App/SpeakerProfile.swift App/SpeakerInterval.swift App/SpeakerAnalysisResult.swift App/SpeakerDiarizationService.swift \
  App/SpeakerTranscriptAligner.swift App/SpeakerIdentificationService.swift App/KnownVoiceMatcher.swift App/SpeakerTaskOwnershipEvidence.swift \
  App/SummaryEvidenceLink.swift App/SummaryEvidence.swift App/RecordingAudioPart.swift App/RecordingAudioManifest.swift \
  App/SummaryDiagnostics.swift App/LocalStore.swift App/ProcessingService.swift App/SummaryBackgroundScheduling.swift App/SummaryJobFingerprint.swift \
  App/BridgeCancelReason.swift App/BridgeCancellationRegistry.swift \
  tools/checks/MeetingKnowledgeHookStub.swift App/MemoraModel+ProcessingLease.swift App/MemoraModel+BackgroundSummary.swift App/MemoraModel+SummaryGeneration.swift App/MemoraModel+SummaryTasks.swift App/MemoraModel+Speakers.swift \
  App/SummaryModeClassifier.swift App/SummaryModeBreadcrumb.swift App/MemoraModel+SummaryMode.swift \
  tools/checks/BackgroundSummaryFixture.swift tools/checks/BackgroundSummaryExecutionChecks.swift -o "$check_dir/execution"
"$check_dir/execution"

python3 tools/checks/run-summary-scheduler-checks.py
