# Bootstrap

Apply one of these directories once per cluster. They are not inside the OCI artifact. They are the pointer that tells Flux which artifact to pull.

| Directory | When |
| --- | --- |
| `dev/` | Public package. Kind, or any Flux cluster that can pull GHCR anonymously. |
| `dev-private/` | Same dev root, plus `secretRef: ghcr-auth` on the root and on `podinfo-dev`. |
| `prod/` and `prod-private/` | Same idea for the prod tag and the `podinfo-prod` namespace. |

`hack/kind-up.sh` picks the public or private directory from whether `GHCR_TOKEN` is set. Create the secret before the private root:

```bash
flux create secret oci ghcr-auth \
  --namespace=flux-system \
  --url=ghcr.io \
  --username="$GHCR_USERNAME" \
  --password="$GHCR_TOKEN"
```

On a cluster that already runs Flux, skip `flux install` and apply the same directory. This creates a `podinfo-dev` namespace and a deployment. Use a lab cluster.
