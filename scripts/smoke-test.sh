#!/usr/bin/env bash
set -euo pipefail
base="${1:?URL}"
expected_env="${2:?Environment}"
expected_version="${3:?Version}"
curl -fsS "$base/health" | jq -e '.status=="ok"'
curl -fsS "$base/ready" | jq -e '.status=="ready"'
curl -fsS "$base/environment" | jq -e --arg env "$expected_env" '.environment==$env'
curl -fsS "$base/version" | jq -e --arg version "$expected_version" '.version==$version'
curl -fsS "$base/" | grep -q 'Task Manager'
task_id=$(curl -fsS -X POST -H 'Content-Type: application/json' \
  -d '{"title":"Pipeline smoke test"}' "$base/api/tasks" | jq -er '.id')
curl -fsS "$base/api/tasks" | jq -e --arg id "$task_id" 'any(.[]; .id==$id)'
curl -fsS -X PATCH -H 'Content-Type: application/json' -d '{"done":true}' \
  "$base/api/tasks/$task_id" | jq -e '.done==true'
curl -fsS -X DELETE "$base/api/tasks/$task_id"
