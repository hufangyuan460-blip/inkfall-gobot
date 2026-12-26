#!/usr/bin/env python3
"""《墨劫》T-043 Batch 2 — 全场景物件 / 5 机关 / 引魂灯 / 传送石碑 / 四级宝箱（含开箱态）/
全地形 tiles / 占位道具 / 3 张子区背景 / 竹前景 / 掉落与消耗品/钥匙/图纸 2× 统一像素升级管线（幂等）。

标准复用 `tools/build_refined_hero_2x.py` / `tools/build_actors_2x.py`：
  · 高分辨率母版 / RGBA 源 / G 2K sheet / archive tileset 清晰源 → 抠底 / 去边
  · 预乘 BOX 面积下采样到精确 2× 目标像素画布
  · 共享 ≤27 色中位切分量化 + 冷墨/暗金克制调色（保留朱砂/暖琥珀点）
  · `#161b22` 深墨灰 1px 外描边（总色数 ≤28，硬边 alpha 仅 0/255，无死黑/白边/品红边）
  · 输出与原 1× 运行期同路径（或明确新路径），运行期统一 scale=0.5 → 屏幕逻辑占位/碰撞 100% 不变

源映射（全部入仓，不依赖 G 盘 / 临时目录）：
  · P0 架构师补绘母版：assets/sprite_sources/t043_gap/*.png（只读归档 + manifest.json）
  · G 2K props-steles / cinnabar-loot：assets/sprite_sources/t043_masters/inkfall-2k-*.jpg（只读）
  · 既有高清 RGBA 源：assets/sprite_sources/props/**、assets/sprite_sources/ui/icons/**
  · 地形/竹前景：assets/sprites/archive/bamboo-bridge-tileset.png（只读 1344×756）
  · 3 张子区背景：assets/sprite_sources/bg/*.png（1280×720）

用法：
  python tools/build_world_2x.py            # 生成/覆盖运行期 2× 资产 + 子区 2× 背景
  python tools/build_world_2x.py --check    # 只校验：重新计算并与运行期字节比对
"""
from __future__ import annotations

import argparse
import colorsys
import hashlib
import json
import sys
from collections import deque
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
SPRITES = ROOT / "assets" / "sprites"
SOURCES = ROOT / "assets" / "sprite_sources"
GAP = SOURCES / "t043_gap"
MASTERS = SOURCES / "t043_masters"
BG_DIR = ROOT / "assets" / "bg"
ARCHIVE_TILESET = SPRITES / "archive" / "bamboo-bridge-tileset.png"

sys.path.insert(0, str(ROOT / "tools"))
from build_refined_hero_2x import (  # noqa: E402
    OUTLINE_RGB,
    add_ink_outline_inplace,
    box_downsample_premul,
    quantize_shared_palette,
)

PALETTE_BODY_COLORS = 27  # + 1 深墨描边 = ≤28
OUTLINE_HEX = (22, 27, 34)  # #161b22
KEY_BG_NEAR = 9.0
KEY_HOLE_MIN_AREA = 24
KEY_NOISE_MAX_AREA = 10
ARCHIVE_BG = np.array([226.0, 229.0, 234.0], dtype=np.float32)
G_WARP_BOX = (365, 24, 652, 386)
G_CINNABAR_BOXES = {
    "chest_wood": (68, 518, 252, 712),
    "chest_cyan": (322, 518, 510, 712),
    "chest_amber": (577, 518, 768, 712),
    "chest_vermilion": (817, 518, 1049, 712),
    "key_seal": (1102, 518, 1270, 712),
}
ARCHIVE_BOXES = {
    "stone_top_1": (232, 104, 354, 252),
    "stone_top_2": (356, 106, 478, 252),
    "stone_brick": (940, 118, 1058, 234),
    "bamboo_plank": (520, 328, 825, 416),
    "bamboo_clump": (1090, 430, 1310, 718),
    "stone_lantern": (38, 368, 246, 720),
    "stone_stele": (242, 486, 525, 722),
    "hanging_vine": (920, 488, 1087, 705),
    "chest_closed": (545, 579, 717, 720),
    "chest_open": (724, 540, 908, 720),
}

