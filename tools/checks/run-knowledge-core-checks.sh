#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
check_root=${MEMORA_CHECK_ROOT:-${TMPDIR:-/tmp}}
check_dir=$(mktemp -d "$check_root/memora-knowledge-core.XXXXXX")
trap 'rm -rf "$check_dir"' EXIT
swiftc \
  App/SummarySensitivity.swift App/RecordPrivacy.swift App/RecordAccessPolicy.swift \
  App/KnowledgeHash.swift App/KnowledgeLayer.swift App/KnowledgeKind.swift App/KnowledgeStatus.swift \
  App/KnowledgeOrigin.swift App/KnowledgeReviewState.swift App/KnowledgeSourceType.swift \
  App/KnowledgeEvidence.swift App/KnowledgeItem.swift App/KnowledgeEvent.swift \
  App/KnowledgeRelationship.swift App/KnowledgeCandidate.swift App/KnowledgeSnapshot.swift \
  App/KnowledgeLevel2Usage.swift App/KnowledgeExtractionJob.swift App/KnowledgeReconciler.swift App/KnowledgeProjection.swift \
  App/KnowledgeScope.swift App/KnowledgeInvalidation.swift App/KnowledgeAccessPolicy.swift App/KnowledgeLedger.swift \
  tools/checks/KnowledgeCoreChecks.swift -o "$check_dir/knowledge-core"
"$check_dir/knowledge-core"
swiftc App/KnowledgeLayer.swift App/KnowledgeKind.swift App/KnowledgeStatus.swift \
  App/KnowledgeOrigin.swift App/KnowledgeReviewState.swift App/KnowledgeSourceType.swift \
  App/KnowledgeEvidence.swift App/KnowledgeItem.swift App/KnowledgeEvent.swift \
  App/KnowledgeContext.swift tools/checks/KnowledgeContextChecks.swift -o "$check_dir/knowledge-context"
"$check_dir/knowledge-context"
swiftc App/KnowledgeLayer.swift App/KnowledgeKind.swift App/KnowledgeStatus.swift \
  App/KnowledgeOrigin.swift App/KnowledgeReviewState.swift App/KnowledgeSourceType.swift \
  App/KnowledgeEvidence.swift App/KnowledgeItem.swift App/KnowledgeEvent.swift \
  App/KnowledgeScope.swift App/KnowledgeContext.swift App/KnowledgeContextPack.swift \
  tools/checks/KnowledgeContextPackChecks.swift -o "$check_dir/knowledge-context-pack"
"$check_dir/knowledge-context-pack"
swiftc App/KnowledgeLayer.swift App/KnowledgeKind.swift App/KnowledgeStatus.swift \
  App/KnowledgeOrigin.swift App/KnowledgeReviewState.swift App/KnowledgeSourceType.swift \
  App/KnowledgeEvidence.swift App/KnowledgeItem.swift App/KnowledgeEvent.swift \
  App/KnowledgeCandidate.swift App/MeetingKnowledgeDiff.swift tools/checks/KnowledgeDiffChecks.swift -o "$check_dir/knowledge-diff"
"$check_dir/knowledge-diff"
swiftc App/KnowledgeLayer.swift App/KnowledgeKind.swift App/KnowledgeStatus.swift \
  App/KnowledgeOrigin.swift App/KnowledgeReviewState.swift App/KnowledgeSourceType.swift \
  App/KnowledgeEvidence.swift App/KnowledgeItem.swift App/KnowledgeEvent.swift \
  App/KnowledgeCandidate.swift App/MeetingKnowledgeDiff.swift App/LivingDocumentBuilder.swift \
  tools/checks/LivingDocumentChecks.swift -o "$check_dir/living-document"
"$check_dir/living-document"
swiftc -O App/KnowledgeHash.swift App/KnowledgeLayer.swift App/KnowledgeKind.swift App/KnowledgeStatus.swift \
  App/KnowledgeOrigin.swift App/KnowledgeReviewState.swift App/KnowledgeSourceType.swift \
  App/KnowledgeEvidence.swift App/KnowledgeItem.swift App/KnowledgeEvent.swift \
  App/KnowledgeRelationship.swift App/KnowledgeCandidate.swift App/KnowledgeSnapshot.swift \
  App/KnowledgeLevel2Usage.swift App/KnowledgeExtractionJob.swift \
  App/KnowledgeScope.swift App/KnowledgeProjection.swift App/KnowledgeContext.swift \
  App/MeetingKnowledgeDiff.swift App/LivingDocumentBuilder.swift \
  tools/checks/KnowledgeScaleChecks.swift -o "$check_dir/knowledge-scale"
