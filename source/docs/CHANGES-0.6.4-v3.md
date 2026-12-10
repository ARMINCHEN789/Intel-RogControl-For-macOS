# RogControl 0.6.4 Layout19 — v2 修改说明（两个界面复原）

> 日期：2026-12-10　基线：`RogControl-0.6.4-bilingual-Layout19-source`（build 14）

## 一、需求

以 0.6.4 Layout19 版为基础，**只改两个界面**，其余一律保持 0.6.4 原样：

| 界面 | 以谁为准 | 目标效果 |
|---|---|---|
| **声音界面** | 我之前的 0.6.3 双语版（截图 00.34.09） | 内建扬声器 / 直接播放 / 关闭 |
| **键盘灯光界面** | 我之前的 0.6.3 双语版（截图 00.34.41） | 键盘（关闭·低·中·高）+ 神光同步颜色 + 效果（含**渐变**）+ 速度 |
| 其他界面（00.35.34 / 00.37.04） | 0.6.4 原样 | **不改动** |

## 二、根因：0.6.4 把整套键盘灯光功能删掉了

0.6.4 的双语方案是**编译两套独立二进制**（`localization/en/main.swift`、`localization/zh/main.swift`，字符串按语言硬编码），而不是靠运行时语言包。对比两版源码后发现：

- 0.6.4 删除了独立的 `AuraColor.swift`（键盘灯光的颜色 / 效果 / 速度全部逻辑），`LightingTile` 只剩 Slash / Keyboard / Aura 三个开关；
- 声音界面的**代码**两版完全相同，差异纯粹在**文案**：0.6.4 显示「内建 / 未安装 RogAudio / Off」，我的旧版显示「内建扬声器 / 直接播放 / 关闭」。

因此不能只改语言包，必须把 AuraColor 功能移植回 0.6.4 的三份源码并重新编译。

## 三、改动清单

### 1. 键盘灯光（复原图 2 的完整界面）

- 从旧版复制 `AuraColor.swift` 到三处：`macos/RogControl/`、`localization/en/`、`localization/zh/`
- 三份 `main.swift`／`RogControl.swift` 的 `RogModel` 中补回 4 个状态属性：`auraMode` / `auraSpeed` / `auraColorOn` / `auraColor`
- `applyLighting()` 中补回 `if auraColorOn { sendAuraColor() }`
- 用旧版完整实现替换 `LightingTile`：**键盘亮度 + 神光同步开关 + 8 色色卡 + 效果 + 速度 + 底部说明**，并补上 `Color.isClose` 扩展
- 按语言分别注入文案：
  - 中文：`键盘背光` / `关闭·低·中·高` / `神光同步` / `颜色` / `常亮·呼吸·渐变·闪烁` / `慢·正常·快`
  - 英文：`Keyboard lighting` / `Off·Low·Med·High` / `Aura` / `Color` / `Static·Breathe·Cycle·Strobe` / `Slow·Normal·Fast`
- `zh/AuraColor.swift` 的 `modes` 改为中文名（其余逻辑按 index 判断，不受影响）

### 2. 声音界面（复原图 1 的文案）

`localization/zh/main.swift` 改 4 处（源码级修改，重新编译，非二进制补丁）：

| 位置 | 原（0.6.4） | 改后（图 1） |
|---|---|---|
| `SoundTile.profiles` 第一项 | `"Off"` | `"关闭"` |
| `OutputCard.name`（内置） | `"内建"` | `"内建扬声器"` |
| `OutputCard.note`（未选中） | `"直接播放，无音效"` | `"直接播放"` |
| `outputLine`（内置选中） | `"未安装 RogAudio"` | `"直接播放"` |

并在 `zh-Hans.lproj/Localizable.strings` 补 `Off = 关闭`。

> `Power` 的「功率 / 功耗」差异属于其他界面，按你的要求**未改动**。

### 3. 编译与组装

```sh
swiftc -O -target x86_64-apple-macos13.0 \
  main.swift HardwareCards.swift AuraColor.swift \
  -o RogControl_<lang>.bin \
  -framework IOKit -framework SwiftUI -framework CoreAudio -framework CoreMediaIO
```