# ---------------------------------------------------------------------------
# 资产规格表
# ---------------------------------------------------------------------------
# 世界物件 / 机关 / 引魂灯 / 宝箱 / 占位道具：{runtime rel: (W,H, source spec, mode, luma_cap)}
#   source spec: ("rgba", rel-to-sprite_sources) | ("gap", filename) | ("g_warp", None) |
#                ("archive", key) | ("derived_warp_locked", None)
#   mode: "fill"（bbox 裁剪后拉伸填满 W-2×H-2，保证旧逻辑占位/贴地不变）
#         "canvas"（整张母版画布 BOX 下采样到 W×H，保留原始留白与描边）
#         "contain"（bbox 裁剪后等比缩放居中于 W×H 画布）
WORLD_PROPS = {
    # ---- 序章 / 探索道具（既有高清透明 RGBA 源，严格 2×）----
    "props/prologue/celadon_jar.png": (32, 40, ("rgba", "props/prologue/celadon_jar.png"), "fill", 190.0),
    "props/prologue/charcoal_brazier.png": (76, 48, ("rgba", "props/prologue/charcoal_brazier.png"), "fill", 190.0),
    "props/prologue/broken_fence.png": (72, 72, ("rgba", "props/prologue/broken_fence.png"), "fill", 186.0),
    "props/prologue/stone_sword.png": (58, 88, ("rgba", "props/prologue/stone_sword.png"), "fill", 196.0),
    "props/exploration/old_stele.png": (66, 116, ("rgba", "props/exploration/old_stele.png"), "fill", 184.0),
    "props/exploration/broken_notice.png": (84, 88, ("rgba", "props/exploration/broken_notice.png"), "fill", 186.0),
    "props/exploration/tattered_banner.png": (58, 104, ("rgba", "props/exploration/tattered_banner.png"), "fill", 186.0),
    "props/exploration/cracked_wall.png": (128, 136, ("rgba", "props/exploration/cracked_wall.png"), "fill", 188.0),
    "props/exploration/shortcut_gate.png": (100, 120, ("rgba", "props/exploration/shortcut_gate.png"), "fill", 186.0),
    # ---- 传送石碑亮/灭：G 2K props-steles 上中亮碑重切，灭碑减色派生 ----
    "props/exploration/warp_stele_lit.png": (66, 116, ("g_warp", None), "fill", 204.0),
    "props/exploration/warp_stele_locked.png": (66, 116, ("derived_warp_locked", None), "fill", 170.0),
    # ---- 4 件占位道具改用 P0 补绘母版 ----
    "props/exploration/ruined_grand_gate.png": (240, 280, ("gap", "ruined_grand_gate.png"), "canvas", 194.0),
    "props/exploration/broken_bridge_void.png": (256, 200, ("gap", "broken_bridge_void.png"), "canvas", 186.0),
    "props/exploration/stop_sign.png": (50, 56, ("gap", "stop_sign.png"), "canvas", 190.0),
    "props/exploration/abandoned_sword.png": (58, 88, ("gap", "abandoned_sword.png"), "canvas", 196.0),
    # ---- 5 机关（清晰 RGBA 源，比例与原 1× 完全一致）----
    "props/mechanics/prop_bell_beam.png": (174, 32, ("rgba", "props/mechanics/prop_bell_beam.png"), "fill", 184.0),
    "props/mechanics/prop_bell_small.png": (34, 48, ("rgba", "props/mechanics/prop_bell_small.png"), "fill", 190.0),
    "props/mechanics/prop_bell_mid.png": (42, 58, ("rgba", "props/mechanics/prop_bell_mid.png"), "fill", 190.0),
    "props/mechanics/prop_bell_large.png": (56, 68, ("rgba", "props/mechanics/prop_bell_large.png"), "fill", 190.0),
    "props/mechanics/prop_hanging_lantern.png": (32, 48, ("rgba", "props/mechanics/prop_hanging_lantern.png"), "fill", 216.0),
    "props/mechanics/prop_sluice_winch.png": (78, 68, ("rgba", "props/mechanics/prop_sluice_winch.png"), "fill", 186.0),
    "props/mechanics/prop_bridge_pillar.png": (110, 128, ("rgba", "props/mechanics/prop_bridge_pillar.png"), "fill", 188.0),
    "props/mechanics/prop_cracked_wall.png": (144, 128, ("rgba", "props/mechanics/prop_cracked_wall.png"), "fill", 188.0),
    # ---- 引魂灯 3 件（P0 补绘母版，画布精确 2×）----
    "props/shrine-lamp-v2.png": (56, 112, ("gap", "shrine_lamp_v2.png"), "canvas", 220.0),
    "props/shrine-lamp-fallback-lit.png": (56, 112, ("gap", "shrine_lamp_fallback.png"), "canvas", 220.0),
    "props/shrine-lamp-prop.png": (128, 96, ("gap", "shrine_lamp_prop.png"), "canvas", 214.0),
    # ---- 四级宝箱世界贴图闭/开态 ----
    "props/chests/chest_wood.png": (58, 48, ("rgba", "props/chests/chest_wood.png"), "fill", 194.0),
    "props/chests/chest_cyan.png": (54, 48, ("rgba", "props/chests/chest_cyan.png"), "fill", 198.0),
    "props/chests/chest_amber.png": (56, 50, ("rgba", "props/chests/chest_amber.png"), "fill", 208.0),
    "props/chests/chest_vermilion.png": (66, 56, ("rgba", "props/chests/chest_vermilion.png"), "fill", 212.0),
    "props/chests/chest_wood_open.png": (58, 54, ("gap", "chest_t1_wood_open.png"), "contain", 196.0),
    "props/chests/chest_cyan_open.png": (54, 54, ("gap", "chest_t2_iron_open.png"), "contain", 200.0),
    "props/chests/chest_amber_open.png": (56, 56, ("gap", "chest_t3_gilded_open.png"), "contain", 208.0),
    "props/chests/chest_vermilion_open.png": (66, 62, ("gap", "chest_t4_cinnabar_open.png"), "contain", 212.0),
}

