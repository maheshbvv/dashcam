#!/bin/zsh
# Explore the folder structure to find video files

CAMERA_IP="192.168.1.1"

echo "============================================"
echo " Exploring Qubo folders for video files"
echo "============================================"
echo ""

# Check the most likely folders
FOLDERS=(
  "HERO_IOT"
  "DCIM"
  "Recordings"
  "Movies"
)

for folder in "${FOLDERS[@]}"; do
  echo "--- Contents of /$folder/ ---"
  curl -s "http://$CAMERA_IP:8080/$folder/" 2>&1 | head -100
  echo ""
  echo ""
done

echo "--- Looking for subfolders in HERO_IOT ---"
# Parse HTML to find subdirectories
subfolders=$(curl -s "http://$CAMERA_IP:8080/HERO_IOT/" | grep -o 'href="[^"]*/"' | sed 's/href="//;s/\/"$//' | grep -v "^\\.\\.")

if [ -n "$subfolders" ]; then
  echo "Found subfolders:"
  echo "$subfolders"
  echo ""
  
  # Explore first level subfolders
  echo "$subfolders" | while read -r subfolder; do
    echo "--- Contents of /HERO_IOT/$subfolder/ ---"
    curl -s "http://$CAMERA_IP:8080/HERO_IOT/$subfolder/" 2>&1 | head -50
    echo ""
  done
fi

echo "============================================"
echo " Copy everything above and share with Kiro"
echo "============================================"
