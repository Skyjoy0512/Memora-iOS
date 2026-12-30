#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
check_root=${MEMORA_CHECK_ROOT:-${TMPDIR:-/tmp}}
check_dir=$(mktemp -d "$check_root/memora-folder-presentation.XXXXXX")
trap 'rm -rf "$check_dir"' EXIT
swiftc -O Shared/MemoraIcon.swift App/MemoraSpace.swift App/FolderIcon.swift App/CollectionSearch.swift App/FolderSummary.swift \
  App/FolderSummaryIndex.swift App/FolderSorting.swift App/FolderSortField.swift \
  App/FolderHierarchy.swift App/FolderDeletionPlan.swift App/FolderReferences.swift \
  App/FolderChatSuggestions.swift App/FolderDisplayMode.swift App/FolderGridLayout.swift \
  tools/checks/FolderPresentationChecks.swift -o "$check_dir/folder-presentation"
"$check_dir/folder-presentation"
swiftc -O Shared/MemoraIcon.swift App/LibraryEntryRef.swift App/RecordPrivacy.swift \
  App/SummarySensitivity.swift App/TaskRelationships.swift App/TaskProgress.swift App/MemoraTask.swift App/TaskTrail.swift \
  App/KnowledgeKind.swift App/KnowledgeStatus.swift App/KnowledgeOrigin.swift App/KnowledgeReviewState.swift \
  App/KnowledgeItem.swift App/FolderOverview.swift tools/checks/FolderOverviewChecks.swift \
  -o "$check_dir/folder-overview"
"$check_dir/folder-overview"
swiftc -O Shared/MemoraIcon.swift App/MemoraSpace.swift App/CollectionSearch.swift App/FolderSummary.swift \
  App/FolderSummaryIndex.swift App/FolderSorting.swift App/FolderSortField.swift \
  App/FolderHierarchy.swift App/FolderDeletionPlan.swift App/FolderReferences.swift \
  App/FolderChatSuggestions.swift App/FolderDisplayMode.swift App/FolderGridLayout.swift \
  App/LibraryEntryRef.swift App/RecordPrivacy.swift App/SummarySensitivity.swift \
  App/TaskRelationships.swift App/TaskProgress.swift App/MemoraTask.swift App/TaskTrail.swift \
  App/KnowledgeKind.swift App/KnowledgeStatus.swift App/KnowledgeOrigin.swift App/KnowledgeReviewState.swift \
  App/KnowledgeItem.swift App/FolderOverview.swift \
  tools/checks/FolderScaleChecks.swift -o "$check_dir/folder-scale"
swiftc Shared/MemoraIcon.swift App/MemoraSpace.swift App/FolderIcon.swift \
  tools/checks/FolderIconChecks.swift -o "$check_dir/folder-icons"
"$check_dir/folder-icons"
swiftc App/ProjectSourceService.swift tools/checks/ProjectSourceLogoChecks.swift -o "$check_dir/source-logos"
"$check_dir/source-logos"
"$check_dir/folder-scale"
swiftc Shared/MemoraIcon.swift App/MemoraSpace.swift App/FolderIcon.swift \
  tools/checks/FolderIconChecks.swift -o "$check_dir/folder-icons"
"$check_dir/folder-icons"
swiftc App/ProjectSourceService.swift tools/checks/ProjectSourceLogoChecks.swift -o "$check_dir/source-logos"
"$check_dir/source-logos"
swiftc Shared/MemoraIcon.swift Shared/MemoraTone.swift App/MemoraSpace.swift App/FolderIcon.swift \
  App/FolderToneAssigner.swift tools/checks/FolderToneChecks.swift -o "$check_dir/folder-tones"
"$check_dir/folder-tones"