# 全地形 tiles：12 张全部 2×
TILES = {
    "tiles/stone_top_1.png": (64, 80, ("archive", "stone_top_1"), "fill", 186.0),
    "tiles/stone_top_2.png": (64, 80, ("archive", "stone_top_2"), "fill", 182.0),
    "tiles/stone_brick.png": (64, 64, ("archive", "stone_brick"), "fill", 180.0),
    "tiles/bamboo_plank.png": (144, 36, ("archive", "bamboo_plank"), "fill", 190.0),
    "tiles/bamboo_left.png": (144, 76, ("gap", "bamboo_left.png"), "contain", 190.0),
    "tiles/bamboo_right.png": (144, 56, ("gap", "bamboo_right.png"), "contain", 190.0),
    "tiles/bamboo_clump.png": (68, 104, ("archive", "bamboo_clump"), "fill", 180.0),
    "tiles/stone_lantern.png": (56, 96, ("archive", "stone_lantern"), "fill", 190.0),
    "tiles/stone_stele.png": (84, 68, ("archive", "stone_stele"), "fill", 184.0),
    "tiles/hanging_vine.png": (56, 72, ("archive", "hanging_vine"), "fill", 184.0),
    "tiles/chest_closed.png": (52, 42, ("archive", "chest_closed"), "fill", 188.0),
    "tiles/chest_open.png": (56, 54, ("archive", "chest_open"), "fill", 188.0),
}

# 掉落物 / 消耗品 / 钥匙 / 图纸 图标：统一 64×64 2× 像素图标（≤28 色 + #161b22 描边）
ICON_SIZE = 64
ITEM_ICONS = {
    # 既有高清透明母版重导
    "ui/icons/gear/icon_ink_crystal.png": (("rgba", "ui/icons/gear/icon_ink_crystal.png"), 204.0),
    "ui/icons/gear/icon_seal.png": (("rgba", "ui/icons/gear/icon_seal.png"), 204.0),
    "ui/icons/gear/icon_ink_amber_bead.png": (("rgba", "ui/icons/gear/icon_ink_amber_bead.png"), 200.0),
    "ui/icons/gear/icon_gourd.png": (("rgba", "ui/icons/gear/icon_gourd.png"), 204.0),
    "ui/icons/gear/icon_scroll.png": (("rgba", "ui/icons/gear/icon_scroll.png"), 204.0),
    "ui/icons/key_iron.png": (("rgba", "ui/icons/key_iron.png"), 198.0),
    "ui/icons/key_bronze.png": (("rgba", "ui/icons/key_bronze.png"), 200.0),
    "ui/icons/key_gold.png": (("rgba", "ui/icons/key_gold.png"), 206.0),
    "ui/icons/key_seal.png": (("rgba", "ui/icons/key_seal.png"), 204.0),
    "ui/icons/key_cinnabar_seal_pixel.png": (("rgba", "ui/icons/key_seal.png"), 204.0),
    # G 2K cinnabar-loot 四级宝箱图标
    "ui/icons/chest_wood.png": (("g_cinnabar", "chest_wood"), 198.0),
    "ui/icons/chest_cyan.png": (("g_cinnabar", "chest_cyan"), 202.0),
    "ui/icons/chest_amber.png": (("g_cinnabar", "chest_amber"), 210.0),
    "ui/icons/chest_vermilion.png": (("g_cinnabar", "chest_vermilion"), 212.0),
    # P0 补齐独立图标
    "ui/icons/gear/icon_ink_jade_shard.png": (("gap", "ink_jade_shard.png"), 200.0),
    "ui/icons/gear/icon_abyss_ink_core.png": (("gap", "abyss_ink_core.png"), 198.0),
    "ui/icons/gear/icon_med_ink_pill.png": (("gap", "med_ink_pill.png"), 200.0),
    "ui/icons/key_seal_shard.png": (("gap", "key_seal_shard.png"), 202.0),
    "ui/icons/gear/icon_bp_ch1_xuanmo_heavy_sword.png": (("gap", "bp_ch1_xuanmo_heavy_sword.png"), 204.0),
    "ui/icons/gear/icon_bp_ch1_cangqing_jade_ring.png": (("gap", "bp_ch1_cangqing_jade_ring.png"), 204.0),
    "ui/icons/gear/icon_ch1_torn_seal_strip.png": (("gap", "ch1_torn_seal_strip.png"), 204.0),
}

