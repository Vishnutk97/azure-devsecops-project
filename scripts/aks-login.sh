#!/usr/bin/env bash
# Source within the same Azure CLI login task.
export KUBECONFIG="$(mktemp)"
if ! command -v kubectl >/dev/null || ! command -v kubelogin >/dev/null; then
  sudo az aks install-cli
fi
az aks get-credentials -g rg-devsecops-cac -n aks-devsecops-cac --file "$KUBECONFIG" --overwrite-existing
kubelogin convert-kubeconfig -l azurecli