分别编译 `RogControl_zh.bin` / `RogControl_en.bin`，替换进 `/Applications/RogControl.app`，同步语言包，`codesign --force --deep --sign -` 深度签名。启动脚本、自动切换逻辑、其他界面资源**全部保持 0.6.4 原样**。

## 四、验证结果（用程序自带的 `--snapshot` 生成真实界面快照逐字核对）

| 界面 | 中文版 | 英文版 |
|---|---|---|
| 键盘灯光 | 键盘背光：关闭/低/中/高、神光同步+颜色色卡、效果 常亮/呼吸/**渐变**/闪烁、速度 慢/正常/快、底部说明 ✓ | KEYBOARD LIGHTING：Off/Low/Med/High、Aura+Color、Effect Static/Breathe/Cycle/Strobe、Speed Slow/Normal/Fast、底部说明 ✓ |
| 声音 | 内建扬声器 / 直接播放；音效配置 关闭/平衡/电影/音乐/人声 ✓ | SOUND OUTPUT / SOUND PROFILE 全英文 ✓ |
| 其他界面 | 0.6.4 原样，未改 ✓ | 0.6.4 原样，未改 ✓ |

- 中文界面无英文残留、英文界面无中文残留
- 两个二进制都含移植后的 AuraColor 功能（约 3.04 MB，比原 2.95 MB 大）
- zip 与当前 app 的二进制 MD5 一致，压缩包 `unzip -t` 无错误
- 深度签名验证通过

## 五、交付文件

| 文件 | 说明 |
|---|---|
| `RogControl-0.6.4-bilingual-Layout19-v2.zip` | 修改版 app（3.3 MB），解压即用 |
| `RogControl-0.6.4-bilingual-Layout19-v2-source.zip` | 修改后的完整源码（含三份 AuraColor.swift），可重新编译 |
| `CHANGES-0.6.4-v2.md` | 本说明 |

**备份**（放在工作区，可随时回退）：
- `rog-0.6.4-source.bak/` — 修改前的 0.6.4 源码
- `RogControl-0.6.4.before-port.app.bak/` — 修改前的 0.6.4 app

## 六、使用与语言切换

语言切换逻辑沿用 0.6.4 的智能启动脚本：**系统设置里把中文 / English 拖到第一位 → 注销重登**，界面自动整套切换，无需执行任何命令。

> 因重新编译了二进制，签名为 ad-hoc。若 Gatekeeper 拦截，执行 `xattr -cr /Applications/RogControl.app` 后重新打开。

---

## 七、追加修正：模式卡片底部间隙（2026-12-10）

**问题**：右上角「模式」卡片中，「使用电池」行下方有一大块空白（约 70pt）。

**根因**：`RogWindowView` 给 `ModeCard` 写死 `frame(width: Self.column, height: 350)`，用来与左侧 `LiveCard(236) + HardwareGpuCard(112) = 358` 配平；但 ModeCard 的内容实际只需约 300pt，而 `Card(stretch: true)` 是 `.frame(maxHeight: .infinity, alignment: .topLeading)` **顶部对齐**，多出的高度全部堆在底部成为空白。这是 0.6.4 Layout19 原有的布局问题，v2 首版沿用了它。

**修正方案**（不改动其他任何卡片）：保持 350 高度与左右齐平不变，把多出的空间分摊为内容自身的正常间距：

| 位置 | 原值 | 改后 |
|---|---|---|
| 模式列表 `VStack(spacing:)` | 5 | 8 |
| 模式列表 `.padding(.top:)` | 10 | 14 |
| 模式行 `.frame(height:)` | 34 | 38 |
| 分隔线 `.padding(.vertical:)` | 12 | 17 |
| 自动切换 `VStack(spacing:)` | 8 | 11 |
| 自动切换 `.padding(.top:)` | 8 | 12 |

三份源码（`macos/RogControl/RogControl.swift`、`localization/en/main.swift`、`localization/zh/main.swift`）同步修改，重新编译两套二进制。

