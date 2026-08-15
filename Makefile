.PHONY: ci

CI_IMAGE ?= to-do-list-ci
CI_TAG ?= $(if $(GITHUB_RUN_ID),$(GITHUB_RUN_ID)-$(GITHUB_RUN_ATTEMPT),dev)
LOCAL_CI_RUN_ID ?= local-dev

ci:
	docker build --file Dockerfile.ci --tag $(CI_IMAGE):$(CI_TAG) .
	docker run --rm \
		--network none \
		--read-only \
		--tmpfs /tmp:rw,noexec,nosuid,size=64m \
		--tmpfs /app/node_modules/.vite:rw,noexec,nosuid,size=32m \
		--tmpfs /app/dist:rw,noexec,nosuid,size=32m \
		--label local-ci.run=$(LOCAL_CI_RUN_ID) \
		--env CI=true \
		$(CI_IMAGE):$(CI_TAG)
