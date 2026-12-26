#!/usr/bin/env bash
set -euo pipefail
ns="${1:?dev or stage}"
release_file="${2:?release.json path}"
chart="${3:?chart path}"
case "$ns" in dev|stage) ;; *) echo "Unsupported environment"; exit 1;; esac
repo=$(jq -er '.repository' "$release_file")
digest=$(jq -er '.digest' "$release_file")
version=$(jq -er '.version' "$release_file")
[[ "$digest" =~ ^sha256:[0-9a-f]{64}$ ]]
mkdir -p reports/zap
source scripts/aks-login.sh
pf_pid=""
cleanup() {
  if [[ -n "$pf_pid" ]]; then kill "$pf_pid" 2>/dev/null || true; fi
  rm -f "$KUBECONFIG"
}
trap cleanup EXIT
helm upgrade --install task-manager "$chart" -n "$ns" \
  -f "$chart/values-$ns.yaml" --set-string image.repository="$repo" \
  --set-string image.digest="$digest" --set-string version="$version" \
  --atomic --wait --timeout 5m
kubectl -n "$ns" rollout status deployment/task-manager --timeout=180s
actual=$(kubectl -n "$ns" get deployment task-manager -o jsonpath='{.spec.template.spec.containers[0].image}')
test "$actual" = "$repo@$digest"
kubectl -n "$ns" get pods,svc -o wide | tee reports/deployment.txt
helm -n "$ns" history task-manager >> reports/deployment.txt
kubectl -n "$ns" port-forward svc/task-manager 18080:80 > reports/port-forward.log 2>&1 &
pf_pid=$!
url=http://127.0.0.1:18080
for attempt in {1..30}; do
  if curl -fsS "$url/health" >/dev/null 2>&1; then break; fi
  sleep 2
done
bash scripts/smoke-test.sh "$url" "$ns" "$version"
# Linux hosted agent: container shares host network, reaching the local port-forward.
cp security/zap/baseline.conf reports/zap/baseline.conf
chmod a+rwx reports/zap
docker run --rm --network host -v "$PWD/reports/zap:/zap/wrk:rw" \
  ghcr.io/zaproxy/zaproxy:stable zap-baseline.py -t "$url" -m 1 \
  -c baseline.conf -r zap.html -J zap.json -I
