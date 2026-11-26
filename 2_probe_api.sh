#!/bin/zsh
# Step 2: Probe the dashcam's API / file server
# Run this while connected to Qubo WiFi, after running 1_discover.sh

CAMERA_IP=$(cat /tmp/qubo_camera_ip.txt 2>/dev/null)
if [ -z "$CAMERA_IP" ]; then
  echo "Camera IP not found. Run 1_discover.sh first, or enter IP manually:"
  read -r CAMERA_IP
fi

echo "============================================"
echo " Probing Qubo API at $CAMERA_IP"
echo "============================================"
echo ""

# Common dashcam API endpoints (Qubo uses a chip from Novatek/Ambarella — many share similar APIs)
ENDPOINTS=(
  "/"
  "/index.html"
  "/api/info"
  "/api/device"
  "/api/files"
  "/cgi-bin/api.cgi?CMD=GetFileList"
  "/cgi-bin/api.cgi?CMD=GetDeviceInfo"
  "/sdcard/"
  "/DCIM/"
  "/video/"
  "/record/"
  "/?custom=1&cmd=3015"
  "/?custom=1&cmd=2001"
)

for endpoint in "${ENDPOINTS[@]}"; do
  url="http://${CAMERA_IP}${endpoint}"
  echo "--- GET $url ---"
  response=$(curl -s --max-time 5 "$url" 2>&1)
  if [ -n "$response" ]; then
    echo "$response" | head -30
  else
    echo "(no response)"
  fi
  echo ""
done

# Try FTP
echo "--- Trying FTP anonymous login ---"
curl -s --max-time 5 "ftp://$CAMERA_IP/" 2>&1 | head -20

echo ""
echo "--- Trying RTSP probe ---"
curl -s --max-time 5 -X OPTIONS "rtsp://$CAMERA_IP/live" 2>&1 | head -10

echo ""
echo "============================================"
echo " Copy everything above and share with Kiro"
echo "============================================"
