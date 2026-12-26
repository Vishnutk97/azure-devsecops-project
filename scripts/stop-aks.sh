#!/usr/bin/env bash
set -euo pipefail
az account show --query '{subscription:id, name:name}' -o table
echo "This stops AKS compute only; registry, disks and networking may still bill."
read -r -p 'Type STOP to continue: ' confirmation
[[ "$confirmation" == STOP ]] || exit 1
az aks stop -g rg-devsecops-cac -n aks-devsecops-cac
