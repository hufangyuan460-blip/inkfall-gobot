#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""V9.1 配对传送点双态石碑像素素材生成（T-032）：
从既有真实切图 assets/sprites/props/exploration/old_stele.png（33×58）派生两态：
  - warp_stele_locked.png：暗墨冷灰石碑 + 锁闭符文（未连通/暗淡锁闭态）
  - warp_stele_lit.png   ：暖琥珀点亮石碑 + 燃亮符文（已连通/呼吸暖光态）
保持原尺寸/硬边 alpha/低色数，幂等可复现；不引入任何纯色占位块。
运行：python tools/gen_warp_stele_assets.py
"""
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "assets" / "sprites" / "props" / "exploration" / "old_stele.png"

# 暖琥珀（点亮态）：暗墨紫褐 → 古铜 → 暖琥珀 → 高光金白
LIT_STOPS = [
    (0.00, (20, 16, 26)),
    (0.22, (54, 36, 34)),
    (0.45, (116, 74, 38)),
    (0.68, (196, 132, 54)),
    (0.86, (246, 190, 96)),
    (1.00, (255, 236, 178)),
]
# 冷墨（锁闭态）：深墨蓝灰 → 青灰 → 冷石高光
LOCKED_STOPS = [
    (0.00, (10, 14, 18)),
    (0.30, (30, 38, 44)),
    (0.58, (58, 70, 78)),
    (0.82, (92, 104, 112)),
    (1.00, (136, 148, 154)),
]


def _ramp(stops, t):
    t = max(0.0, min(1.0, t))
    for i in range(len(stops) - 1):
        t0, c0 = stops[i]
        t1, c1 = stops[i + 1]
        if t <= t1:
            k = 0.0 if t1 <= t0 else (t - t0) / (t1 - t0)
            return tuple(int(round(c0[j] + (c1[j] - c0[j]) * k)) for j in range(3))
    return stops[-1][1]


def _luma(p):
    return (0.299 * p[0] + 0.587 * p[1] + 0.114 * p[2]) / 255.0


def _put(img, x, y, rgb, alpha=255):
    if 0 <= x < img.width and 0 <= y < img.height:
        img.putpixel((x, y), (rgb[0], rgb[1], rgb[2], alpha))


def _face_mask(src):
    # 碑身正面矩形区域（避开底座与顶檐），仅在原像素不透明处落符文
    mask = set()
    for y in range(17, 46):
        for x in range(8, 26):
            if src.getpixel((x, y))[3] > 0:
                mask.add((x, y))
    return mask


def _build_variant(src, stops, sigil_colors, glow_rgb, glow_strength, dim):
    w, h = src.size
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    for y in range(h):
        for x in range(w):
            r, g, b, a = src.getpixel((x, y))
            if a <= 0:
                continue
            t = _luma((r, g, b))
            # 原图高光保留一点对比，暗部略压
            t = max(0.0, min(1.0, (t - 0.06) * 1.12))
            rgb = _ramp(stops, t)
            rgb = tuple(int(round(c * dim)) for c in rgb)
            img.putpixel((x, y), (rgb[0], rgb[1], rgb[2], a))

    # 符文：菱形灵纹 + 中轴灯芯（正面区域）
    cx, cy = 17, 30
    sigil = [
        (0, -7), (0, 7), (-1, -6), (1, -6), (-1, 6), (1, 6),
        (-2, -5), (2, -5), (-2, 5), (2, 5),
        (-3, -4), (3, -4), (-3, 4), (3, 4),
        (-4, -2), (4, -2), (-4, 2), (4, 2),
        (-5, -1), (5, -1), (-5, 0), (5, 0), (-5, 1), (5, 1),
        (0, -3), (0, 3), (-1, -2), (1, -2), (-1, 2), (1, 2),
    ]
    core = [(0, -1), (0, 0), (0, 1), (-1, 0), (1, 0)]
    face = _face_mask(src)

    # 柔光晕（符文外扩，叠加到碑面暖光）
    if glow_strength > 0.0:
        for y in range(cy - 11, cy + 12):
            for x in range(cx - 10, cx + 11):
                if (x, y) not in face:
                    continue
                d = ((x - cx) ** 2 + (y - cy) ** 2) ** 0.5
                if d > 10.5:
                    continue
                k = max(0.0, 1.0 - d / 10.5) ** 1.8 * glow_strength
                pr, pg, pb, pa = img.getpixel((x, y))
                nr = int(min(255, round(pr + (glow_rgb[0] - pr) * k)))
                ng = int(min(255, round(pg + (glow_rgb[1] - pg) * k)))
                nb = int(min(255, round(pb + (glow_rgb[2] - pb) * k)))
                img.putpixel((x, y), (nr, ng, nb, pa))

    for (dx, dy) in sigil:
        x, y = cx + dx, cy + dy
        if (x, y) in face:
            _put(img, x, y, sigil_colors["ring"], 255)
    for (dx, dy) in core:
        x, y = cx + dx, cy + dy
        if (x, y) in face:
            _put(img, x, y, sigil_colors["core"], 255)
    # 锁闭态：符心上横一道封条（槽化暗纹）
    if "bar" in sigil_colors:
        for dx in range(-4, 5):
            x, y = cx + dx, cy
            if (x, y) in face:
                _put(img, x, y, sigil_colors["bar"], 255)
    return img


def main() -> int:
    src = Image.open(SRC).convert("RGBA")
    locked = _build_variant(
        src,
        LOCKED_STOPS,
        {"ring": (128, 140, 148), "core": (40, 48, 54), "bar": (22, 28, 32)},
        glow_rgb=(120, 140, 152),
        glow_strength=0.16,
        dim=0.86,
    )
    lit = _build_variant(
        src,
        LIT_STOPS,
        {"ring": (255, 222, 140), "core": (255, 250, 224)},
        glow_rgb=(255, 186, 86),
        glow_strength=0.58,
        dim=1.0,
    )
    out_locked = SRC.parent / "warp_stele_locked.png"
    out_lit = SRC.parent / "warp_stele_lit.png"
    locked.save(out_locked)
    lit.save(out_lit)
    print("[gen_warp_stele_assets] wrote %s and %s (%dx%d)" % (out_locked.name, out_lit.name, src.width, src.height))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
