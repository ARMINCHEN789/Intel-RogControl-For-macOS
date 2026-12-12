# RogControl 0.6.4 — 135W 功耗上限 + 自定义按钮高亮修正版

基于 `v0.6.4-rogaudio-v4`。本次修正两处：

## 1. 功耗上限放开到 135W
- 持续功耗（SPL/PL1）滑块上限提升至 135W，同步修改 kext 的 AC 功率范围。
- 实测收益（Geekbench 7，MacBookPro16,2）：
  - CPU 单核 1577、多核 6562（较 80W 略有提高）
  - GPU Compute 70654（约 +10%）

## 2. 自定义（Manual）按钮数值高亮
- 主窗口模式按钮与菜单栏弹窗中，自定义按钮的「持续功耗上限」数值随设定高亮：
  设 80W 显示红色高亮的 **80**，设 135W 显示红色高亮的 **135**；其余数值保持暗色。
- 中英双语均生效（编译期字符串替换机制，已重新编译 zh/en 两个二进制）。

## 3. AsusWmi.kext 升级到 0.3.5
- 配套 kext 已重新编译，**版本 0.3.5**，二进制内含 135W 功率范围（Spl/Sppt/Fppt AC 上限 15/25/35–135W）。
- 取自当前 EFI 分区 `/EFI/OC/Kexts/AsusWmi.kext`，替换后需重建 OpenCore 引导缓存（或使用已有 0.3.5 的 EFI）。

## 附件
- `RogControl-0.6.4-highlight.zip` — 已签名的 App 包，解压后拖入应用程序即可
- `AsusWmi-0.3.5-kext.zip` — 配套 0.3.5 版 kext（135W 功率范围）
- `RogControl-0.6.4-highlight-source.zip` — 双语工程完整源码（含 localization/{zh,en}、构建脚本、二进制）
- `SHA256-0.6.4-highlight.txt` — 附件校验值

> 首次运行若被系统拦截，右键 → 打开，或在「系统设置 → 隐私与安全性」中允许。
