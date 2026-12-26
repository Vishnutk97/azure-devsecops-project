#!/usr/bin/env bash
set -euo pipefail
: "${IMAGE:?}"
mkdir -p reports
docker save "$IMAGE" -o reports/image.tar
docker run --rm -v "$PWD/reports:/work" aquasec/trivy:0.69.3 image \
  --input /work/image.tar --scanners vuln --format cyclonedx --output /work/sbom.json
docker run --rm -v "$PWD/reports:/work" aquasec/trivy:0.69.3 image \
  --input /work/image.tar --scanners vuln --severity HIGH,CRITICAL --ignore-unfixed \
  --exit-code 1 --format json --output /work/image-scan.json
