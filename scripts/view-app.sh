#!/usr/bin/env bash
set -euo pipefail
# Run after az login on your Mac, with kubectl and kubelogin installed.
ns="${1:-dev}"
case "$ns" in dev|stage) ;; *) exit 1;; esac
# Use the existing Azure CLI user session without altering the usual kubeconfig.
source scripts/aks-login.sh
trap 'rm -f "$KUBECONFIG"' EXIT
echo "Open http://localhost:8080. Ctrl+C stops port forwarding."
kubectl -n "$ns" port-forward svc/task-manager 8080:80
