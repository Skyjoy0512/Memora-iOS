#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
check_dir=$(mktemp -d "${TMPDIR:-/tmp}/memora-backup.XXXXXX")
trap 'rm -rf "$check_dir"' EXIT
python3 - "$check_dir/TeamShareProduction.swift" <<'PY'
from pathlib import Path
import sys
source = Path('App/MemoraModel+Backup.swift').read_text()
method = source[source.index('  func makeTeamSharePackage('):source.index('  /// Shares a project')]
# Suspend only at the writer boundary to deterministically revoke access during export.
method = method.replace('try BackupPackage.write(', 'try await TeamSharePackageWriter.write(')
materialize = source[source.index('  private func materializePendingLegacyPhotos('):source.index('  /// True when a restore')]
Path(sys.argv[1]).write_text('import Foundation\nextension TeamShareModelFixture {\n' + materialize + method + '}\n')
PY
swiftc App/MemoraErrorMessage.swift App/LocalStore.swift App/BackupPreferences.swift App/BackupSchedulePolicy.swift App/WeeklyBackupLedger.swift tools/checks/BackupScheduleChecks.swift -lsqlite3 -o "$check_dir/schedule"
"$check_dir/schedule"
swiftc -D MEMORA_HOST_CHECKS App/BackupIdleTimer.swift App/BackupLockFailure.swift tools/checks/BackupActivityChecks.swift -o "$check_dir/activity"
"$check_dir/activity"
swiftc App/MemoraErrorMessage.swift App/TemplateSummary.swift App/SummaryPresentation.swift App/SummaryView.swift App/SummaryViewKind.swift App/SummarySection.swift App/SummaryEvidence.swift App/SummaryEvidenceLink.swift App/GeneratedSummaryEvidence.swift App/SummaryPreferences.swift App/SummaryProcessingMode.swift App/SummaryKnowledge.swift App/SummaryModeClassifier.swift App/SummaryModeBreadcrumb.swift App/RecordingAudioPart.swift App/RecordingAudioManifest.swift App/LibraryVisibility.swift App/Meeting.swift App/MeetingSource.swift App/MeetingStatus.swift App/RecordingMarker.swift App/TranscriptSegment.swift App/SpeakerIdentificationStatus.swift \
  App/SourceSummaryOptions.swift App/SummaryLength.swift App/SummaryEngineChoice.swift App/AIAttachmentCitation.swift Shared/MemoraIcon.swift App/LocalStore.swift App/AIMemory.swift App/AIMemory+Editing.swift \
  App/ProjectCitation.swift App/AIAttachment.swift App/AIAttachmentFileReference.swift App/AIConversationEntry.swift App/JSONRenderSnapshot.swift App/AIEpisode.swift App/AIConversationProvenance.swift App/AIRecordReference.swift App/ArtifactProvenance.swift App/ArtifactProjectSourceReference.swift App/RecordPrivacyTarget.swift \
  App/MailDraft.swift App/PresentationPlan.swift App/DocumentArtifactRevision.swift App/MemoraDocument.swift App/DocumentPageRevision.swift App/MemoraDocumentKind.swift App/SlideArchetype.swift App/SlideContent.swift App/PresentationTheme.swift App/PresentationElement.swift App/PresentationText.swift App/TokenEstimate.swift App/PresentationEvidencePack.swift App/PresentationTypography.swift App/PresentationLayoutEngine.swift App/SlidePage.swift App/SlidePageLayout.swift App/PresentationValidator.swift App/PresentationExportCheck.swift App/PresentationOOXML.swift App/PresentationToolInput.swift App/DocumentSlide.swift \
  App/CompanyTemplate.swift App/CompanyTemplateEngine.swift App/CompanyPresentationProfile.swift App/CompanyPresentationAnalyzer.swift App/OfficeTemplateTextPart.swift App/DOCXWriter.swift App/ZipArchive.swift App/ProjectSourceText.swift \
  App/OfficeArchiveReader.swift App/OfficeXMLDocument.swift App/OfficeDocumentExtraction.swift \
  App/ProjectSource.swift App/ProjectSourceURL.swift App/RecordPrivacy.swift App/SummarySensitivity.swift \
  App/WebResearchReport.swift App/WebResearchSource.swift App/ResearchPlan.swift \
  App/MemoraSkill.swift App/MemoraSkill+Business.swift App/MemoraSkill+Workflows.swift App/MemoraSkill+Breadth.swift App/MemoraSkillMarkdown.swift App/SkillSelection.swift App/JournalKeptQuote.swift \
  App/CalendarEventSeries.swift App/MeetingAutoFilingRule.swift App/MeetingSeriesIdentity.swift App/KnowledgeHash.swift App/KnowledgeLayer.swift App/KnowledgeKind.swift App/KnowledgeStatus.swift App/KnowledgeOrigin.swift App/KnowledgeReviewState.swift App/KnowledgeSourceType.swift App/KnowledgeEvidence.swift App/KnowledgeItem.swift App/KnowledgeEvent.swift App/KnowledgeRelationship.swift App/KnowledgeSnapshot.swift App/KnowledgeLevel2Usage.swift App/KnowledgeExtractionJob.swift App/BackupPackage.swift App/BackupPackageFile.swift App/BackupSecureStorage.swift App/BackupEncryption.swift App/BackupRestoreFlow.swift App/ProjectWorkspaceBackup.swift App/BackupRestoreTransaction.swift \
  App/Person.swift App/RecordAccessPolicy.swift App/TeamShareError.swift \
  tools/checks/BackupRestoreChecks.swift tools/checks/TeamSharePackageChecks.swift "$check_dir/TeamShareProduction.swift" -o "$check_dir/backup"
"$check_dir/backup"
bash tools/checks/run-weekly-backup-checks.sh
python3 tools/checks/check_backup_ui_source.py
