#!/usr/bin/env python3
"""《墨劫》T-043 Batch 1 — 人物/NPC、双 Boss、4 隐藏精英、全量小怪 2× 统一像素升级管线（幂等）。

标准复用 `tools/build_refined_hero_2x.py`：
  · 高分辨率母版 / RGBA 源 → 抠底 / 去边 → 预乘 BOX 面积下采样到精确 2× 目标像素高
  · 共享 ≤27 色中位切分量化 + 冷墨/暗金克制调色（保留肤色/朱砂暖点）
  · `#161b22` 深墨灰 1px 外描边（总色数 ≤28，硬边 alpha 仅 0/255，无死黑）
  · 输出与 1× 运行期同路径，运行期以 `scale=0.5` 渲染，屏幕高度/碰撞/攻击框完全一致

母版：
  · 2K sheet（仓库内只读归档）：assets/sprite_sources/t043_masters/inkfall-2k-*.jpg
    - ch1-enemies（5×2 网格，10 种机制新怪，按标定切图顺序）
    - ch1-elites（2×2 网格，4 名隐藏精英）
    - bosses（左侧立绘 = 焚门守卫，火焰巨斧）
  · 墨蛟 4 姿态：assets/sprites/archive/boss-mojia-sheet.png（1493×640，只读）
  · 坐姿 NPC：assets/sprite_sources/bosses_npcs/*.png（RGBA 旧源）
  · P1 补绘新母版（架构师 2026-12 交付）：assets/sprite_sources/t043_masters/p1/*.png
    - 序章/第一章既有 6 怪（220px 透明硬边）+ 断碑执事普通态（288px 透明硬边）

用法：
  python tools/build_actors_2x.py            # 生成/覆盖运行期 2× PNG
  python tools/build_actors_2x.py --check    # 只校验：重新计算并与运行期 PNG 字节比对
"""
from __future__ import annotations

import argparse
import colorsys
import hashlib
import sys
from collections import deque
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
SPRITES = ROOT / "assets" / "sprites"
SOURCES = ROOT / "assets" / "sprite_sources"
MASTERS = SOURCES / "t043_masters"

sys.path.insert(0, str(ROOT / "tools"))
from build_refined_hero_2x import (  # noqa: E402
    OUTLINE_RGB,
    add_ink_outline_inplace,
    box_downsample_premul,
    quantize_shared_palette,
)

PALETTE_BODY_COLORS = 27  # + 1 深墨描边色 = ≤28
OUTLINE_HEX = (22, 27, 34)  # #161b22
DARK_BG_THRESHOLD = 24.0
LIGHT_BG_THRESHOLD = 30.0
BG_HOLE_NEAR_DIST = 9.0
BG_HOLE_MIN_AREA = 18
FG_NOISE_MAX_AREA = 15
ATTACH_MIN_AREA = 24
ATTACH_MAX_DIST = 54
MOJIA_CELL_W = 384
MOJIA_CELL_H = 320
MOJIA_FRAMES = 4
MOJIA_BOTTOM_Y = 304
MOJIA_TARGET_H = 200

# 2K ch1-enemies sheet：5×2 网格，按行→列顺序（与 data/enemies.json / 旧 1× 造型逐一核对）
ENEMY_SHEET_ORDER = [
    "enemy_fire_puppet",
    "enemy_chain_ferryman",
    "enemy_kite_child",
    "enemy_bamboo_spear_corpse",
    "enemy_lantern_mimic",
    "enemy_cinnabar_beetle",
    "enemy_weeping_scroll",
    "enemy_bronze_drummer",
    "enemy_drowned_oarsman",
    "enemy_forbidden_page_wraith",
]

# 2K ch1-elites sheet：2×2 网格 行→列
ELITE_SHEET_ORDER = [
    "elite_faceless_bellringer",
    "elite_well_warden",
    "elite_marsh_helmsman",
    "elite_stele_deacon_ex",
]

# 既有 6 怪（T-043 P1 架构师补绘透明硬边新母版，优先于旧灰底 sprite_sources）
OLD_ENEMY_TARGETS = [
    ("sweep_servant", 110),
    ("red_blade_soldier", 110),
    ("talisman_archer", 110),
    ("tablet_shield_guard", 136),
    ("eave_ink_shadow", 110),
    ("miasma_lantern_wraith", 110),
]

