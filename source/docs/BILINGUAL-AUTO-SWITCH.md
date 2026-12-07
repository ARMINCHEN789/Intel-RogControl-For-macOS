# RogControl 中英双语自动切换修改版说明

> 版本：`0.6.3-bilingual`（build 13）　日期：2026-12-07
> 适用：Intel 平台 ROG 笔记本（12700H / GU603ZM 等），基于 MHelper-0.3.1 + RogControl 0.6.0 合并修改版。

本修改版在原版基础上，把 RogControl.app 改造成**中文界面完全中文、英文界面完全英文、且随系统语言自动切换**的双语版本。本文档记录改动原理、文件构成与验证方法。

---

## 一、要解决的问题

原版只带中文语言包，且部分文案并非走 `.strings` 本地化，而是**硬编码在程序二进制与注入动态库里**（如「静音 / 平衡 / 极速 / 处理器 / 瞬时峰值 / 内置扬声器 / 耳机 / 最近 N 分钟 / N 毫安」等）。这带来三个层次的问题：

1. **英文包缺失**：原版没有 `en.lproj`，无法切英文。
2. **硬编码中文翻不动**：只改 `.strings` 无效，因为硬编码字符串根本不经过本地化查找。
3. **两套界面互相串语言**：
   - 应用的开发语言是英文（`CFBundleDevelopmentRegion = en`）。中文包 key 全是英文原文，而程序有一部分文案是拿**中文文本本身**当 `LocalizedStringKey`。中文环境下中文包找不到该中文 key，会按 macOS 规则 **fallback 到开发语言 en 包**，命中反向映射后被翻成英文 → 中文界面出现英文。
   - 登录启动项 `~/Library/LaunchAgents/com.itlmt7925.RogControl.plist` 曾直接指向 `RogControl.bin`，绕过启动脚本，造成「语言包是英文 + 二进制是中文」错配 → 半中半英。

---

## 二、最终架构：两套完全独立的界面 + 自动切换

核心思路：**把语言相关的三类资源全部做成中英两份，由启动脚本在每次启动时根据系统首选语言统一选择**，保证二进制、动态库、语言包三者语种始终一致。

### 2.1 资源分层

| 语言 | 主二进制 | 音频标签动态库 | 语言包 |
| --- | --- | --- | --- |
| 中文 | `Contents/MacOS/RogControl_zh.bin`（原始二进制，含 75 个中文串） | `Contents/Resources/libRogAudioLabel.dylib`（含「耳机 / 内建扬声器」） | `Contents/Resources/zh-Hans.lproj/Localizable.strings`（790 条） |
| 英文 | `Contents/MacOS/RogControl_en.bin`（已英化，0 中文串） | `Contents/Resources/libRogAudioLabel_en.dylib`（含 `Headph` / `Speakers`） | `Contents/Resources/en.lproj/Localizable.strings`（791 条） |

- `RogControl_en.bin` 由原始二进制修补而来：`__DATA` 段中英字符串对、长中文句，以及 `__text` 中的 Swift 小字符串立即数（`最近 ` → `Last:  `、` 分钟` → ` minute`、` 毫安` → ` mA`，并同步修正长度标记）全部替换为英文。
- `en.lproj` 采用「英文原文 → 英文」恒等映射 + 「中文文本 → 英文」反向映射；`zh-Hans.lproj` 在原 399 条基础上补齐了大量「中文 key → 中文 value」恒等映射，堵住 fallback 漏洞。

### 2.2 自动切换机制

`Contents/MacOS/RogControl`（即 `CFBundleExecutable`）与兼容入口 `Contents/MacOS/RogControl.bin` 是**同一个智能启动脚本**，逻辑为：

