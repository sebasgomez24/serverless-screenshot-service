#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUT="${1:-$ROOT/lambda.zip}"
(
  cd "$ROOT/services/lambda-capture"
  rm -f "$OUT"
  zip -q "$OUT" handler.py
)
echo "Wrote $OUT (upload to artifact bucket, key e.g. lambda.zip)"
