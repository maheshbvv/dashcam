#!/bin/zsh
# Step 1: Discover Qubo dashcam on the network
# Run this while connected to Qubo WiFi

echo "============================================"
echo " Qubo Dashcam Network Discovery"
echo "============================================"
echo ""

# Find our own IP and gateway
MY_IP=$(ipconfig getifaddr en0 2>/dev/null || ipconfig getifaddr en1 2>/dev/null)
GATEWAY=$(netstat -rn | awk '/default/{print $2; exit}')

echo "Your Mac IP   : $MY_IP"
echo "Likely camera : $GATEWAY"
echo ""

# Try common dashcam IPs
CANDIDATES=("$GATEWAY" "192.168.1.1" "192.168.0.1" "192.168.43.1" "192.168.2.1" "10.0.0.1")

echo "--- Pinging candidates ---"
CAMERA_IP=""
for ip in "${CANDIDATES[@]}"; do
  result=$(ping -c 1 -W 1 "$ip" 2>&1)
  if echo "$result" | grep -q "1 packets received"; then
    echo "✅ RESPONDING: $ip"
    CAMERA_IP="$ip"
  else
    echo "❌ No response: $ip"
  fi
done

echo ""
if [ -z "$CAMERA_IP" ]; then
  # Try ARP scan of whole subnet
  echo "No common IPs responded. Scanning full subnet..."
  SUBNET=$(echo "$MY_IP" | cut -d. -f1-3)
  for i in $(seq 1 254); do
    ping -c 1 -W 1 "$SUBNET.$i" &>/dev/null && echo "✅ Found device: $SUBNET.$i" &
  done
  wait
  echo "Subnet scan complete."
else
  echo "Camera IP found: $CAMERA_IP"
  echo ""
  echo "--- Scanning open ports on $CAMERA_IP ---"
  # Check common ports: 80 (HTTP), 21 (FTP), 554 (RTSP), 8080 (alt HTTP), 7878, 8888
  for port in 21 80 554 1935 7878 8080 8554 8888; do
    nc -z -w 2 "$CAMERA_IP" "$port" 2>/dev/null && echo "✅ Port $port OPEN" || echo "   Port $port closed"
  done

  echo ""
  echo "--- Trying HTTP on port 80 ---"
  curl -s --max-time 5 "http://$CAMERA_IP/" | head -50

  echo ""
  echo "--- Trying HTTP on port 8080 ---"
  curl -s --max-time 5 "http://$CAMERA_IP:8080/" | head -50

  echo ""
  echo "--- Saving camera IP for next scripts ---"
  echo "$CAMERA_IP" > /tmp/qubo_camera_ip.txt
  echo "Saved to /tmp/qubo_camera_ip.txt"
fi

echo ""
echo "============================================"
echo " Copy everything above and share with Kiro"
echo "============================================"
