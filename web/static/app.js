(function () {
  const form = document.getElementById("capture-form");
  const urlInput = document.getElementById("url");
  const statusEl = document.getElementById("status");
  const preview = document.getElementById("preview");
  const jobIdEl = document.getElementById("job-id");

  const apiBase = (window.KODAK_API_BASE || "").replace(/\/?$/, "/");
  const cdnBase = (window.KODAK_CDN_BASE || "").replace(/\/?$/, "/");

  function setStatus(msg) {
    statusEl.textContent = msg;
  }

  function showImage(jobId) {
    const src = `${cdnBase}${encodeURIComponent(jobId)}.png`;
    preview.innerHTML = "";
    const img = document.createElement("img");
    img.alt = "Screenshot";
    img.src = src;
    img.width = 640;
    img.className =
      "max-h-[70vh] w-auto max-w-full rounded-lg border border-slate-200 bg-white shadow-md shadow-slate-900/10";
    preview.appendChild(img);
  }

  function probeImage(url) {
    return new Promise((resolve) => {
      const img = new Image();
      img.onload = () => resolve(true);
      img.onerror = () => resolve(false);
      img.src = url;
    });
  }

  async function pollUntilReady(jobId, maxAttempts) {
    const hint =
      "If this hangs, check EC2 worker logs and S3 jobs/ + screenshots/ prefixes.";
    const path = `${cdnBase}${encodeURIComponent(jobId)}.png`;
    for (let i = 0; i < maxAttempts; i++) {
      await new Promise((r) => setTimeout(r, 2000));
      const url = `${path}?t=${Date.now()}`;
      const ok = await probeImage(url);
      if (ok) {
        showImage(jobId);
        setStatus("Ready.");
        return;
      }
      setStatus(`Waiting for screenshot… (${i + 1}/${maxAttempts}) ${hint}`);
    }
    setStatus("Timed out waiting for image. " + hint);
  }

  form.addEventListener("submit", async (e) => {
    e.preventDefault();
    preview.innerHTML = "";
    jobIdEl.textContent = "";
    const url = (urlInput.value || "").trim();
    if (!apiBase || apiBase.includes("REPLACE")) {
      setStatus("Set window.KODAK_API_BASE in config.js (copy from config.example.js).");
      return;
    }
    if (!cdnBase || cdnBase.includes("REPLACE")) {
      setStatus("Set window.KODAK_CDN_BASE in config.js.");
      return;
    }
    setStatus("Submitting…");
    try {
      const captureUrl = new URL("capture", apiBase).toString();
      const res = await fetch(captureUrl, {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ url }),
      });
      const data = await res.json().catch(() => ({}));
      if (!res.ok) {
        setStatus(data.error || `Error ${res.status}`);
        return;
      }
      const jobId = data.job_id;
      if (!jobId) {
        setStatus("Unexpected response (no job_id).");
        return;
      }
      jobIdEl.textContent = jobId;
      setStatus("Job queued. Waiting for worker…");
      await pollUntilReady(jobId, 90);
    } catch (err) {
      setStatus(String(err));
    }
  });
})();
