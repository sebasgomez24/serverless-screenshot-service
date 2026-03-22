"""
Lambda Function URL handler: POST /capture (or POST /) with JSON { "url": "https://..." }.
Writes jobs/<job_id>.json to the data bucket and returns { "job_id": "..." }.
"""

from __future__ import annotations

import base64
import json
import os
import re
import secrets
from datetime import datetime, timezone
from typing import Any
from urllib.parse import urlparse

import boto3

DATA_BUCKET = os.environ["DATA_BUCKET_NAME"]
s3 = boto3.client("s3")

_URL_RE = re.compile(r"^https?://", re.IGNORECASE)


def _response(
    status: int,
    body: dict[str, Any],
    *,
    event: dict[str, Any],
) -> dict[str, Any]:
    origin = None
    for key in ("origin", "Origin"):
        if key in event.get("headers") or {}:
            origin = (event.get("headers") or {}).get(key)
            break
    allow = origin or "*"
    return {
        "statusCode": status,
        "headers": {
            "Content-Type": "application/json",
            "Access-Control-Allow-Origin": allow,
            "Access-Control-Allow-Headers": "content-type",
            "Access-Control-Allow-Methods": "OPTIONS,GET,POST",
        },
        "body": json.dumps(body),
    }


def _parse_body(event: dict[str, Any]) -> dict[str, Any]:
    raw = event.get("body") or "{}"
    if event.get("isBase64Encoded"):
        raw = base64.b64decode(raw).decode("utf-8")
    try:
        return json.loads(raw) if isinstance(raw, str) else {}
    except json.JSONDecodeError:
        return {}


def _validate_url(url: str) -> str | None:
    url = (url or "").strip()
    if not url or not _URL_RE.match(url):
        return None
    parsed = urlparse(url)
    if parsed.scheme not in ("http", "https") or not parsed.netloc:
        return None
    return url


def handler(event: dict[str, Any], context: Any) -> dict[str, Any]:
    method = (
        (event.get("requestContext") or {})
        .get("http", {})
        .get("method")
        or event.get("requestContext", {})
        .get("httpMethod")
        or ""
    ).upper()

    if method == "OPTIONS":
        r = _response(204, {}, event=event)
        r["body"] = ""
        return r

    if method not in ("POST",):
        return _response(
            405,
            {"error": "Method not allowed"},
            event=event,
        )

    raw_path = (event.get("rawPath") or event.get("path") or "").rstrip("/") or "/"
    if raw_path not in ("/", "/capture"):
        return _response(404, {"error": "Not found"}, event=event)

    payload = _parse_body(event)
    target = _validate_url(str(payload.get("url", "")))
    if not target:
        return _response(
            400,
            {"error": "Invalid or missing url; expected http(s) URL in JSON body."},
            event=event,
        )

    job_id = secrets.token_hex(16)
    now = datetime.now(timezone.utc).isoformat().replace("+00:00", "Z")
    doc = {
        "url": target,
        "status": "pending",
        "created_at": now,
    }
    key = f"jobs/{job_id}.json"
    s3.put_object(
        Bucket=DATA_BUCKET,
        Key=key,
        Body=json.dumps(doc, separators=(",", ":")).encode("utf-8"),
        ContentType="application/json",
    )

    return _response(200, {"job_id": job_id}, event=event)
