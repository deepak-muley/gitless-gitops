# Video series

Three short recordings. Each script has a title, a description you can paste, chapters, and a shot list. Record the terminal and a browser. Cut the token entry. The PAT must never be on screen; `docker login` from an env var is enough if the shell does not echo it.

Publish order:

| # | Script | Length | Title |
| --- | --- | --- | --- |
| 1 | [01-what-it-is.md](01-what-it-is.md) | 5 min | Gitless GitOps in five minutes |
| 2 | [02-kind-demo.md](02-kind-demo.md) | 8 min | Push a manifest artifact and watch Flux apply it |
| 3 | [03-promote-and-sign.md](03-promote-and-sign.md) | 8 min | Promote with a tag, then verify the signature |

Suggested playlist description:

> A lab for Flux OCI artifacts on GHCR. The cluster pulls Kubernetes YAML from ghcr.io/deepak-muley/gitless-gitops. Git stays the authoring repo. Code and the written version: https://github.com/deepak-muley/gitless-gitops

The written article that can stand next to the playlist is [../blog/gitless-gitops.md](../blog/gitless-gitops.md).

Before video 2, push once and make the packages public so the recording is the happy path. Keep a second terminal tailing `flux get sources oci` so the digest change is visible without a long pause. Dev polls every minute; `flux reconcile source oci podinfo-dev -n flux-system` skips the wait if you want the cut to be tight.
