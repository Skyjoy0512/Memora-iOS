#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
check_root=${MEMORA_CHECK_ROOT:-${TMPDIR:-/tmp}}
check_dir=$(mktemp -d "$check_root/memora-project-hybrid.XXXXXX")
trap 'rm -rf "$check_dir"' EXIT
swiftc App/KnowledgeKind.swift App/KnowledgeStatus.swift App/KnowledgeOrigin.swift \
  App/KnowledgeReviewState.swift App/KnowledgeSourceType.swift App/KnowledgeEvidence.swift \
  App/KnowledgeItem.swift App/ProjectCitation.swift App/ProjectKnowledgeSearchSupport.swift \
  App/ProjectEvidenceChunk.swift App/ProjectContextBuilder.swift \
  tools/checks/ProjectHybridSearchChecks.swift -o "$check_dir/hybrid"
"$check_dir/hybrid"
