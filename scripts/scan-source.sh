#!/usr/bin/env bash
set -euo pipefail
mkdir -p reports
status=0
docker run --rm -v "$PWD:/src" -w /src semgrep/semgrep:1.128.0 \
  semgrep scan --config p/python --config security/semgrep.yml --metrics off --error \
  --json --output reports/semgrep.json app || status=1
docker run --rm --user "$(id -u):$(id -g)" -v "$PWD:/repo" -w /repo \
  zricethezav/gitleaks:v8.24.3 git /repo --redact --report-format json \
  --report-path reports/gitleaks.json || status=1
docker run --rm -v "$PWD:/work" -w /work aquasec/trivy:0.69.3 fs \
  --scanners vuln --severity HIGH,CRITICAL --ignore-unfixed --exit-code 1 \
  --format json --output reports/dependencies.json . || status=1
exit "$status"