NEW_ENEMY_TARGET_H = {
    "enemy_fire_puppet": 108,
    "enemy_chain_ferryman": 110,
    "enemy_kite_child": 108,
    "enemy_bamboo_spear_corpse": 112,
    "enemy_lantern_mimic": 108,
    "enemy_cinnabar_beetle": 104,
    "enemy_weeping_scroll": 108,
    "enemy_bronze_drummer": 110,
    "enemy_drowned_oarsman": 112,
    "enemy_forbidden_page_wraith": 110,
}

ELITE_TARGET_H = {
    "elite_faceless_bellringer": 144,
    "elite_well_warden": 144,
    "elite_marsh_helmsman": 140,
    "elite_stele_deacon_ex": 148,
}

NPC_TARGETS = [
    ("npc_blacksmith", "bosses_npcs/npc_blacksmith.png", "bosses_npcs/npc_blacksmith.png", 88, 204.0),
    ("npc_blind_musician", "bosses_npcs/npc_blind_musician.png", "bosses_npcs/npc_blind_musician.png", 88, 192.0),
]

DUANBEI_SOURCE = MASTERS / "p1" / "elite_duanbei_zhishi.png"
DUANBEI_TARGET_H = 192

GATEKEEPER_TARGET = ("pro_boss_gatekeeper", 200)

ENEMIES_SHEET = MASTERS / "inkfall-2k-ch1-enemies-sheet.jpg"
ELITES_SHEET = MASTERS / "inkfall-2k-ch1-elites-sheet.jpg"
BOSSES_SHEET = MASTERS / "inkfall-2k-bosses-sheet.jpg"
MOJIA_ARCHIVE = SPRITES / "archive" / "boss-mojia-sheet.png"


