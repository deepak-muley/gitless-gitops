#!/usr/bin/env bash
# Build every kustomize package so a bad path fails before a push.
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"

if command -v kustomize >/dev/null 2>&1; then
  build() { kustomize build "$1"; }
elif command -v kubectl >/dev/null 2>&1; then
  build() { kubectl kustomize "$1"; }
else
  echo "Install kustomize or kubectl, then re-run."
  exit 1
fi

dirs=(
  apps/podinfo/overlays/dev
  apps/podinfo/overlays/prod
  clusters/dev
  clusters/prod
  bootstrap/dev
  bootstrap/prod
  bootstrap/dev-private
  bootstrap/prod-private
  examples/helm-oci
  examples/verify
)

for rel in "${dirs[@]}"; do
  out="$(build "$root/$rel")"
  if [[ -z "$out" ]]; then
    echo "empty build: $rel"
    exit 1
  fi
  echo "ok  $rel"
done
