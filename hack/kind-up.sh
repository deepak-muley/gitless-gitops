#!/usr/bin/env bash
# Create a kind cluster, install Flux, and apply one bootstrap root.
#
#   bash hack/kind-up.sh dev|prod|both
#
# Public GHCR packages need no secret. For private packages, export
# GHCR_USERNAME and GHCR_TOKEN (read:packages) first. The script creates
# the flux-system secret and applies the private bootstrap, which patches
# secretRef onto the app OCIRepository.
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
target="${1:-dev}"
cluster="${KIND_CLUSTER:-gitless-gitops}"

need() {
  if ! command -v "$1" >/dev/null 2>&1; then
    echo "Install $1, then re-run."
    exit 1
  fi
}

need kind
need kubectl
need flux

case "$target" in
  dev|prod|both) ;;
  *)
    echo "usage: $0 [dev|prod|both]" >&2
    exit 1
    ;;
esac

if kind get clusters | grep -qx "$cluster"; then
  echo "Reusing kind cluster ${cluster}."
else
  kind create cluster --name "$cluster"
fi

kubectl config use-context "kind-${cluster}"
flux install

private=0
if [[ -n "${GHCR_TOKEN:-}" ]]; then
  if [[ -z "${GHCR_USERNAME:-}" ]]; then
    echo "GHCR_TOKEN is set. Set GHCR_USERNAME too (your GitHub login)."
    exit 1
  fi
  private=1
  flux create secret oci ghcr-auth \
    --namespace=flux-system \
    --url=ghcr.io \
    --username="$GHCR_USERNAME" \
    --password="$GHCR_TOKEN" \
    --export | kubectl apply -f -
  echo "Applied secret flux-system/ghcr-auth."
else
  echo "No GHCR_TOKEN. Applying the public bootstrap."
  echo "Private packages will fail to pull until you run hack/make-public.sh or re-run with a token."
fi

apply_root() {
  local env="$1"
  local dir="$root/bootstrap/${env}"
  if [[ "$private" -eq 1 ]]; then
    dir="$root/bootstrap/${env}-private"
  fi
  echo "Applying ${dir}"
  kubectl apply -k "$dir"
}

case "$target" in
  dev) apply_root dev ;;
  prod) apply_root prod ;;
  both)
    apply_root dev
    apply_root prod
    ;;
esac

cat <<'EOF'

Flux is installed and the bootstrap root is applied.
The root stays Ready after the clusters artifact exists in GHCR.

  flux get sources oci
  flux get kustomizations
  kubectl -n podinfo-dev get deploy,svc,pods

Port-forward the dev UI:

  kubectl -n podinfo-dev port-forward svc/podinfo 9898:9898

EOF
