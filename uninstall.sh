#!/bin/bash
set -e

INSTALL_DIR="$HOME/.local/bin"
PLIST_NAME="com.awake.app.plist"
LAUNCH_AGENTS="$HOME/Library/LaunchAgents"

echo "Stopping Awake..."
pkill -f "$INSTALL_DIR/Awake" 2>/dev/null || true
killall caffeinate 2>/dev/null || true

if [ -f "$LAUNCH_AGENTS/$PLIST_NAME" ]; then
    launchctl unload "$LAUNCH_AGENTS/$PLIST_NAME" 2>/dev/null || true
    rm "$LAUNCH_AGENTS/$PLIST_NAME"
    echo "LaunchAgent removed."
fi

if [ -f "$INSTALL_DIR/Awake" ]; then
    rm "$INSTALL_DIR/Awake"
    echo "Binary removed."
fi

echo "Awake uninstalled."
