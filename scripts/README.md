# Deploy scripts

## 1. Artifact bucket

Create an S3 bucket in the **same region** as the stack (Lambda reads the zip from this bucket). Example:

```bash
aws s3 mb s3://YOUR_ARTIFACT_BUCKET --region us-east-1
```

## 2. Package artifacts

From the repo root:

```bash
chmod +x scripts/*.sh
./scripts/package-lambda.sh
./scripts/package-worker.sh
```

Upload (or use `./scripts/deploy-stack.sh`, which packages and uploads):

```bash
aws s3 cp lambda.zip s3://YOUR_ARTIFACT_BUCKET/lambda.zip
aws s3 cp worker.tar.gz s3://YOUR_ARTIFACT_BUCKET/worker.tar.gz
```

## 3. Deploy CloudFormation

You need a **VPC** and **public subnet** (default VPC is fine). Example discovery:

```bash
aws ec2 describe-vpcs --filters Name=isDefault,Values=true --query 'Vpcs[0].VpcId' --output text
aws ec2 describe-subnets --filters Name=default-for-az,Values=true --query 'Subnets[0].SubnetId' --output text
```

Deploy:

```bash
export ARTIFACT_BUCKET=your-artifact-bucket
export VPC_ID=vpc-xxxxxxxx
export SUBNET_ID=subnet-xxxxxxxx   # must route to an internet gateway for worker egress
export AWS_REGION=us-east-1
./scripts/deploy-stack.sh
```

Or use `aws cloudformation deploy` manually with [infra/cloudformation/template.yaml](../infra/cloudformation/template.yaml) and the parameters documented in [AGENTS.md](../AGENTS.md).

## 4. Configure and sync the frontend

1. Copy stack outputs `CaptureFunctionUrl` and `CloudFrontDomainName`.
2. Edit [web/static/config.js](../web/static/config.js): set `KODAK_API_BASE` to the Function URL (with trailing slash) and `KODAK_CDN_BASE` to `https://<CloudFrontDomain>/`.
3. Sync static files:

```bash
export FRONTEND_BUCKET=...   # output FrontendBucketName
./scripts/sync-frontend.sh
```

4. Open `https://<CloudFrontDomain>/` in a browser, submit a URL, wait for the image.

## Troubleshooting

- **Lambda** must read the same artifact bucket **region** as the stack.
- **Worker** needs outbound internet (public subnet + route table) for `npm ci` and `page.goto` targets.
- If Chromium fails to launch, SSH (if key pair set) and run `which chromium` / `journalctl -u kodak-worker -f`.
