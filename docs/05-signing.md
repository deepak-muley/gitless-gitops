# Signing

Flux can refuse an artifact whose cosign signature does not verify. This repo signs in GitHub Actions and leaves verification off until you opt in, so a laptop push with `make push-dev` still rolls out.

## What CI does

On a push to `main` or a `v*.*.*` tag, `.github/workflows/publish.yaml`:

1. Logs in to GHCR with `GITHUB_TOKEN`.
2. Runs `hack/push.sh` with `SIGN=1`.
3. `flux push artifact --output=json` prints the digest.
4. `cosign sign --yes` keyless-signs that digest using the workflow's OIDC token.

The signature is on the digest. Moving the `dev` or `prod` tag afterward still verifies, because verification follows the tag to the digest.

Keyless signing writes to the public Sigstore Rekor log. The repo is meant to be public, and the signed object is the manifest tarball. Skip `SIGN=1` when you push from a laptop and you do not want a local key or a laptop identity in that log. CI is the path that matches [examples/verify](../examples/verify).

The workflow asks for `id-token: write` so GitHub will issue the OIDC token, and `packages: write` so it can push. It installs Cosign v2.4.3. Flux 2.7 verifies those signatures. Cosign v3 writes a bundle format that needs a newer Flux, so bump the CLI and Cosign together if you move to that.

## Turn verification on

Wait until a signed `dev` tag exists. A local unsigned `make push-dev` after that moves `dev` to an unsigned digest and verification will fail closed, which is what you want, and it will also stop the lab rollout until CI publishes again.

Replace `clusters/dev/podinfo.yaml` with `examples/verify/podinfo.yaml` and publish:

```bash
cp examples/verify/podinfo.yaml clusters/dev/podinfo.yaml
make push-clusters
flux reconcile source oci cluster-dev -n flux-system
kubectl -n flux-system get ocirepository podinfo-dev -o yaml
```

A good pull has condition `SourceVerified=True`. A bad one stays `Ready=False` with reason `VerificationError`, and source-controller does not unpack the tarball.

The match in the example is:

| Field | Regular expression |
| --- | --- |
| issuer | `^https://token\.actions\.githubusercontent\.com$` |
| subject | `^https://github\.com/deepak-muley/gitless-gitops/\.github/workflows/publish\.yaml@refs/heads/main$` |

That subject is the `main` branch workflow. A prod artifact signed from a git tag has a subject ending in `@refs/tags/vX.Y.Z`. Add a second `matchOIDCIdentity` entry before you verify prod, or prod verification will reject a signature that is valid and simply from the tag workflow.

Keyless verification in Flux is experimental. The cluster must reach Fulcio and the public Rekor instance. Custom Fulcio roots and a private Rekor are a different setup; the Flux OCI verification docs are the reference: https://fluxcd.io/flux/components/source/ocirepositories/

## Key pair instead of keyless

For a registry you do not want to check against GitHub OIDC:

```bash
cosign generate-key-pair
kubectl -n flux-system create secret generic cosign-pub --from-file=cosign.pub=cosign.pub
cosign sign --key cosign.key ghcr.io/deepak-muley/gitless-gitops/apps/podinfo@sha256:DIGEST
```

Point `spec.verify` at that secret and drop `matchOIDCIdentity`:

```yaml
spec:
  verify:
    provider: cosign
    secretRef:
      name: cosign-pub
```

Keep `cosign.key` off the cluster and out of git. `.gitignore` already ignores `cosign.key` and `cosign.pub`.

## See a failure on purpose

Move `dev` to a digest you signed with a different identity, or push unsigned from the laptop after verification is on. `kubectl -n flux-system describe ocirepository podinfo-dev` should say the signature did not verify, and the deployment should stay on the last digest that did.
