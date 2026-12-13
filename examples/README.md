# Optional samples

These are not published by `make push-dev`. Copy one into `clusters/dev` (and list it in that kustomization) when you want Flux to apply it, then `make push-clusters`.

| Directory | What it adds |
| --- | --- |
| [helm-oci](helm-oci/) | A Helm release whose chart is Stefan Prodan's public podinfo chart on GHCR. This is a Helm OCI artifact, a different media type from the manifest tarball this repo publishes. |
| [verify](verify/) | The dev `OCIRepository` with keyless cosign verification turned on. Read [docs/05-signing.md](../docs/05-signing.md) before you replace `clusters/dev/podinfo.yaml` with it. Unsigned tags will stop reconciling. |
