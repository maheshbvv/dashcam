const express = require('express');
const fetch = require('node-fetch');
const http = require('http');
const path = require('path');
const os = require('os');

const app = express();
const PORT = 3200;

const CAMERA_IP = '192.168.1.1';
const CAMERA_PORT = 8080;
const CAMERA_BASE = `http://${CAMERA_IP}:${CAMERA_PORT}`;
const DEVICE_PATH = 'HERO_IOT/BC_FD_0C_66_27_5A';

// ── Static frontend ───────────────────────────────────────────────────────────
app.use(express.static(path.join(__dirname, 'public')));

// ── Health / camera status check ─────────────────────────────────────────────
app.get('/api/status', async (req, res) => {
  try {
    const r = await fetch(`${CAMERA_BASE}/${DEVICE_PATH}/`, { timeout: 4000 });
    res.json({ online: r.ok, camera: CAMERA_IP });
  } catch {
    res.json({ online: false, camera: CAMERA_IP });
  }
});

// ── List a folder (returns JSON array of items) ───────────────────────────────
// ?path=Recordings/19-Nov-2026
app.get('/api/list', async (req, res) => {
  const relPath = (req.query.path || '').replace(/^\/+/, '');
  const remotePath = relPath
    ? `${DEVICE_PATH}/${relPath}`
    : DEVICE_PATH;

  try {
    const r = await fetch(`${CAMERA_BASE}/${remotePath}/`, { timeout: 8000 });
    if (!r.ok) return res.status(r.status).json({ error: 'Camera returned ' + r.status });
    const html = await r.text();
    const items = parseIndex(html, relPath);
    res.json(items);
  } catch (e) {
    res.status(503).json({ error: 'Camera unreachable: ' + e.message });
  }
});

// ── Proxy / stream a file from the camera ────────────────────────────────────
// ?path=Recordings/19-Nov-2026/clip.mp4
app.get('/api/stream', async (req, res) => {
  const relPath = (req.query.path || '').replace(/^\/+/, '');
  if (!relPath) return res.status(400).send('Missing path');

  const url = `${CAMERA_BASE}/${DEVICE_PATH}/${relPath}`;

  // Forward Range header so the browser can seek inside the video
  const headers = {};
  if (req.headers.range) headers['Range'] = req.headers.range;

  try {
    const upstream = await fetch(url, { headers, timeout: 0 });
    res.status(upstream.status);
    // Forward relevant headers
    for (const h of ['content-type', 'content-length', 'content-range', 'accept-ranges']) {
      const v = upstream.headers.get(h);
      if (v) res.setHeader(h, v);
    }
    upstream.body.pipe(res);
  } catch (e) {
    res.status(503).send('Camera unreachable: ' + e.message);
  }
});

// ── Thumbnail proxy (for images) ──────────────────────────────────────────────
app.get('/api/thumb', async (req, res) => {
  const relPath = (req.query.path || '').replace(/^\/+/, '');
  if (!relPath) return res.status(400).send('Missing path');
  const url = `${CAMERA_BASE}/${DEVICE_PATH}/${relPath}`;
  try {
    const upstream = await fetch(url, { timeout: 10000 });
    res.status(upstream.status);
    const ct = upstream.headers.get('content-type');
    if (ct) res.setHeader('content-type', ct);
    upstream.body.pipe(res);
  } catch (e) {
    res.status(503).send('Camera unreachable');
  }
});

// ── HTML parser ───────────────────────────────────────────────────────────────
function parseIndex(html, currentPath) {
  const items = [];
  const re = /href="([^"?]+)"[^>]*>.*?<\/a>\s*<\/td>\s*<td[^>]*>&nbsp;([^<]*)<\/td>\s*<td[^>]*>&nbsp;&nbsp;([^<]*)<\/td>/g;
  let m;
  while ((m = re.exec(html)) !== null) {
    let href = m[1];
    const modified = m[2].trim();
    const size = m[3].trim();

    // Skip parent directory
    if (href.endsWith('/..') || href === '/') continue;

    // Strip the full /HERO_IOT/BC_.../  prefix so we get a path relative to device root
    const devicePrefix = `/${DEVICE_PATH}/`;
    if (href.startsWith(devicePrefix)) {
      href = href.slice(devicePrefix.length);
    }
    href = href.replace(/^\/+/, '');

    const isDir = size === '[DIRECTORY]';
    const name = href.split('/').filter(Boolean).pop() || href;

    // Determine file type
    const ext = name.split('.').pop().toLowerCase();
    let type = 'other';
    if (['mp4', 'avi', 'mov'].includes(ext)) type = 'video';
    else if (['jpg', 'jpeg', 'png'].includes(ext)) type = 'image';
    else if (isDir) type = 'dir';

    items.push({ name, path: href, type, modified, size, isDir });
  }
  return items;
}

// ── Start ─────────────────────────────────────────────────────────────────────
app.listen(PORT, '0.0.0.0', () => {
  const ifaces = os.networkInterfaces();
  const ips = [];
  for (const iface of Object.values(ifaces)) {
    for (const addr of iface) {
      if (addr.family === 'IPv4' && !addr.internal) ips.push(addr.address);
    }
  }

  console.log('\n🎥  Qubo Dashcam Web UI');
  console.log('─────────────────────────────────────');
  console.log(`  Local  : http://localhost:${PORT}`);
  ips.forEach(ip => console.log(`  Network: http://${ip}:${PORT}`));
  console.log('─────────────────────────────────────');
  console.log('  Open either address in any browser.');
  console.log('  Must be connected to Qubo WiFi.\n');
});
