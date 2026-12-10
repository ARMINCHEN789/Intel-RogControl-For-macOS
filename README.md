# Intel-RogControl-For-macOS

## ROGcontrol 控制中心

经过WorkBuddy多次修改后适配 12700H，并增加了键盘神光同步、键盘呼吸颜色等功能（原版只有单一颜色，只能调节亮度，无法调节颜色，可能只适合ASUS ROG Zephyrus G14 (GA403WM)）。它基于 MHelper-0.3.1（https://github.com/FranciumOS-org/MHelper）与 RogControl 0.6.0（ROG Control for macOS on the ASUS ROG Zephyrus G14 (GA403WM)，原版仅支持 AMD CPU，https://github.com/thanhnndev/rog-control-macos）合并修改而成。ROGcontrol 已重新打包，加入中文语言包和内置扬声器与耳机的自动切换界面，并已通过认证。传感器部分使用 WorkBuddy 修改的 AsusWmi.kext，电源部分使用 12700H 专用的 IntelPower.kext 修改版。

**功能键 / 修饰键（2026-12-02）**：针对 GU603ZM 补全并修正了 Fn+F1～F12、M1～M4 的键位，对照 Linux 上游 `hid-asus.c` / `asus-nb-wmi.c` 逐一核对（完整对照见 `source/docs/FN-HOTKEYS.md`）。其中 Fn+F1 与 M1 静音键此前在 macOS 下只显示图标、不出声也不静音：原因是 ALC285 的「内建输出」没有原生 mute 属性，且左右声道是独立的音量通道。现由 `rogkeyd` 接管 consumer `0xE2`，按一下保存所有声道音量并全部静音，再按一下恢复，左右声道同时生效；`0xEC` 是杂讯码已忽略。F2/F3 背光、F4 AURA、F5 性能模式、F7/F8 亮度、F9 显示切换、F11 睡眠、F12 飞行模式、M3 麦克风静音、M4 ROG 控制中心均已对应；F10 触控板开关仍在 roadmap。**重装 / 重新编译后必须重勾权限**：`build-rogkeys.sh --install` 每次都会生成新的 `rogkeyd.app` 二进制，macOS 会把它当成新 App、原有授权随之失效，表现就是静音键等按键不再响应（日志里出现 `no Input Monitoring access`）。处理办法：打开「系统设置 → 隐私与安全性 → 输入监控」，先删掉列表里旧的 `rogkeyd`（若有），再点「+」重新添加 `~/Library/Application Support/RogControl/rogkeyd.app` 并勾选；同样到「辅助功能」里删旧项、重新添加并勾选同一个 App（Fn+F9 拦截 Cmd+P 需要辅助功能）。也可以在 ROG Control → Doctor → Fix it 里自动修复。授权后需要注销并重新登录（或重启）才对自启的守护进程生效。**懒人办法**：运行 `bash source/scripts/regrant-rogkeyd.sh`，它会读取当前 rogkeyd 二进制的 cdhash，自动刷新系统隐私库里的「输入监控」和「辅助功能」两条授权并重启守护进程，只需输入一次管理员密码，不用再去系统设置里删旧项、拖 app。每次 `build-rogkeys.sh --install` 生成新二进制后跑一次即可。

## 新增板块：显卡 / 硬盘 / 网卡

v0.6.4 Layout19 起，主界面在原「传感器与风扇 / 模式」之外新增三张只读信息卡，原有硬件控制（模式、风扇、键盘灯光、音频、麦克风）保持不变：

| 板块 | 显示内容 | 数据来源 |
| --- | --- | --- |
| **显卡** | 显卡温度、功耗、核心频率、GPU 利用率 | 温度 / 功耗走 AsusWmi 传感器；利用率取 `kern.nvgutil ÷ 100`；读不到时显示「不可用」，不拿风扇转速顶替 |
| **硬盘** | 系统卷总容量、占用条、可用空间（APFS 共享空间） | `statfs` 读取系统卷 `/` |
| **网卡** | 已连接接口（`en*` IPv4）、实时 ↓ / ↑ 速率、最近 60 秒曲线 | `getifaddrs` + 接口字节计数每秒采样；无接口 / 无数据时显示 `–` |

