#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUT="${1:-$ROOT/worker.tar.gz}"
(
  cd "$ROOT/services/ec2-worker"
  if [[ ! -f package-lock.json ]]; then
    echo "Run: (cd services/ec2-worker && npm install)" >&2
    exit 1
  fi
  tar czf "$OUT" \
    --exclude=node_modules \
    package.json \
    package-lock.json \
    worker.mjs \
    kodak-worker.service
)
echo "Wrote $OUT (upload to artifact bucket, key e.g. worker.tar.gz)"
