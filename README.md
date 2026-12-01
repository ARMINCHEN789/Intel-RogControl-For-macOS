# Intel-RogControl-For-macOS

## ROGcontrol 控制中心

经过WorkBuddy多次修改后适配 12700H，并增加了键盘神光同步、键盘呼吸颜色等功能（原版只有单一颜色，只能调节亮度，无法调节颜色，可能只适合ASUS ROG Zephyrus G14 (GA403WM)）。它基于 MHelper-0.3.1（https://github.com/FranciumOS-org/MHelper）与 RogControl 0.6.0（ROG Control for macOS on the ASUS ROG Zephyrus G14 (GA403WM)，原版仅支持 AMD CPU，https://github.com/thanhnndev/rog-control-macos）合并修改而成。ROGcontrol 已重新打包，加入中文语言包和内置扬声器与耳机的自动切换界面，并已通过认证。传感器部分使用 WorkBuddy 修改的 AsusWmi.kext，电源部分使用 12700H 专用的 IntelPower.kext 修改版。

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
