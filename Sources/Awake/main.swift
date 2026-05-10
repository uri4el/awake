import Cocoa

// MARK: - CaffeinateManager

class CaffeinateManager {
    private var process: Process?
    private var watchdogTimer: Timer?
    private let stateKey = "awake.enabled"

    var isEnabled: Bool {
        get { UserDefaults.standard.bool(forKey: stateKey) }
        set { UserDefaults.standard.set(newValue, forKey: stateKey) }
    }

    func start() {
        guard process == nil || process?.isRunning == false else { return }
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/usr/bin/caffeinate")
        proc.arguments = ["-dis"]
        proc.terminationHandler = { [weak self] _ in
            DispatchQueue.main.async { self?.handleTermination() }
        }
        do {
            try proc.run()
            process = proc
        } catch {
            process = nil
        }
    }

    func stop() {
        watchdogTimer?.invalidate()
        watchdogTimer = nil
        if let proc = process, proc.isRunning {
            proc.terminate()
        }
        process = nil
    }

    func startWatchdog() {
        watchdogTimer?.invalidate()
        watchdogTimer = Timer.scheduledTimer(withTimeInterval: 2.0, repeats: true) { [weak self] _ in
            guard let self = self else { return }
            if self.isEnabled && (self.process == nil || self.process?.isRunning == false) {
                self.start()
            }
        }
    }

    private func handleTermination() {
        process = nil
        if isEnabled {
            start()
        }
    }

    /// Count all caffeinate processes system-wide
    static func globalCaffeinateCount() -> Int {
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/bin/sh")
        proc.arguments = ["-c", "pgrep caffeinate | wc -l"]
        let pipe = Pipe()
        proc.standardOutput = pipe
        proc.standardError = Pipe()
        do {
            try proc.run()
            proc.waitUntilExit()
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            if let str = String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines),
               let count = Int(str) {
                return count
            }
        } catch {}
        return 0
    }
}

// MARK: - AppDelegate

class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem!
    private let manager = CaffeinateManager()
    private var pollTimer: Timer?

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        guard let button = statusItem.button else { return }
        button.target = self
        button.action = #selector(handleClick)
        button.sendAction(on: [.leftMouseUp, .rightMouseUp])

        if manager.isEnabled {
            manager.start()
        }
        manager.startWatchdog()
        updateIcon()

        // Poll every 5 seconds to update badge count
        pollTimer = Timer.scheduledTimer(withTimeInterval: 5.0, repeats: true) { [weak self] _ in
            self?.updateIcon()
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        pollTimer?.invalidate()
        manager.stop()
    }

    @objc private func handleClick() {
        let event = NSApp.currentEvent!
        if event.type == .rightMouseUp {
            killAll()
        } else {
            toggle()
        }
    }

    @objc private func toggle() {
        if manager.isEnabled {
            manager.isEnabled = false
            manager.stop()
            manager.startWatchdog()
        } else {
            manager.isEnabled = true
            manager.start()
            manager.startWatchdog()
        }
        updateIcon()
    }

    private func killAll() {
        // Disable widget
        manager.isEnabled = false
        manager.stop()
        manager.startWatchdog()
        // Kill ALL caffeinate processes system-wide
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/usr/bin/killall")
        proc.arguments = ["caffeinate"]
        proc.standardError = Pipe()
        try? proc.run()
        proc.waitUntilExit()
        // Clean up any kiro PID files
        let fm = FileManager.default
        if let files = try? fm.contentsOfDirectory(atPath: "/tmp") {
            for f in files where f.hasPrefix("kiro-caffeinate-") {
                try? fm.removeItem(atPath: "/tmp/\(f)")
            }
        }
        updateIcon()
    }

    private func updateIcon() {
        guard let button = statusItem.button else { return }
        let count = CaffeinateManager.globalCaffeinateCount()
        let iconSize = NSSize(width: 22, height: 22)
        let image = NSImage(size: iconSize, flipped: false) { rect in
            // Draw coffee icon
            let config = NSImage.SymbolConfiguration(pointSize: 14, weight: .medium)
            let symbolName = "cup.and.saucer.fill"
            guard let symbol = NSImage(systemSymbolName: symbolName, accessibilityDescription: nil)?
                .withSymbolConfiguration(config) else { return false }

            if self.manager.isEnabled {
                let colored = symbol.copy() as! NSImage
                colored.isTemplate = false
                colored.lockFocus()
                NSColor.systemBlue.set()
                NSRect(origin: .zero, size: colored.size).fill(using: .sourceAtop)
                colored.unlockFocus()
                let symbolRect = NSRect(x: 0, y: (rect.height - colored.size.height) / 2,
                                        width: colored.size.width, height: colored.size.height)
                colored.draw(in: symbolRect)
            } else {
                let grayed = symbol.copy() as! NSImage
                grayed.isTemplate = false
                grayed.lockFocus()
                NSColor.white.withAlphaComponent(0.7).set()
                NSRect(origin: .zero, size: grayed.size).fill(using: .sourceAtop)
                grayed.unlockFocus()
                let symbolRect = NSRect(x: 0, y: (rect.height - grayed.size.height) / 2,
                                        width: grayed.size.width, height: grayed.size.height)
                grayed.draw(in: symbolRect)
            }

            // Draw red badge with count (top-right corner)
            if count > 0 {
                let badgeStr = "\(count)"
                let badgeFont = NSFont.systemFont(ofSize: 8, weight: .bold)
                let badgeAttrs: [NSAttributedString.Key: Any] = [
                    .font: badgeFont,
                    .foregroundColor: NSColor.white
                ]
                let textSize = (badgeStr as NSString).size(withAttributes: badgeAttrs)
                let badgeDiameter = max(textSize.width + 4, 12.0)
                let badgeRect = NSRect(x: rect.width - badgeDiameter,
                                       y: rect.height - badgeDiameter,
                                       width: badgeDiameter, height: badgeDiameter)
                let path = NSBezierPath(ovalIn: badgeRect)
                NSColor.systemRed.setFill()
                path.fill()

                let textRect = NSRect(x: badgeRect.midX - textSize.width / 2,
                                      y: badgeRect.midY - textSize.height / 2,
                                      width: textSize.width, height: textSize.height)
                (badgeStr as NSString).draw(in: textRect, withAttributes: badgeAttrs)
            }
            return true
        }
        image.isTemplate = false
        button.image = image
        button.title = ""
    }
}

// MARK: - Main

// Single-instance check: kill any other running Awake processes
let myPid = ProcessInfo.processInfo.processIdentifier
let pgrep = Process()
pgrep.executableURL = URL(fileURLWithPath: "/usr/bin/pgrep")
pgrep.arguments = ["-f", "Awake"]
let pipe = Pipe()
pgrep.standardOutput = pipe
try? pgrep.run()
pgrep.waitUntilExit()
let data = pipe.fileHandleForReading.readDataToEndOfFile()
if let output = String(data: data, encoding: .utf8) {
    for line in output.split(separator: "\n") {
        if let pid = Int32(line.trimmingCharacters(in: .whitespaces)), pid != myPid {
            kill(pid, SIGTERM)
        }
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.run()
