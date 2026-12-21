#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
check_root=${MEMORA_CHECK_ROOT:-${TMPDIR:-/tmp}}
check_dir=$(mktemp -d "$check_root/memora-folder-presentation.XXXXXX")
trap 'rm -rf "$check_dir"' EXIT
swiftc -O Shared/MemoraIcon.swift App/MemoraSpace.swift App/CollectionSearch.swift App/FolderSummary.swift \
  App/FolderSummaryIndex.swift App/FolderSorting.swift App/FolderSortField.swift \
  App/FolderHierarchy.swift App/FolderDeletionPlan.swift App/FolderReferences.swift \
  App/FolderChatSuggestions.swift App/FolderDisplayMode.swift App/FolderGridLayout.swift \
  tools/checks/FolderPresentationChecks.swift -o "$check_dir/folder-presentation"
"$check_dir/folder-presentation"
swiftc -O Shared/MemoraIcon.swift App/MemoraSpace.swift App/CollectionSearch.swift App/FolderSummary.swift \
  App/FolderSummaryIndex.swift App/FolderSorting.swift App/FolderSortField.swift \
  App/FolderHierarchy.swift App/FolderDeletionPlan.swift App/FolderReferences.swift \
  App/FolderChatSuggestions.swift App/FolderDisplayMode.swift App/FolderGridLayout.swift \
  tools/checks/FolderScaleChecks.swift -o "$check_dir/folder-scale"
"$check_dir/folder-scale"
