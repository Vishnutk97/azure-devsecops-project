#!/usr/bin/env bash
set -euo pipefail
source scripts/aks-login.sh
trap 'rm -f "$KUBECONFIG"' EXIT
for attempt in {1..30}; do
  if kubectl auth can-i create namespaces --quiet; then
    break
  fi
  sleep 10
done
for ns in dev stage; do
  kubectl create namespace "$ns" --dry-run=client -o yaml | kubectl apply -f -
  kubectl label namespace "$ns" pod-security.kubernetes.io/enforce=restricted --overwrite
done
kubectl get nodes
