# ADR-0001: vLLM as the serving engine

- Status: accepted
- Date: 2026-12-06

## Context

The platform needs an inference server that is used in production, exposes an OpenAI-compatible
API, publishes Prometheus metrics, and runs on both CPU (for local development and CI) and GPU.

## Options

- **vLLM**: continuous batching, PagedAttention KV cache, prefix caching, OpenAI-compatible API,
  official CPU and CUDA images, rich `vllm:*` metrics. It is the default backend for the
  Gateway API Inference Extension and llm-d.
- **Hugging Face TGI**: similar features, smaller ecosystem around Kubernetes routing.
- **SGLang**: very fast, especially for structured output and prefix reuse; less CPU support.
- **Triton + TensorRT-LLM**: highest GPU throughput on NVIDIA, but heavy build steps and no CPU path.
- **Ollama / llama.cpp**: easy on laptops, not designed for multi-tenant serving at scale.

## Decision

Use vLLM, pinned to a released version (`v0.34.0`), with the `vllm-openai-cpu` image by default
and `vllm-openai` for GPUs. Both are driven by the same Helm chart; only values change.

## Consequences

- The same metrics (`vllm:num_requests_waiting`, `vllm:gpu_cache_usage_perc`, TTFT and TPOT
  histograms) drive autoscaling and dashboards on CPU and GPU.
- CPU throughput is low, so local benchmarks show relative differences between designs, not
  absolute production numbers. GPU numbers are recorded separately in M6.