# ---------------------------------------------------------------------------
# 基础工具
# ---------------------------------------------------------------------------
def sha256(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as f:
        for chunk in iter(lambda: f.read(65536), b""):
            h.update(chunk)
    return h.hexdigest()


def _flood_bg(cand: np.ndarray) -> np.ndarray:
    """从四边泛洪标记与画布边缘连通的背景候选像素（4 邻域）。"""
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


def _remove_enclosed_bg_holes(fg: np.ndarray, near: np.ndarray, min_area: int) -> np.ndarray:
    """清除被角色完全包住、颜色与背景近乎一致的封闭空洞（避免残留灰底/白底块）。"""
    h, w = near.shape
    target = near & fg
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
        if len(pts) >= min_area:
            for y, x in pts:
                fg[y, x] = False
    return fg


def _connected_components(mask: np.ndarray) -> tuple[np.ndarray, list[dict]]:
    """8 邻域前景连通分量（返回 label 图与按像素数排序的分量信息）。"""
    h, w = mask.shape
    labels = np.zeros((h, w), dtype=np.int32)
    comps: list[dict] = []
    cur = 0
    for sy, sx in zip(*np.where(mask)):
        if labels[sy, sx] != 0:
            continue
        cur += 1
        stack = [(int(sy), int(sx))]
        labels[sy, sx] = cur
        n = 0
        x0 = x1 = int(sx)
        y0 = y1 = int(sy)
        while stack:
            y, x = stack.pop()
            n += 1
            if x < x0:
                x0 = x
            if x > x1:
                x1 = x
            if y < y0:
                y0 = y
            if y > y1:
                y1 = y
            for dy in (-1, 0, 1):
                for dx in (-1, 0, 1):
                    if dy == 0 and dx == 0:
                        continue
                    ny, nx = y + dy, x + dx
                    if 0 <= ny < h and 0 <= nx < w and mask[ny, nx] and labels[ny, nx] == 0:
                        labels[ny, nx] = cur
                        stack.append((ny, nx))
        comps.append({"id": cur, "area": n, "bbox": (x0, y0, x1 + 1, y1 + 1)})
    comps.sort(key=lambda c: -c["area"])
    return labels, comps


def _erode4(mask: np.ndarray, iters: int = 1) -> np.ndarray:
    out = mask.copy()
    for _ in range(iters):
        p = np.pad(out, 1, mode="constant", constant_values=False)
        out = p[1:-1, 1:-1] & p[:-2, 1:-1] & p[2:, 1:-1] & p[1:-1, :-2] & p[1:-1, 2:]
    return out


def _assign_detached(labels: np.ndarray, comps: list[dict], n_main: int, max_dist: int, min_area: int) -> dict[int, list[int]]:
    """把主连通分量附近的小部件（飘带/火苗/链尾）归属到最近的主分量。"""
    h, w = labels.shape
    main_ids = [c["id"] for c in comps[:n_main]]
    main_of = {cid: i for i, cid in enumerate(main_ids)}
    owner = np.full((h, w), -1, dtype=np.int16)
    dist = np.full((h, w), 32767, dtype=np.int16)
    dq: deque[int] = deque()
    for c in comps[:n_main]:
        x0, y0, x1, y1 = c["bbox"]
        sub = labels[y0:y1, x0:x1] == c["id"]
        ys, xs = np.where(sub)
        idx = main_of[c["id"]]
        for yy, xx in zip(ys, xs):
            gy = y0 + int(yy)
            gx = x0 + int(xx)
            owner[gy, gx] = idx
            dist[gy, gx] = 0
            dq.append(gy * w + gx)
    while dq:
        code = dq.popleft()
        y = code // w
        x = code % w
        d = int(dist[y, x])
        if d >= max_dist:
            continue
        nd = d + 1
        for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            ny, nx = y + dy, x + dx
            if 0 <= ny < h and 0 <= nx < w and dist[ny, nx] > nd:
                dist[ny, nx] = nd
                owner[ny, nx] = owner[y, x]
                dq.append(ny * w + nx)
    assign: dict[int, list[int]] = {i: [] for i in range(n_main)}
    for c in comps[n_main:]:
        if c["area"] < min_area:
            continue
        x0, y0, x1, y1 = c["bbox"]
        sub = labels[y0:y1, x0:x1] == c["id"]
        ys, xs = np.where(sub)
        best_idx = -1
        best_d = max_dist + 1
        for yy, xx in zip(ys, xs):
            gy = y0 + int(yy)
            gx = x0 + int(xx)
            o = int(owner[gy, gx])
            dd = int(dist[gy, gx])
            if o >= 0 and dd < best_d:
                best_d = dd
                best_idx = o
        if best_idx >= 0 and best_d <= max_dist:
            assign[best_idx].append(c["id"])
    return assign, main_ids


def _extract_keyed_characters(path: Path, key_mode: str, n_main: int, erode: int = 1) -> list[tuple[np.ndarray, np.ndarray, float, float]]:
    """从 2K sheet 抠出全部主角色（返回 [(rgb, alpha, cx, cy)]，由调用方按原图坐标排序）。"""
    im = np.array(Image.open(path).convert("RGB")).astype(np.float32)
    h, w, _ = im.shape
    border = np.concatenate([
        im[0:8].reshape(-1, 3), im[-8:].reshape(-1, 3),
        im[:, 0:8].reshape(-1, 3), im[:, -8:].reshape(-1, 3),
    ])
    bg = np.median(border, axis=0)
    dist = np.sqrt(((im - bg) ** 2).sum(axis=2))
    th = DARK_BG_THRESHOLD if key_mode == "dark" else LIGHT_BG_THRESHOLD
    bgmask = _flood_bg(dist < th)
    fg = ~bgmask
    fg = _remove_enclosed_bg_holes(fg, dist < BG_HOLE_NEAR_DIST, BG_HOLE_MIN_AREA)
    labels, comps = _connected_components(fg)
    # 去掉 <16px 的孤立噪点
    small = [c["id"] for c in comps if c["area"] <= FG_NOISE_MAX_AREA]
    if small:
        fg[np.isin(labels, small)] = False
        labels, comps = _connected_components(fg)
    assign, main_ids = _assign_detached(labels, comps, n_main, ATTACH_MAX_DIST, ATTACH_MIN_AREA)
    out: list[tuple[np.ndarray, np.ndarray, float, float]] = []
    for idx, main_id in enumerate(main_ids):
        ids = [main_id] + assign[idx]
        mask = np.isin(labels, ids)
        mask = _erode4(mask, erode)
        bb = _mask_bbox(mask)
        if bb is None:
            raise RuntimeError(f"empty character mask in {path.name} #{idx}")
        x0, y0, x1, y1 = bb
        sub_rgb = im[y0:y1, x0:x1].copy()
        sub_a = mask[y0:y1, x0:x1].astype(np.float32)
        sub_rgb[sub_a < 0.5] = 0.0
        out.append((sub_rgb, sub_a, float(x0 + x1) * 0.5, float(y0 + y1) * 0.5))
    return out


def _mask_bbox(mask: np.ndarray):
    ys, xs = np.where(mask)
    if len(xs) == 0:
        return None
    return int(xs.min()), int(ys.min()), int(xs.max()) + 1, int(ys.max()) + 1


def _extract_sheet_by_order(path: Path, key_mode: str, order: list[str]) -> dict[str, tuple[np.ndarray, np.ndarray]]:
    chars = _extract_keyed_characters(path, key_mode, len(order), erode=1)
    # 按原图绝对中心 (cx, cy) 排序：先行后列（2K 网格每行等距）
    ys_sorted = sorted(c[3] for c in chars)
    row_split = None
    if len(chars) >= 4:
        gaps = [(ys_sorted[i + 1] - ys_sorted[i], (ys_sorted[i] + ys_sorted[i + 1]) * 0.5) for i in range(len(ys_sorted) - 1)]
        if gaps:
            row_split = max(gaps)[1]
    indexed = list(range(len(chars)))
    if row_split is not None:
        indexed.sort(key=lambda i: (0 if chars[i][3] < row_split else 1, chars[i][2]))
    else:
        indexed.sort(key=lambda i: chars[i][2])
    if len(indexed) != len(order):
        raise RuntimeError(f"sheet {path.name}: expected {len(order)} sprites, got {len(indexed)}")
    return {name: (chars[i][0], chars[i][1]) for i, name in zip(indexed, order)}


def _extract_rgba_source(path: Path) -> tuple[np.ndarray, np.ndarray]:
    im = Image.open(path).convert("RGBA")
    arr = np.array(im).astype(np.float32)
    rgb = arr[..., :3]
    a = arr[..., 3] / 255.0
    bb = im.getchannel("A").getbbox()
    if bb is None:
        raise RuntimeError(f"empty alpha source: {path}")
    x0, y0, x1, y1 = bb
    rgb = rgb[y0:y1, x0:x1].copy()
    a = a[y0:y1, x0:x1].copy()
    rgb[a < 0.01] = 0.0
    return rgb, a


# ---------------------------------------------------------------------------
# 下采样 / 调色 / 描边
# ---------------------------------------------------------------------------
def _downsample_body(rgb: np.ndarray, alpha: np.ndarray, target_h: int) -> Image.Image:
    """预乘 BOX 面积下采样到精确 target_h(含描边预留则调用方传 target-2) 像素高。"""
    sh, sw = alpha.shape
    if sh <= 0 or sw <= 0:
        raise RuntimeError("empty sprite for downsample")
    tw = max(4, int(round(sw * target_h / float(sh))))
    out = box_downsample_premul(rgb, alpha, tw, target_h)
    bb = out.getchannel("A").getbbox()
    if bb is not None:
        out = out.crop(bb)
    # 下采样清理孤立碎点后可能收紧 1~2px：NEAREST 收紧回精确目标高（硬边 alpha 不变）
    for _ in range(4):
        if out.height == target_h:
            break
        nw = max(1, int(round(out.width * target_h / float(out.height))))
        out = out.resize((nw, target_h), Image.Resampling.NEAREST)
        bb = out.getchannel("A").getbbox()
        if bb is not None and bb != (0, 0, out.width, out.height):
            out = out.crop(bb)
    return out


def _grade_color(rgb: tuple[int, int, int], luma_cap: float) -> tuple[int, int, int]:
    """冷墨低饱和 + 暗金/克制朱砂暖点统一调色（确定性，不改变色数上限）。"""
    r, g, b = (float(v) for v in rgb)
    h, s, v = colorsys.rgb_to_hsv(r / 255.0, g / 255.0, b / 255.0)
    warm = (h <= 0.115) or (h >= 0.915)
    if s < 0.20:
        luma = 0.299 * r + 0.587 * g + 0.114 * b
        nl = max(22.0, min(float(luma_cap), luma * 0.84))
        rr, gg, bb = nl * 0.92, nl * 0.99, nl * 1.08
    elif warm:
        ns = min(0.80, s * 0.88)
        nv = min(0.90, v * 0.94)
        rr, gg, bb = (c * 255.0 for c in colorsys.hsv_to_rgb(h, ns, nv))
    else:
        ns = min(0.56, s * 0.64)
        nv = min(0.80, v * 0.88)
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


def _grade_images(images: list[Image.Image], luma_cap: float) -> list[Image.Image]:
    cache: dict[tuple[int, int, int], tuple[int, int, int]] = {}
    out: list[Image.Image] = []
    for im in images:
        arr = np.array(im, dtype=np.uint8)
        mask = arr[..., 3] >= 128
        res = np.zeros_like(arr)
        if np.any(mask):
            pts = arr[mask, :3]
            uniq = {tuple(int(v) for v in p) for p in pts.tolist()}
            for c in uniq:
                if c not in cache:
                    cache[c] = _grade_color(c, luma_cap)
            mapped = np.array([cache[tuple(int(v) for v in p)] for p in pts.tolist()], dtype=np.uint8)
            res[mask, :3] = mapped
            res[mask, 3] = 255
        out.append(Image.fromarray(res, mode="RGBA"))
    return out


def _finalize_frames(frames: list[Image.Image], luma_cap: float) -> list[Image.Image]:
    """共享 ≤27 色量化 → 冷墨/暗金调色 → #161b22 1px 外描边（总 ≤28 色）。"""
    quant = quantize_shared_palette(frames, max_colors=PALETTE_BODY_COLORS)
    graded = _grade_images(quant, luma_cap)
    outlined: list[Image.Image] = []
    for im in graded:
        pad = Image.new("RGBA", (im.width + 4, im.height + 4), (0, 0, 0, 0))
        pad.alpha_composite(im, (2, 2))
        out = add_ink_outline_inplace(pad, OUTLINE_RGB)
        bb = out.getchannel("A").getbbox()
        if bb is not None:
            out = out.crop(bb)
        outlined.append(out)
    return outlined


def _build_single_from_rgb_alpha(rgb: np.ndarray, alpha: np.ndarray, target_h: int, luma_cap: float) -> Image.Image:
    body = _downsample_body(rgb, alpha, target_h - 2)
    out = _finalize_frames([body], luma_cap)[0]
    if out.height != target_h:
        # 极端情况下描边后有 1px 偏差：以 NEAREST 收紧到精确目标高，保持像素硬边
        nw = max(1, int(round(out.width * target_h / float(out.height))))
        out = out.resize((nw, target_h), Image.Resampling.NEAREST)
    return out


def _build_mojia_frames(target_h: int, luma_cap: float) -> list[Image.Image]:
    chars = _extract_keyed_characters(MOJIA_ARCHIVE, "light", MOJIA_FRAMES, erode=1)
    # 按原图绝对 x 中心从左到右排序为 4 姿态帧
    chars.sort(key=lambda it: it[2])
    bodies: list[Image.Image] = []
    for rgb, a, _cx, _cy in chars:
        # 去除立绘中浅粉白爆发光晕（避免暗墨色板上残留“白/粉边”）
        r_, g_, b_ = rgb[..., 0], rgb[..., 1], rgb[..., 2]
        pale_glow = (a > 0.5) & (r_ > 212.0) & (g_ > 150.0) & (b_ > 125.0) & (r_ > g_ + 12.0)
        a = a.copy()
        a[pale_glow] = 0.0
        rgb = rgb.copy()
        rgb[a < 0.5] = 0.0
        body = _downsample_body(rgb, a, target_h - 2)
        if body.height != target_h - 2:
            raise RuntimeError(f"mojia frame body height {body.height} != {target_h - 2}")
        bodies.append(body)
    return _finalize_frames(bodies, luma_cap)


# ---------------------------------------------------------------------------
# 构建
# ---------------------------------------------------------------------------
def build_all() -> dict[str, dict]:
    """返回 {runtime_rel: {"image": PIL.Image or list, "kind": ...}} 并写盘由调用方决定。"""
    outputs: dict[str, dict] = {}

    # 1) NPC 坐姿（88px）：RGBA 高分辨率旧源 → 2×
    for _nid, src_rel, out_rel, target_h, luma_cap in NPC_TARGETS:
        rgb, a = _extract_rgba_source(SOURCES / src_rel)
        img = _build_single_from_rgb_alpha(rgb, a, target_h, luma_cap)
        outputs[out_rel] = {"kind": "single", "image": img, "target_h": target_h}

    # 2) 焚门守卫（2K bosses sheet 左侧立绘）→ 200px
    gate_chars = _extract_keyed_characters(BOSSES_SHEET, "dark", 2, erode=1)
    # 左侧立绘 = 原图绝对 x 中心较小者
    gate_chars.sort(key=lambda it: it[2])
    rgb, a = gate_chars[0][0], gate_chars[0][1]
    img = _build_single_from_rgb_alpha(rgb, a, GATEKEEPER_TARGET[1], 198.0)
    outputs["bosses_npcs/pro_boss_gatekeeper.png"] = {"kind": "single", "image": img, "target_h": GATEKEEPER_TARGET[1]}

    # 3) 墨蛟 4 姿态 → 384×320 cell / 1536×320 sheet，角色高 200px，脚底 y=304
    frames = _build_mojia_frames(MOJIA_TARGET_H, 190.0)
    sheet = Image.new("RGBA", (MOJIA_CELL_W * MOJIA_FRAMES, MOJIA_CELL_H), (0, 0, 0, 0))
    for i, fr in enumerate(frames):
        if fr.height != MOJIA_TARGET_H:
            raise RuntimeError(f"mojia frame {i} height {fr.height} != {MOJIA_TARGET_H}")
        if fr.width > MOJIA_CELL_W:
            raise RuntimeError(f"mojia frame {i} width {fr.width} exceeds cell {MOJIA_CELL_W}; adjust scale")
        dx = i * MOJIA_CELL_W + (MOJIA_CELL_W - fr.width) // 2
        dy = MOJIA_BOTTOM_Y - fr.height
        sheet.alpha_composite(fr, (dx, dy))
    outputs["boss/boss-mojia-pixel.png"] = {"kind": "mojia", "image": sheet, "target_h": MOJIA_TARGET_H}

    # 4) 4 名隐藏精英（2K ch1-elites 2×2）→ 140~148px
    elite_chars = _extract_sheet_by_order(ELITES_SHEET, "dark", ELITE_SHEET_ORDER)
    for name in ELITE_SHEET_ORDER:
        rgb, a = elite_chars[name]
        target_h = ELITE_TARGET_H[name]
        img = _build_single_from_rgb_alpha(rgb, a, target_h, 196.0)
        outputs[f"enemies_ch1/{name}.png"] = {"kind": "single", "image": img, "target_h": target_h}

    # 5) 断碑执事·普通态（P1 新母版 288px 透明硬边）→ 192px
    rgb, a = _extract_rgba_source(DUANBEI_SOURCE)
    img = _build_single_from_rgb_alpha(rgb, a, DUANBEI_TARGET_H, 198.0)
    outputs["bosses_npcs/elite_duanbei_zhishi.png"] = {"kind": "single", "image": img, "target_h": DUANBEI_TARGET_H}

    # 6) 序章/第一章既有 6 怪（P1 新母版 220px 透明硬边）→ 110/136px
    for name, target_h in OLD_ENEMY_TARGETS:
        rgb, a = _extract_rgba_source(MASTERS / "p1" / f"{name}.png")
        img = _build_single_from_rgb_alpha(rgb, a, target_h, 196.0)
        outputs[f"enemies_ch1/{name}.png"] = {"kind": "single", "image": img, "target_h": target_h}

    # 7) 10 机制新怪（2K ch1-enemies 5×2）→ 104~112px
    enemy_chars = _extract_sheet_by_order(ENEMIES_SHEET, "dark", ENEMY_SHEET_ORDER)
    for name in ENEMY_SHEET_ORDER:
        rgb, a = enemy_chars[name]
        target_h = NEW_ENEMY_TARGET_H[name]
        img = _build_single_from_rgb_alpha(rgb, a, target_h, 198.0)
        outputs[f"enemies_ch1/{name}.png"] = {"kind": "single", "image": img, "target_h": target_h}

    return outputs


def main() -> int:
    ap = argparse.ArgumentParser(description="Build T-043 Batch 1 2x actors (NPC/bosses/elites/monsters)")
    ap.add_argument("--check", action="store_true", help="verify runtime PNGs byte-match deterministic rebuild")
    args = ap.parse_args()
    outputs = build_all()
    all_ok = True
    for rel, spec in outputs.items():
        runtime = SPRITES / rel
        img: Image.Image = spec["image"]
        if args.check:
            if not runtime.exists():
                print(f"[FAIL] {rel} missing")
                all_ok = False
                continue
            cur = Image.open(runtime).convert("RGBA")
            same = cur.size == img.size and cur.tobytes() == img.tobytes()
            if not same:
                print(f"[FAIL] {rel} differs from deterministic rebuild (runtime {cur.size} vs built {img.size})")
                all_ok = False
            else:
                print(f"[PASS] {rel} {img.width}x{img.height} sha256={sha256(runtime)[:12]}")
        else:
            runtime.parent.mkdir(parents=True, exist_ok=True)
            img.save(runtime, format="PNG", optimize=False)
            print(f"[WRITE] {rel} {img.width}x{img.height} target_h={spec['target_h']}")
    if args.check:
        print("SUMMARY: %d items, %s" % (len(outputs), "ALL PASS" if all_ok else "FAILED"))
    return 0 if all_ok else 1


if __name__ == "__main__":
    sys.exit(main())
