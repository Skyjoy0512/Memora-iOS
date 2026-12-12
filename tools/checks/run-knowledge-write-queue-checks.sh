#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
check_root=${MEMORA_CHECK_ROOT:-${TMPDIR:-/tmp}}
check_dir=$(mktemp -d "$check_root/memora-knowledge-write-queue.XXXXXX")
trap 'rm -rf "$check_dir"' EXIT
swiftc -swift-version 6 App/KnowledgeWriteQueue.swift \
  tools/checks/KnowledgeWriteQueueChecks.swift -o "$check_dir/knowledge-write-queue"
"$check_dir/knowledge-write-queue"
