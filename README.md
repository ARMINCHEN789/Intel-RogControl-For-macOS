# Intel-RogControl-For-macOS

## ROGcontrol 控制中心

经过WorkBuddy多次修改后适配 12700H，并增加了键盘神光同步、键盘呼吸颜色等功能（原版只有单一颜色，只能调节亮度，无法调节颜色，可能只适合ASUS ROG Zephyrus G14 (GA403WM)）。它基于 MHelper-0.3.1（https://github.com/FranciumOS-org/MHelper）与 RogControl 0.6.0（ROG Control for macOS on the ASUS ROG Zephyrus G14 (GA403WM)，原版仅支持 AMD CPU，https://github.com/thanhnndev/rog-control-macos）合并修改而成。ROGcontrol 已重新打包，加入中文语言包和内置扬声器与耳机的自动切换界面，并已通过认证。传感器部分使用 WorkBuddy 修改的 AsusWmi.kext，电源部分使用 12700H 专用的 IntelPower.kext 修改版。

**功能键 / 修饰键（2026-12-02）**：针对 GU603ZM 补全并修正了 Fn+F1～F12、M1～M4 的键位，对照 Linux 上游 `hid-asus.c` / `asus-nb-wmi.c` 逐一核对（完整对照见 `source/docs/FN-HOTKEYS.md`）。其中 Fn+F1 与 M1 静音键此前在 macOS 下只显示图标、不出声也不静音：原因是 ALC285 的「内建输出」没有原生 mute 属性，且左右声道是独立的音量通道。现由 `rogkeyd` 接管 consumer `0xE2`，按一下保存所有声道音量并全部静音，再按一下恢复，左右声道同时生效；`0xEC` 是杂讯码已忽略。F2/F3 背光、F4 AURA、F5 性能模式、F7/F8 亮度、F9 显示切换、F11 睡眠、F12 飞行模式、M3 麦克风静音、M4 ROG 控制中心均已对应；F10 触控板开关仍在 roadmap。**重装 / 重新编译后必须重勾权限**：`build-rogkeys.sh --install` 每次都会生成新的 `rogkeyd.app` 二进制，macOS 会把它当成新 App、原有授权随之失效，表现就是静音键等按键不再响应（日志里出现 `no Input Monitoring access`）。处理办法：打开「系统设置 → 隐私与安全性 → 输入监控」，先删掉列表里旧的 `rogkeyd`（若有），再点「+」重新添加 `~/Library/Application Support/RogControl/rogkeyd.app` 并勾选；同样到「辅助功能」里删旧项、重新添加并勾选同一个 App（Fn+F9 拦截 Cmd+P 需要辅助功能）。也可以在 ROG Control → Doctor → Fix it 里自动修复。授权后需要注销并重新登录（或重启）才对自启的守护进程生效。**懒人办法**：运行 `bash source/scripts/regrant-rogkeyd.sh`，它会读取当前 rogkeyd 二进制的 cdhash，自动刷新系统隐私库里的「输入监控」和「辅助功能」两条授权并重启守护进程，只需输入一次管理员密码，不用再去系统设置里删旧项、拖 app。每次 `build-rogkeys.sh --install` 生成新二进制后跑一次即可。

## 截图

![主界面 - 传感器与风扇](screenshots/01-main.png)

![主界面 - 控制面板](screenshots/02-main2.png)

![诊断界面](screenshots/03-diagnosis.png)

![键盘灯效设置](screenshots/04-keyboard.png)

![诊断 - 全部检查通过](screenshots/05-diagnosis-ok.png)

![设置界面](screenshots/06-settings.png)

## 目录结构

| 目录 | 说明 |
| --- | --- |
| `source/` | 上游 rog-control-macos 源码（含 kexts、macOS App、构建脚本） |
| `release/` | 重新打包后的安装文件：RogControl.app、rogkeyd.app、各 kext |
| `screenshots/` | 界面截图 |

## 修改版源文件清单

| 组件 | 类型 | 源文件 / 位置 |
| --- | --- | --- |
| RogControl.app（中文版 + 扬声器切换） | App | 源码 `source/macos/RogControl/RogControl.swift`；音频标签注入库 `release/RogControl.app/Contents/Resources/libRogAudioLabel.dylib` |
| rogkeyd.app（键盘守护） | App | 源码 `source/macos/RogKeys/rogkeyd.swift`；构建脚本 `source/scripts/build-rogkeys.sh` |
| AsusWmi.kext（传感器，WorkBuddy 修改版） | Kext 源码 | `source/kexts/AsusWmi/AsusWmi.cpp`、`asuswmi_abi.h`、`kmod_info.c` |
| IntelPower.kext（12700H 电源专用修改版） | Kext 二进制 | `release/IntelPower.kext`（无源码工程，仅提供编译后的 kext） |
| HWPRequestFix.kext | Kext 二进制 | `release/HWPRequestFix.kext` |
| SMCNvidiaGPU.kext | Kext 二进制 | `release/SMCNvidiaGPU.kext` |
| StrixDgpuGate.kext | Kext 二进制 | `release/StrixDgpuGate.kext`（源码 `source/kexts/StrixDgpuGate/StrixDgpuGate.cpp`） |

## 致谢

- Francium — MHelper-0.3.1：https://github.com/FranciumOS-org/MHelper
- thanhnndev — RogControl 0.6.0：https://github.com/thanhnndev/rog-control-macos
- 黄家慧 zzzyy678 — SMCNvidiaGPU：https://github.com/zzzyy678/SMCNvidiaGPU
