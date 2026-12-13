# Video 2 — Push a manifest artifact and watch Flux apply it

**Title:** Push a manifest artifact and watch Flux apply it

**Description:**

From a laptop: docker login to ghcr.io, `make push-dev`, pull the tarball back, install Flux on kind, and change the podinfo UI by publishing a new `dev` digest. No git clone on the cluster. Lab: https://github.com/deepak-muley/gitless-gitops

**Chapters:**

- 0:00 Push the artifact
- 1:30 Pull it back
- 2:30 Kind and the one-time bootstrap
- 4:30 Two OCIRepositories
- 6:00 Change the message and publish again

## Setup

Do this once before you hit record, so the recording is not a package-visibility debug session:

- `docker login ghcr.io` already done in the shell you will show. Clear the scrollback so the token is not above the prompt.
- Packages public (`make public`), or accept a private cluster and do not show the token.
- `make kind` can happen on camera if kind is fast on your machine. If it is slow, start it before the 2:30 chapter and cut the wait.
- A browser ready for `http://127.0.0.1:9898`.

Commands below assume the repo is the current directory.

## Shot list

**0:00** Terminal. Say: "This push packs `apps/podinfo` and sends it to GHCR. The tag `dev` will point at the new digest."

```bash
make push-dev
```

Scroll to the two `published oci://…` lines. Read the app URL and the clusters URL out loud.

**1:30** Say: "I can pull that artifact with no cluster. This is the tarball Flux will unpack."

```bash
rm -rf _pulled
flux pull artifact oci://ghcr.io/deepak-muley/gitless-gitops/apps/podinfo:dev --output ./_pulled
find _pulled -type f
```

Open `_pulled/overlays/dev/color-patch.yaml` and show `gitless dev`.

**2:30** Say: "Kind gets Flux with `flux install`, not `flux bootstrap git`. The bootstrap manifest is the only kubectl apply."

```bash
make kind
```

If the cluster already exists from the rehearsal, say so, and show `kubectl apply -k bootstrap/dev` instead of a second create.

**4:30** Say: "Two sources. `cluster-dev` pulled the subscription. `podinfo-dev` pulled the app."

```bash
flux get sources oci
flux get kustomizations
kubectl -n flux-system describe ocirepository podinfo-dev
```

Pause on `org.opencontainers.image.revision`. Say: "That is the git commit, stored on the artifact. Flux did not clone the repo to learn it."

```bash
kubectl -n podinfo-dev port-forward svc/podinfo 9898:9898
```

Browser: blue page, message `gitless dev`.

**6:00** Edit `apps/podinfo/overlays/dev/color-patch.yaml`. Change the message to `gitless dev 2` on camera. Save.

```bash
make push-dev
flux reconcile source oci podinfo-dev -n flux-system
kubectl -n podinfo-dev rollout status deploy/podinfo
```

Refresh the browser. Say: "The rollout was the new digest on tag `dev`."

End by putting the message back, or leave the change if video 3 starts from this cluster. Tell the viewer which you did.
