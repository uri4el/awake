#!/bin/bash
set -e

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
INSTALL_DIR="$HOME/.local/bin"
PLIST_NAME="com.awake.app.plist"
LAUNCH_AGENTS="$HOME/Library/LaunchAgents"

echo "Building Awake..."
cd "$SCRIPT_DIR"
swift build -c release

BINARY="$SCRIPT_DIR/.build/release/Awake"
if [ ! -f "$BINARY" ]; then
    echo "ERROR: Build failed, binary not found."
    exit 1
fi

mkdir -p "$INSTALL_DIR"
cp "$BINARY" "$INSTALL_DIR/Awake"
chmod +x "$INSTALL_DIR/Awake"
echo "Installed binary to $INSTALL_DIR/Awake"

mkdir -p "$LAUNCH_AGENTS"
sed "s|__BINARY_PATH__|$INSTALL_DIR/Awake|g" "$SCRIPT_DIR/$PLIST_NAME" > "$LAUNCH_AGENTS/$PLIST_NAME"
launchctl unload "$LAUNCH_AGENTS/$PLIST_NAME" 2>/dev/null || true
launchctl load "$LAUNCH_AGENTS/$PLIST_NAME"
echo "LaunchAgent installed and loaded."

echo ""
echo "Awake installed successfully!"
echo "It will start automatically on login."
echo "Starting now..."
"$INSTALL_DIR/Awake" &
disown
