# Video 1 — Gitless GitOps in five minutes

**Title:** Gitless GitOps in five minutes

**Description:**

Flux can apply Kubernetes YAML pulled from a container registry. This video is the picture: git for authoring, GHCR for the artifact the cluster reads, one kubectl apply to point Flux at the registry. Lab: https://github.com/deepak-muley/gitless-gitops

**Chapters:**

- 0:00 The cluster reads a registry
- 0:45 Two artifacts
- 2:00 Tag versus digest
- 3:10 What still happens in git
- 4:10 Where the lab lives

## Setup

Have the README diagram on screen, or draw the same boxes: git, CI, `apps/podinfo`, `clusters`, Flux, namespace `podinfo-dev`. No cluster required for this video.

## Shot list

**0:00** Say: "Gitless means the cluster's copy of desired state is an OCI artifact. I still edit YAML in git. Flux does not clone that repo."

Show `docs/01-what-gitless-means.md` and the mermaid in the README. Point at the arrow from CI to GHCR, then from Flux back to GHCR.

**0:45** Two boxes. Say: "The app artifact is the Deployment. The cluster artifact is the Flux object that watches a tag of the app artifact. I apply one bootstrap file once, and that file only says: watch `clusters:latest`."

Open `clusters/dev/podinfo.yaml`. Highlight `url` and `ref.tag: dev`. Then `path: ./overlays/dev`.

**2:00** Say: "A tag is a name I move. A digest is the immutable push. Flux rolls out when the digest behind `dev` changes."

If you already pushed, run `flux list artifacts oci://ghcr.io/deepak-muley/gitless-gitops/apps/podinfo` and point at `dev` and the `sha256`.

**3:10** Say: "Pull requests, review, and GitHub Actions stay in git. The workflow runs `flux push artifact`. The push writes the git SHA onto the artifact as an annotation, so I can still trace a running pod back to a commit."

Show `.github/workflows/publish.yaml` at the step named "Push and sign artifacts". Do not scroll through tokens.

**4:10** Point at the repo URL and say the next video is the actual push and the podinfo page changing color. End on the README "First session" commands.
