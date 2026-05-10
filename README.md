# Awake

A lightweight macOS menu bar app that prevents system sleep using `caffeinate -dis`. Single-click toggle with automatic process recovery and a badge showing all active caffeinate processes.

## Features

- Menu bar icon (cup & saucer) toggles `caffeinate -dis` on/off with a single click
- Blue icon = widget enabled, white/gray icon = widget disabled
- Red badge counter shows total caffeinate processes system-wide (polls every 5s)
- Right-click: kill ALL caffeinate processes and reset (nuclear option for cleanup)
- Watchdog: if the caffeinate process dies unexpectedly, auto-restarts within 2 seconds
- Persists state across app restarts (remembers if you had it enabled)
- Auto-starts on login via LaunchAgent
- No Xcode required - builds with Swift Package Manager

## Kiro Integration

Includes hooks for Kiro CLI that start caffeinate during response generation:
- `userPromptSubmit` hook starts `caffeinate -dis`
- `stop` hook kills it when response completes
- Each session is isolated (uses kiro-cli-chat PID as key)
- Multiple parallel sessions each get their own caffeinate process
- Badge counter reflects all active processes (widget + kiro sessions)

Hook files: `~/.kiro/hooks/pre-response-caffeinate.sh` and `~/.kiro/hooks/post-response-caffeinate.sh`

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

## Usage

| Action | Effect |
|--------|--------|
| Left-click | Toggle widget's caffeinate on/off |
| Right-click | Kill ALL caffeinate processes, disable widget, reset badge to 0 |

## Architecture

Single-file Swift app (`Sources/Awake/main.swift`) with two main components:

### AppDelegate
- Creates an `NSStatusItem` (menu bar icon)
- Left-click toggles, right-click kills all
- Draws icon with red badge overlay showing process count
- Polls every 5 seconds to update badge

### CaffeinateManager
- Manages the widget's own `caffeinate -dis` child process
- **Watchdog timer**: Every 2 seconds, if user wants enabled but process is dead, restarts it
- **Termination handler**: Immediate detection via `Process.terminationHandler`
- **Persistence**: `UserDefaults` key `awake.enabled`
- **Global count**: `pgrep caffeinate | wc -l` for badge

### Auto-start
- LaunchAgent plist at `~/Library/LaunchAgents/com.awake.app.plist`
- `RunAtLoad: true` starts on login
- `LSUIElement: true` hides from Dock

### Single-instance
- On launch, kills any other running Awake processes via `pgrep`

## File Structure

```
awake/
├── Package.swift              # SwiftPM manifest (macOS 13+)
├── Sources/Awake/
│   ├── main.swift             # All app code (~160 lines)
│   └── Info.plist             # LSUIElement + bundle ID
├── com.awake.app.plist        # LaunchAgent template
├── install.sh                 # Build + install + register
├── uninstall.sh               # Remove everything
└── README.md
```

## Troubleshooting

- **Icon not appearing**: Check `pgrep -f Awake`
- **Badge stuck**: Right-click to kill all, then left-click to re-enable
- **Not auto-starting**: `launchctl list | grep awake`
- **Reset state**: `defaults delete com.awake.app`
- **Kiro hooks not firing**: Hooks only work in sessions started after config change. Check `/hooks` command in Kiro.