> 曾试过直接把 350 改成贴合内容高度：空白虽消失，但右列比左列矮约 50pt、左右底部不再齐平，观感反而更差，故未采用。

**验证**：中/英两版 `--snapshot` 快照确认「使用电池 / On battery」到卡片底边只剩正常内边距，左右两列底部齐平；键盘灯光、声音界面与其余卡片均保持上一节验证过的状态。两个 zip 已按同名重新打包（内容为修正后版本），深度签名通过。

---

## 八、追加修正：模式板块下拉对齐 + 诊断移除 ROG 扬声器（2026-12-10）

用户反馈两点：①「模式」板块下面再下拉一些，让底部间隙与左边一致；② 诊断里把 ROG 扬声器删掉。

### 1) 模式卡片与左列底部齐平

**根因**：`RogWindowView` 里 `ModeCard` 高度写死 `350`，而左列 `LiveCard(236) + VStack 间距(10) + HardwareGpuCard(112) = 358`。右列比左列矮 8pt，导致模式卡片下方到第二行的间隙比左边多 8pt，视觉上「没拉到底」。

**修正**：三份源码同步把 `ModeCard(m: m).frame(width: Self.column, height: 350)` 改为 `height: 358`（与左列精确相等）。同时把卡片内分隔线 `.padding(.vertical:)` 由 `17` 调到 `21`，将新增的 8pt 分摊到内容间距，让下半部分自然下拉填满新高度。改动只涉及 `ModeCard` 自身，其余卡片不变。

| 位置 | 原值 | 改后 |
|---|---|---|
| `ModeCard` 外层 `.frame(height:)` | 350 | 358 |
| `ModeCard` 分隔线 `.padding(.vertical:)` | 17 | 21 |

### 2) 诊断（Doctor）中移除 ROG 扬声器

`Doctor.run()` 的音频段原本包含与 RogAudio 音效链相关的三条检查：

- `ROG 扬声器` / `ROG Speakers`（`RogAudio.driver` 未安装时的告警）
- `rogaudiod`（守护进程运行/空闲状态，含 `kickstart` 修复按钮）
- `输出设备`（详情含 "the sound profile only runs on ROG Speakers."，且带 `Fix(label: "使用 ROG 扬声器" / "Use ROG Speakers")` 修复按钮）

**修正**：删除整段音效链检查，「音频」分组只保留两条通用项：

| 中文版 | 英文版 |
|---|---|
| `声卡驱动`（已加载 + 版本，纯中文文案） | `SimpleHDA`（Loaded + version） |
| `输出设备`（显示当前设备名；ROG 设备统一显示为「内建扬声器」/「Built-in」） | `Output`（device name / "Built-in"） |

同时把中文版「声卡驱动」详情里残留的英文 `Loaded (...): the speakers and jack have a driver.` 改为纯中文「已加载（…）：内建扬声器和耳机接口有驱动。」，避免中文界面串英文。

> 说明：主界面「声音输出」板块里的 ROG 扬声器卡片属于用户指定要保留的图 1 界面，本次**不改动**；仅删除「诊断」弹窗内的相关检查项。

### 验证与交付

- 中文真机 `--doctor`：音频分组为 `声卡驱动`、`输出设备` 两条，无 ROG 扬声器 / RogAudio / rogaudiod / 音效字样。
- 英文真机 `--doctor`：`SimpleHDA`、`Output` 两条，无 ROG Speakers 字样。
- 中/英 `--snapshot` 主窗口：模式卡片底边与左列精确齐平，下方间隙一致。
- 两套二进制重新编译并装入 `/Applications/RogControl.app`，ad-hoc 深度签名 `codesign -v --deep --strict` 通过。
- 两个 zip（App 包、源码包）按同名重打包，`unzip -t` 通过，包内二进制与 App 内 MD5 一致。
- 已按当前系统语言 `zh-Hans-SG` 重启为中文版。

---

## 九、追加修正：键盘灯光界面按截图还原（2026-12-10 02:50）

