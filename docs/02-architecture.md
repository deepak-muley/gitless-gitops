# Architecture

```mermaid
flowchart TD
  subgraph authoring [Authoring]
    apps["apps/podinfo"]
    clustersrc["clusters/dev and clusters/prod"]
  end
  subgraph registry [ghcr.io/deepak-muley/gitless-gitops]
    app["apps/podinfo tags: sha, dev, prod"]
    cl["clusters tags: sha, latest"]
  end
  subgraph once [Applied once with kubectl]
    boot["bootstrap OCIRepository cluster-dev"]
  end
  subgraph cluster [Flux in the cluster]
    rootk["Kustomization cluster-dev path ./dev"]
    src["OCIRepository podinfo-dev tag dev"]
    appk["Kustomization podinfo-dev path ./overlays/dev"]
    ns["Namespace podinfo-dev"]
  end
  apps --> app
  clustersrc --> cl
  boot --> cl
  boot --> rootk
  rootk --> src
  rootk --> appk
  src --> app
  appk --> ns
```

## App artifact

`flux push artifact oci://ghcr.io/deepak-muley/gitless-gitops/apps/podinfo:<sha> --path apps/podinfo` stores the kustomize tree. The dev subscription builds `overlays/dev`. The prod subscription builds `overlays/prod`. One artifact, two paths, so a promotion can ship the same commit to both environments and let the overlay decide replicas, namespace, and the UI message.

The container image inside the Deployment, `ghcr.io/stefanprodan/podinfo:6.7.1`, is upstream and public. This lab does not build it. Learning goals stay on the manifest artifact.

## Cluster artifact

`clusters/dev/podinfo.yaml` is a normal Flux pair:

- `OCIRepository/podinfo-dev` polls `apps/podinfo` at tag `dev` every minute.
- `Kustomization/podinfo-dev` builds `./overlays/dev`, waits until the Deployment is ready, and prunes.

`clusters/prod/podinfo.yaml` is the same pair for tag `prod`, namespace `podinfo-prod`, with a five-minute interval.

Those files reach the cluster only after they have been pushed to `clusters:latest` and the bootstrap `Kustomization` has applied path `./dev` or `./prod`. Editing them on your laptop does nothing to the cluster until that push.

## Bootstrap

`bootstrap/dev/root.yaml` is the only object you apply by hand:

- `OCIRepository/cluster-dev` polls `clusters:latest`.
- `Kustomization/cluster-dev` builds path `./dev` from that artifact.

`bootstrap/dev-private/root.yaml` adds `secretRef: ghcr-auth` on `cluster-dev`, and a JSON patch that adds the same secret to `podinfo-dev` as the root kustomization applies it. The secret is created in `flux-system` and is not stored in git. Public packages leave the secret out, which is why the public and private roots are separate files.

Prod has the same split under `bootstrap/prod` and `bootstrap/prod-private`.

## What Flux records

After a successful pull, `kubectl -n flux-system describe ocirepository podinfo-dev` shows:

- `status.artifact.revision`: the tag and the digest, such as `dev@sha256:…`
- `status.artifact.metadata.org.opencontainers.image.source`: `https://github.com/deepak-muley/gitless-gitops`
- `status.artifact.metadata.org.opencontainers.image.revision`: `<branch-or-tag>@sha1:<git sha>`

`flux trace` on the Deployment walks back through the Kustomization to that source. The git commit is provenance on the artifact. It is not the URL Flux cloned.

## Intervals in this lab

Dev polls every minute so a tag move shows up while you watch. Prod polls every five minutes. Short intervals are for the lab. A real cluster often uses something like ten minutes and relies on a webhook `Receiver` when you want the next digest immediately.

## What a push of unchanged YAML still does

`flux push artifact` stamps `org.opencontainers.image.created`. Pushing the same tree again produces a new digest. Flux will reconcile. The apply is a no-op when the objects already match. That is why `make push-dev` republishes `clusters:latest` even when you only changed the app overlay: the cluster artifact's digest changes, the Flux objects in it do not, and the meaningful rollout is the new `dev` digest on the app artifact.
