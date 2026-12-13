# Classic GitOps beside this

Classic Flux GitOps stores a `GitRepository` on the cluster. `source-controller` clones that repo. A `Kustomization` builds a path in the clone. `flux bootstrap git` writes those objects back into the repo so the install is itself reconciled from git.

This lab uses the same `Kustomization`. The source kind changes.

Classic:

```yaml
apiVersion: source.toolkit.fluxcd.io/v1
kind: GitRepository
metadata:
  name: flux-system
  namespace: flux-system
spec:
  interval: 1m
  url: https://github.com/deepak-muley/gitless-gitops
  ref:
    branch: main
---
apiVersion: kustomize.toolkit.fluxcd.io/v1
kind: Kustomization
metadata:
  name: podinfo-dev
  namespace: flux-system
spec:
  interval: 1m
  prune: true
  sourceRef:
    kind: GitRepository
    name: flux-system
  path: ./apps/podinfo/overlays/dev
```

Gitless, which is what `clusters/dev/podinfo.yaml` already is:

```yaml
apiVersion: source.toolkit.fluxcd.io/v1
kind: OCIRepository
metadata:
  name: podinfo-dev
  namespace: flux-system
spec:
  interval: 1m
  url: oci://ghcr.io/deepak-muley/gitless-gitops/apps/podinfo
  ref:
    tag: dev
---
apiVersion: kustomize.toolkit.fluxcd.io/v1
kind: Kustomization
metadata:
  name: podinfo-dev
  namespace: flux-system
spec:
  interval: 1m
  prune: true
  sourceRef:
    kind: OCIRepository
    name: podinfo-dev
  path: ./overlays/dev
```

The path is inside the artifact, so it is `./overlays/dev` and not `./apps/podinfo/overlays/dev`. The extra directory prefix was only there because the git repo root was the clone root.

## What you gain and what you give up

The cluster no longer needs git credentials for this workload. CI can run generators and publish the YAML it actually wants applied. Cosign verifies the digest before unpack. Promotion is a tag move, which you can do without another commit, or a digest pin, which is a commit in `clusters/`.

Git history of the applied YAML is the history of published digests, not `git log` of the cluster clone. `flux push` copies the git SHA into an OCI annotation so you can still walk back to a commit. The registry becomes a system you operate: retention, visibility, and the token that can move `prod`.

## A cluster that already runs Flux

NKP and Kommander clusters already run Flux. You do not reinstall it to try this. On a lab cluster, apply `bootstrap/dev` (public package) or `bootstrap/dev-private` (after creating `ghcr-auth`). The new objects are `cluster-dev`, then `podinfo-dev`. They sit next to whatever `GitRepository` that cluster already reconciles.

Do that on a lab cluster. The bootstrap creates namespace `podinfo-dev` and a deployment.

A common production shape is mixed: the platform `GitRepository` still carries cluster admin objects, and application desired state arrives as OCI artifacts. The app `Kustomization` looks like the gitless sample. The platform repo is the thin git root. This repository is the app side of that shape, taken one step further so the subscription itself is also an artifact. You can stop at the app artifact and keep `clusters/dev/podinfo.yaml` in an existing git repo if you want the smaller change first.

## Commands you stop using for this workload

`flux bootstrap git` writes a git deploy key and a `GitRepository`. For a cluster that should only pull these artifacts, use `flux install` and apply `bootstrap/`. Alerts, receivers, and `flux trace` work with `OCIRepository` the same way they work with `GitRepository`. The OCI cheatsheet shows an `Alert` whose `eventSources` include the `OCIRepository` and the `Kustomization`: https://fluxcd.io/flux/cheatsheets/oci-artifacts/