用户给出目标截图 `截屏2026-12-10 02.04.30.png`，要求「键盘灯光这块以截图的样子为准，其他不做改变」，并附官方仓库 `~/Desktop/Intel-RogControl-For-macOS-main` 作为源文件参考（其中的 `source/macos/RogControl/RogControl.swift` 与 `screenshots/04-keyboard.png` 用来核对 0.6.4 原版的神光同步模式行）。

### 差异与根因

对照截图与仓库自带 `screenshots/04-keyboard.png`，上一版 v2 的键盘灯光卡片有 4 处不符：

1. **缺少独立的「神光同步」模式行**：0.6.4 原版有 `常亮/呼吸/闪烁` 三个按钮，绑定 `m.st.aura` / `m.setAura(_:)`（`auraModes = [Static, Breathe, Strobe]`）。上一轮移植时把它删掉、并把「神光同步」挤进了「颜色」行 —— 旧源码注释写着 `The standalone Aura row is gone`。
2. **「颜色」没有独占一行**：截图里是文字在左、红色 Toggle 在最右，中间不再夹「神光同步」。
3. **色块行**：截图是 8 个圆角方块 + 第 9 个六边形（旧版 `AuraColor.swatches` 正好 9 个），上一版是 8 个小圆，且开关关闭时被 `.disabled` 压暗。
4. **「效果」行少一个颜色名小方框**：截图在标签与四个效果按钮之间有一个带浅色边框的深色小框，显示「青」。

### 改动（三份源码同步）

| 位置 | 改后 |
|---|---|
| 标题 | 「键盘背光」/「Keyboard lighting」，不变 |
| 键盘行 | `关闭/低/中/高`（en: `Off/Low/Med/High`），不变 |
| 神光同步行 | **新增** `Pills(Self.driverModes)`，绑定 `m.st.aura`、`.disabled(!m.st.hasAura)` |
| 分隔线 | 仅一条，位于「神光同步」与「颜色」之间（改用 `Rectangle` 显式描边，保证可见） |
| 颜色行 | `颜色` / `Color` 独占一行 + 右置红色 Toggle |
| 色块 | 8 个 `RoundedRectangle(cornerRadius: 5)` + 第 9 个 `HexSwatch` 六边形（取 `swatches[8]`）；始终鲜艳，开关关闭时用 `if m.auraColorOn` 守卫点击，不再用 `.disabled` 以免被系统压暗 |
| 效果行 | `效果` / `Effect` + **颜色名小方框**（`swatchNames[preset]`，默认「青」/「Cyan」）+ 4 个效果按钮 |
| 速度行、底部说明 | 不变 |
| 卡片尺寸 | `frame(width: Self.column, height: 248)` **不变**，内部 `VStack(spacing: 5)` 紧凑排布；窗口栅格与其余卡片零改动 |

新增 `struct HexSwatch`（六边形 `Path`）、`static let driverModes`、`static let swatchNames`、`@State preset`。三份源码：`localization/zh/main.swift`、`localization/en/main.swift`、`macos/RogControl/RogControl.swift`。

> 实现说明：初版第 9 个色块用了隐藏的 `ColorPicker`，验证时发现颜色开关打开会拉起系统 `NSColorPanel`（快照进程被中断），已改为纯 SwiftUI 六边形按钮，无系统面板依赖。

### 验证

- 中文 `--snapshot` 放大逐项核对：键盘 `中`、神光同步 `呼吸`、分隔线、颜色开关、9 个鲜艳色块（含六边形）、`青` 小方框 + `常亮/呼吸/渐变/闪烁`、速度 `正常`、底部说明，与截图一致；卡片内容无溢出、与左列底部齐平。
- 英文 `--snapshot`：`KEYBOARD LIGHTING / Keyboard / Aura (Static, Breathe, Strobe) / Color / Effect (Cyan) / Speed / Colour is sent…`，**无任何中文残留**。
- 两套二进制重新编译 → 装入 `/Applications/RogControl.app` → ad-hoc 深度签名 `codesign -v --deep --strict` 通过。
- 两个 zip 同名重打包，`unzip -t` 通过，包内二进制与 App 内 MD5 一致；源码包内三份源码均含新标记。
- 已按系统语言 `zh-Hans-SG` 重启为中文版（`RogControl_zh.bin` 常驻）。