# 3 张第一章子区背景：直接 2× 像素网格 960×540（scale=0.5 全屏 480×270，无拉伸糊）
BG_2X = {
    "bg_broken_bell_corridor.png": {"luma_cap": 176.0, "desat": 0.28, "shadow": 0.34},
    "bg_dry_well_cavern.png": {"luma_cap": 168.0, "desat": 0.30, "shadow": 0.38},
    "bg_sunken_reed_marsh.png": {"luma_cap": 174.0, "desat": 0.26, "shadow": 0.34},
}
BG_2X_SIZE = (960, 540)
FG_2X_PATH = "props/bamboo-fg-silhouette.png"
FG_2X_SIZE = (960, 540)


# ---------------------------------------------------------------------------
# 工具
# ---------------------------------------------------------------------------
def sha256(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as f:
        for chunk in iter(lambda: f.read(65536), b""):
            h.update(chunk)
    return h.hexdigest()


def _flood_bg(cand: np.ndarray) -> np.ndarray:
    h, w = cand.shape
    bg = np.zeros((h, w), dtype=bool)
    dq: deque[tuple[int, int]] = deque()
    for x in range(w):
        for y in (0, h - 1):
            if cand[y, x] and not bg[y, x]:
                bg[y, x] = True
                dq.append((y, x))
    for y in range(h):
        for x in (0, w - 1):
            if cand[y, x] and not bg[y, x]:
                bg[y, x] = True
                dq.append((y, x))
    while dq:
        y, x = dq.popleft()
        if y > 0 and cand[y - 1, x] and not bg[y - 1, x]:
            bg[y - 1, x] = True
            dq.append((y - 1, x))
        if y + 1 < h and cand[y + 1, x] and not bg[y + 1, x]:
            bg[y + 1, x] = True
            dq.append((y + 1, x))
        if x > 0 and cand[y, x - 1] and not bg[y, x - 1]:
            bg[y, x - 1] = True
            dq.append((y, x - 1))
        if x + 1 < w and cand[y, x + 1] and not bg[y, x + 1]:
            bg[y, x + 1] = True
            dq.append((y, x + 1))
    return bg


def _remove_components(mask: np.ndarray, max_area: int) -> np.ndarray:
    h, w = mask.shape
    out = mask.copy()
    vis = np.zeros((h, w), dtype=bool)
    for sy, sx in zip(*np.where(mask)):
        if vis[sy, sx]:
            continue
        stack = [(int(sy), int(sx))]
        vis[sy, sx] = True
        pts = []
        while stack:
            y, x = stack.pop()
            pts.append((y, x))
            for dy in (-1, 0, 1):
                for dx in (-1, 0, 1):
                    if dy == 0 and dx == 0:
                        continue
                    ny, nx = y + dy, x + dx
                    if 0 <= ny < h and 0 <= nx < w and mask[ny, nx] and not vis[ny, nx]:
                        vis[ny, nx] = True
                        stack.append((ny, nx))
        if len(pts) <= max_area:
            for y, x in pts:
                out[y, x] = False
    return out


def _key_crop(im_rgb: Image.Image, box: tuple[int, int, int, int], bg_rgb: np.ndarray, thresh: float) -> tuple[np.ndarray, np.ndarray]:
    """裁剪矩形区域 → 从四边泛洪去底 → 返回 (rgb float HxWx3, alpha float HxW in {0,1})."""
    sub = np.array(im_rgb.crop(box).convert("RGB")).astype(np.float32)
    dist = np.sqrt(((sub - bg_rgb[None, None, :]) ** 2).sum(axis=2))
    bg = _flood_bg(dist < thresh)
    fg = ~bg
    # 清掉与底色近似且封闭的小洞（避免残留灰底块）
    near_bg = dist < KEY_BG_NEAR
    # 只清面积较大的封闭洞（小高光保留）
    h, w = fg.shape
    target = near_bg & fg
    vis = np.zeros((h, w), dtype=bool)
    for sy, sx in zip(*np.where(target)):
        if vis[sy, sx]:
            continue
        stack = [(int(sy), int(sx))]
        vis[sy, sx] = True
        pts = []
        while stack:
            y, x = stack.pop()
            pts.append((y, x))
            for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                ny, nx = y + dy, x + dx
                if 0 <= ny < h and 0 <= nx < w and target[ny, nx] and not vis[ny, nx]:
                    vis[ny, nx] = True
                    stack.append((ny, nx))
        if len(pts) >= KEY_HOLE_MIN_AREA:
            for y, x in pts:
                fg[y, x] = False
    fg = _remove_components(fg, KEY_NOISE_MAX_AREA)
    rgb = sub.copy()
    rgb[~fg] = 0.0
    return rgb, fg.astype(np.float32)


def _load_rgba_source(spec: tuple[str, str]) -> tuple[np.ndarray, np.ndarray]:
    kind, rel = spec
    if kind == "gap":
        path = GAP / rel
    elif kind == "rgba":
        path = SOURCES / rel
    else:
        raise ValueError(f"bad source kind {spec}")
    im = Image.open(path).convert("RGBA")
    arr = np.array(im).astype(np.float32)
    rgb = arr[..., :3]
    a = arr[..., 3] / 255.0
    return rgb, a


def _load_archive_crop(key: str) -> tuple[np.ndarray, np.ndarray]:
    im = Image.open(ARCHIVE_TILESET).convert("RGB")
    box = ARCHIVE_BOXES[key]
    return _key_crop(im, box, ARCHIVE_BG, 26.0)


def _load_g_warp() -> tuple[np.ndarray, np.ndarray]:
    im = Image.open(MASTERS / "inkfall-2k-props-steles-sheet.jpg").convert("RGB")
    bg = np.array([22.0, 25.0, 30.0], dtype=np.float32)
    return _key_crop(im, G_WARP_BOX, bg, 24.0)


def _load_g_cinnabar_crop(key: str) -> tuple[np.ndarray, np.ndarray]:
    im = Image.open(MASTERS / "inkfall-2k-cinnabar-loot-sheet.jpg").convert("RGB")
    bg = np.array([21.0, 24.0, 29.0], dtype=np.float32)
    return _key_crop(im, G_CINNABAR_BOXES[key], bg, 22.0)


def _crop_alpha(rgb: np.ndarray, a: np.ndarray, thresh: float = 0.02) -> tuple[np.ndarray, np.ndarray]:
    ys, xs = np.where(a > thresh)
    if len(xs) == 0:
        raise RuntimeError("empty alpha source")
    x0, x1 = int(xs.min()), int(xs.max()) + 1
    y0, y1 = int(ys.min()), int(ys.max()) + 1
    return rgb[y0:y1, x0:x1].copy(), a[y0:y1, x0:x1].copy()


def _grade_color(rgb: tuple[int, int, int], luma_cap: float) -> tuple[int, int, int]:
    r, g, b = (float(v) for v in rgb)
    h, s, v = colorsys.rgb_to_hsv(r / 255.0, g / 255.0, b / 255.0)
    warm = (h <= 0.115) or (h >= 0.915)
    if s < 0.20:
        luma = 0.299 * r + 0.587 * g + 0.114 * b
        nl = max(22.0, min(float(luma_cap), luma * 0.86))
        rr, gg, bb = nl * 0.92, nl * 0.99, nl * 1.08
    elif warm:
        ns = min(0.82, s * 0.90)
        nv = min(0.92, v * 0.96)
        rr, gg, bb = (c * 255.0 for c in colorsys.hsv_to_rgb(h, ns, nv))
    else:
        ns = min(0.52, s * 0.62)
        nv = min(0.82, v * 0.90)
        rr, gg, bb = (c * 255.0 for c in colorsys.hsv_to_rgb(h, ns, nv))
    luma = 0.299 * rr + 0.587 * gg + 0.114 * bb
    if luma > luma_cap and luma > 1.0:
        k = luma_cap / luma
        rr *= k
        gg *= k
        bb *= k
    rr = max(20.0, min(255.0, rr))
    gg = max(22.0, min(255.0, gg))
    bb = max(24.0, min(255.0, bb))
    return (int(round(rr)), int(round(gg)), int(round(bb)))


def _grade_image(im: Image.Image, luma_cap: float) -> Image.Image:
    arr = np.array(im, dtype=np.uint8)
    mask = arr[..., 3] >= 128
    res = np.zeros_like(arr)
    if np.any(mask):
        pts = arr[mask, :3]
        uniq = {tuple(int(v) for v in p) for p in pts.tolist()}
        cache = {c: _grade_color(c, luma_cap) for c in uniq}
        mapped = np.array([cache[tuple(int(v) for v in p)] for p in pts.tolist()], dtype=np.uint8)
        res[mask, :3] = mapped
        res[mask, 3] = 255
    return Image.fromarray(res, mode="RGBA")


def _finalize_body(canvas: Image.Image, luma_cap: float) -> Image.Image:
    """共享 ≤27 色量化 → 冷墨/暗金调色 → 画布内 #161b22 1px 外描边（总 ≤28 色）。"""
    quant = quantize_shared_palette([canvas], max_colors=PALETTE_BODY_COLORS)[0]
    graded = _grade_image(quant, luma_cap)
    out = add_ink_outline_inplace(graded, OUTLINE_RGB)
    return out


def _place_body(body: Image.Image, tw: int, th: int, mode: str, rgb: np.ndarray, a: np.ndarray) -> Image.Image:
    canvas = Image.new("RGBA", (tw, th), (0, 0, 0, 0))
    if mode == "fill":
        bw, bh = max(2, tw - 2), max(2, th - 2)
        b = box_downsample_premul(rgb, a, bw, bh)
        # 清除下采样碎点后可能留下透明空边：裁剪主内容并以 NEAREST 回填到精确 2× 占位
        bb = b.getchannel("A").getbbox()
        if bb is not None:
            b = b.crop(bb)
        if b.size != (bw, bh):
            b = b.resize((bw, bh), Image.Resampling.NEAREST)
        canvas.alpha_composite(b, (1, 1))
    elif mode == "contain":
        sh, sw = a.shape
        max_w, max_h = max(2, tw - 4), max(4, th - 4)
        scale = min(float(max_w) / float(max(1, sw)), float(max_h) / float(max(1, sh)))
        bw = max(2, int(round(sw * scale)))
        bh = max(2, int(round(sh * scale)))
        b = box_downsample_premul(rgb, a, bw, bh)
        dx = (tw - b.width) // 2
        dy = (th - b.height) // 2
        canvas.alpha_composite(b, (dx, dy))
    else:
        raise ValueError(mode)
    return canvas


def _build_asset(spec: tuple[str, str] | tuple, tw: int, th: int, mode: str, luma_cap: float,
                 preloaded: tuple[np.ndarray, np.ndarray] | None = None) -> Image.Image:
    kind = spec[0]
    if preloaded is not None:
        rgb, a = preloaded
    elif kind in ("rgba", "gap"):
        rgb, a = _load_rgba_source(spec)  # type: ignore[arg-type]
    elif kind == "archive":
        rgb, a = _load_archive_crop(spec[1])  # type: ignore[index]
    elif kind == "g_warp":
        rgb, a = _load_g_warp()
    elif kind == "g_cinnabar":
        rgb, a = _load_g_cinnabar_crop(spec[1])  # type: ignore[index]
    else:
        raise ValueError(f"unsupported source spec {spec}")

    if mode == "canvas":
        # 整张母版画布保比例下采样到目标画布（保留原有留白），再量化 + 画布内描边
        body = box_downsample_premul(rgb, a, tw, th)
        canvas = Image.new("RGBA", (tw, th), (0, 0, 0, 0))
        canvas.alpha_composite(body, ((tw - body.width) // 2, (th - body.height) // 2))
    else:
        crgb, ca = _crop_alpha(rgb, a)
        canvas = _place_body(None, tw, th, mode, crgb, ca)  # type: ignore[arg-type]
    return _finalize_body(canvas, luma_cap)


def _derive_locked_warp(lit_body: Image.Image, tw: int, th: int, luma_cap: float) -> Image.Image:
    """由亮碑减色派生灭碑：暖琥珀符纹/光点转为冷石刻，整体压暗但保留双态辨识。"""
    arr = np.array(lit_body, dtype=np.float32)
    h, w = arr.shape[:2]
    out = np.zeros_like(arr)
    mask = arr[..., 3] >= 128
    if np.any(mask):
        pts = arr[mask, :3]
        uniq = np.unique(pts.astype(np.uint8), axis=0)
        lut = {}
        for p in uniq.tolist():
            r, g, b = (float(v) for v in p)
            # 去除暖琥珀发光：偏暖/亮朱砂像素 → 冷灰石刻
            if r > b + 16.0 and r > 84.0:
                lum = 0.299 * r + 0.587 * g + 0.114 * b
                lum = min(118.0, lum * 0.62)
                c = (int(round(lum * 0.78)), int(round(lum * 0.88)), int(round(lum * 1.02)))
            else:
                c = (int(round(r * 0.70)), int(round(g * 0.77)), int(round(b * 0.88)))
            lut[tuple(int(v) for v in p)] = c
        mapped = np.array([lut[tuple(int(v) for v in p)] for p in pts.tolist()], dtype=np.uint8)
        out[mask, :3] = mapped
        out[mask, 3] = 255
    return _finalize_body(Image.fromarray(out.astype(np.uint8), mode="RGBA"), luma_cap)


def _build_bg(filename: str, cfg: dict) -> Image.Image:
    src = SOURCES / "bg" / filename
    im = Image.open(src).convert("RGB")
    scaled = im.resize(BG_2X_SIZE, Image.Resampling.BOX).convert("RGBA")
    # 复用 normalize 的暗墨调色/量化（≤28 色，无模糊平滑）
    sys.path.insert(0, str(ROOT / "tools"))
    import normalize_pixel_art as npa  # type: ignore
    final = npa.quantize_and_tint(
        scaled,
        npa.PALETTE_COLORS,
        float(cfg["luma_cap"]),
        float(cfg["desat"]),
        float(cfg["shadow"]),
        False,
    )
    return final.convert("RGB")


def _build_bamboo_fg() -> Image.Image:
    """由 archive 竹丛派生 960×540 2× 像素竹影前景（硬边 alpha，≤28 色，稀疏框景不遮中央战斗区）。"""
    rgb, a = _load_archive_crop("bamboo_clump")
    crgb, ca = _crop_alpha(rgb, a)
    # 底层竹丛做暗墨双色剪影（按原图明度分两阶）
    luma = 0.299 * crgb[..., 0] + 0.587 * crgb[..., 1] + 0.114 * crgb[..., 2]
    # 预先将竹丛像素化到 2× 密度的小图，保留硬边叶形
    small_w, small_h = 104, 150
    base = box_downsample_premul(crgb, ca, small_w, small_h)
    barr = np.array(base)
    bmask = barr[..., 3] >= 128
    # 两阶暗墨色
    bluma = (0.299 * barr[..., 0] + 0.587 * barr[..., 1] + 0.114 * barr[..., 2]).astype(np.float32)
    dark = np.zeros_like(barr)
    dark[..., 3] = 255
    dark[..., :3] = (13, 20, 26)
    hi = bluma > 105.0
    dark[hi, :3] = (24, 35, 44)
    dark[~bmask] = 0
    sprite = Image.fromarray(dark, mode="RGBA")

    W, H = FG_2X_SIZE
    canvas = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    # 稀疏框景：左右两侧各 3 丛，顶部两角各 1 丛，中央留空
    placements = [
        # (x, y_anchor, height, flip)
        (-56, H + 10, 520, False),
        (18, H + 12, 400, True),
        (-86, 250, 330, False),
        (W - 48, H + 10, 520, True),
        (W - 122, H + 12, 400, False),
        (W - 70, 250, 330, True),
        (120, -10, 250, True),
        (W - 224, -10, 250, False),
    ]
    for x, y_bottom, height, flip in placements:
        sc = float(height) / float(sprite.height)
        w = max(2, int(round(sprite.width * sc)))
        h = max(2, int(round(sprite.height * sc)))
        piece = sprite.resize((w, h), Image.Resampling.NEAREST)
        if flip:
            piece = piece.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
        canvas.alpha_composite(piece, (int(x), int(y_bottom - h)))
    # 确保硬边 alpha + 限制配色 ≤28
    arr = np.array(canvas)
    arr[..., 3] = np.where(arr[..., 3] >= 128, 255, 0)
    arr[arr[..., 3] == 0] = 0
    return Image.fromarray(arr, mode="RGBA")


# ---------------------------------------------------------------------------
# 构建
# ---------------------------------------------------------------------------
def build_all() -> dict[str, dict]:
    outputs: dict[str, dict] = {}

    # 1) 世界物件 / 机关 / 引魂灯 / 宝箱 / 占位道具
    warp_lit_body = None
    for rel, (w, h, spec, mode, luma) in WORLD_PROPS.items():
        if spec[0] == "g_warp":
            rgb, a = _load_g_warp()
            crgb, ca = _crop_alpha(rgb, a)
            canvas = _place_body(None, w, h, mode, crgb, ca)  # type: ignore[arg-type]
            warp_lit_body = canvas
            img = _finalize_body(canvas, luma)
            outputs[rel] = {"kind": "sprite", "image": img, "target": (w, h)}
        elif spec[0] == "derived_warp_locked":
            if warp_lit_body is None:
                raise RuntimeError("warp lit must be built first")
            img = _derive_locked_warp(warp_lit_body, w, h, luma)
            outputs[rel] = {"kind": "sprite", "image": img, "target": (w, h)}
        else:
            img = _build_asset(spec, w, h, mode, luma)
            outputs[rel] = {"kind": "sprite", "image": img, "target": (w, h)}

    # 2) 全地形 tiles
    for rel, (w, h, spec, mode, luma) in TILES.items():
        img = _build_asset(spec, w, h, mode, luma)
        outputs[rel] = {"kind": "sprite", "image": img, "target": (w, h)}

    # 3) 掉落 / 消耗 / 钥匙 / 图纸 2× 图标（64×64）
    for rel, (spec, luma) in ITEM_ICONS.items():
        img = _build_asset(spec, ICON_SIZE, ICON_SIZE, "contain", luma)
        outputs[rel] = {"kind": "icon", "image": img, "target": (ICON_SIZE, ICON_SIZE)}

    # 4) 3 张第一章子区背景（960×540 2× 像素，RGB）
    for fn, cfg in BG_2X.items():
        outputs["bg/" + fn] = {"kind": "bg", "image": _build_bg(fn, cfg), "target": BG_2X_SIZE}

    # 5) 竹前景 960×540
    outputs[FG_2X_PATH] = {"kind": "fg", "image": _build_bamboo_fg(), "target": FG_2X_SIZE}

    return outputs


def _runtime_path(rel: str) -> Path:
    if rel.startswith("bg/"):
        return BG_DIR / rel[len("bg/"):]
    return SPRITES / rel


def main() -> int:
    ap = argparse.ArgumentParser(description="Build T-043 Batch 2 2x world props/tiles/icons/backgrounds")
    ap.add_argument("--check", action="store_true", help="verify runtime PNGs byte-match deterministic rebuild")
    args = ap.parse_args()
    outputs = build_all()
    all_ok = True
    for rel, spec in outputs.items():
        runtime = _runtime_path(rel)
        img: Image.Image = spec["image"]
        if args.check:
            if not runtime.exists():
                print(f"[FAIL] {rel} missing")
                all_ok = False
                continue
            cur = Image.open(runtime)
            same = cur.size == img.size and cur.mode == img.mode and cur.tobytes() == img.tobytes()
            if not same:
                print(f"[FAIL] {rel} differs from deterministic rebuild (runtime {cur.size}/{cur.mode} vs built {img.size}/{img.mode})")
                all_ok = False
            else:
                print(f"[PASS] {rel} {img.width}x{img.height} {spec['kind']} sha256={sha256(runtime)[:12]}")
        else:
            runtime.parent.mkdir(parents=True, exist_ok=True)
            if spec["kind"] == "bg":
                img.convert("RGB").save(runtime, format="PNG", optimize=False)
            else:
                img.save(runtime, format="PNG", optimize=False)
            print(f"[WRITE] {rel} {img.width}x{img.height} target={spec['target']} kind={spec['kind']}")
    if args.check:
        print("SUMMARY: %d items, %s" % (len(outputs), "ALL PASS" if all_ok else "FAILED"))
    return 0 if all_ok else 1


if __name__ == "__main__":
    sys.exit(main())
