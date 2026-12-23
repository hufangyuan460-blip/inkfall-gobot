#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""V9.2 配对传送石碑双态像素素材生成（T-033）：
从既有真实切图 assets/sprites/props/exploration/old_stele.png（33×58）派生两态：
  - warp_stele_locked.png：暗石冷灰符文（未激活/单端未开/锁闭态）
  - warp_stele_lit.png   ：暖琥珀发光符文（已激活/双向互传/点亮态；顶部悬浮菱形印由 PairedWarpPoint 实体绘制）
保持原尺寸/硬边 alpha/低色数（≤28 色，满足 tools/normalize_pixel_art.py --check），幂等可复现；不引入纯色占位块。
运行：python tools/gen_warp_stele_assets.py
"""
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "assets" / "sprites" / "props" / "exploration" / "old_stele.png"

# 暖琥珀（点亮态）：暗墨紫褐 → 古铜 → 暖琥珀 → 高光金白（8 阶离散色，配合符文/光晕 ≤28 色）
LIT_RAMP = [
    (18, 14, 22),
    (36, 25, 24),
    (62, 40, 26),
    (92, 58, 30),
    (128, 82, 36),
    (172, 114, 48),
    (220, 160, 78),
    (252, 224, 154),
]
# 冷墨（锁闭态）：深墨蓝灰 → 青灰 → 冷石高光
LOCKED_RAMP = [
    (10, 14, 18),
    (24, 31, 37),
    (38, 48, 55),
    (54, 66, 75),
    (74, 88, 98),
    (96, 110, 120),
    (120, 134, 142),
    (148, 160, 166),
]

LOCKED_LEVELS = 8
LIT_LEVELS = 8


def _luma(p):
    return (0.299 * p[0] + 0.587 * p[1] + 0.114 * p[2]) / 255.0


def _put(img, x, y, rgb, alpha=255):
    if 0 <= x < img.width and 0 <= y < img.height:
        img.putpixel((x, y), (rgb[0], rgb[1], rgb[2], alpha))


def _ramp_lookup(ramp, level):
    level = max(0, min(len(ramp) - 1, level))
    return ramp[level]


def _face_mask(src):
    mask = set()
    for y in range(15, 48):
        for x in range(8, 26):
            if src.getpixel((x, y))[3] >= 128:
                mask.add((x, y))
    return mask


def _build_variant(src, ramp, sigil, glow_strength, dim, bar=None):
    w, h = src.size
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    face = _face_mask(src)
    cx, cy = 17, 30
    for y in range(h):
        for x in range(w):
            r, g, b, a = src.getpixel((x, y))
            if a < 128:
                continue
            t = _luma((r, g, b))
            t = max(0.0, min(1.0, (t - 0.06) * 1.12))
            if (x, y) in face and glow_strength > 0.0:
                d = ((x - cx) ** 2 + (y - cy) ** 2) ** 0.5
                if d < 9.0:
                    t = min(1.0, t + (1.0 - d / 9.0) ** 1.8 * glow_strength)
            level = int(round(t * (len(ramp) - 1)))
            rgb = _ramp_lookup(ramp, level)
            rgb = tuple(max(0, min(255, int(round(c * dim)))) for c in rgb)
            img.putpixel((x, y), (rgb[0], rgb[1], rgb[2], 255))

    sigil_pts = [
        (0, -7), (0, 7), (-1, -6), (1, -6), (-1, 6), (1, 6),
        (-2, -5), (2, -5), (-2, 5), (2, 5),
        (-3, -4), (3, -4), (-3, 4), (3, 4),
        (-4, -2), (4, -2), (-4, 2), (4, 2),
        (-5, -1), (5, -1), (-5, 0), (5, 0), (-5, 1), (5, 1),
        (0, -3), (0, 3), (-1, -2), (1, -2), (-1, 2), (1, 2),
    ]
    core_pts = [(0, -1), (0, 0), (0, 1), (-1, 0), (1, 0)]
    for (dx, dy) in sigil_pts:
        x, y = cx + dx, cy + dy
        if (x, y) in face:
            _put(img, x, y, sigil["ring"])
    for (dx, dy) in core_pts:
        x, y = cx + dx, cy + dy
        if (x, y) in face:
            _put(img, x, y, sigil["core"])
    if bar is not None:
        for dx in range(-4, 5):
            x, y = cx + dx, cy
            if (x, y) in face:
                _put(img, x, y, bar)
    return img


def main() -> int:
    src = Image.open(SRC).convert("RGBA")
    locked = _build_variant(
        src,
        LOCKED_RAMP,
        {"ring": (128, 140, 148), "core": (34, 42, 48)},
        glow_strength=0.0,
        dim=0.92,
        bar=(22, 28, 32),
    )
    lit = _build_variant(
        src,
        LIT_RAMP,
        {"ring": (255, 226, 148), "core": (255, 250, 224)},
        glow_strength=0.34,
        dim=1.0,
        bar=None,
    )
    out_locked = SRC.parent / "warp_stele_locked.png"
    out_lit = SRC.parent / "warp_stele_lit.png"
    locked.save(out_locked)
    lit.save(out_lit)
    for name, img in [("locked", locked), ("lit", lit)]:
        cols = [c for _n, c in img.getcolors(maxcolors=65536) if c[3] > 0]
        print("[gen_warp_stele_assets] %s colors=%d size=%s" % (name, len(cols), img.size))
    print("[gen_warp_stele_assets] wrote %s and %s" % (out_locked.name, out_lit.name))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
