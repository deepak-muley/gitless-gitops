# What gitless means

Gitless GitOps means the cluster's source of truth is an OCI artifact in a container registry. Flux pulls a tarball of Kubernetes manifests the same way a kubelet pulls an image. This repository stays the place where you edit those manifests. Continuous integration publishes them with `flux push artifact`.

The word names the cluster's read path. People still review pull requests in git. The cluster does not need a deploy key, a GitHub app, or a clone of this repo.

## The loop

1. You change YAML under `apps/podinfo/` or `clusters/`.
2. CI, or `hack/push.sh` on your laptop, packs that directory into an OCI artifact and pushes it to `ghcr.io/deepak-muley/gitless-gitops/...`.
3. The artifact gets an immutable digest. A mutable tag (`dev`, `prod`, `latest`) is moved to that digest.
4. Flux `source-controller` polls the tag, sees a new digest, and stores the tarball.
5. Flux `kustomize-controller` builds the path inside the tarball and applies it. `prune: true` deletes objects you removed from the artifact.

A digest that did not change is a no-op. The rollout is the tag move.

## Two artifacts, on purpose

| Artifact | OCI URL | Tag a cluster follows | Contents |
| --- | --- | --- | --- |
| App | `oci://ghcr.io/deepak-muley/gitless-gitops/apps/podinfo` | `dev` or `prod` | Deployment, Service, Namespace, overlays |
| Cluster | `oci://ghcr.io/deepak-muley/gitless-gitops/clusters` | `latest` | The Flux objects that subscribe to the app artifact |

The app artifact is the workload. The cluster artifact is the subscription: which tag, which overlay path, which namespace. Editing a color is an app publish. Editing the subscription (for example, switching prod from tag `prod` to a semver range) is a cluster publish.

There is a third, smaller manifest that is not an artifact: `bootstrap/`. You apply it once with kubectl. It is the `OCIRepository` named `cluster-dev` (or `cluster-prod`) plus a `Kustomization` that builds `./dev` or `./prod` out of `clusters:latest`. After that apply, kubectl is out of the deploy path.

`flux install` is also once per cluster. It installs the controllers. `flux bootstrap git` is the command you skip, because that command exists to commit a GitRepository back into a git repo.

## Words

| Word | Meaning in this repo |
| --- | --- |
| OCI artifact | A registry object. Here it is a gzipped tar of YAML, media type `application/vnd.cncf.flux.content.v1.tar+gzip`, created by `flux push artifact`. |
| Tag | A mutable name (`dev`, `prod`, `latest`) that points at one digest. |
| Digest | The immutable `sha256:` of one push. Flux records it on `OCIRepository.status.artifact.revision`. |
| `OCIRepository` | Flux source object. The registry equivalent of `GitRepository`. |
| `Kustomization` | Flux apply object. `sourceRef.kind` is `OCIRepository`. `path` is a directory inside the tarball. |
| Revision annotation | `org.opencontainers.image.revision` and `org.opencontainers.image.source`, set by `--revision` and `--source`. `kubectl describe ocirepository` shows them, so a running deployment still points back at a git commit. |

## Why teams do this

The manifests Flux applies are often generated. Kustomize, Helm, CUE, or jsonnet run in CI. The git repo holds the generator input, and the registry holds the YAML that was actually applied. The cluster pulls that output from the same registry that already stores container images.

Registry auth is the same machinery as image pulls: a docker config secret, or a cloud identity, or a public package. Git credentials never land on the cluster. Pulls are of a single digest, which is easy to sign with cosign. A git outage does not stop a cluster from reconciling the digest it can still see, and a new release is a push to the registry.

## What you still use git for

Authoring, review, and CI all stay in [the GitHub repo](https://github.com/deepak-muley/gitless-gitops). The workflow in `.github/workflows/publish.yaml` is the publisher. Running `hack/push.sh` from a laptop is the same publisher, which is useful while you are learning the moving parts before the workflow exists on GitHub.

## Related, and different: Helm charts in OCI

A Helm chart stored at `oci://ghcr.io/stefanprodan/charts/podinfo` is also an OCI artifact, with a Helm media type. Flux can install it with a `HelmRelease`. That feature is older and narrower than gitless GitOps. The chart is one package. The manifests-as-tarball model can carry any YAML, including the `OCIRepository` and `HelmRelease` objects themselves. Both are in this repo: the main lab is the tarball, and [examples/helm-oci](../examples/helm-oci) is the chart.
