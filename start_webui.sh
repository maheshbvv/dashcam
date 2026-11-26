#!/bin/zsh
# Start the Qubo dashcam web UI
# Must be connected to Qubo WiFi

cd "$(dirname "$0")/webui"

# Check camera is reachable first
if ! nc -z -w 3 192.168.1.1 8080 2>/dev/null; then
  echo ""
  echo "⚠️  Qubo camera not found at 192.168.1.1:8080"
  echo "   Connect to Qubo WiFi first, then run this script again."
  echo ""
  exit 1
fi

echo ""
echo "✅ Camera found — starting web UI..."
echo ""

# Open browser after a short delay (Mac only)
(sleep 1.5 && open "http://localhost:3200") &

node server.js
