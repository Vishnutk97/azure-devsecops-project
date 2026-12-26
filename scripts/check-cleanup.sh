#!/usr/bin/env bash
set -euo pipefail
az account show --query '{subscription:id,name:name}' -o table
for rg in rg-devsecops-cac rg-devsecops-cac-nodes rg-devsecops-state-cac; do
  echo "$rg exists: $(az group exists -n "$rg")"
  if [[ "$(az group exists -n "$rg")" == true ]]; then
    az resource list -g "$rg" --query '[].{name:name,type:type,location:location}' -o table
  fi
done
echo "State resource group is intentionally retained. Inspect Cost Management for other or delayed charges."
