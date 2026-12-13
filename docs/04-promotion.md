# Promotion

Dev and prod subscribe to different tags of one app artifact.

| Environment | App tag | Overlay path | Namespace | Replicas | UI message |
| --- | --- | --- | --- | --- | --- |
| dev | `dev` | `./overlays/dev` | `podinfo-dev` | 1 | `gitless dev` |
| prod | `prod` | `./overlays/prod` | `podinfo-prod` | 2 | `gitless prod` |

The cluster artifact at `clusters:latest` holds both subscriptions. Promoting is moving the `prod` tag to a digest you already trust. It is not a second copy of the YAML.

## By hand

Publish whatever is in the working tree as prod:

```bash
make push-prod
```

That tags `apps/podinfo` with the current git SHA and with `prod`, and refreshes `clusters:latest`.

Move an existing dev digest to prod without rebuilding, once you know the dev tag's digest:

```bash
flux tag artifact oci://ghcr.io/deepak-muley/gitless-gitops/apps/podinfo:dev --tag prod
```

`flux tag artifact` moves a tag. It does not rebuild the tarball. Prod's overlay path is still `./overlays/prod`, so the same tarball yields the prod namespace, two replicas, and the prod message. Dev and prod overlays both live in every app artifact this repo pushes.

Watch prod pick it up:

```bash
flux reconcile source oci podinfo-prod -n flux-system
flux get kustomizations
kubectl -n podinfo-prod get deploy podinfo
```

The prod `OCIRepository` interval is five minutes. The reconcile command skips the wait.

## By git tag

`.github/workflows/publish.yaml` does the same publish when you push a semver tag:

```bash
git tag v0.1.0
git push origin v0.1.0
```

The workflow runs `hack/push.sh prod` on `refs/tags/v*`. The script adds the git tag name as a third OCI tag, so the artifact is tagged `v0.1.0` and `prod`. Keyless cosign signs the digest. The workflow subject for a tag is `@refs/tags/v0.1.0`, which matters when you turn verification on. See [05-signing.md](05-signing.md).

Pushing `main` only moves `dev`. It does not move `prod`.

## Pin prod to a digest

A tag can still move. To pin prod, set `spec.ref.digest` on `OCIRepository/podinfo-prod` and delete `spec.ref.tag`. Publish that change with `make push-clusters`. Flux then reconciles that digest only. The next promotion is a commit that changes the digest, a push of `clusters:latest`, and a reviewable diff. Many teams keep `dev` on a moving tag and pin `prod` this way.

## Semver

The same `OCIRepository` field can follow a range instead of a tag:

```yaml
spec:
  ref:
    semver: ">=0.1.0"
```

Flux picks the newest matching tag. That only works after you have pushed version tags such as `v0.1.0`. The range belongs in `clusters/prod/podinfo.yaml`, and it takes effect after `make push-clusters`.

## What does not promote

Changing `color-patch.yaml` locally does nothing until an artifact tag moves. Applying the overlay with kubectl bypasses the loop; the next Flux reconcile with `prune: true` will put back whatever is in the artifact. The experiment is the push.
