#!/usr/bin/env bash
set -euo pipefail
version=1.11.4
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
cd "$tmp"
file="terraform_${version}_linux_amd64.zip"
base="https://releases.hashicorp.com/terraform/${version}"
curl -fsSLO "$base/$file"
curl -fsSLO "$base/terraform_${version}_SHA256SUMS"
grep " $file$" "terraform_${version}_SHA256SUMS" | sha256sum -c -
unzip -q "$file"
sudo install -m 0755 terraform /usr/local/bin/terraform
terraform version
