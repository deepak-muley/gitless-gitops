# Video 3 — Promote with a tag, then verify the signature

**Title:** Promote with a tag, then verify the signature

**Description:**

Move the same manifest artifact from the `dev` tag to the `prod` tag and watch a second namespace come up. Then look at how GitHub Actions keyless-signs the digest, and what Flux checks before it will unpack it. Lab: https://github.com/deepak-muley/gitless-gitops

**Chapters:**

- 0:00 Dev and prod are tags
- 1:20 Publish prod
- 3:30 Two namespaces
- 5:00 What CI signs
- 6:30 Verification fails closed

## Setup

- The kind cluster from video 2, with dev already Ready. If you are recording this alone, run `make push-dev` and `make kind` first.
- `docker login` already done, token off screen.
- Do not flip verification on until the last chapter, and only if a signed `dev` tag from GitHub Actions exists. If you have not pushed `main` yet, record the signing chapter as a read of the workflow and `examples/verify/podinfo.yaml`, and say the fail-closed demo waits on that signed tag. A forged failure is worse than a short chapter.

## Shot list

**0:00** Side by side, `clusters/dev/podinfo.yaml` and `clusters/prod/podinfo.yaml`. Say: "Same artifact URL. Dev follows tag `dev` and builds the dev overlay. Prod follows tag `prod` and builds the prod overlay. Promotion moves the prod tag. It does not copy the YAML into another repo."

**1:20** Say: "I am publishing the current tree as prod. The script tags the digest `prod`."

```bash
make push-prod
flux list artifacts oci://ghcr.io/deepak-muley/gitless-gitops/apps/podinfo
```

Point at `dev` and `prod`. If they share a digest, say so: both tags, one tarball, two overlays inside it.

```bash
kubectl apply -k bootstrap/prod
flux reconcile source oci podinfo-prod -n flux-system
flux get kustomizations
```

**3:30**

```bash
kubectl -n podinfo-dev get deploy
kubectl -n podinfo-prod get deploy
```

Say: "Dev is one replica. Prod is two. Same artifact, different path."

Port-forward `podinfo-prod` on 9899 if 9898 is taken:

```bash
kubectl -n podinfo-prod port-forward svc/podinfo 9899:9898
```

Browser on 9899: orange, message `gitless prod`.

**5:00** Open `.github/workflows/publish.yaml`. Say: "On `main`, CI publishes and signs `dev`. On a git tag `v0.1.0`, it publishes `prod` and signs that digest. The signature is on the digest, so moving the tag does not strip it."

Show `examples/verify/podinfo.yaml`. Read the issuer and the subject. Say: "That subject is the main branch workflow. Cosign keyless uses the workflow's OIDC identity. The registry login is a separate `GITHUB_TOKEN`. A tag workflow has a different subject, so prod needs its own line before I verify it."

**6:30** Only if a signed digest is already behind `dev`. Say: "I am turning verification on. The next unpack has to match that GitHub Actions identity."

Show the copy and the push:

```bash
cp examples/verify/podinfo.yaml clusters/dev/podinfo.yaml
make push-clusters
flux reconcile source oci cluster-dev -n flux-system
kubectl -n flux-system describe ocirepository podinfo-dev
```

Pause on `SourceVerified`.

If you then move `dev` with an unsigned local `make push-dev`, show `VerificationError` and say the deployment stays on the last good digest. Put the unsigned verify file back, or leave the tree dirty and say you will restore `clusters/dev/podinfo.yaml` before the next commit. Do not end the video with a broken sample committed by accident.

If you have no signed artifact yet, end on the verify YAML and say the fail-closed run is the homework after the first green Actions publish.
