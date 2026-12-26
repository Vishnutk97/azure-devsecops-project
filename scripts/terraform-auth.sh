#!/usr/bin/env bash
# Source inside AzureCLI@2 with addSpnToEnvironment=true and WIF.
export ARM_CLIENT_ID="${servicePrincipalId:?WIF service connection required}"
export ARM_TENANT_ID="${tenantId:?}"
export ARM_SUBSCRIPTION_ID="$(az account show --query id -o tsv)"
export ARM_USE_OIDC=true
export ARM_USE_AZUREAD=true
export ARM_OIDC_TOKEN="${idToken:?}"
