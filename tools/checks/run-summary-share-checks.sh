#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
check_dir=$(mktemp -d "${TMPDIR:-/tmp}/memora-summary-share.XXXXXX")
trap 'rm -rf "$check_dir"' EXIT
source tools/checks/audio-diagnostic-sources.sh
sources=(Shared/MemoraIcon.swift App/SummaryKnowledge.swift App/SummaryProcessingMode.swift App/ReadabilityGuide.swift
  App/SummaryPresentation.swift App/SummaryPresentation+Validation.swift App/SummaryPresentationPrompt.swift App/SummaryPresentationRequest.swift App/SummaryViewKind.swift App/SummaryView.swift App/SummarySceneGuide.swift App/SummarySceneClassifier.swift
  App/SummaryViewText.swift App/SummaryViewSamples.swift App/SummaryDateParts.swift App/SummaryMonthGrid.swift App/SummaryBodyProjection.swift App/MemoraTask.swift App/TaskTrail.swift App/TaskRelationships.swift App/TaskProgress.swift App/SummaryNoteDetails.swift App/SummaryViewPlacement.swift App/SpeakerNameReplacement.swift App/NoteContinuation.swift App/NoteTopicTrail.swift
  App/SummaryPrompt.swift App/SummaryTemplate.swift App/SummaryMarketTemplate.swift App/SummaryTemplateChoice.swift App/SummaryTemplateCategory.swift
  App/SummarySensitivity.swift App/SummaryLength.swift App/SummaryPreferences.swift App/VideoSummaryTemplate.swift App/SummaryUseCase.swift
  App/TranscriptSegment.swift App/SpeakerIdentificationStatus.swift App/SummaryArtifactScope.swift App/MeetingSummaryInput.swift App/SummarySourceSegmentID.swift App/MemoraFormat.swift
  App/SummarySection.swift App/SummaryEvidence.swift App/SummaryEvidenceLink.swift App/GeneratedSummaryEvidence.swift
  App/TemplateSummary.swift App/SummaryModeClassifier.swift App/SummaryModeBreadcrumb.swift App/Meeting+SummaryContent.swift App/LibraryVisibility.swift App/Meeting.swift App/MeetingStatus.swift App/MeetingSource.swift
  App/SummaryPreviewCache.swift App/MarkdownBlock.swift App/SourcedMarkdownBlock.swift App/MarkdownFence.swift App/MarkdownBlockParser.swift App/Meeting+Privacy.swift App/SummaryTemplateCatalog.swift App/SummaryTemplateCatalog+Workflows.swift App/OccupationSummaryTemplates.swift App/SummaryTemplateSelector.swift
  App/OccupationCatalog.swift App/Occupation.swift App/OccupationCategory.swift App/UserOccupationProfile.swift App/RecordPrivacy.swift App/Person.swift App/RecordingMarker.swift App/RecordingAudioManifest.swift App/RecordingAudioPart.swift
  App/SummaryTopic.swift App/SummaryRelation.swift App/SummaryRelationMarkdown.swift App/SummaryMarkdownBuilder.swift
  App/SummaryActionItem.swift App/MeetingSummary.swift App/SummaryResponseParser.swift App/MarkdownSummaryExtractor.swift)
swiftc -D DEBUG "${sources[@]}" "${audio_diagnostic_sources[@]}" \
  App/SummaryContentProjection.swift App/MinutesDateFormat.swift App/MarkdownPlainText.swift App/SummaryShare.swift App/SummaryShare+Meeting.swift App/TaskOwnership.swift \
  tools/checks/SummaryShareChecks.swift -o "$check_dir/share"
"$check_dir/share" "$@"
