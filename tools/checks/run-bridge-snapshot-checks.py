#!/usr/bin/env python3
"""Generate real Bridge snapshots with the production Swift generator, then verify MCP responses."""
from pathlib import Path
import os
import subprocess
import tempfile

root = Path(__file__).resolve().parents[2]
os.chdir(root)
with tempfile.TemporaryDirectory(prefix="memora-bridge-snapshot-", dir=os.environ.get("MEMORA_CHECK_ROOT")) as temp:
    work = Path(temp)
    binary = work / "snapshot-check"
    sources = [
        "App/RecordPrivacy.swift", "App/SummarySensitivity.swift", "App/RecordAccessPolicy.swift",
        "App/KnowledgeAccessPolicy.swift", "App/KnowledgeItem.swift", "App/KnowledgeEvidence.swift",
        "App/KnowledgeEvent.swift", "App/KnowledgeKind.swift", "App/KnowledgeStatus.swift",
        "App/KnowledgeReviewState.swift", "App/KnowledgeOrigin.swift", "App/KnowledgeSourceType.swift",
        "App/BridgeShareSettings.swift", "App/BridgeMemorySnapshot.swift",
        "tools/checks/BridgeSnapshotChecks.swift",
    ]
    subprocess.run(["swiftc", *sources, "-o", str(binary)], check=True)
    snapshots = work / "snapshots.json"
    subprocess.run([str(binary), str(snapshots)], check=True)
    subprocess.run(["node", "bridge/test/snapshot-mcp-check.mjs", str(snapshots)], check=True)
    policy_binary = work / "bridge-policy-check"
    subprocess.run(["swiftc", "App/BridgeShareSettings.swift", "tools/checks/BridgeSharePolicyChecks.swift",
                    "-o", str(policy_binary)], check=True)
    subprocess.run([str(policy_binary)], check=True)
    planner_binary = work / "bridge-planner-check"
    subprocess.run(["swiftc", "App/BridgeSyncSession.swift", "App/BridgeSyncManifest.swift",
                    "App/BridgeSyncPlanner.swift", "tools/checks/BridgeSyncPlannerChecks.swift",
                    "-o", str(planner_binary)], check=True)
    subprocess.run([str(planner_binary)], check=True)
    lifecycle_binary = work / "bridge-job-lifecycle-check"
    subprocess.run(["swiftc", "App/BridgeCancelReason.swift", "App/BridgeJobState.swift",
                    "App/BridgeJobLifecycle.swift", "App/BridgeCancellationRegistry.swift",
                    "App/BridgeJobRecord.swift", "tools/checks/BridgeJobLifecycleChecks.swift",
                    "-o", str(lifecycle_binary)], check=True)
    subprocess.run([str(lifecycle_binary)], check=True)
    job_binary = work / "bridge-job-store-check"
    subprocess.run(["swiftc", "App/LocalStore.swift", "App/LocalSaveFailure.swift",
                    "App/BridgeCancelReason.swift", "App/BridgeJobState.swift",
                    "App/BridgeJobLifecycle.swift", "App/BridgeJobRecord.swift",
                    "App/BridgeJobStore.swift", "tools/checks/BridgeJobStoreChecks.swift",
                    "-o", str(job_binary)], check=True)
    subprocess.run([str(job_binary), str(work)], check=True)
