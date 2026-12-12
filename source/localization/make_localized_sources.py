#!/usr/bin/env python3
r"""Build English/Chinese Layout19 sources and bilingual Localizable.strings.

The upstream RogControl source is English; the official 0.6.3 bilingual release
ships an English binary plus a Chinese binary patched at string level.  This
script reproduces that split from the Layout19 source tree by replacing whole
Swift string literals (quotes included), so interpolation fragments such as
`Last \(minutes) minute...` and `mAh` are handled exactly.

  * en/main.swift + en/HardwareCards.swift  -> English UI
  * zh/main.swift + zh/HardwareCards.swift  -> Chinese UI
  * resources/{en,zh-Hans}.lproj/Localizable.strings -> official catalogs plus new labels

No kext, driver or resource binary is modified here.
"""
from __future__ import annotations

import json
import re
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SOURCE = ROOT / "IntelRogControl-LayoutPreview" / "macos" / "RogControl"
OFFICIAL = ROOT / "release-download" / "official" / "RogControl.app" / "Contents" / "Resources"
OUT = Path(__file__).resolve().parent

# New labels introduced by the Layout19 hardware cards / charge-limit UI.
# key = Chinese text in the current Layout19 source, value = English text used in the en binary.
NEW_ZH_EN = {
    "保留60/80/100预设；自定义值应用后以驱动实际返回为准。": "60/80/100 presets are kept; the driver's actual response is authoritative after applying a custom value.",
    "处理器": "Processor",
    "封装功耗": "Package Power",
    "应用": "Apply",
    "现有AsusWmi接口仅接受20–100%，10–19%仅可选择显示，不会发送或伪报成功。": "The current AsusWmi interface only accepts 20–100%; 10–19% can be selected for display only and is never sent or reported as successful.",
    "现有驱动支持20–100%限充，未发送设置。": "Current driver supports 20–100% charge limit; nothing was sent.",
    "界面预览版 · GPU / 磁盘 / 网络信息新增；原有硬件控制保持原接口": "Preview build · GPU / disk / network info added; existing hardware controls unchanged",
    "自定义充电上限": "Custom Charge Limit",
    " 已连接": " connected",
    "GPU 利用率": "GPU Utilization",
    "GPU核心利用率：kern.nvgutil ÷ 100；不可用时不以风扇转速代替": "GPU core utilization: kern.nvgutil / 100; fan speed is not used as a substitute when unavailable",
    "上传": "Upload",
    "下载": "Download",
    "不可用": "Unavailable",
    "功耗": "Power",
    "可用 %.1f GB · APFS共享空间": "%.1f GB available · APFS shared container",
    "按接口字节计数每秒采样；无接口数据时显示 –": "Sampled from per-interface byte counters every second; shows – when no interface data",
    "显卡": "GPU",
    "未连接 IPv4 网络": "No IPv4 network connected",
    "检测中": "Detecting",
    "硬盘 · 系统卷": "Disk · System Volume",
    "网卡 · 实时流量": "Network · Live Traffic",
    "速率趋势": "rate trend",
    "频率 –": "Clock –",
}

# Strings added after the official 0.6.3 catalog was released, or fragments the
# official binary patched in __text.  These need explicit en -> zh pairs.
EXTRA_EN_ZH = {
    "Applies": "适用",
    "Apply": "应用",
    "Battery poll": "电池轮询",
    "Created by thanhnndev (GitHub)": "作者：thanhnndev（GitHub）",
    "Device state": "设备状态",
    "Disabled": "已禁用",
    "Driver update waiting": "驱动更新待生效",
    "Enabled": "已启用",
    "Events": "事件",
    "Everyday": "日常使用",
    "How the CPU uses them": "CPU 如何使用这些功耗",
    "Last seen by": "最近来源",
    "Longest gap": "最长间隔",
    "Movie": "电影",
    "Music": "音乐",
    "Needs charger": "需要接通电源",
    "Not loaded": "未加载",
    "Powering off": "正在关闭",
    "Requested": "请求",
    "Running": "运行中",
    "Travel": "旅行",
    "Turn on": "开启",
    "Use ROG Speakers": "使用 ROG 扬声器",
    "Voice": "人声",
    "Window": "窗口",
    "could not read the fan curve": "无法读取风扇曲线",
    "could not set the profile": "无法设置档位",
    "custom limits": "自定义功耗上限",
    "dGPU switch (firmware)": "独显切换（固件）",
    "keyboard light refused": "键盘背光设置被拒绝",
    "manual limits": "手动功耗上限",
    "no profile": "无音效",
    "on battery": "使用电池",
    "Last Eco start failed, RTX stayed on. Choose Eco to retry.": "上次节能模式启动失败，RTX 保持开启。选择「节能」重试。",
    'Last \\(minutes) minute\\(minutes == 1 ? "" : "s")': '最近 \\(minutes) 分钟',
    "health %.0f %% (%d / %d mAh)": "健康度 %.0f %% (%d / %d 毫安时)",
    r" · charging \(st.batRate) mA": r" · 充电中 \(st.batRate) 毫安",
    r" · \(st.batRate) mA": r" · \(st.batRate) 毫安",
    r", \(st.batRate) mA": r"，\(st.batRate) 毫安",
    r"\(String(m.st.batFull)) of \(String(m.st.batDesign)) mAh design capacity": r"\(String(m.st.batFull)) / \(String(m.st.batDesign)) 毫安时 设计容量",
    r"\(h) % of design (\(st.batFull) of \(st.batDesign) mAh).": r"\(h) % 设计容量（\(st.batFull) / \(st.batDesign) 毫安时）。",
}

