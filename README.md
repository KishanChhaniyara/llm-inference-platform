# LLM Inference Platform on Kubernetes

[![ci](https://github.com/KishanChhaniyara/llm-inference-platform/actions/workflows/ci.yaml/badge.svg)](https://github.com/KishanChhaniyara/llm-inference-platform/actions/workflows/ci.yaml)

A production-style platform for serving large language models on Kubernetes: OpenAI-compatible
serving with vLLM, LLM-aware routing, autoscaling on queue depth, SLO-driven observability, and
reproducible load tests. It runs end to end on a laptop (kind, CPU, a 0.5B model) and the same
Helm chart runs on GPUs.

## Quick start (local, CPU)

Requirements: Docker (8 GB RAM for Docker or more), [kind](https://kind.sigs.k8s.io/), kubectl, Helm 3.

```bash
make up      # create kind cluster, deploy Qwen2.5-0.5B on vLLM (CPU), run the smoke test
make smoke   # re-run: /health, /v1/models, a chat completion, vLLM metrics
make down    # delete the cluster
```

Low on memory (for example a MacBook with 8 GB)? Use `make up-lite`, which shrinks the KV cache
and memory limits. If the pod restarts right after "Loading weights", Docker does not have
enough memory: raise it in Docker Desktop under Settings > Resources.

The first `make up` pulls the vLLM CPU image and model weights, so expect several minutes.
Weights are cached on a PersistentVolume, so restarts are fast.

Call it yourself:

```bash
kubectl -n llm port-forward svc/qwen-vllm-model 8000:8000
curl http://localhost:8000/v1/chat/completions \
  -H 'Content-Type: application/json' \
  -d '{"model":"qwen2.5-0.5b-instruct","messages":[{"role":"user","content":"Hello!"}]}'
```

## GPU path

```bash
helm upgrade --install qwen charts/vllm-model -n llm --create-namespace \
  -f charts/vllm-model/values.yaml -f charts/vllm-model/values-gpu.yaml
```

Needs a node with the NVIDIA device plugin (or GPU operator) and a `nvidia.com/gpu` taint.
Terraform for a GKE GPU node pool lands in milestone M6.

## Architecture (target)

```
client / k6
    |
Envoy Gateway (Gateway API): API keys, per-tenant rate limits         (M1)
    |
Gateway API Inference Extension: InferencePool + endpoint picker      (M4)
    |   routes on KV-cache affinity and queue depth, not round robin
    v
vLLM model servers (this chart), one Deployment per model             (M0)
    |
KEDA autoscaling on vllm:num_requests_waiting, scale to zero          (M3)

Prometheus + Grafana: TTFT, TPOT, tokens/s, KV cache usage, cost/1M tokens (M2)
```

## Roadmap

| Milestone | Scope | Status |
|---|---|---|
| M0 | Repo skeleton, vLLM Helm chart (CPU + GPU values), kind, Makefile, CI with kind e2e | ✅ |
| M1 | Envoy Gateway, multi-model routing by `model` field, API keys, rate limits | ⏳ |
| M2 | Prometheus/Grafana, dashboards as code, SLOs and alerts | ⏳ |
| M3 | KEDA on queue depth, scale to zero, HPA-on-CPU vs KEDA experiment | ⏳ |
| M4 | Inference Extension routing; round robin vs cache/queue-aware benchmark | ⏳ |
| M5 | k6 load tests (steady, spike, long context); results table | ⏳ |
| M6 | Terraform GKE GPU node pool; GPU benchmarks | ⏳ |
| M7 | Canary model rollout, PDBs, chaos test, runbook | ⏳ |

## Repository layout

```
charts/vllm-model/   Helm chart for one vLLM model server (values.yaml = CPU, values-gpu.yaml = GPU)
deploy/local/        kind cluster config and local/CI value overrides
docs/adr/            Architecture decision records
scripts/             Smoke test and helpers
.github/workflows/   CI: helm lint, kubeconform, shellcheck, kind end-to-end test
```

## Design decisions

See [docs/adr](docs/adr). Highlights:

- [ADR-0001: vLLM as the serving engine](docs/adr/0001-vllm-serving-engine.md)
- [ADR-0002: CPU-first local environment](docs/adr/0002-cpu-first-local-environment.md)

## License

MIT
