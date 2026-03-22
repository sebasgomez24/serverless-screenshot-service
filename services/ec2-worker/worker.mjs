/**
 * Polls S3 jobs/ for pending work, captures with Puppeteer, uploads screenshots/<job_id>.png.
 * Environment: DATA_BUCKET_NAME, AWS_REGION, POLL_INTERVAL_MS (optional), PUPPETEER_EXECUTABLE_PATH (optional).
 */

import { S3Client, ListObjectsV2Command, GetObjectCommand, PutObjectCommand } from '@aws-sdk/client-s3';
import puppeteer from 'puppeteer-core';

const bucket = process.env.DATA_BUCKET_NAME;
const region = process.env.AWS_REGION || 'us-east-1';
const pollMs = Number(process.env.POLL_INTERVAL_MS || 5000);
const executablePath = process.env.PUPPETEER_EXECUTABLE_PATH || '/usr/bin/chromium';

if (!bucket) {
  console.error('DATA_BUCKET_NAME is required');
  process.exit(1);
}

const s3 = new S3Client({ region });

async function streamToString(stream) {
  const chunks = [];
  for await (const chunk of stream) chunks.push(chunk);
  return Buffer.concat(chunks).toString('utf8');
}

async function listJobKeys() {
  const out = await s3.send(
    new ListObjectsV2Command({
      Bucket: bucket,
      Prefix: 'jobs/',
      MaxKeys: 100,
    }),
  );
  return (out.Contents || [])
    .map((o) => o.Key)
    .filter((k) => k && k.endsWith('.json'));
}

async function getJobJson(key) {
  const res = await s3.send(
    new GetObjectCommand({
      Bucket: bucket,
      Key: key,
    }),
  );
  const body = await streamToString(res.Body);
  return JSON.parse(body);
}

async function putJobJson(key, doc) {
  await s3.send(
    new PutObjectCommand({
      Bucket: bucket,
      Key: key,
      Body: JSON.stringify(doc),
      ContentType: 'application/json',
    }),
  );
}

async function putPng(key, buf) {
  await s3.send(
    new PutObjectCommand({
      Bucket: bucket,
      Key: key,
      Body: buf,
      ContentType: 'image/png',
      CacheControl: 'public, max-age=60',
    }),
  );
}

async function captureUrl(url) {
  const browser = await puppeteer.launch({
    executablePath,
    headless: true,
    args: [
      '--no-sandbox',
      '--disable-setuid-sandbox',
      '--disable-dev-shm-usage',
      '--disable-gpu',
      '--window-size=1280,720',
    ],
  });
  try {
    const page = await browser.newPage();
    await page.setViewport({ width: 1280, height: 720, deviceScaleFactor: 1 });
    await page.goto(url, { waitUntil: 'networkidle2', timeout: 120000 });
    const buf = await page.screenshot({ type: 'png', fullPage: false });
    return buf;
  } finally {
    await browser.close();
  }
}

function jobIdFromKey(key) {
  const base = key.replace(/^jobs\//, '').replace(/\.json$/, '');
  return base;
}

async function processJob(key, doc) {
  const jobId = jobIdFromKey(key);
  doc.status = 'processing';
  doc.updated_at = new Date().toISOString();
  await putJobJson(key, doc);

  try {
    const png = await captureUrl(doc.url);
    await putPng(`screenshots/${jobId}.png`, png);
    doc.status = 'complete';
    doc.completed_at = new Date().toISOString();
    delete doc.error;
    await putJobJson(key, doc);
    console.log('Completed job', jobId);
  } catch (e) {
    console.error('Job failed', jobId, e);
    doc.status = 'failed';
    doc.error = String(e?.message || e);
    doc.failed_at = new Date().toISOString();
    await putJobJson(key, doc);
  }
}

async function loop() {
  console.log('Worker started; bucket=', bucket, 'region=', region);
  for (;;) {
    try {
      const keys = await listJobKeys();
      let found = false;
      for (const key of keys) {
        let doc;
        try {
          doc = await getJobJson(key);
        } catch (e) {
          console.error('Failed to read', key, e);
          continue;
        }
        if (doc.status === 'pending') {
          found = true;
          await processJob(key, doc);
          break;
        }
      }
      if (!found) {
        await new Promise((r) => setTimeout(r, pollMs));
      }
    } catch (e) {
      console.error('Loop error', e);
      await new Promise((r) => setTimeout(r, pollMs));
    }
  }
}

loop();
