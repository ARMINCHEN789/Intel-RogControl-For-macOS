// 首次启动安装引导：检测音效控件（RogAudio.driver + rogaudiod），缺失时弹窗让用户选择自动安装或手动安装。
// 设计约束：
//  - App 无 root 权限，自动安装通过 osascript「管理员权限」弹系统密码框，脚本随 App 内置。
//  - kext 位于 EFI 分区，需挂载 ESP、改 config.plist 并重启，App 内不能安全自动完成，只给出说明与路径。
//  - 全部状态只读检测；是否弹窗由 UserDefaults 标志控制，用户关闭后不再打扰，可从命令行 --setup-guide 重新打开。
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
            Item(name: "音效驱动 RogAudio.driver", ok: driverOK(),
                 note: driverOK() ? "已安装，CoreAudio 能看到 ROG 扬声器" : "未安装，音效用不了"),
            Item(name: "音效服务 rogaudiod", ok: daemonOK(),
                 note: daemonOK() ? "已安装并设置为开机启动" : "未安装，缺少音效处理与降噪"),
            Item(name: "AsusWmi 驱动 (kext)", ok: kextOK(),
                 note: kextOK() ? "已加载，按键 / 灯光 / 风扇可用" : "未加载，需写入 EFI 分区并重启"),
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
        alert.messageText = force ? "安装 ROG 音效控件" : "首次运行：安装 ROG 音效控件？"
        let state = items().map { "\($0.ok ? "●" : "○") \($0.name)：\($0.note)" }.joined(separator: "\n")
        alert.informativeText = """
        下面的控件为本机音效与降噪所需。可自动安装音效驱动与服务（会请求管理员密码），或查看手动安装步骤。
        kext 位于 EFI 分区，需要挂载 ESP、修改 OpenCore config.plist 并重启，无法在 App 内自动完成，仅提供说明。

        \(state)
        """
        let auto = alert.addButton(withTitle: "自动安装音效控件")
        _ = alert.addButton(withTitle: "查看手动安装步骤")
        alert.addButton(withTitle: "以后再说")
        auto.keyEquivalent = ""
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
        let r = alert.runModal()
        UserDefaults.standard.set(true, forKey: seenKey)
        switch r {
        case .alertFirstButtonReturn:
            let done = NSAlert()
            done.alertStyle = .informational
            done.messageText = "安装结束"
            done.informativeText = installAudio() + "\n\n音效设备可能要几秒后才出现在系统里；若没有，请重启一次。"
            done.addButton(withTitle: "好")
            done.runModal()
        case .alertSecondButtonReturn:
            showManual()
        default:
            break
        }
        if NSApp.windows.filter({ $0.isVisible }).isEmpty { NSApp.setActivationPolicy(.accessory) }
    }

    // 通过系统授权对话框提权执行随 App 内置的安装脚本；脚本路径与用户信息由参数传入，避免写死路径。
    static func installAudio() -> String {
        guard let res = Bundle.main.resourceURL,
              FileManager.default.fileExists(atPath: res.appendingPathComponent("install-audio.sh").path) else {
            return "找不到内置安装脚本，请改用手动安装。"
        }
        let script = res.appendingPathComponent("install-audio.sh").path
        let cmd = "bash '\(script)' '\(res.path)' '\(home.path)' '\(NSUserName())'"
        let p = Process(); p.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
        p.arguments = ["-e", "do shell script \"\(cmd)\" with administrator privileges"]
        let out = Pipe(); p.standardOutput = out; p.standardError = out
        do {
            try p.run()
            p.waitUntilExit()               // 管理员对话框由系统 SecurityAgent 渲染，阻塞等待不影响其显示
            let text = String(data: out.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8)?
                .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            return p.terminationStatus == 0 ?
                "已安装音效驱动与服务。当前状态：\n" + items().map { "\($0.ok ? "●" : "○") \($0.name)" }.joined(separator: "\n") +
                    (text.isEmpty ? "" : "\n\(text)") :
                "安装未能完成（用户取消或脚本报错）。\(text.isEmpty ? "" : "\n\(text)")\n请查看手动安装步骤。"
        } catch {
            return "无法启动安装：\(error.localizedDescription)"
        }
    }

    static func showManual() {
        let a = NSAlert()
        a.alertStyle = .informational
        a.messageText = "手动安装步骤"
        a.informativeText = """
        1) 音效驱动（需管理员密码）——终端执行：
           sudo bash "/Applications/RogControl.app/Contents/Resources/install-audio.sh" \\
             "/Applications/RogControl.app/Contents/Resources" "\(home.path)" "\(NSUserName())"

        2) 音效服务：上面的脚本会一并安装 rogaudiod 与开机启动项；
           若只需重装服务，可运行 App 内置脚本并传 --daemon-only。

        3) kext（AsusWmi 0.3.3）——App 无法安全自动完成：
           • 挂载 EFI：sudo diskutil mount disk0s1（盘号以 diskutil list 为准）
           • 复制 AsusWmi.kext 到 /Volumes/EFI/EFI/OC/Kexts/
           • 用 OpenCore Configurator / ProperTree 在 config.plist 的 Kernel→Add 加入条目
           • 重启后在「诊断」里确认 AsusWmi 0.3.3 已加载

        发行包下载页与完整说明：github.com/ARMINCHEN789/Intel-RogControl-For-macOS/releases
        """
        a.addButton(withTitle: "好")
        a.addButton(withTitle: "打开发行页")
        if a.runModal() == .alertSecondButtonReturn {
            NSWorkspace.shared.open(URL(string: "https://github.com/ARMINCHEN789/Intel-RogControl-For-macOS/releases")!)
        }
    }
}
