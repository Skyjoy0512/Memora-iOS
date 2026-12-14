#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
python3 tools/checks/native_polish.py generation
