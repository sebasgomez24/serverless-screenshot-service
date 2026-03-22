# Agent guide — Kodak AWS hackathon stack

This repository contains two tracks:

1. **AWS hackathon (this document)** — CloudFormation, S3, CloudFront, Lambda, EC2 worker. Use this for the serverless screenshot pipeline demo.
2. **Local Laravel (optional)** — See [README.md](README.md) for PHP, Docker, and the legacy monolith API.

Agents should treat **API and storage contracts below as canonical** when changing Lambda, worker, frontend, or CloudFormation.

## Directory map

| Path | Purpose |
|------|---------|
| [infra/cloudformation/](infra/cloudformation/) | CloudFormation templates (`template.yaml`) |
| [services/lambda-capture/](services/lambda-capture/) | Lambda source: `POST /capture`, writes job JSON to S3 |
| [services/ec2-worker/](services/ec2-worker/) | Node + Puppeteer worker (polls jobs, uploads PNGs) |
| [web/static/](web/static/) | Static HTML/JS UI (Tailwind via Play CDN; sync to frontend S3 bucket) |
| [scripts/](scripts/) | Package Lambda/worker zips, deploy helpers |

## API contract — capture

**Endpoint:** `POST /capture` (Lambda Function URL in AWS; no path prefix on the Function URL itself — the handler accepts both `/` and `/capture` for convenience.)

**Request body (JSON):**

```json
{ "url": "https://example.com" }
```

**Success response (JSON):**

```json
{ "job_id": "<id>" }
```

**Errors:** JSON body with `error` string; HTTP 4xx for validation, 5xx for server failures.

**Rules:**

- `url` must be `http` or `https` with a host.
- `job_id` is lowercase hex (32 chars), from `secrets.token_hex(16)`.

## S3 contract — data bucket

One **data bucket** (stack output `DataBucketName`) stores jobs and screenshots.

| Key | Content |
|-----|---------|
| `jobs/<job_id>.json` | Job metadata (see below) |
| `screenshots/<job_id>.png` | PNG bytes (created by worker) |

**`jobs/<job_id>.json` fields:**

| Field | Type | Notes |
|-------|------|--------|
| `url` | string | Page to capture |
| `status` | string | `pending` → `processing` → `complete` or `failed` |
| `created_at` | string | ISO 8601 UTC |
| `error` | string \| omitted | Set when `failed` |

## CDN URL for screenshots

After the job completes, the image is available at:

```text
https://<CloudFrontDomain>/<job_id>.png
```

CloudFront maps viewer path `/<job_id>.png` to the object `screenshots/<job_id>.png` in the data bucket (origin path `screenshots` on the screenshots origin).

The static UI is served from the same distribution’s default behavior (frontend S3 origin, `index.html`).

## Environment variables

### Lambda (`CaptureFunction`)

| Variable | Description |
|----------|-------------|
| `DATA_BUCKET_NAME` | S3 bucket for `jobs/` and `screenshots/` |
| `AWS_REGION` | Set automatically in Lambda |

### EC2 worker

| Variable | Description |
|----------|-------------|
| `DATA_BUCKET_NAME` | Same data bucket |
| `AWS_REGION` | Region (e.g. `us-east-1`) |
| `POLL_INTERVAL_MS` | Optional; default `5000` |

## Deployment artifacts

CloudFormation expects **Lambda** and **worker** packages in S3 **before** stack create/update:

1. Create or choose an **artifact bucket** in the **same region** as the stack (Lambda reads the zip from S3).
2. Run `./scripts/package-lambda.sh` and `./scripts/package-worker.sh` (see [scripts/README.md](scripts/README.md)).
3. Upload `lambda.zip` and `worker.tar.gz` to the artifact bucket (or run `./scripts/deploy-stack.sh`, which packages, uploads, and deploys).
4. Deploy the stack with parameters `ArtifactBucketName`, `LambdaArtifactKey`, `WorkerArtifactKey`, `VpcId`, `WorkerSubnetId`.

### End-to-end demo (integration)

1. Deploy the stack; note outputs `CaptureFunctionUrl`, `CloudFrontDomainName`, `FrontendBucketName`.
2. Set `window.KODAK_API_BASE` and `window.KODAK_CDN_BASE` in [web/static/config.js](web/static/config.js) (HTTPS CloudFront URL with trailing slash for the CDN base).
3. Run `./scripts/sync-frontend.sh` with `FRONTEND_BUCKET` set to `FrontendBucketName`.
4. Open `https://<CloudFrontDomain>/`, submit a public `https` URL, wait for the PNG (EC2 worker must finish; typical 30–120s on first boot).

**CORS:** The browser calls the **Lambda Function URL** from the **CloudFront** origin (different host). The Lambda handler and Function URL CORS settings allow `POST`/`OPTIONS` from browsers. If you change auth on the Function URL, update CORS accordingly.

**CloudFront and PNGs:** Viewer path `/<job_id>.png` maps to the object `screenshots/<job_id>.png` in the data bucket (screenshots origin + `/screenshots` origin path). The worker uploads that key after capture.

## Conventions

- **Stack name:** use a short prefix, e.g. `kodak-hackathon`, via `--stack-name`.
- **Region:** pass `--region` consistently; document in PRs if defaults change.
- **Secrets:** never commit AWS keys, `.env` secrets, or session tokens. Use IAM roles on Lambda and EC2; local dev uses `aws configure` or environment variables.
- **Naming:** resource `Kodak*` prefix in templates where logical IDs matter for readability.

## PR checklist (AWS path)

- [ ] If CloudFormation **outputs** change (URLs, bucket names), update [web/static/config.js](web/static/config.js) instructions or deployment docs.
- [ ] If the **capture API** request/response shape changes, update this file and [services/lambda-capture/handler.py](services/lambda-capture/handler.py) and [web/static/app.js](web/static/app.js).
- [ ] If **S3 keys** or **job status** values change, update **Lambda**, **worker**, and **AGENTS.md** together.

## Local development (optional — Laravel)

The Laravel app under `app/`, `routes/`, etc. is **not** required for the AWS demo. To run it locally, see [README.md](README.md).

## Stretch goals (optional)

See [docs/STRETCH_GOALS.md](docs/STRETCH_GOALS.md) for SQS, Auto Scaling, presigned URLs, and Lambda container notes. These are **not** part of the MVP stack.
