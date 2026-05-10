# Awake

A lightweight macOS menu bar app that prevents system sleep using `caffeinate -s`. Single-click toggle with automatic process recovery.

## Features

- Menu bar icon (☕) toggles `caffeinate -s` on/off with a single click
- Blue icon = enabled, gray icon = disabled
- Watchdog: if the caffeinate process dies unexpectedly, it auto-restarts within 2 seconds
- Persists state across app restarts (remembers if you had it enabled)
- Auto-starts on login via LaunchAgent
- No Xcode required - builds with Swift Package Manager

## Requirements

- macOS 13+ (Ventura or later)
- Swift 5.9+ (included with Xcode Command Line Tools)

## Install

```bash
./install.sh
```

This will:
1. Build the release binary
2. Copy it to `~/.local/bin/Awake`
3. Install a LaunchAgent for auto-start on login
4. Start the app immediately

## Uninstall

```bash
./uninstall.sh
```

Removes the binary, LaunchAgent, and kills any running instance.

## Build Manually

```bash
swift build -c release
# Binary at .build/release/Awake
```

## Architecture

Single-file Swift app (`Sources/Awake/main.swift`) with two main components:

### AppDelegate
- Creates an `NSStatusItem` (menu bar icon)
- Handles click events to toggle state
- Updates icon color (blue = active, gray = inactive)

### CaffeinateManager
- Manages the `caffeinate -s` child process via Foundation's `Process`
- **Watchdog timer**: Runs every 2 seconds. If user's desired state is "enabled" but process is dead, restarts it.
- **Termination handler**: `Process.terminationHandler` provides immediate detection of process death, triggering restart without waiting for the timer.
- **Persistence**: Uses `UserDefaults` with key `awake.enabled` to store desired state.

### Auto-start
- LaunchAgent plist (`com.awake.app.plist`) registered at `~/Library/LaunchAgents/`
- `RunAtLoad: true` ensures the app starts on login
- `LSUIElement: true` in Info.plist hides the app from the Dock

## File Structure

```
awake/
├── Package.swift              # SwiftPM manifest
├── Sources/Awake/
│   ├── main.swift             # All app code
│   └── Info.plist             # App metadata (LSUIElement)
├── com.awake.app.plist        # LaunchAgent template
├── install.sh                 # Build + install + register
├── uninstall.sh               # Remove everything
└── README.md
```

## How the Watchdog Works

1. User clicks icon to enable -> `isEnabled = true` saved to UserDefaults
2. `caffeinate -s` process is started
3. A 2-second repeating timer checks: is `isEnabled == true` AND process not running? If so, restart.
4. Additionally, `Process.terminationHandler` fires immediately on process death for faster recovery.
5. When user clicks to disable -> `isEnabled = false` saved, process killed, watchdog stops restarting.

This dual mechanism (timer + termination handler) ensures recovery even if the termination handler fails to fire.

## Troubleshooting

- **Icon not appearing**: Ensure the app is running (`pgrep -f Awake`)
- **caffeinate not starting**: Check if another caffeinate instance is blocking (`pgrep caffeinate`)
- **Not auto-starting**: Verify LaunchAgent is loaded: `launchctl list | grep awake`
- **Reset state**: `defaults delete com.awake.app` (clears UserDefaults)
