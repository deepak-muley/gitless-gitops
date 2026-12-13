# Experiment

Two loops. The first needs Flux CLI, Docker, and a GHCR login. The second adds a cluster. Use kind, or any cluster that already runs Flux. This sample creates a namespace and a deployment. Keep it on a lab cluster.

## Tools

- [Flux CLI](https://fluxcd.io/flux/installation/) 2.7 or newer (`OCIRepository` is `source.toolkit.fluxcd.io/v1`). This lab was checked with 2.7.5, and CI installs that CLI.
- Docker, logged in to `ghcr.io`
- For the cluster loop: [kind](https://kind.sigs.k8s.io/) and kubectl, or kubectl pointed at an existing Flux install
- A GitHub personal access token with `write:packages` for the push, and `read:packages` if the package stays private

Check the [Flux Kubernetes compatibility table](https://fluxcd.io/flux/installation/#kubernetes-compatibility) if `flux install` refuses the node version. A current kind image is the right default.

## 1. Push from your laptop

```bash
echo "$GHCR_TOKEN" | docker login ghcr.io -u "$GHCR_USERNAME" --password-stdin
make push-dev
```

`make push-dev` builds every kustomize package, pushes `apps/podinfo` tagged with the git SHA and `dev`, then pushes `clusters` tagged with the SHA and `latest`. The script prints the login hint because `flux` reads `~/.docker/config.json` and the Docker credential helper. There is no separate Flux login.

If this directory is not a git checkout yet, the revision annotation is `local@sha1:0000…` and the immutable tag is `local`. Commit first when you want the annotation to name a real commit. The format Flux expects is `<name>@sha1:<40-hex-chars>`.

## 2. Pull the artifact back

This is the whole idea, without a cluster:

```bash
flux pull artifact oci://ghcr.io/deepak-muley/gitless-gitops/apps/podinfo:dev --output ./_pulled
find _pulled -type f
```

`_pulled/` is gitignored. You should see `base/` and `overlays/`. That tree is what `Kustomization` path `./overlays/dev` builds.

`flux list artifacts oci://ghcr.io/deepak-muley/gitless-gitops/apps/podinfo` shows the tags.

## 3. Make the packages public

GHCR creates packages as private. A cluster pull then returns 401 until you either publish them or give Flux a secret.

```bash
make public
```

That calls the GitHub API for `gitless-gitops/apps/podinfo` and `gitless-gitops/clusters`. `gh` must be logged in as the owner. The UI path is in [07-ghcr.md](07-ghcr.md).

Anonymous pull check:

```bash
flux pull artifact oci://ghcr.io/deepak-muley/gitless-gitops/apps/podinfo:dev --output ./_pulled
```

Run that in a shell that is not logged in to `ghcr.io` (or after `docker logout ghcr.io`) if you want to be sure the package is actually public.

## 4. Install Flux and apply the root

Kind:

```bash
make kind
```

`hack/kind-up.sh` creates a cluster named `gitless-gitops` if it is missing, runs `flux install`, and applies `bootstrap/dev`. If `GHCR_TOKEN` and `GHCR_USERNAME` are set, it writes secret `flux-system/ghcr-auth` and applies `bootstrap/dev-private` instead.

Existing Flux cluster (skip `flux install`):

```bash
kubectl apply -k bootstrap/dev
```

Use a context you mean to experiment on. The root creates `podinfo-dev` when the artifacts exist.

## 5. Watch the two sources

```bash
flux get sources oci
flux get kustomizations
kubectl -n podinfo-dev get deploy,svc,pods
```

You want:

| Object | Ready means |
| --- | --- |
| `ocirepository/cluster-dev` | `clusters:latest` was pulled |
| `kustomization/cluster-dev` | `OCIRepository/podinfo-dev` and `Kustomization/podinfo-dev` exist |
| `ocirepository/podinfo-dev` | `apps/podinfo:dev` was pulled |
| `kustomization/podinfo-dev` | Deployment `podinfo` in `podinfo-dev` is available |

```bash
kubectl -n flux-system describe ocirepository podinfo-dev
```

The artifact metadata should include this repo's URL and the git revision you pushed.

Open the UI:

```bash
kubectl -n podinfo-dev port-forward svc/podinfo 9898:9898
```

The page is blue and says `gitless dev`.

## 6. Change the manifest and publish again

Edit the message in `apps/podinfo/overlays/dev/color-patch.yaml`. Then:

```bash
make push-dev
flux get sources oci
kubectl -n flux-system get ocirepository podinfo-dev
kubectl -n podinfo-dev rollout status deploy/podinfo
```

Within about a minute the dev `OCIRepository` stores a new digest and the deployment rolls. Refresh the port-forward page. The cluster did not fetch git.

`flux reconcile source oci podinfo-dev -n flux-system` forces the poll if you do not want to wait out the interval.

## If something stays not ready

| Symptom | What to check |
| --- | --- |
| `401 Unauthorized` or `denied` | Package is still private, or `secretRef` points at a missing or wrong `ghcr-auth`. See [07-ghcr.md](07-ghcr.md). |
| `cluster-dev` ready, `podinfo-dev` missing | `clusters:latest` does not contain `clusters/dev`, or the root path is not `./dev`. `flux pull` the clusters artifact and look. |
| `podinfo-dev` source ready, kustomization failing | `kubectl -n flux-system describe kustomization podinfo-dev` and `kubectl -n podinfo-dev describe pod`. Image pull and the readiness probe `/readyz` on port 9898 are the usual causes. |
| Tag did not move | `flux list artifacts oci://ghcr.io/deepak-muley/gitless-gitops/apps/podinfo`. A push that failed still leaves the old `dev` tag in place. |
| You applied this on a shared cluster | Delete the roots: `kubectl delete -k bootstrap/dev` and `kubectl delete -k bootstrap/prod`. Prune on those kustomizations removes the namespaces they created. |

## Prod on the same cluster

`make push-prod` creates tag `prod`. Then:

```bash
bash hack/kind-up.sh prod
```

or, on a cluster that already has the dev root:

```bash
kubectl apply -k bootstrap/prod
```

Namespace `podinfo-prod` runs two replicas and an orange UI message, `gitless prod`. Dev is unchanged. Promotion details are in [04-promotion.md](04-promotion.md).
