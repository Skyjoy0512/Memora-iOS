#!/bin/bash
# Push main to Bitrig and to the external review repository without rewriting
# either history. A remote that has commits the local branch lacks stops the
# sync so the person can merge them deliberately.
set -euo pipefail

cd -- "$(dirname -- "$0")/.."

if [[ -n "$(git status --porcelain)" ]]; then
  printf 'Warning: uncommitted changes are not part of this sync.\n' >&2
fi

git fetch origin --prune
git fetch github --prune

local_sha="$(git rev-parse main)"
for remote in origin github; do
  remote_sha="$(git rev-parse "${remote}/main")"
  if ! git merge-base --is-ancestor "$remote_sha" "$local_sha"; then
    printf '%s/main has commits that main lacks. Merge them before syncing.\n' "$remote" >&2
    exit 1
  fi
done

git push origin main:main
git push github main:main

for remote in origin github; do
  remote_sha="$(git ls-remote "$remote" refs/heads/main | cut -f1)"
  if [[ "$remote_sha" != "$local_sha" ]]; then
    printf '%s/main is %s after the push, expected %s.\n' "$remote" "$remote_sha" "$local_sha" >&2
    exit 1
  fi
done

printf 'Synced main to origin and github at %s\n' "$local_sha"
