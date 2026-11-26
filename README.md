# Qubo Pro Dashcam — WiFi Backup & Web Viewer

A set of tools to back up and browse footage from a **Qubo Pro dashcam** directly over its built-in WiFi hotspot — no SD card reader, no USB cable, no cloud subscription required.

---

## The Problem This Solves

The Qubo Pro dashcam syncs recordings to its companion phone app over its own WiFi hotspot. This works fine until you add an **Android Auto dongle**: the dongle takes over the phone's WiFi connection, so the Qubo app loses its link to the camera and stops receiving footage. The SD card keeps recording, but nothing reaches your phone.

This project works around that entirely. Instead of relying on the Qubo app, it talks directly to the camera's built-in HTTP file server — the same network the app uses, but accessed from your Mac or any browser on the same WiFi network.

---

## How It Works

When the dashcam is powered on, it creates a WiFi hotspot (`192.168.1.x` subnet by default). On port `8080`, it runs a plain HTTP file server that exposes the full contents of the SD card. Your devices can browse and download files directly from this server without any special drivers or the Qubo app.

```
[ Qubo Dashcam ]
       |
   WiFi hotspot (192.168.1.1:8080)
       |
[ Your Mac / Phone ]  ←── this project
```

The footage is organised on the SD card under:

```
HERO_IOT/<device-MAC>/
  Recordings/
    DD-Mon-YYYY/     ← one folder per driving day
      *.mp4
  Images/
    DD-Mon-YYYY/
      *.jpg
  Timelapse/
    DD-Mon-YYYY/
      *.mp4
  Recordings/Emergency00/
      *.mp4          ← collision/G-sensor triggered clips
```

---

## What's in This Repo

| File | What it does |
|---|---|
| `start_webui.sh` | **Start here.** Checks camera, opens the web UI |
| `3_backup.sh` | Download new footage to your Mac |
| `install_scheduler.sh` | Schedule weekly automatic backups |
| `webui/server.js` | Express proxy server — bridges browser to camera |
| `webui/public/index.html` | The browser UI |
| `1_discover.sh` | Network discovery (run once to find camera IP) |
| `2_probe_api.sh` | Port/API probe (used during initial setup) |
| `explore_folders.sh` | Folder structure explorer (used during initial setup) |

---

## Requirements