> 两点保留说明：① 标题右侧原有的「动画 > / Animations」入口按「其他不做改变」保留（截图未显示），如需去掉一行即可改回；② 「青 / Cyan」小方框是显示当前选中预设颜色名的标签（点击色块时同步更新），截图里的「青」即当时的选中状态。

---

## 十、追加修正：键盘灯光发不出颜色（只有红灯）+ 按 0.6.3 截图还原界面（2026-12-10 03:15）

用户反馈：**0.6.4 里键盘颜色根本换不了，只有一盏红灯；0.6.3 是可以换色的**，要求照 0.6.3 的键盘面板恢复，其他板块不动。

### 1) 根因：三处叠加，颜色报文一条都没发出去

| # | 位置 | 问题 | 后果 |
|---|---|---|---|
| ① | `AuraColor.devices(withReport:)` | 过滤条件写成 `MaxFeatureReportSize >= Int(reportID)`，即要求 ≥ **93**（0x5D）字节 | 本机 N-KEY 键盘只暴露 **61 / 64** 字节的 feature report，过滤后一个设备都不剩 → `available == false` → 直接 return，一条报文都没发 |
| ② | `AuraColor.openManager()` | `IOHIDManagerOpen` 返回非 0 就 `return nil` | 输入监控权限被绑定在**代码签名 cdhash** 上（TCC 里记录的是旧构建的 `4f48dbb0…`，与当前 `630bce59…` 不符），每次重编译都会失去该权限；但实测 manager 打不开时 `IOHIDManagerCopyDevices` / `IOHIDDeviceOpen` / `IOHIDDeviceSetReport` 依然全部成功，不该判为致命 |
| ③ | `AuraColor.send()` | 一律把报文补齐到 **128** 字节 | 这些接口只接受 61/64 字节，超长会被 `IOHIDDeviceSetReport` 拒绝 |

**实测证据**（用小探针直接发报文，全部返回 0 成功）：

```
managerOpen = -536870174 (NotPermitted)
device maxFeature=61 open=0   greet=0,0  msg=0  set=0  apply=0   len=61
device maxFeature=64 open=0   greet=0,0  msg=0  set=0  apply=0   len=64
successful devices = 2
```

**修正**：

- 设备筛选改为 `MaxFeatureReportSize >= 46`（0x5D 的一半，实际按 17 字节报文本身的门槛），61/64 字节接口全部入选。
- `openManager()` 不再把 `IOHIDManagerOpen` 的返回码当致命错误，只记录并继续枚举；是否可用由 `IOHIDDeviceOpen` 决定。
- `send()` 按设备真实的 `MaxFeatureReportSize` 补齐/截断（上限 128），不再硬写 128。
- `setAura(_:)`（神光同步）和 `setKbd(_:)`（亮度）在写入驱动后补一次 `sendAuraColor()` —— 驱动的 `ASUS_SET_AURA` 只会写固定红色，否则用户一调亮度/模式颜色就被改回红灯。
- 新增诊断命令 `--aura-test`：打印 `aura 0x5D interface available: true/false`，并发送一条静态绿色报文，便于以后快速判断是"权限/接口"问题还是"报文"问题。

### 2) 界面：按 0.6.3 截图还原

