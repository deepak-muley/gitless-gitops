# GHCR for this repo

OCI URLs, login, and visibility. The host is GitHub Container Registry for [deepak-muley/gitless-gitops](https://github.com/deepak-muley/gitless-gitops).

## Package names

GHCR lowercases the path. GitHub links a package to this repo when the workflow in the repo pushes it and the path starts with the repository name.

| Flux URL | GitHub package name |
| --- | --- |
| `oci://ghcr.io/deepak-muley/gitless-gitops/apps/podinfo` | `gitless-gitops/apps/podinfo` |
| `oci://ghcr.io/deepak-muley/gitless-gitops/clusters` | `gitless-gitops/clusters` |

Tags used by the lab:

| Package | Tags |
| --- | --- |
| `apps/podinfo` | git SHA, `dev` on main, `prod` and `vX.Y.Z` on a release tag |
| `clusters` | git SHA and `latest` |

The tag is not part of `spec.url`. It goes in `spec.ref.tag`. A digest pin goes in `spec.ref.digest` and replaces the tag.

## Login from a laptop

Create a classic personal access token with `write:packages`. Add `read:packages` if you will pull private packages. `delete:packages` is only needed when you want to clean up.

```bash
echo "$GHCR_TOKEN" | docker login ghcr.io -u "$GHCR_USERNAME" --password-stdin
make push-dev
```

`GHCR_USERNAME` is your GitHub login. `flux push artifact` and `flux tag artifact` both use that Docker config. `hack/push.sh` passes `--source` and `--revision` because current Flux CLI builds refuse a push without them.

List what you pushed:

```bash
flux list artifacts oci://ghcr.io/deepak-muley/gitless-gitops/apps/podinfo
gh api 'user/packages?package_type=container' --jq '.[] | {name,visibility}'
```

## Make them public

New packages are private. Flux gets a 401 on an anonymous pull until visibility changes.

```bash
make public
```

`hack/make-public.sh` runs, for each package:

```bash
gh api --method PUT \
  /user/packages/container/gitless-gitops%2Fapps%2Fpodinfo/visibility \
  -f visibility=public
```

The slash in the package name is `%2F`. `gh` must be logged in as `deepak-muley`. If the API says the package does not exist, push once and retry.

UI, when you would rather click: open the package from the repo's Packages sidebar, or from https://github.com/users/deepak-muley/packages , then Package settings, Change visibility, Public. Do that for both packages. Also connect the package to this repository if GitHub did not link it automatically, so the repo page shows it.

The publish workflow tries the same API with `GITHUB_TOKEN` and is marked `continue-on-error`. That token often cannot change visibility. The reliable step is `make public` on your laptop, once per package.

## Private packages on the cluster

Leave visibility private and give `source-controller` a docker config.

```bash
flux create secret oci ghcr-auth \
  --namespace=flux-system \
  --url=ghcr.io \
  --username="$GHCR_USERNAME" \
  --password="$GHCR_TOKEN"
kubectl apply -k bootstrap/dev-private
```

The token needs `read:packages`. The private root sets `secretRef` on `OCIRepository/cluster-dev`, and it patches `secretRef` onto `OCIRepository/podinfo-dev` when that object is applied. Both pulls need the secret. A secret only on the root still leaves the app pull unauthorized.

`hack/kind-up.sh` does this when `GHCR_TOKEN` and `GHCR_USERNAME` are both set.

The workload image `ghcr.io/stefanprodan/podinfo` is a public upstream image. It does not use `ghcr-auth`.

## What GitHub Actions uses

The workflow logs in with `github.actor` and `secrets.GITHUB_TOKEN`, and it requests `packages: write`. The first successful run on `main` creates the packages. They stay private until the visibility step above works.

`REGISTRY` is `ghcr.io/${{ github.repository }}`, lowercased by `hack/push.sh`.

## Errors you will actually see

| Message | Fix |
| --- | --- |
| `unauthorized` during `flux push` | `docker login ghcr.io` again. The token needs `write:packages`, and the path must start with `gitless-gitops/`. |
| `denied` or `401` on the `OCIRepository` | Make the package public, or apply the private bootstrap and the secret. `kubectl -n flux-system describe ocirepository podinfo-dev` prints the registry error. |
| `manifest unknown` for tag `prod` | `make push-prod` has not run, and no `vX.Y.Z` tag has been pushed. Dev can be healthy while prod is not. |
| Package name differs from this doc | `gh api 'user/packages?package_type=container' --jq '.[].name'` shows the name GitHub stored. The Flux URL is `oci://ghcr.io/deepak-muley/<that-name>`. |
| Visibility API returns 404 | Push so the package exists, then encode slashes as `%2F`. |
| Visibility API returns 403 from Actions | Expected for `GITHUB_TOKEN`. Run `make public` locally. |

Official Flux write-up of the same push and pull commands: https://fluxcd.io/flux/cheatsheets/oci-artifacts/
