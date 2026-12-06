# ADR-0002: CPU-first local environment

- Status: accepted
- Date: 2026-12-06

## Context

Reviewers and interviewers should be able to run the whole platform without a GPU or a cloud
account, and CI should exercise the real deployment on every pull request.

## Decision

- Local and CI clusters use **kind** with a dedicated worker node labelled `llm.platform/pool=cpu-models`.
- The default model is **Qwen2.5-0.5B-Instruct** (ungated, ~1 GB of weights, usable on CPU).
- Model weights are cached on a PersistentVolumeClaim; the Deployment uses the `Recreate`
  strategy while the cache is `ReadWriteOnce` so two pods never fight over the volume.
- A generous startup probe (up to 15 minutes) covers image pull, download and warmup, so the
  liveness probe never kills a pod that is still loading.
- The GPU path is a values overlay (`values-gpu.yaml`), not a separate chart.

## Consequences

- `make up` works on a laptop with roughly 8 GB of RAM available to Docker.
- CI runs a real end-to-end test (deploy, readiness, chat completion, metrics) in about 15 to 30
  minutes, most of it pulling the vLLM CPU image.
