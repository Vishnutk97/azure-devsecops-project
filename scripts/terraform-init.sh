#!/usr/bin/env bash
set -euo pipefail
: "${STATE_ACCOUNT:?}"
terraform -chdir=terraform init -input=false \
  -backend-config=resource_group_name=rg-devsecops-state-cac \
  -backend-config=storage_account_name="$STATE_ACCOUNT" \
  -backend-config=container_name=tfstate \
  -backend-config=key=lab.tfstate