NEW_EN_ZH = {v: k for k, v in NEW_ZH_EN.items()}
ALL_NEW_EN_ZH = {**NEW_EN_ZH, **EXTRA_EN_ZH}
CJK_RE = re.compile(r"[\u3400-\u9fff]")


def load_strings(path: Path) -> dict[str, str]:
    data = subprocess.check_output(["plutil", "-convert", "json", "-o", "-", str(path)])
    return json.loads(data)


def write_strings(obj: dict[str, str], path: Path) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    tmp = path.with_suffix(".json")
    tmp.write_text(json.dumps(obj, ensure_ascii=False, sort_keys=True), encoding="utf-8")
    subprocess.run(["plutil", "-convert", "binary1", "-o", str(path), str(tmp)], check=True)
    tmp.unlink()


def has_cjk(text: str) -> bool:
    return bool(CJK_RE.search(text))


def replace_literals(text: str, mapping: dict[str, str]) -> tuple[str, int]:
    """Replace whole quoted Swift literals; longest keys first to protect substrings."""
    count = 0
    for old, new in sorted(mapping.items(), key=lambda kv: -len(kv[0])):
        needle = '"' + old + '"'
        n = text.count(needle)
        if n:
            text = text.replace(needle, '"' + new + '"')
            count += n
    return text, count


def main() -> None:
    en = load_strings(OFFICIAL / "en.lproj" / "Localizable.strings")
    zh = load_strings(OFFICIAL / "zh-Hans.lproj" / "Localizable.strings")

    en_zh: dict[str, str] = {}
    for key, en_value in en.items():
        if key == "__lang":
            continue
        zh_value = zh.get(key)
        if not zh_value:
            continue
        if not has_cjk(key) and has_cjk(zh_value):
            en_zh[key] = zh_value
    en_zh.update(ALL_NEW_EN_ZH)

    # Bilingual catalogs: both English and Chinese keys resolve in both languages.
    for zh_text, en_text in NEW_ZH_EN.items():
        en[en_text] = en_text
        en[zh_text] = en_text
        zh[en_text] = zh_text
        zh[zh_text] = zh_text
    for en_text, zh_text in EXTRA_EN_ZH.items():
        en[en_text] = en_text
        en[zh_text] = en_text
        zh[en_text] = zh_text
        zh[zh_text] = zh_text
    write_strings(en, OUT / "resources" / "en.lproj" / "Localizable.strings")
    write_strings(zh, OUT / "resources" / "zh-Hans.lproj" / "Localizable.strings")

    total_en = total_zh = 0
    for name in ("RogControl.swift", "HardwareCards.swift"):
        text = (SOURCE / name).read_text(encoding="utf-8")

        en_text, n_en = replace_literals(text, NEW_ZH_EN)
        total_en += n_en
        out_en = OUT / "en" / ("main.swift" if name == "RogControl.swift" else name)
        out_en.parent.mkdir(parents=True, exist_ok=True)
        out_en.write_text(en_text, encoding="utf-8")

        zh_text, n_zh = replace_literals(en_text, en_zh)
        total_zh += n_zh
        out_zh = OUT / "zh" / ("main.swift" if name == "RogControl.swift" else name)
        out_zh.parent.mkdir(parents=True, exist_ok=True)
        out_zh.write_text(zh_text, encoding="utf-8")

        en_cjk = len(CJK_RE.findall(en_text))
        zh_cjk = len(CJK_RE.findall(zh_text))
        print(f"{name}: en replacements={n_en}, zh replacements={n_zh}, CJK chars en={en_cjk} zh={zh_cjk}")

    print(f"official en->zh rules={len(en_zh)}, new rules={len(ALL_NEW_EN_ZH)}")
    print(f"resources: en={len(en)} entries, zh-Hans={len(zh)} entries")
    print(f"total replacements: en={total_en}, zh={total_zh}")


if __name__ == "__main__":
    main()
