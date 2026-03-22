#!/usr/bin/env bash
# Sync web/static to the frontend S3 bucket (after stack deploy). Requires aws cli.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
REGION="${AWS_REGION:-us-east-1}"

usage() {
  echo "Usage: FRONTEND_BUCKET=your-bucket $0" >&2
  exit 1
}

[[ -n "${FRONTEND_BUCKET:-}" ]] || usage

aws s3 sync "$ROOT/web/static/" "s3://${FRONTEND_BUCKET}/" \
  --region "$REGION" \
  --exclude ".DS_Store" \
  --cache-control "max-age=30"

echo "Synced to s3://${FRONTEND_BUCKET}/ — open CloudFront domain in browser (update config.js first)."
