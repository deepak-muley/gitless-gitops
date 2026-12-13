# App artifact

This directory is the body of `oci://ghcr.io/deepak-muley/gitless-gitops/apps/podinfo`.

`hack/push.sh` packs the whole tree. Flux then builds one overlay:

| Cluster artifact | Kustomize path | Namespace |
| --- | --- | --- |
| `clusters/dev` | `./overlays/dev` | `podinfo-dev` |
| `clusters/prod` | `./overlays/prod` | `podinfo-prod` |

The podinfo container image is a normal image, `ghcr.io/stefanprodan/podinfo:6.7.1`. It is a different OCI object from this manifest artifact. Gitless GitOps here is about the YAML, not about building that image.

Edit `overlays/dev/color-patch.yaml`, run `make push-dev`, and the `dev` tag moves to a new digest.
