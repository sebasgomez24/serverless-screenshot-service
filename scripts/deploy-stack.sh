#!/usr/bin/env bash
# Deploy or update the CloudFormation stack. Prereqs: AWS CLI, artifacts in S3, jq optional.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
STACK_NAME="${STACK_NAME:-kodak-hackathon}"
REGION="${AWS_REGION:-us-east-1}"
TEMPLATE="$ROOT/infra/cloudformation/template.yaml"

usage() {
  echo "Usage: ARTIFACT_BUCKET=your-bucket VPC_ID=vpc-... SUBNET_ID=subnet-... $0" >&2
  echo "Optional: LAMBDA_KEY=lambda.zip WORKER_KEY=worker.tar.gz INSTANCE_TYPE=t3.medium KEY_PAIR=name-or-empty" >&2
  exit 1
}

[[ -n "${ARTIFACT_BUCKET:-}" ]] || usage
[[ -n "${VPC_ID:-}" ]] || usage
[[ -n "${SUBNET_ID:-}" ]] || usage

LAMBDA_KEY="${LAMBDA_KEY:-lambda.zip}"
WORKER_KEY="${WORKER_KEY:-worker.tar.gz}"

( cd "$ROOT" && ./scripts/package-lambda.sh "$ROOT/lambda.zip" )
( cd "$ROOT" && ./scripts/package-worker.sh "$ROOT/worker.tar.gz" )

aws s3 cp "$ROOT/lambda.zip" "s3://${ARTIFACT_BUCKET}/${LAMBDA_KEY}" --region "$REGION"
aws s3 cp "$ROOT/worker.tar.gz" "s3://${ARTIFACT_BUCKET}/${WORKER_KEY}" --region "$REGION"

PARAMS=(
  "ArtifactBucketName=${ARTIFACT_BUCKET}"
  "LambdaArtifactKey=${LAMBDA_KEY}"
  "WorkerArtifactKey=${WORKER_KEY}"
  "VpcId=${VPC_ID}"
  "WorkerSubnetId=${SUBNET_ID}"
)
if [[ -n "${INSTANCE_TYPE:-}" ]]; then
  PARAMS+=("InstanceType=${INSTANCE_TYPE}")
fi
if [[ -n "${KEY_PAIR:-}" ]]; then
  PARAMS+=("KeyPairName=${KEY_PAIR}")
fi

aws cloudformation deploy \
  --region "$REGION" \
  --stack-name "$STACK_NAME" \
  --template-file "$TEMPLATE" \
  --capabilities CAPABILITY_IAM \
  --parameter-overrides "${PARAMS[@]}"

echo "Stack outputs:"
aws cloudformation describe-stacks --region "$REGION" --stack-name "$STACK_NAME" \
  --query 'Stacks[0].Outputs' --output table