| 元素 | 之前（0.6.4 Layout19 v2） | 现在（对齐截图） |
|---|---|---|
| 标题 | `键盘背光` + 右侧「动画 >」 | `键盘背光`，**无**右侧入口 |
| 神光同步 | 与「颜色」挤在同一行 | 独立一行 `常亮 / 呼吸 / 闪烁` |
| 分隔线 | 两条（神光同步下、色块下） | **一条**，只在「神光同步」下方 |
| 颜色行 | 文字 + 右侧 Toggle | 同左，标签用暗灰（与截图一致） |
| 色块 | 8 个圆形 + 六边形自定义色 | **8 个圆角方块（20×20，圆角 5）+ 一个 40×20 的宽胶囊**（自定义色） |
| 效果行 | 有「青」颜色名小方框 + 4 个按钮 | **去掉小方框**，只留 `常亮 / 呼吸 / 渐变 / 闪烁` |
| 速度行 | `慢 / 正常 / 快` | 不变 |
| 底部说明 | 不变 | 中文不变；英文缩短为一行 `Colour goes straight to the keyboard; a reboot resets it.`（原句在 353pt 宽下会被省略号截断） |

宽胶囊是真正的自定义取色入口：点开是 SwiftUI `popover` 里放 `ColorPicker`（`supportsOpacity: false`），不会像之前那样一进界面就拉起系统 `NSColorPanel`。点任一预设色块会直接把颜色写进键盘（并自动打开「颜色」开关），不需要先手动拨开关。

### 3) 验证

- `--aura-test`：中英文两套二进制均输出 `aura 0x5D interface available: true` 且报文发送成功；装入 `/Applications/RogControl.app` 后再次运行同样为 `true`。
- 中文 `--snapshot`：`键盘背光 / 键盘(中) / 神光同步(呼吸) / 分隔线 / 颜色 + 开关 / 8 个色块 + 橙色胶囊 / 效果(常亮) / 速度(正常) / 颜色直接写入键盘；…`，与截图逐行一致，无溢出错位、底部无多余空白。
- 英文 `--snapshot`：`KEYBOARD LIGHTING / Keyboard(Med) / Aura(Breathe) / Color / Effect(Static) / Speed(Normal) / Colour goes straight to the keyboard; a reboot resets it.`，纯英文、说明完整不截断。
- 两套二进制装入 App → ad-hoc 深度签名 `codesign -v --deep --strict` 通过 → 两个 zip 同名重打包，`unzip -t` 通过，包内二进制与 App 内 MD5 一致（`ac99d626…` / `8f078d1e…`）。
- 已按系统语言 `zh-Hans-SG` 重启为中文版，`RogControl_zh.bin` 常驻（PID 见工作日志）。

> 补充说明：输入监控授权是按 **cdhash** 记录的，本项目每次重编译都会换 cdhash，所以系统设置里那条旧授权永远对不上新构建。现在代码已不再依赖这条授权（manager 打不开也能发报文），无需用户重新去系统设置里勾选。

---

## 十一、追加修正：设置面板「型号」改为 GU603ZM（2026-12-10 09:45）

用户反馈：设置面板里的机型还写着 `ROG Zephyrus G14 · GA403WM`（上游 0.6.4 原始文案），与这台机器不符，要求改成 0.6.3 里显示的 `ROG Zephyrus M16 · GU603ZM (Intel port)`。

**改动**：`SettingsEditor` 里型号行写死了字符串，三份源码同步替换。

| 文件 | 行 | 原值 | 改后 |
|---|---|---|---|
| `localization/zh/main.swift` | 2494 | `ROG Zephyrus G14 · GA403WM` | `ROG Zephyrus M16 · GU603ZM (Intel port)` |
| `localization/en/main.swift` | 2495 | 同上 | 同上 |
| `macos/RogControl/RogControl.swift` | 2495 | 同上 | 同上 |

**验证**：
- 两份二进制里 `GA403WM` 出现次数为 **0**，新字符串出现 **1** 次（`strings` 校验）。
- 中文快照 `window-6-settings.png`：`型号  ROG Zephyrus M16 · GU603ZM (Intel port)` / `版本 0.6.4`；英文快照同一行 `Model  ROG Zephyrus M16 · GU603ZM (Intel port)`。
- App 内二进制重新渲染快照，版本号读 `CFBundleShortVersionString` 显示 **0.6.4**（命令行直跑显示 `dev`，属正常）。
- 重新签名 `codesign -v --deep --strict` 通过；两个 zip 重打包，包内二进制与 App 内 MD5 一致（zh `0832f5d0…`、en `0c768db6…`）。
