#!/bin/zsh
# Installs a launchd job that runs the backup every Sunday at 9am
# Only downloads when the Qubo WiFi is reachable — safe to leave always-on

PLIST_PATH="$HOME/Library/LaunchAgents/com.qubo.backup.plist"
SCRIPT_PATH="$HOME/qubo-backup/3_backup.sh"
LOG_PATH="$HOME/qubo-backup/scheduler.log"

cat > "$PLIST_PATH" << EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN"
  "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key>
  <string>com.qubo.backup</string>

  <key>ProgramArguments</key>
  <array>
    <string>/bin/zsh</string>
    <string>$SCRIPT_PATH</string>
    <string>--all</string>
  </array>

  <key>StartCalendarInterval</key>
  <dict>
    <key>Weekday</key>
    <integer>0</integer>
    <key>Hour</key>
    <integer>9</integer>
    <key>Minute</key>
    <integer>0</integer>
  </dict>

  <key>StandardOutPath</key>
  <string>$LOG_PATH</string>
  <key>StandardErrorPath</key>
  <string>$LOG_PATH</string>

  <key>RunAtLoad</key>
  <false/>
</dict>
</plist>
EOF

launchctl unload "$PLIST_PATH" 2>/dev/null
launchctl load "$PLIST_PATH"

echo "✅ Scheduler installed: runs every Sunday at 9:00am"
echo "   It will silently skip if Qubo WiFi is not connected."
echo ""
echo "To run manually any time:"
echo "   cd ~/qubo-backup && ./3_backup.sh --all"
echo ""
echo "To uninstall the scheduler:"
echo "   launchctl unload ~/Library/LaunchAgents/com.qubo.backup.plist"
