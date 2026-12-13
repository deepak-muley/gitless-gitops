---
title: Gitless GitOps means the cluster reads the registry
description: Flux can pull Kubernetes manifests from GHCR as OCI artifacts. Git stays the authoring repo. A small public lab you can push, tag, and watch roll out.
date: 2026-12-13
tags: gitops, flux, kubernetes, oci, ghcr
---

# Gitless GitOps means the cluster reads the registry

GitOps, in the form most clusters run today, means Flux clones a git repository and applies a path from that clone. Gitless GitOps means Flux pulls a tarball of the same kind of YAML from a container registry. The git repository is still where you edit and review. The cluster never clones it.

I published a lab that does only that: [deepak-muley/gitless-gitops](https://github.com/deepak-muley/gitless-gitops). The registry is GitHub Container Registry for that repository. This post is the map. The repo is the thing you run.

## The picture

```mermaid
flowchart TD
  git["Git repo: edit and review YAML"] --> ci["CI: flux push artifact"]
  ci --> app["GHCR apps/podinfo:dev"]
  ci --> cluster["GHCR clusters:latest"]
  once["kubectl apply once"] --> root["Flux watches clusters:latest"]
  root --> sub["Flux watches apps/podinfo:dev"]
  sub --> app
  sub --> pods["Namespace podinfo-dev"]
```

Two artifacts, because two different things change.

The **app artifact** is the workload. In the lab it is a Deployment and Service for [podinfo](https://github.com/stefanprodan/podinfo), plus a dev overlay and a prod overlay. CI pushes it to `oci://ghcr.io/deepak-muley/gitless-gitops/apps/podinfo`. The `dev` tag moves on every push to `main`. The `prod` tag moves when you publish a `vX.Y.Z` git tag, or when you retag by hand.

The **cluster artifact** is the subscription. It holds the Flux `OCIRepository` and `Kustomization` that say "follow tag `dev` and build `./overlays/dev`". It lives at `oci://ghcr.io/deepak-muley/gitless-gitops/clusters`, tag `latest`. You publish it when you want the cluster to watch something else: a different tag, a digest pin, a new path.

A third manifest is not an artifact. `bootstrap/` is applied once with kubectl. It points Flux at `clusters:latest`. `flux install` puts the controllers on the cluster. You skip `flux bootstrap git`, because that command's job is to commit a `GitRepository` back into git.

After that, a deploy is a new digest behind a tag you already told Flux to follow.

## What Flux is actually pulling

`flux push artifact` packs a directory into an OCI object. The content type is `application/vnd.cncf.flux.content.v1.tar+gzip`. GHCR stores it beside ordinary images. Flux `source-controller` polls the tag, and when the digest changes it unpacks the tar. `kustomize-controller` builds the path inside that tar and applies it. `prune: true` deletes objects that disappeared from the tar.

The tag is mutable. The digest is not. Flux records both on the `OCIRepository` status, along with two annotations the push command stamps on the artifact:

- `org.opencontainers.image.source`, the git URL
- `org.opencontainers.image.revision`, `<branch-or-tag>@sha1:<commit>`

`kubectl describe ocirepository` shows them. You can still answer "which commit is this?" without giving the cluster a deploy key.

The podinfo container image in the Deployment is a normal image, `ghcr.io/stefanprodan/podinfo:6.7.1`. It is a different object from the manifest artifact. Gitless, in this lab, is about the YAML.

## Why bother

Generated manifests are the usual reason. The git repo holds CUE, jsonnet, Helm, or kustomize overlays. CI runs the generator and publishes the YAML that should be applied. The cluster pulls that output. Git credentials stay in CI.

The registry is also a place you may already know how to lock down. The same docker config secret that pulls images can pull manifests. Cosign can sign the digest, and Flux can refuse to unpack a digest that does not verify. Promotion can be `flux tag artifact … --tag prod` on a digest you have already watched in dev, with no second copy of the files.

A git outage does not erase the digest the registry is still serving. The next release waits on the registry, not on a clone.

## What I run in the lab

Dev and prod are two namespaces on one cluster, so you can see both.

| | dev | prod |
| --- | --- | --- |
| Tag | `dev` | `prod` |
| Path inside the artifact | `overlays/dev` | `overlays/prod` |
| Namespace | `podinfo-dev` | `podinfo-prod` |
| Replicas | 1 | 2 |
| UI | blue, "gitless dev" | orange, "gitless prod" |

Pushing `main` moves `dev` only. Pushing a git tag `v0.1.0` signs the digest and moves `prod` and `v0.1.0`. The workflow is `.github/workflows/publish.yaml`. The same script, `hack/push.sh`, runs on a laptop after `docker login ghcr.io`.

GHCR packages start private. The lab includes `make public` because an anonymous Flux pull returns 401 until `gitless-gitops/apps/podinfo` and `gitless-gitops/clusters` are public. A private package works too: a `ghcr-auth` secret in `flux-system`, and the private bootstrap, which adds `secretRef` to both the root pull and the app pull. One secret on the root is not enough. The second pull is a different `OCIRepository`.

## A rollout, end to end

```bash
echo "$GHCR_TOKEN" | docker login ghcr.io -u "$GHCR_USERNAME" --password-stdin
make push-dev
make public
make kind
kubectl -n podinfo-dev port-forward svc/podinfo 9898:9898
```

Edit the message in `apps/podinfo/overlays/dev/color-patch.yaml`, run `make push-dev` again, and refresh the page after the `dev` digest changes. The cluster did not fetch GitHub.

You can stop before kind. `flux pull artifact oci://ghcr.io/deepak-muley/gitless-gitops/apps/podinfo:dev --output ./_pulled` writes the tarball back to disk. If that tree looks like the overlay you pushed, the registry half of the design is working.

## If you already run Flux

The `Kustomization` does not change its job. `sourceRef.kind` becomes `OCIRepository`, and `path` becomes a directory inside the artifact (`./overlays/dev`) rather than a directory in a git clone (`./apps/podinfo/overlays/dev`).

Clusters that already run Flux, including NKP clusters, can take the app artifact without a new install. Apply the bootstrap on a lab cluster. A pattern I want room for later is mixed: platform objects stay in a git repo, and application desired state arrives as OCI. This lab takes the extra step of putting the subscription in an artifact too, so the only kubectl apply is the first pointer.

## Signing, when you want it

The GitHub Actions workflow keyless-signs each digest with cosign. Verification in the cluster is off by default, so a laptop push still works. `examples/verify` is the `OCIRepository` with `spec.verify.provider: cosign` and a GitHub Actions OIDC identity for the `main` workflow. Turn it on after CI has published a signed `dev` tag. An unsigned push then fails closed, and the previous verified digest stays applied.

Signatures from a `vX.Y.Z` tag have a different OIDC subject (`@refs/tags/…`). Prod needs its own match if you verify that tag too.

## Where to go next

The repo docs walk the same design as a lab: architecture, the kind session, promotion, signing, and the GHCR package names. Three recording scripts live in `videos/` for a short public series. The Flux reference I kept open while writing this is the [OCI artifacts cheatsheet](https://fluxcd.io/flux/cheatsheets/oci-artifacts/).
