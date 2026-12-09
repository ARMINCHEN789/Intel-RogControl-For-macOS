# RogControl 0.6.4 — Layout19 双语正式版

面向 ROG Zephyrus M16 2022（GU603ZM / i7-12700H / macOS 26）的应用层正式版。本版本只替换应用层界面和资源，保留用户现有的 `AsusWmi.kext`，没有修改、重新编译或替换任何驱动。

## 本次更新

- 使用用户确认可用的 Layout19 界面：MODE 与 LIGHTING 间距修正，其他卡片边界保持 Layout18 的紧凑布局。
- 完整双语：保留官方智能语言启动器，根据系统首选语言自动选择 `RogControl_en.bin` / `RogControl_zh.bin`、对应音频 dylib 与语言包。
- 新增硬件信息卡：
  - CPU 只读 IntelPower（`tctl` / `pkg_mw` / `hw.cpufrequency`）。
  - GPU 只读 SMCNvidiaGPU（`kern.nvgutil / 100`、`kern.nvgputemp`、`kern.nvgpupower`、`kern.nvgpugfxclk`）；利用率线不再用风扇转速代替。
  - 硬盘显示系统卷容量与可用空间。
  - 网卡按接口字节计数每 2 秒差分，显示实时下载 / 上传速率。
- 电池详情新增 10–100 自定义限充选择；现有 AsusWmi 接口仅接受 20–100%，10–19% 只显示、不发送、不伪报成功。
- 补齐新增文案的中英词条与两种语言的二进制字符串，简体中文和英文界面均来自同一份 Layout19 源码。
- 版本号从 0.6.3 递增到 0.6.4（build 14）。

## 保留与兼容

- `AsusWmi.kext`、`IntelPower.kext`、`SMCNvidiaGPU.kext`、`StrixDgpuGate.kext`、`HWPRequestFix.kext` 均沿用官方 0.6.3 发布包原文件，未改动。
- `rogkeyd.app` 沿用官方 0.6.3 发布包原文件，未改动。
- 所有新增功能都在应用层；驱动不支持的能力继续禁用并给出说明。

## 文件

- `RogControl-0.6.4-bilingual-Layout19.zip`：正式发布包（`RogControl.app`，含双语二进制、语言包、音频标签库和图标）。
- `RogControl-0.6.4-bilingual-Layout19-source.zip`：Layout19 修改源码、生成的 en/zh 源码与本地化构建脚本。
- `SHA256.txt`：两个 ZIP 的 SHA256 校验值。

## 安装提示

如覆盖旧版后键盘 Fn / M 键失效，请按原版说明重新授权 `rogkeyd`，或运行 `source/scripts/regrant-rogkeyd.sh`。本版本没有重新生成 `rogkeyd.app`，因此正常覆盖不需要重授权。
