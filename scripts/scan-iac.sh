#!/usr/bin/env bash
set -euo pipefail
mkdir -p reports/rendered
helm template task-manager helm/task-manager \
  --set-string image.digest=sha256:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa > reports/rendered/helm.yaml
# Report all IaC findings; critical findings block. High findings require review at approval.
docker run --rm -v "$PWD:/work" -w /work aquasec/trivy:0.69.3 config \
  --format json --output reports/iac.json terraform
docker run --rm -v "$PWD:/work" -w /work aquasec/trivy:0.69.3 config \
  --severity CRITICAL --exit-code 1 terraform
docker run --rm -v "$PWD:/work" -w /work aquasec/trivy:0.69.3 config \
  --format json --output reports/kubernetes-iac.json reports/rendered
docker run --rm -v "$PWD:/work" -w /work aquasec/trivy:0.69.3 config \
  --severity CRITICAL --exit-code 1 reports/rendered
