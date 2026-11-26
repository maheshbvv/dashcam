#!/bin/zsh
# Explore HERO_IOT subfolder and find video files

CAMERA_IP="192.168.1.1"
BASE="http://$CAMERA_IP:8080"
DEVICE_PATH="HERO_IOT/BC_FD_0C_66_27_5A"

echo "============================================"
echo " Exploring $DEVICE_PATH"
echo "============================================"
echo ""

echo "--- Contents of /$DEVICE_PATH/ ---"
curl -s "$BASE/$DEVICE_PATH/" 2>&1
echo ""
echo ""

echo "--- Checking one level deeper (parsing subfolders) ---"
subfolders=$(curl -s "$BASE/$DEVICE_PATH/" | grep -o 'href="/[^"]*/"' | sed 's/href="//;s/"$//' | grep -v '\.\.$' | grep -v "^/$")

if [ -n "$subfolders" ]; then
  echo "Subfolders found:"
  echo "$subfolders"
  echo ""

  echo "$subfolders" | while read -r sf; do
    echo "--- Contents of $sf ---"
    curl -s "$BASE$sf" 2>&1 | head -80
    echo ""
  done
else
  echo "(no subfolders, files may be listed directly above)"
fi

echo "============================================"
echo " Copy everything above and share with Kiro"
echo "============================================"
