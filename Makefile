.PHONY: help validate push-dev push-prod push-clusters kind public

help:
	@printf '%s\n' \
	  'validate        build every kustomize package' \
	  'push-dev        publish apps/podinfo:dev and clusters:latest' \
	  'push-prod       publish apps/podinfo:prod and clusters:latest' \
	  'push-clusters   publish only clusters:latest' \
	  'kind            kind cluster + flux install + dev bootstrap' \
	  'public          mark the two GHCR packages public'

validate:
	bash ./hack/validate.sh

push-dev:
	bash ./hack/push.sh dev

push-prod:
	bash ./hack/push.sh prod

push-clusters:
	bash ./hack/push.sh clusters

kind:
	bash ./hack/kind-up.sh dev

public:
	bash ./hack/make-public.sh
