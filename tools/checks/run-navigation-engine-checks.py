#!/usr/bin/env python3
"""Check the Debug navigation-engine default and its one-time migration."""
from pathlib import Path
import subprocess
import tempfile

root = Path(__file__).resolve().parents[2]
with tempfile.TemporaryDirectory(prefix="memora-navigation-engine-") as temporary:
    binary = Path(temporary) / "checks"
    subprocess.run([
        "swiftc", "-DDEBUG",
        str(root / "App/Reference/NavigationEngine.swift"),
        str(root / "tools/checks/NavigationEngineMigrationChecks.swift"),
        "-o", str(binary),
    ], check=True)
    subprocess.run([str(binary)], check=True)
