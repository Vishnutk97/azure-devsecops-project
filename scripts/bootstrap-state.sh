#!/usr/bin/env bash
set -euo pipefail
: "${STATE_ACCOUNT:?Set globally unique Azure storage account name}"
: "${INFRA_OBJECT_ID:?Set infrastructure service principal object ID}"
az account show --query '{subscription:id, tenant:tenantId}' -o table
for provider in Microsoft.ContainerService Microsoft.ContainerRegistry Microsoft.Network Microsoft.Compute Microsoft.ManagedIdentity Microsoft.Storage; do
  az provider register --namespace "$provider" --wait
done
az group create -n rg-devsecops-state-cac -l canadacentral -o none
az storage account create -n "$STATE_ACCOUNT" -g rg-devsecops-state-cac -l canadacentral \
  --sku Standard_LRS --kind StorageV2 --allow-blob-public-access false \
  --min-tls-version TLS1_2 --allow-shared-key-access false -o none
state_id=$(az storage account show -n "$STATE_ACCOUNT" -g rg-devsecops-state-cac --query id -o tsv)
operator_id=$(az ad signed-in-user show --query id -o tsv)
az role assignment create --assignee-object-id "$operator_id" --assignee-principal-type User \
  --role "Storage Blob Data Contributor" --scope "$state_id" -o none
az role assignment create --assignee-object-id "$INFRA_OBJECT_ID" --assignee-principal-type ServicePrincipal \
  --role "Storage Blob Data Contributor" --scope "$state_id" -o none
for attempt in {1..30}; do
  if az storage container create --name tfstate --account-name "$STATE_ACCOUNT" --auth-mode login -o none; then
    break
  fi
  if [[ "$attempt" = 30 ]]; then echo "Storage RBAC has not propagated"; exit 1; fi
  sleep 10
done
az storage account blob-service-properties update -g rg-devsecops-state-cac --account-name "$STATE_ACCOUNT" \
  --enable-versioning true --enable-delete-retention true --delete-retention-days 7 -o none
echo "State backend ready: $STATE_ACCOUNT/tfstate"
