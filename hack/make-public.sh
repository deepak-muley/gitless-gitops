#!/usr/bin/env bash
# Mark this repo's two GHCR packages public so a cluster can pull without a secret.
# Push first. `gh` must be logged in as deepak-muley.
set -euo pipefail

if ! command -v gh >/dev/null 2>&1; then
  echo "Install GitHub CLI: https://cli.github.com/"
  exit 1
fi

names=(
  "gitless-gitops/apps/podinfo"
  "gitless-gitops/clusters"
)

for name in "${names[@]}"; do
  enc="${name//\//%2F}"
  echo "public: ${name}"
  gh api --method PUT "/user/packages/container/${enc}/visibility" -f visibility=public
done

echo "Done. Confirm with: gh api 'user/packages?package_type=container' --jq '.[] | {name,visibility}'"
