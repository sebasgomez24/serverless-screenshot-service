# Stretch goals (optional)

These items extend the MVP described in [AGENTS.md](../AGENTS.md). Implement them as separate changes so the base hackathon stack stays small and testable.

## 1. SQS between Lambda and worker

- Lambda sends a message `{ job_id, url }` to an SQS queue after creating the job JSON (or instead of S3 job file for dispatch only).
- EC2 worker uses long polling (`ReceiveMessage`) instead of listing S3.
- CloudFormation: `AWS::SQS::Queue`, IAM updates for Lambda `sqs:SendMessage` and EC2 `sqs:ReceiveMessage`, `sqs:DeleteMessage`, `sqs:ChangeMessageVisibility`.
- Keep `jobs/<job_id>.json` in S3 for status and debugging, or move status to DynamoDB.

## 2. Auto Scaling Group for workers

- Replace `AWS::EC2::Instance` with `AWS::AutoScaling::AutoScalingGroup` + `AWS::EC2::LaunchTemplate` (same user data).
- Use SQS approximate queue depth as a scaling metric (CloudWatch + target tracking).
- Ensure **at-most-once** or **idempotent** job processing if multiple workers run the same job (e.g. visibility timeout + delete on success only).

## 3. Pre-signed URLs

- Lambda returns `image_url` as an S3 presigned GET URL with short TTL instead of relying on public CloudFront paths.
- IAM: Lambda needs `s3:GetObject` on `screenshots/*` or restrict via bucket policy.
- Frontend uses the returned URL directly (no CDN required for that path, or CloudFront can still cache if you use origin request signing patterns).

## 4. Lambda container for capture

- Package Puppeteer/Chrome in a **container image** for `AWS::Lambda::Function` with `PackageType: Image`.
- Removes EC2 for capture but hits Lambda timeout/memory limits; good learning exercise for container builds and Lambda limits.

## 5. API Gateway instead of Function URL

- Replace `AWS::Lambda::Url` with `AWS::ApiGatewayV2::Api` (HTTP API) + Lambda integration for custom domain and throttling.

When you add a stretch goal, update [AGENTS.md](../AGENTS.md) PR checklist and deployment scripts if parameters or outputs change.