三张卡都是纯读取，不写入任何硬件寄存器；数据缺失时统一显示 `–` / 「不可用」，不会用假值填充。

## 最新版本下载

| 版本 | 说明 | 下载 |
| --- | --- | --- |
| **v0.6.4-rogaudio-v4** | **音效控件 + 界面数据修正版**：新增可安装的 ROG 音效控件（RogAudio.driver + rogaudiod），首次启动引导自动/手动安装；修复切换爆音、声音小、音乐低音薄；恢复功耗白色虚线、CPU 图表与电池百分比、菜单栏真机温度/功耗、充电上限高亮、「保持充电上限」/「人声」文案 | [Releases](https://github.com/ARMINCHEN789/Intel-RogControl-For-macOS/releases/tag/v0.6.4-rogaudio-v4) |
| v0.6.4-layout19-v3 | **键盘灯光修复 + 新界面版**：修复「颜色换不了、只有一盏红灯」；键盘灯光面板按 0.6.3 还原；主界面新增显卡 / 硬盘 / 网卡三块；设置面板型号改为 GU603ZM；诊断移除 ROG 扬声器；模式卡片与左列底部齐平 | [Releases](https://github.com/ARMINCHEN789/Intel-RogControl-For-macOS/releases/tag/v0.6.4-layout19-v3) |
| v0.6.3-bilingual | 0.6.3 中英双语自动切换修改版 | [Releases](https://github.com/ARMINCHEN789/Intel-RogControl-For-macOS/releases/tag/v0.6.3-bilingual) |

> **键盘颜色为什么之前换不了（v3 已修复）**：颜色报文走 HID feature report `0x5D`（17 字节），旧代码却要求接口的 `MaxFeatureReportSize ≥ 93`（即 0x5D 本身）。N-KEY 键盘实际只暴露 **61 / 64** 字节的接口，过滤后设备列表为空，一条报文都没发出，只剩驱动固定的红色。现已改为按报文真实长度筛选、按接口真实容量补齐，并在 `神光同步` / `键盘亮度` 写入驱动后补发颜色（驱动的 `ASUS_SET_AURA` 只写红色）。自检：`RogControl_zh.bin --aura-test` → `aura 0x5D interface available: true`。逐条记录见 `source/docs/CHANGES-0.6.4-v3.md`。

> **ROG 音效控件（v4）**：v3 及更早版本的音效面板需要另装 `RogAudio.driver` + `rogaudiod` 才会真正生效。v4 起发行包内置整套控件，首次打开 App 会引导自动安装（需管理员密码）或查看手动步骤；硬件 kext 六件套（CPU 读取 3 + GPU 读取/门控 2 + AsusWmi）已随包提供（主包 `audio-controls/kexts/` 或独立包 `RogControl-kexts-bundle.zip`），因涉及 EFI 分区仍需手动写入并重启。详见 Release `v0.6.4-rogaudio-v4` 与附件 `CHANGES-0.6.4-v4-rogaudio.md`。逐条记录见工作区 `CHANGES-0.6.4-v4-rogaudio.md`。

## 截图

![主界面 - 新增显卡 / 硬盘 / 网卡板块](screenshots/07-main-newpanels.png)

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
| RogControl.app（中英双语 + 扬声器切换） | App | 源码 `source/macos/RogControl/RogControl.swift`、`AuraColor.swift`、`HardwareCards.swift`（显卡 / 硬盘 / 网卡卡片）；双语编译目录见 Release 附件 `*-source.zip`（`localization/zh`、`localization/en`）；音频标签注入库 `release/RogControl.app/Contents/Resources/libRogAudioLabel.dylib` |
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
