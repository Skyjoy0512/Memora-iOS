#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
check_root=${MEMORA_CHECK_ROOT:-${TMPDIR:-/tmp}}
check_dir=$(mktemp -d "$check_root/memora-knowledge-store.XXXXXX")
trap 'rm -rf "$check_dir"' EXIT
swiftc \
  App/LocalStore.swift \
  App/KnowledgeHash.swift App/KnowledgeLayer.swift App/KnowledgeKind.swift \
  App/KnowledgeStatus.swift App/KnowledgeOrigin.swift App/KnowledgeReviewState.swift \
  App/KnowledgeSourceType.swift App/KnowledgeEvidence.swift App/KnowledgeItem.swift \
  App/KnowledgeEvent.swift App/KnowledgeRelationship.swift App/KnowledgeCandidate.swift \
  App/KnowledgeSnapshot.swift App/KnowledgeLevel2Usage.swift App/KnowledgeExtractionJob.swift App/KnowledgeStore.swift \
  tools/checks/KnowledgeStoreChecks.swift -o "$check_dir/knowledge-store"
"$check_dir/knowledge-store"
