# Gitless GitOps

The cluster reads desired state from a container registry. This git repository is where you edit YAML and where CI publishes it. Flux never clones the git remote.

Two OCI artifacts on GitHub Container Registry carry the lab:

| Artifact | Tag that moves | What is inside |
| --- | --- | --- |
| `ghcr.io/deepak-muley/gitless-gitops/apps/podinfo` | `dev`, `prod`, and a commit SHA | Kustomize tree for a small [podinfo](https://github.com/stefanprodan/podinfo) deploy |
| `ghcr.io/deepak-muley/gitless-gitops/clusters` | `latest` and a commit SHA | The Flux `OCIRepository` and `Kustomization` objects that point at the app artifact |

```mermaid
flowchart TD
  git["This git repo: authoring"] --> ci["GitHub Actions or hack/push.sh"]
  ci --> app["GHCR apps/podinfo:dev"]
  ci --> cluster["GHCR clusters:latest"]
  kubectl["kubectl apply once: bootstrap/"] --> root["Flux OCIRepository cluster-dev"]
  root --> cluster
  root --> appcr["Flux OCIRepository podinfo-dev"]
  appcr --> app
  appcr --> ns["Namespace podinfo-dev"]
```

After the one-time bootstrap, a deploy is a new artifact digest. Moving the `dev` tag is the rollout. Moving the `prod` tag is the promotion.

## Start here

| You want to | Read |
| --- | --- |
| Understand the term | [docs/01-what-gitless-means.md](docs/01-what-gitless-means.md) |
| See how the two artifacts fit | [docs/02-architecture.md](docs/02-architecture.md) |
| Run it on kind, or on a Flux cluster you already have | [docs/03-experiment-on-kind.md](docs/03-experiment-on-kind.md) |
| Promote dev to prod | [docs/04-promotion.md](docs/04-promotion.md) |
| Sign artifacts and make Flux verify them | [docs/05-signing.md](docs/05-signing.md) |
| Compare this with a GitRepository | [docs/06-classic-gitops.md](docs/06-classic-gitops.md) |
| Log in, push, and make the packages public | [docs/07-ghcr.md](docs/07-ghcr.md) |
| Publish a standalone article | [blog/gitless-gitops.md](blog/gitless-gitops.md) |
| Record the three short videos | [videos/README.md](videos/README.md) |

## Layout

```text
apps/podinfo/          sample workload, pushed as the app artifact
clusters/              Flux objects, pushed as the cluster artifact
bootstrap/             applied once with kubectl; not pushed
examples/helm-oci/     optional: a Helm chart that already lives in GHCR
examples/verify/       optional: keyless cosign verification
hack/                  push, kind, validate, make packages public
.github/workflows/     validate on pull requests; publish on main and on vX.Y.Z tags
```

## First session

Install the [Flux CLI](https://fluxcd.io/flux/installation/), Docker, and either kind or an existing Flux cluster. Then:

```bash
echo "$GHCR_TOKEN" | docker login ghcr.io -u "$GHCR_USERNAME" --password-stdin
make push-dev
bash hack/make-public.sh
make kind
flux get sources oci
flux get kustomizations
kubectl -n podinfo-dev port-forward svc/podinfo 9898:9898
```

`GHCR_TOKEN` is a GitHub personal access token with `write:packages`. Pulls work without a cluster secret once the two packages are public. Details and the private-package path are in [docs/07-ghcr.md](docs/07-ghcr.md).

Change `apps/podinfo/overlays/dev/color-patch.yaml`, run `make push-dev` again, and watch Flux roll the deployment when the `dev` tag points at a new digest.

## What CI publishes

Pushing `main` tags the app artifact `dev` and refreshes `clusters:latest`. Pushing a `vX.Y.Z` git tag also tags the app artifact with that version and with `prod`. Both paths sign the digest with keyless cosign. Verification in the cluster stays off until you opt in with [examples/verify](examples/verify).
