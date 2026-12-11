#!/usr/bin/env python3
"""Luxnoria QA 标注宫格图生成器
读取 qa/screenshots/00_qa_contact_sheet.jpg + telemetry.json，
为每格叠加「验证内容 + 通过状态」标注，输出 qa/qa_annotated_sheet.jpg。
用法: python3 qa/annotate_sheet.py
依赖: Pillow (python3 -m pip install pillow)
"""
import json
import os
from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SHOTS = os.path.join(ROOT, "qa", "screenshots")
FONT_CANDIDATES = [
    "/System/Library/Fonts/PingFang.ttc",
    "/System/Library/Fonts/Hiragino Sans GB.ttc",
    "/System/Library/Fonts/STHeiti Medium.ttc",
]


def _font(size: int) -> ImageFont.FreeTypeFont:
    for p in FONT_CANDIDATES:
        try:
            return ImageFont.truetype(p, size)
        except OSError:
            continue
    raise RuntimeError("未找到可用中文字体（PingFang/Hiragino/STHeiti）")

# 每格验证内容（与 auto_qa.gd 的 16 步一一对应）
LABELS = [
    "冲刺跑图 · 卡死/浮空扫描",
    "穿村跑图 · 卡死/浮空扫描",
    "随机天气/时刻 · 渲染稳定",
    "御风飞行 · 飞行状态",
    "西部高空 · 远景渲染",
    "天空事件 · 世界事件触发",
    "水晶光环+契灵 · VFX",
    "全屏地图 · UI",
    "混沌输入 · 空中状态",
    "混沌输入 · 技能取消",
    "混沌后 · 状态机断言",
    "飞向Boss · 长途飞行",
    "魔女时间 · 完美闪避",
    "战利品 · 磁吸拾取",
    "暴击 · 暴击触发",
    "Boss技能 · 预警=判定",
]


def main():
    sheet = Image.open(os.path.join(SHOTS, "00_qa_contact_sheet.jpg")).convert("RGB")
    tele = json.load(open(os.path.join(SHOTS, "telemetry.json"), encoding="utf-8"))
    steps = {int(r["step"]): r for r in tele.get("steps", [])}
    s = tele.get("summary", {})
    nd = tele.get("normal_duel", {})

    title_h, footer_h, bar_h = 64, 56, 30
    w, h = sheet.size
    canvas = Image.new("RGB", (w, title_h + h + footer_h), (16, 18, 24))
    canvas.paste(sheet, (0, title_h))
    d = ImageDraw.Draw(canvas)

    f_title = _font(26)
    f_bar = _font(17)
    f_foot = _font(19)

    seed = tele.get("qa_seed", "?")
    d.text((16, 16), f"Luxnoria QA 自动巡检 · 16 格验证图  (seed {seed} · {tele.get('timestamp', '')})",
           font=f_title, fill=(235, 240, 245))

    cols, rows = 4, 4
    cw, ch = w // cols, h // rows
    for idx in range(16):
        col, row = idx % cols, idx // cols
        x0, y0 = col * cw, title_h + row * ch
        r = steps.get(idx + 1, {})
        ok = r.get("pass_clearance", True) and r.get("pass_orphans", True) and int(r.get("fps", 120)) >= 90
        mark = "✓" if ok else "⚠"
        color = (120, 230, 160) if ok else (255, 190, 90)
        label = f"R{row+1}C{col+1} {LABELS[idx]}  {mark}"
        # 半透明底条
        overlay = Image.new("RGBA", (cw, bar_h), (10, 12, 16, 200))
        canvas.paste(Image.alpha_composite(
            canvas.crop((x0, y0 + ch - bar_h, x0 + cw, y0 + ch)).convert("RGBA"), overlay
        ).convert("RGB"), (x0, y0 + ch - bar_h))
        d.text((x0 + 8, y0 + ch - bar_h + 5), label, font=f_bar, fill=color)

    anomalies = int(s.get("total_anomalies", 0))
    gate = "GATE PASSED" if anomalies == 0 and int(s.get("max_orphan_nodes", 0)) == 0 else "GATE FAIL"
    foot = (f"门禁: {gate} | 16/16 格 | avg {s.get('avg_fps')} FPS | 异常 {anomalies} | "
            f"经济决斗 {nd.get('seconds', '?')}s 违规 {len(nd.get('violations', []))} | "
            f"Boss实损 {nd.get('boss_hp_lost', '?')} HP")
    d.text((16, title_h + h + 16), foot, font=f_foot,
           fill=(120, 230, 160) if gate == "GATE PASSED" else (255, 120, 110))

    out = os.path.join(ROOT, "qa", "qa_annotated_sheet.jpg")
    canvas.save(out, quality=90)
    print("annotated sheet ->", out)


if __name__ == "__main__":
    main()