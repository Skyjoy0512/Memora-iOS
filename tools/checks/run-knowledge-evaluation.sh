#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
check_root=${MEMORA_CHECK_ROOT:-${TMPDIR:-/tmp}}
check_dir=$(mktemp -d "$check_root/memora-knowledge-evaluation.XXXXXX")
trap 'rm -rf "$check_dir"' EXIT
swiftc \
  App/SummaryKnowledge.swift App/SummaryPreferences.swift App/SummaryLength.swift App/SummaryProcessingMode.swift App/KnowledgeHash.swift App/KnowledgeLayer.swift App/KnowledgeKind.swift \
  App/KnowledgeStatus.swift App/KnowledgeOrigin.swift App/KnowledgeReviewState.swift App/KnowledgeSourceType.swift \
  App/KnowledgeEvidence.swift App/KnowledgeItem.swift App/KnowledgeEvent.swift App/KnowledgeRelationship.swift \
  App/KnowledgeCandidate.swift App/KnowledgeSnapshot.swift App/KnowledgeLevel2Usage.swift App/KnowledgeExtractionJob.swift \
  App/KnowledgeReconciler.swift App/KnowledgeScope.swift App/KnowledgeAccessPolicy.swift \
  App/SummarySensitivity.swift App/RecordPrivacy.swift App/RecordAccessPolicy.swift \
  App/SummarySourceSegmentID.swift App/SummaryKnowledgeMapping.swift \
  App/KnowledgeSourceRevision.swift App/MeetingKnowledgeSource.swift App/MeetingKnowledgeExtractor.swift \
  tools/checks/SeedKnowledgeStubs.swift tools/checks/MeetingKnowledgeStubs.swift \
  tools/checks/KnowledgeEvaluationChecks.swift -o "$check_dir/evaluation"
SWIFT_BACKTRACE=disable "$check_dir/evaluation" tools/checks/fixtures/knowledge-evaluation.json
