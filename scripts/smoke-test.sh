#!/usr/bin/env bash
# Port-forwards the model service and checks /health, /v1/models and a completion.
set -euo pipefail

NAMESPACE="${NAMESPACE:-llm}"
RELEASE="${RELEASE:-qwen}"
MODEL="${MODEL:-qwen2.5-0.5b-instruct}"
LOCAL_PORT="${LOCAL_PORT:-8000}"
SVC="${RELEASE}-vllm-model"

kubectl -n "$NAMESPACE" port-forward "svc/${SVC}" "${LOCAL_PORT}:8000" >/tmp/port-forward.log 2>&1 &
PF_PID=$!
trap 'kill $PF_PID 2>/dev/null || true' EXIT

BASE="http://127.0.0.1:${LOCAL_PORT}"
for _ in $(seq 1 30); do
  curl -sf "${BASE}/health" >/dev/null && break
  sleep 1
done

echo "== /health"
curl -sf "${BASE}/health" && echo ok

echo "== /v1/models"
curl -sf "${BASE}/v1/models" | tee /tmp/models.json
grep -q "\"${MODEL}\"" /tmp/models.json || { echo "model ${MODEL} not listed"; exit 1; }

echo
echo "== /v1/chat/completions"
RESP=$(curl -sf "${BASE}/v1/chat/completions" \
  -H 'Content-Type: application/json' \
  -d "{\"model\":\"${MODEL}\",\"messages\":[{\"role\":\"user\",\"content\":\"Say hello in five words.\"}],\"max_tokens\":32,\"temperature\":0}")
echo "$RESP"
echo "$RESP" | grep -q '"choices"' || { echo "no choices in response"; exit 1; }

echo
echo "== /metrics (vLLM)"
curl -sf "${BASE}/metrics" >/tmp/metrics.txt
grep -E '^vllm:(num_requests_running|num_requests_waiting)' /tmp/metrics.txt \
  || { echo "vLLM queue metrics not found"; exit 1; }

echo
echo "Smoke test passed."