```sh
# 读取系统第一个首选语言
L=$(defaults read -g AppleLanguages | tr -d '",()' | awk 'NF{print $1;exit}')
case "$L" in
  en*)   # 覆盖 en / en-SG / en_US 等所有英文变体
    BIN=RogControl_en.bin; DYLIB=libRogAudioLabel_en.dylib; LANGSET=en;;
  *)     # 中文及其它
    BIN=RogControl_zh.bin; DYLIB=libRogAudioLabel.dylib; LANGSET=zh-Hans;;
esac
defaults write com.itlmt7925.RogControl AppleLanguages -array "$LANGSET"
export DYLD_INSERT_LIBRARIES="$DYLIB"
exec "$BIN" "$@"
```

脚本每次启动都会：① 选对主二进制（决定内嵌字符串语种）；② 注入对应音频库（决定音频设备标签语种）；③ 重写应用级 AppleLanguages（决定 `.lproj` 语言包语种）。三者由同一个语言开关统一决定，杜绝错配。

登录启动项 `~/Library/LaunchAgents/com.itlmt7925.RogControl.plist` 的 `ProgramArguments[0]` 已指向该启动脚本，因此**注销 / 重登 / 开机自启都会自动跟随系统语言**。

> 关键坑：判断英文必须用 `en*` 前缀匹配，不能用 `en_*`。macOS 系统语言实际值是 `en-SG`（连字符），写成 `en_*`（下划线）会匹配失败并错误落到中文分支。本版已修正。

---

## 三、切换语言的使用方法

1. 系统设置 → 通用 → 语言与地区，把想要的语言（中文 或 English）拖到第一位。
2. 注销并重新登录（或重启）。
3. 界面自动变成对应语言，**无需执行任何命令**。

验证当前生效版本：

```sh
pgrep -fl 'RogControl.*bin'
# 显示 RogControl_en.bin = 英文界面，RogControl_zh.bin = 中文界面
```

---

## 四、验证结果

| 检查项 | 结果 |
| --- | --- |
| 中文界面 → 英文残留 | 0 |
| 英文界面 → 中文残留 | 0 |
| `RogControl_zh.bin` 中文串 | 75（完整） |
| `RogControl_en.bin` 中文串 | 0 |
| 两个音频库语种分离 | 中文库含中文字串、英文库含英文串，互不混用 |
| 系统 `en-SG` 打头 → 启动 | `RogControl_en.bin` + 应用级 `en` ✓ |
| 系统 `zh-Hans-SG` 打头 → 启动 | `RogControl_zh.bin` + 应用级 `zh-Hans` ✓ |
| 命令行 / 双击 App / 登录自启 | 三种入口均正确选版 |
| `codesign -v --deep` | 通过（ad-hoc 签名） |

验证采用「读语言包字节 + 按 macOS 查找/回退规则模拟」与「`launchctl kickstart` 重启服务观察真实选版」两种方式，不依赖不可靠的 swift 命令行运行时语言缓存。

---

## 五、文件改动清单

相对原版 `RogControl.app` 的改动：

- 新增 `Contents/Resources/en.lproj/Localizable.strings`（791 条）
- 修改 `Contents/Resources/zh-Hans.lproj/Localizable.strings`（399 → 790 条，补恒等映射）
- 新增 `Contents/MacOS/RogControl_en.bin`（英化二进制）
- 新增 `Contents/MacOS/RogControl_zh.bin`（原始中文二进制）
- 新增 `Contents/Resources/libRogAudioLabel_en.dylib`（英文音频标签库）
- 替换 `Contents/MacOS/RogControl` 与 `Contents/MacOS/RogControl.bin` 为智能启动脚本
- 修改 `~/Library/LaunchAgents/com.itlmt7925.RogControl.plist`，入口指向启动脚本
- 全 App 重新 ad-hoc 深度签名

> 说明：因对二进制与动态库做了修改，Apple 开发者签名失效，改用 ad-hoc 签名。首次运行若被 Gatekeeper 拦截，可执行 `xattr -cr /Applications/RogControl.app` 后重新打开。

---

## 六、致谢与基础

本项目基于：
- MHelper-0.3.1 — Francium（https://github.com/FranciumOS-org/MHelper）
- RogControl 0.6.0 — thanhnndev（https://github.com/thanhnndev/rog-control-macos）

双语改造由 WorkBuddy 完成。
