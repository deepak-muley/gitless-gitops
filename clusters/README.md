# Cluster artifact

This directory is the body of `oci://ghcr.io/deepak-muley/gitless-gitops/clusters`.

Flux on the cluster does not apply this tree because it lives in git. It applies the copy it pulled from GHCR. `bootstrap/` is the one object that points Flux at `clusters:latest`.

| Path inside the artifact | Creates | App tag it follows |
| --- | --- | --- |
| `./dev` | `OCIRepository/podinfo-dev` and `Kustomization/podinfo-dev` | `apps/podinfo:dev` |
| `./prod` | `OCIRepository/podinfo-prod` and `Kustomization/podinfo-prod` | `apps/podinfo:prod` |

Dev and prod can run on one cluster. They use different namespaces and different Flux object names.

A change to these files is a change to *what Flux is watching*. Publish it with `make push-clusters` or with `make push-dev`, which republishes this tree as `clusters:latest`. A change to the workload YAML is only an app-tag move; these files stay as they are.