- **macOS** (the scripts use zsh; the web UI works on any OS with Node.js)
- **Node.js 18+** — check with `node --version`
- Your Mac and the Qubo dashcam on the **same WiFi network** (the Qubo's hotspot)

Install Node.js dependencies once:

```zsh
cd webui && npm install
```

---

## Quickstart

### 1. Connect to Qubo WiFi

On your Mac, switch WiFi to the Qubo dashcam's hotspot. The network name starts with `QUBO_` or similar. The camera must be powered on (engine running, or parking mode active).

> ⚠️ While connected to Qubo WiFi you won't have internet access. That's expected — the camera's hotspot is an isolated network.

### 2. Start the web UI

```zsh
cd ~/qubo-backup
./start_webui.sh
```

Your browser opens automatically at `http://localhost:3200`.

The terminal also prints a **network address** like `http://192.168.1.11:3200`. Open that on your phone (while your phone is also connected to Qubo WiFi) to browse from there.

### 3. Browse and play footage

The UI has four tabs:

| Tab | Contents |
|---|---|
| 📹 Recordings | All dashcam clips, organised by date |
| 📷 Images | Snapshots, organised by date |
| ⏱ Timelapse | Timelapse recordings, organised by date |
| 🚨 Emergency | Collision / G-sensor triggered clips |

Tap a date folder → tap a clip → it plays inline, streamed directly from the camera. Nothing is downloaded unless you explicitly click **Download this clip**.

The seek bar works fully: you can scrub to any point in a clip without waiting for it to download.

---

## Backing Up Footage

If you want a local copy of footage on your Mac, use the backup script instead of (or alongside) the web UI.

### Download only new recordings

```zsh
./3_backup.sh
```

Skips any files already downloaded. Safe to run repeatedly.

### Download everything (recordings + images + timelapse)

```zsh
./3_backup.sh --all
```

### Download emergency clips only

```zsh
./3_backup.sh --emergency
```

Files are saved to `~/qubo-backup/recordings/`, mirroring the camera's folder structure:

```
~/qubo-backup/recordings/
  Recordings/
    19-Nov-2026/
      clip_001.mp4
      clip_002.mp4
    18-Nov-2026/
      ...
  Images/
  Timelapse/
```

A log of every download run is kept at `~/qubo-backup/backup.log`.

---

## Weekly Automatic Backups

Install a macOS launch agent that runs `3_backup.sh --all` every Sunday at 9 am:

```zsh
./install_scheduler.sh
```

The job checks camera reachability before doing anything — if you're not on Qubo WiFi when it fires, it exits silently without errors.

To remove the scheduler:

```zsh
launchctl unload ~/Library/LaunchAgents/com.qubo.backup.plist
```

---

## Using From Your Phone

You don't need to be on a Mac to use the web UI. Any device connected to the Qubo WiFi hotspot can open the UI in a browser:

1. Connect your phone to the Qubo dashcam's WiFi
2. Start the server on your Mac: `./start_webui.sh`
3. On your phone, open the network address printed in the terminal (e.g. `http://192.168.1.11:3200`)

The UI is fully responsive and works on mobile Safari and Chrome.

> If your Mac is not available, the web UI won't run — it requires Node.js running on a device. Phone-only access would need a different setup (not covered here).

---

## If Your Camera IP Is Different

The default camera IP is `192.168.1.1`. If your Qubo uses a different subnet, run the discovery script while connected to Qubo WiFi:

```zsh
./1_discover.sh
```

It will scan the network and find the camera. Then update the `CAMERA_IP` value at the top of both `webui/server.js` and `3_backup.sh`.

---

## Troubleshooting

**"Camera not reachable" when starting the web UI**
- Confirm your Mac's WiFi is on the Qubo hotspot, not your home network
- Make sure the dashcam is powered on
- Try running `ping 192.168.1.1` — if it times out, the camera may be using a different IP (run `1_discover.sh`)

**Videos won't play / buffer endlessly**
- The camera's WiFi is slower than your home network. Clips typically start within 2–5 seconds.
- If a clip refuses to load, try downloading it instead with the Download button.

**Backup script downloads 0 new files**
- Files already in `~/qubo-backup/recordings/` are skipped by filename. If you deleted local copies and want to re-download, remove the corresponding local folder first.

**The scheduler ran but nothing downloaded**
- Check `~/qubo-backup/backup.log` for the last run timestamp and any error messages.
- The scheduler only runs when your Mac is awake and connected to Qubo WiFi at 9 am Sunday.

---

## Technical Notes

- The camera exposes a standard HTTP directory listing on port `8080`. No proprietary API or authentication is required.
- Port `554` (RTSP) is also open on the camera and can be used for live view, but is not used by these tools.
- The web UI proxies all requests through the local Node.js server. This avoids CORS issues that would prevent a plain HTML file from fetching from `192.168.1.1` directly.
- HTTP `Range` headers are forwarded by the proxy, which is what allows the browser's native `<video>` seek bar to work without downloading the full file first.
- The device folder name (`BC_FD_0C_66_27_5A`) is the dashcam's MAC address. It won't change unless you factory-reset the camera.

---

## Repo Structure

```
qubo-backup/
├── README.md
├── start_webui.sh          # Launch the web UI
├── 3_backup.sh             # Download footage to Mac
├── install_scheduler.sh    # Set up weekly backup schedule
├── 1_discover.sh           # Find camera on network
├── 2_probe_api.sh          # Probe camera ports/API
├── explore_folders.sh      # Explore SD card folder structure
├── explore_folders2.sh     # Explore device subfolder
└── webui/
    ├── package.json
    ├── server.js           # Express proxy + API
    └── public/
        └── index.html      # Browser UI
```

---

## License

MIT — do whatever you want with it.
