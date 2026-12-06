# One-command local platform. Requires: docker, kind, kubectl, helm.
CLUSTER   ?= llm-platform
NAMESPACE ?= llm
RELEASE   ?= qwen
CHART     := charts/vllm-model
VALUES    ?= -f $(CHART)/values.yaml -f deploy/local/values-local.yaml

LITE_VALUES := -f $(CHART)/values.yaml -f deploy/local/values-local.yaml -f deploy/local/values-ci.yaml

.PHONY: help up up-lite cluster deploy wait smoke down lint template logs

help: ## Show targets
	@grep -E '^[a-zA-Z_-]+:.*?## ' $(MAKEFILE_LIST) | awk 'BEGIN {FS = ":.*?## "}; {printf "  %-10s %s\n", $$1, $$2}'

up: cluster deploy wait smoke ## Create cluster, deploy the model, run the smoke test

up-lite: ## Same as up, with a smaller memory footprint (Docker with ~6-8 GB RAM)
	$(MAKE) up VALUES="$(LITE_VALUES)"

cluster: ## Create the kind cluster (no-op if it exists)
	@kind get clusters | grep -qx $(CLUSTER) || kind create cluster --config deploy/local/kind-config.yaml

deploy: ## Install or upgrade the vLLM model release
	helm upgrade --install $(RELEASE) $(CHART) -n $(NAMESPACE) --create-namespace $(VALUES)

wait: ## Wait until the model server is ready (first run downloads the image and weights)
	kubectl -n $(NAMESPACE) rollout status deploy/$(RELEASE)-vllm-model --timeout=20m

smoke: ## Call /health, /v1/models and a chat completion
	NAMESPACE=$(NAMESPACE) RELEASE=$(RELEASE) ./scripts/smoke-test.sh

logs: ## Tail model server logs
	kubectl -n $(NAMESPACE) logs -f deploy/$(RELEASE)-vllm-model

lint: ## Lint the chart and validate rendered manifests
	helm lint $(CHART)
	helm lint $(CHART) -f $(CHART)/values-gpu.yaml
	helm template t $(CHART) | kubeconform -strict -summary
	helm template t $(CHART) -f $(CHART)/values-gpu.yaml | kubeconform -strict -summary

template: ## Render manifests to stdout
	helm template $(RELEASE) $(CHART) -n $(NAMESPACE) $(VALUES)

down: ## Delete the kind cluster
	kind delete cluster --name $(CLUSTER)
