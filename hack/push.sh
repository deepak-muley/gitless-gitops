#!/usr/bin/env bash
# Publish this repo's manifests to GHCR as Flux OCI artifacts.
#
#   bash hack/push.sh dev|prod|clusters
#
# Login first. The password is a GitHub PAT with write:packages:
#   echo "$GHCR_TOKEN" | docker login ghcr.io -u "$GHCR_USERNAME" --password-stdin
#
# SIGN=1 signs the digest with cosign (the GitHub Actions workflow sets this).
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
target="${1:-dev}"
registry="${REGISTRY:-ghcr.io/deepak-muley/gitless-gitops}"
registry="$(printf '%s' "$registry" | tr '[:upper:]' '[:lower:]')"
source_url="${SOURCE:-https://github.com/deepak-muley/gitless-gitops}"

if ! command -v flux >/dev/null 2>&1; then
  echo "Install the Flux CLI: https://fluxcd.io/flux/installation/"
  exit 1
fi

bash "$root/hack/validate.sh"

if git -C "$root" rev-parse --verify HEAD >/dev/null 2>&1; then
  sha="$(git -C "$root" rev-parse --short=12 HEAD)"
  full="$(git -C "$root" rev-parse HEAD)"
  branch="${GITHUB_REF_NAME:-$(git -C "$root" branch --show-current || true)}"
  branch="${branch:-local}"
  revision="${branch}@sha1:${full}"
else
  sha="local"
  revision="local@sha1:0000000000000000000000000000000000000000"
fi

echo "Registry: oci://${registry}"
echo "Revision: ${revision}"
echo "Auth comes from 'docker login ghcr.io'."

push_tree() {
  local path="$1"
  local name="$2"
  shift 2
  local url="oci://${registry}/${name}"
  local tag out digest_url

  if [[ "${SIGN:-}" == "1" ]]; then
    if ! command -v cosign >/dev/null 2>&1 || ! command -v jq >/dev/null 2>&1; then
      echo "SIGN=1 needs cosign and jq on PATH."
      exit 1
    fi
    out="$(flux push artifact "${url}:${sha}" \
      --path="$path" \
      --source="$source_url" \
      --revision="$revision" \
      --output=json)"
    digest_url="$(printf '%s\n' "$out" | jq -r '.repository + "@" + .digest')"
    if [[ -z "$digest_url" || "$digest_url" == "null@null" || "$digest_url" == "@" ]]; then
      echo "flux push did not return a digest."
      printf '%s\n' "$out"
      exit 1
    fi
    cosign sign --yes "$digest_url"
    echo "signed ${digest_url}"
  else
    flux push artifact "${url}:${sha}" \
      --path="$path" \
      --source="$source_url" \
      --revision="$revision"
  fi

  for tag in "$@"; do
    if [[ "$tag" != "$sha" ]]; then
      flux tag artifact "${url}:${sha}" --tag "$tag"
    fi
  done

  echo "published ${url}:${sha}  tags: $*"
}

case "$target" in
  dev)
    push_tree "$root/apps/podinfo" "apps/podinfo" dev
    push_tree "$root/clusters" "clusters" latest
    ;;
  prod)
    prod_tags=(prod)
    if [[ "${GITHUB_REF:-}" == refs/tags/* && -n "${GITHUB_REF_NAME:-}" ]]; then
      prod_tags+=("$GITHUB_REF_NAME")
    fi
    push_tree "$root/apps/podinfo" "apps/podinfo" "${prod_tags[@]}"
    push_tree "$root/clusters" "clusters" latest
    ;;
  clusters)
    push_tree "$root/clusters" "clusters" latest
    ;;
  *)
    echo "usage: $0 dev|prod|clusters" >&2
    exit 1
    ;;
esac

cat <<EOF

Pull a copy back without a cluster:

  flux pull artifact oci://${registry}/apps/podinfo:dev --output ./_pulled

EOF
