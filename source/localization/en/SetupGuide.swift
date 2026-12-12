// First-run setup guide: detects the audio plug-in (RogAudio.driver + rogaudiod) and offers automatic or manual install.
// Constraints:
//  - The app has no root rights; automatic install goes through an osascript administrator prompt and a bundled script.
//  - The kext lives on the EFI partition and needs the ESP mounted + config.plist edited + a reboot; it cannot be
//    installed safely from the app, so only instructions are given.
//  - All checks are read-only; a UserDefaults flag controls the prompt, and --setup-guide reopens it on demand.
import AppKit
import Foundation

@MainActor
enum SetupGuide {
    static let seenKey = "setup.guide.seen.v1"
    static let driverPath = "/Library/Audio/Plug-Ins/HAL/RogAudio.driver"
    static var home: URL { FileManager.default.homeDirectoryForCurrentUser }
    static var daemonExe: URL { home.appendingPathComponent("Library/Application Support/RogControl/rogaudiod") }
    static var agentPlist: URL { home.appendingPathComponent("Library/LaunchAgents/com.itlmt7925.rogaudiod.plist") }

    struct Item {
        let name: String
        let ok: Bool
        let note: String
    }

    static func driverOK() -> Bool {
        FileManager.default.isExecutableFile(atPath: driverPath + "/Contents/MacOS/RogAudio")
    }
    static func daemonOK() -> Bool {
        FileManager.default.isExecutableFile(atPath: daemonExe.path) &&
            FileManager.default.fileExists(atPath: agentPlist.path)
    }
    static func kextOK() -> Bool {
        let p = Process(); p.executableURL = URL(fileURLWithPath: "/usr/sbin/kmutil"); p.arguments = ["showloaded"]
        let pipe = Pipe(); p.standardOutput = pipe
        try? p.run()
        let s = String(data: pipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
        return s.contains("com.itlmt7925.asuswmi")
    }
    static func items() -> [Item] {
        [
            Item(name: "Audio driver RogAudio.driver", ok: driverOK(),
                 note: driverOK() ? "Installed — CoreAudio sees ROG Speakers" : "Missing — sound effects unavailable"),
            Item(name: "Audio service rogaudiod", ok: daemonOK(),
                 note: daemonOK() ? "Installed and set to launch at login" : "Missing — no effects or mic noise reduction"),
            Item(name: "AsusWmi kext", ok: kextOK(),
                 note: kextOK() ? "Loaded — keys, lighting and fans work" : "Not loaded — needs EFI install and a reboot"),
        ]
    }
    static var needsSetup: Bool { !driverOK() || !daemonOK() }

    static func maybeShow() {
        guard !CommandLine.arguments.contains("--background") else { return }
        guard !CommandLine.arguments.contains("--setup-guide") else { show(force: true); return }
        guard !UserDefaults.standard.bool(forKey: seenKey) else { return }
        if needsSetup { show(force: false) }
        else { UserDefaults.standard.set(true, forKey: seenKey) }
    }

    static func show(force: Bool) {
        let alert = NSAlert()
        alert.alertStyle = .informational
        alert.messageText = force ? "Install ROG audio components" : "First run: install ROG audio components?"
        let state = items().map { "\($0.ok ? "●" : "○") \($0.name): \($0.note)" }.joined(separator: "\n")
        alert.informativeText = """
        The components below are needed for sound effects and noise reduction. You can install the audio driver and service
        automatically (an admin password is required), or read the manual steps.
        The kext lives on the EFI partition and needs the ESP mounted + OpenCore config.plist edited + a reboot, so it cannot
        be installed from the app — instructions only.

        \(state)
        """
        let auto = alert.addButton(withTitle: "Install audio components")
        _ = alert.addButton(withTitle: "Show manual steps")
        alert.addButton(withTitle: "Later")
        auto.keyEquivalent = ""
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
        let r = alert.runModal()
        UserDefaults.standard.set(true, forKey: seenKey)
        switch r {
        case .alertFirstButtonReturn:
            let done = NSAlert()
            done.alertStyle = .informational
            done.messageText = "Installation finished"
            done.informativeText = installAudio() + "\n\nAudio devices may take a few seconds to appear; reboot once if not."
            done.addButton(withTitle: "OK")
            done.runModal()
        case .alertSecondButtonReturn:
            showManual()
        default:
            break
        }
        if NSApp.windows.filter({ $0.isVisible }).isEmpty { NSApp.setActivationPolicy(.accessory) }
    }

    static func installAudio() -> String {
        guard let res = Bundle.main.resourceURL,
              FileManager.default.fileExists(atPath: res.appendingPathComponent("install-audio.sh").path) else {
            return "Bundled install script not found — please use the manual steps."
        }
        let script = res.appendingPathComponent("install-audio.sh").path
        let cmd = "bash '\(script)' '\(res.path)' '\(home.path)' '\(NSUserName())'"
        let p = Process(); p.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
        p.arguments = ["-e", "do shell script \"\(cmd)\" with administrator privileges"]
        let out = Pipe(); p.standardOutput = out; p.standardError = out
        do {
            try p.run()
            p.waitUntilExit()
            let text = String(data: out.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8)?
                .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            return p.terminationStatus == 0 ?
                "Installed the audio driver and service. Current state:\n" +
                    items().map { "\($0.ok ? "●" : "○") \($0.name)" }.joined(separator: "\n") +
                    (text.isEmpty ? "" : "\n\(text)") :
                "Install did not complete (cancelled or script error).\(text.isEmpty ? "" : "\n\(text)")\nSee the manual steps."
        } catch {
            return "Could not start install: \(error.localizedDescription)"
        }
    }

    static func showManual() {
        let a = NSAlert()
        a.alertStyle = .informational
        a.messageText = "Manual install steps"
        a.informativeText = """
        1) Audio driver (admin password) — run in Terminal:
           sudo bash "/Applications/RogControl.app/Contents/Resources/install-audio.sh" \\
             "/Applications/RogControl.app/Contents/Resources" "\(home.path)" "\(NSUserName())"

        2) Audio service: the script above also installs rogaudiod and its LaunchAgent;
           to reinstall only the service, run the bundled script with --daemon-only.

        3) kext (AsusWmi 0.3.3) — cannot be automated safely in the app:
           • Mount EFI: sudo diskutil mount disk0s1 (check the disk number with diskutil list)
           • Copy AsusWmi.kext to /Volumes/EFI/EFI/OC/Kexts/
           • Add its entry under Kernel → Add in config.plist (OpenCore Configurator / ProperTree)
           • Reboot, then confirm AsusWmi 0.3.3 is loaded in Diagnostics

        Release page and full notes: github.com/ARMINCHEN789/Intel-RogControl-For-macOS/releases
        """
        a.addButton(withTitle: "OK")
        a.addButton(withTitle: "Open release page")
        if a.runModal() == .alertSecondButtonReturn {
            NSWorkspace.shared.open(URL(string: "https://github.com/ARMINCHEN789/Intel-RogControl-For-macOS/releases")!)
        }
    }
}
