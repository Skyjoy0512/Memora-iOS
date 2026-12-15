#!/bin/bash
set -euo pipefail

if [ "$#" -gt 1 ]; then
  printf 'usage: %s [path]\n' "$0" >&2
  exit 2
fi

script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)
repo_root=$(cd "$script_dir/../.." && pwd -P)
scan_path=${1:-$repo_root}
config_file="$repo_root/.gitleaks.toml"

if ! command -v gitleaks >/dev/null 2>&1; then
  printf 'Leak scan skipped: gitleaks is not installed. Install gitleaks to scan %s.\n' "$scan_path"
  exit 0
fi

args=(--redact --no-banner)
if [ -f "$config_file" ]; then
  args+=(--config "$config_file")
fi

status=0
gitleaks dir "$scan_path" "${args[@]}" || status=$?

# The history scan runs for the repository root (the default), not for an
# arbitrary external directory. It uses the same reviewed allowlist because the
# only matches in history are the fixture phrase "secret-free GET".
if [ -d "$scan_path/.git" ]; then
  (cd "$scan_path" && gitleaks git . "${args[@]}") || status=$?
fi
exit "$status"
