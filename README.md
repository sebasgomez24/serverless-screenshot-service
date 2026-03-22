# Kodak

Kodak is a small **serverless screenshot service** in progress: a Laravel monolith (API and UI in one app) that will capture pages with headless Chrome, queue work, and store results in S3. Features are being rolled out in phases; the Docker image and supporting configs are the first slice.

## Stack

- **PHP 8.4** (FPM in Docker), **Laravel**
- **Node.js 22+** and **npm** for Vite assets and **Puppeteer** (`puppeteer-core`) for browser automation
- **Redis** (optional) for cache/queues when you switch from the default database driver
- **AWS S3** via `league/flysystem-aws-s3-v3` and Laravel’s `s3` disk

## Local development

Prerequisites: PHP 8.3+, Composer, Node 22+, npm.

```bash
cp .env.example .env
php artisan key:generate
composer install
npm install
npm run build
php artisan migrate
php artisan serve
```

Run a queue worker in another terminal when you use queued jobs:

```bash
php artisan queue:work
```

## Docker

The root [`Dockerfile`](Dockerfile) is multi-stage: Composer production `vendor/`, Vite `public/build`, then a **PHP-FPM** runtime with Node 22, Chrome-for-Testing (optional via build arg), fonts, and shared libraries. Supporting configs live under [`docker/`](docker/) (nginx, PHP opcache, Supervisor for workers).

Build the app image:

```bash
docker build -t kodak:latest --target runtime .
```

Build the nginx stage (static `public/` copied from the runtime image):

```bash
docker build -t kodak-nginx:latest --target nginx .
```

To skip installing a local Chrome binary (e.g. you only use a remote browser WebSocket), pass:

```bash
docker build -t kodak:latest --target runtime --build-arg INSTALL_LOCAL_CHROME=false .
```

### Docker Compose

[`docker-compose.yml`](docker-compose.yml) runs **app** (PHP-FPM), **nginx** (port `APP_PORT`, default `8080`), **worker** (`queue:work`), and **Redis** (`REDIS_HOST=redis` is set for app and worker). SQLite data and `storage` use named volumes so the app and worker share the same database file.

```bash
cp .env.example .env
# Set APP_KEY (and APP_URL=http://localhost:8080 if you use the default port)
docker compose build
docker compose up -d
docker compose exec app php artisan migrate
```

Open `http://localhost:8080` (or your `APP_PORT`). To skip Chrome in the image build: `INSTALL_LOCAL_CHROME=false docker compose build`.

## Environment

Copy [`.env.example`](.env.example) and set at least `APP_KEY`. For screenshots and uploads you will use:

- **Browser**: `PUPPETEER_EXECUTABLE_PATH`, `PUPPETEER_ARGS`, `PUPPETEER_WS_ENDPOINT` / `BROWSER_WS_ENDPOINT`
- **S3**: `AWS_ACCESS_KEY_ID`, `AWS_SECRET_ACCESS_KEY`, `AWS_DEFAULT_REGION`, `AWS_BUCKET`, and optionally `AWS_URL` / `AWS_ENDPOINT`

`TMPDIR`/`TEMP`/`TMP` are set to `/tmp` in the Docker image so PHP, Node, and Puppeteer agree on a writable temp directory.

## AWS hackathon stack (CloudFormation)

For the **S3 + CloudFront + Lambda + EC2** pipeline (static UI, capture API, Puppeteer worker), see [AGENTS.md](AGENTS.md) for contracts and [scripts/README.md](scripts/README.md) for packaging and deploy steps.

Quick path: create an artifact bucket, run `./scripts/deploy-stack.sh` with `ARTIFACT_BUCKET`, `VPC_ID`, and `SUBNET_ID`, then configure [web/static/config.js](web/static/config.js) and `./scripts/sync-frontend.sh`.

## License

This project is open-sourced software licensed under the [MIT license](https://opensource.org/licenses/MIT).
