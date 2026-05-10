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
}

// MARK: - AppDelegate

class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem!
    private let manager = CaffeinateManager()

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        guard let button = statusItem.button else { return }
        button.action = #selector(toggle)
        button.target = self

        if manager.isEnabled {
            manager.start()
        }
        manager.startWatchdog()
        updateIcon()
    }

    func applicationWillTerminate(_ notification: Notification) {
        manager.stop()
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

    private func updateIcon() {
        guard let button = statusItem.button else { return }
        let config = NSImage.SymbolConfiguration(pointSize: 14, weight: .medium)
        if manager.isEnabled {
            let image = NSImage(systemSymbolName: "cup.and.saucer.fill", accessibilityDescription: "Awake enabled")!
                .withSymbolConfiguration(config)!
            let colored = image.copy() as! NSImage
            colored.isTemplate = false
            colored.lockFocus()
            NSColor.systemBlue.set()
            NSRect(origin: .zero, size: colored.size).fill(using: .sourceAtop)
            colored.unlockFocus()
            button.image = colored
        } else {
            let image = NSImage(systemSymbolName: "cup.and.saucer.fill", accessibilityDescription: "Awake disabled")!
                .withSymbolConfiguration(config)!
            image.isTemplate = true
            button.image = image
        }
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