swiftc App/SourceFilingSuggestion.swift tools/checks/SourceFilingSuggestionChecks.swift \
  -o "$check_dir/source-filing"
"$check_dir/source-filing"
"$check_dir/knowledge-scale"
swiftc App/TranscriptSegment.swift App/SpeakerIdentificationStatus.swift App/ProjectCitationLocation.swift \
  App/KnowledgeSourceType.swift App/KnowledgeEvidence.swift App/KnowledgeAudioCitation.swift tools/checks/KnowledgeAudioCitationChecks.swift \
  -o "$check_dir/audio-citation"
"$check_dir/audio-citation"
swiftc App/SummaryKnowledge.swift App/SummaryPreferences.swift App/SummaryLength.swift App/SummaryProcessingMode.swift App/KnowledgeLayer.swift App/KnowledgeKind.swift \
  App/KnowledgeStatus.swift App/KnowledgeOrigin.swift App/KnowledgeReviewState.swift \
  App/KnowledgeSourceType.swift App/KnowledgeEvidence.swift App/KnowledgeCandidate.swift \
  App/KnowledgeItem.swift App/KnowledgeClaimSchema.swift App/KnowledgeLevel2Extractor.swift \
  App/MeetingKnowledgeSource.swift tools/checks/MeetingKnowledgeStubs.swift \
  tools/checks/KnowledgeLevel2Checks.swift -o "$check_dir/knowledge-level2"
swiftc App/SummaryKnowledge.swift App/SummaryPreferences.swift App/SummaryLength.swift App/SummaryProcessingMode.swift App/ProjectSourceText.swift \
  App/KnowledgeHash.swift App/KnowledgeLayer.swift App/KnowledgeKind.swift App/KnowledgeStatus.swift \
  App/KnowledgeOrigin.swift App/KnowledgeReviewState.swift App/KnowledgeSourceType.swift \
  App/KnowledgeEvidence.swift App/KnowledgeItem.swift App/KnowledgeCandidate.swift \
  App/SummarySourceSegmentID.swift App/SummaryKnowledgeMapping.swift \
  App/ProjectSourceKnowledgeExtractor.swift tools/checks/ProjectSourceKnowledgeChecks.swift \
  -o "$check_dir/project-source-knowledge"
"$check_dir/project-source-knowledge"
swiftc App/MeetingKnowledgeSource.swift App/KnowledgeEvidence.swift App/KnowledgeEvidenceValidator.swift \
  App/KnowledgeSourceType.swift App/SummaryKnowledge.swift App/SummaryPreferences.swift App/SummaryLength.swift App/SummaryProcessingMode.swift App/ProjectSourceText.swift App/KnowledgeLayer.swift \
  tools/checks/MeetingKnowledgeStubs.swift tools/checks/SeedKnowledgeStubs.swift \
  tools/checks/SourceEvidenceValidationChecks.swift -o "$check_dir/source-evidence"
swiftc App/SummaryKnowledge.swift App/SummaryPreferences.swift App/SummaryLength.swift App/SummaryProcessingMode.swift App/ProjectSourceText.swift App/SummarySourceSegmentID.swift \
  App/KnowledgeHash.swift App/KnowledgeLayer.swift App/KnowledgeSourceType.swift \
  App/KnowledgeSourceRevision.swift tools/checks/MeetingKnowledgeStubs.swift \
  tools/checks/SeedKnowledgeStubs.swift tools/checks/KnowledgeRevisionProcessChecks.swift \
  -o "$check_dir/knowledge-revision"
"$check_dir/knowledge-revision" > "$check_dir/revision-1"
"$check_dir/knowledge-revision" > "$check_dir/revision-2"
cmp "$check_dir/revision-1" "$check_dir/revision-2"
echo "KnowledgeRevisionProcessChecks: passed (revisions stable across processes)"
"$check_dir/source-evidence"
"$check_dir/knowledge-level2"
swiftc -swift-version 6 App/KnowledgeWriteQueue.swift \
  tools/checks/KnowledgeWriteQueueChecks.swift -o "$check_dir/knowledge-write-queue"
"$check_dir/knowledge-write-queue"
