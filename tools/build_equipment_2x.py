#!/usr/bin/env python3
"""《墨劫》T-043 Batch 3 — 26 把武器 2× 精修 + 53 件装备 64×64 2× 图标 + 6 件 P0 衣装纸娃娃升级管线（幂等）。

标准复用 `tools/build_refined_hero_2x.py` / `tools/build_world_2x.py`：
  · 母版：G `inkfall-weapons-sheet.jpg` 26 把立绘（5 剑 / 5 枪 / 5 大剑 / 6 锤 / 5 镖）
          + `assets/sprite_sources/weapons_cinnabar/` 5 把绝世朱砂透明 RGBA 源
          + P0 架构师补绘 9 饰品 / 6 衣装 / 龙玉佩 128×128 透明硬边母版
          + T-042 11 套拆层母版（`assets/sprite_sources/hero_t042/extracted_layers/`）
  · 武器：去底 → 预乘 BOX 下采样到精确 2× 目标长轴 → 共享 ≤27 色中位切分 + 冷墨/标志色相调色
          → `#161b22` 1px 外描边（总 ≤28 色，硬边 alpha 0/255）→ 按 5 类固定握点对齐（2× 像素）
  · 图标：全部 53 件由同一 2× 母版源派生 64×64（武器旋转 42° 并回算握点；衣装/饰品由母版/拆层）
  · 纸娃娃：6 件原程序衣装（旧观灰衫/巡夜短褐/守山旧铠/踏墨云靴/素布头巾/残墨披风）改用 P0 母版
          驱动 256×256 同网格 24 帧层（≤28 色 + #161b22 描边），与 `build_equipment.py` 53/53、288 接缝、
          独立剪影 IoU<0.85 完全兼容
  · 数据：`data/items.json` 全 53 件 icon_path → `ui/icons/gear_2x/<id>.png`；26 武器
          `pixel_source_icon == icon_path`、`pixel_grip_pivot_px` / `grip_pivot_px` 2× 同步；
          `data/weapon_templates.json` 5 类 `mount.grip_pivot` 2× 同步（back_pivot/back_angle_deg/back_scale 不变）

用法：
  python tools/build_equipment_2x.py            # 生成/覆盖 26 武器 + 53 图标 + 6 纸娃娃层 + 更新数据
  python tools/build_equipment_2x.py --check    # 只校验：重新计算并与运行期字节/数据/五端映射比对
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
CINNABAR = SOURCES / "weapons_cinnabar"
ITEMS_JSON = ROOT / "data" / "items.json"
TEMPLATES_JSON = ROOT / "data" / "weapon_templates.json"

sys.path.insert(0, str(ROOT / "tools"))
from build_refined_hero_2x import (  # noqa: E402
    OUTLINE_RGB,
    add_ink_outline_inplace,
    box_downsample_premul,
    quantize_shared_palette,
)
import gear_patterns as gp  # noqa: E402
import gen_paperdoll_assets as pd  # noqa: E402

OUTLINE_HEX = (22, 27, 34)  # #161b22
ICON_SIZE = 64
ICON_DIR_REL = "ui/icons/gear_2x"
WEAPON_DIR_REL = "weapons_pixel"
WEAPON_SHEET = MASTERS / "inkfall-weapons-sheet.jpg"
SHEET_BG = np.array([21.0, 23.0, 27.0], dtype=np.float32)

# ---------------------------------------------------------------------------
# 26 把武器 ↔ G 26 武器立绘区域（5 行：剑/枪/大剑/锤/镖）；5 把绝世用朱砂透明 RGBA 源
# ---------------------------------------------------------------------------
WEAPON_MASTERS: dict[str, tuple[str, object]] = {
    # 第 1 行 长剑（5）
    "wpn_ch1_xuanmo_sword": ("sheet", (26, 81, 267, 154)),      # 玄墨听雨剑：青玉护手+青穗
    "wpn_ch1_bamboo_blade": ("sheet", (287, 71, 531, 150)),     # 守阶竹刃：暗金竹节刃
    "wpn_ch1_frost_sword": ("sheet", (550, 77, 794, 153)),      # 寒溪古剑：霜蓝符纹
    "wpn_ch1_nameless_sword": ("sheet", (815, 74, 1056, 140)),  # 无名铁剑：素铁缺口
    "wpn_v9_crimson_sword": ("cinnabar", "weapon_cinnabar_sword.png"),
    # 第 2 行 长枪（5）
    "wpn_ch1_reed_spear": ("sheet", (25, 228, 267, 279)),       # 芦苇竹枪：竹节杆+叶穗
    "wpn_ch1_ferry_spear": ("sheet", (289, 214, 528, 279)),     # 渡口长矛：青缠三叉矛头
    "wpn_ch1_halberd": ("sheet", (552, 209, 792, 276)),         # 破瘴长戟：双月牙戟刃
    "wpn_ch1_patrol_spear": ("sheet", (813, 218, 1054, 257)),   # 巡山铁枪：暗金曲刃
    "wpn_v9_crimson_spear": ("cinnabar", "weapon_cinnabar_spear.png"),
    # 第 3 行 大剑（5）
    "wpn_v9_iron_greatsword": ("sheet", (26, 344, 267, 415)),   # 粗铁阔剑：灰铁厚刃
    "wpn_ch1_bell_greatsword": ("sheet", (287, 344, 532, 415)), # 裂钟重锋：青铜锯齿刃
    "wpn_ch1_stone_greatsword": ("sheet", (551, 346, 794, 418)),# 断碑石剑：骨石断碑刃
    "wpn_ch1_xuanmo_greatsword": ("sheet", (813, 350, 1055, 410)),  # 重岳大剑：玄墨青纹
    "wpn_ch1_bridge_remnant": ("cinnabar", "weapon_cinnabar_greatsword.png"),
    # 第 4 行 战锤（6）
    "wpn_v9_iron_hammer": ("sheet", (28, 482, 220, 560)),       # 粗铁镇锤：灰石方锤头
    "wpn_v9_mountain_hammer": ("sheet", (246, 479, 443, 562)),  # 山户铁锤：暗金六棱锤头
    "wpn_ch1_warhammer": ("sheet", (467, 465, 658, 576)),       # 镇阶重锤：玄铁方印锤头
    "wpn_v9_breaker_hammer": ("sheet", (684, 472, 885, 570)),   # 破阵战锤：尖刺球锤头
    "wpn_ch1_bell_hammer": ("sheet", (906, 467, 1098, 575)),    # 铜铃铁锤：铜箍云纹钟形
    "wpn_v9_crimson_hammer": ("cinnabar", "weapon_cinnabar_hammer.png"),
    # 第 5 行 暗器（5）
    "wpn_v9_frost_dart": ("sheet", (51, 615, 235, 714)),        # 寒霜折扇镖：五针扇骨
    "wpn_v9_bamboo_dart": ("sheet", (327, 615, 494, 715)),      # 青竹飞镖：三枚竹叶弯刃
    "wpn_v9_ink_dart": ("sheet", (565, 635, 776, 716)),         # 墨羽镖囊：箭囊三矢
    "wpn_ch1_shadow_dart": ("sheet", (825, 626, 1044, 703)),    # 残页飞羽镖：三枚玄铁星镖
    "wpn_v9_crimson_dart": ("cinnabar", "weapon_cinnabar_dart.png"),
}

# 2× 目标长轴（契约：剑 76~89 / 枪 124~140 / 大剑 104~126 / 锤 84~100 / 暗器 ~40~44）
TARGET_W = {"sword": 84, "greatsword": 112, "hammer": 96, "spear": 132, "ranged_dart": 44}
# 握柄在武器长轴上的比例（与原 MOUNTS 握点比例一致：剑 0.20 / 大剑 0.19 / 锤 0.19 / 枪 0.47 / 镖 0.18）
GRIP_FRAC = {"sword": 0.20, "greatsword": 0.19, "hammer": 0.19, "spear": 0.47, "ranged_dart": 0.18}
# 5 类固定 2× 握点（纹理像素；同类型所有武器共用，与 weapon_templates.json mount.grip_pivot 同步）
PIVOT_2X = {
    "sword": (18, 11),
    "greatsword": (22, 21),
    "hammer": (19, 29),
    "spear": (63, 16),
    "ranged_dart": (9, 17),
}
WEAPON_SIZE_RANGE = {
    "sword": (84, 90),
    "greatsword": (110, 116),
    "hammer": (96, 100),
    "spear": (130, 136),
    "ranged_dart": (44, 48),
}

# 9 件 P0 饰品母版 + 龙玉佩既有母版
TRINKET_SOURCES = {
    "trk_ch1_blank_tag": ("gap", "trk_ch1_blank_tag.png"),
    "trk_ch1_cangqing_jade_ring": ("gap", "cangqing_jade_ring.png"),
    "trk_ch1_lone_lamp_shard": ("gap", "lone_lamp_shard.png"),
    "trk_ch1_ink_jade_ring": ("gap", "ink_jade_ring.png"),
    "trk_ch1_broken_stele_charm": ("gap", "broken_stele_charm.png"),
    "trk_ch1_bridge_bell": ("gap", "bridge_bell.png"),
    "trk_ch1_bell_echo_charm": ("gap", "bell_echo_charm.png"),
    "trk_ch1_ferry_lantern_jade": ("gap", "ferry_lantern_jade.png"),
    "trk_ch1_broken_string_pendant": ("gap", "broken_string_pendant.png"),
    "trk_ch1_dragon_jade_pendant": ("rgba", "ui/icons/gear/icon_cinnabar_dragon_jade.png"),
}

P0_GAP_FILES = [
    "trk_ch1_blank_tag.png", "cangqing_jade_ring.png", "lone_lamp_shard.png",
    "ink_jade_ring.png", "broken_stele_charm.png", "bridge_bell.png",
    "bell_echo_charm.png", "ferry_lantern_jade.png", "broken_string_pendant.png",
    "armor_old_grey_robe.png", "armor_night_vest.png", "armor_old_guard.png",
    "boots_ink_treads.png", "head_cloth_band.png", "cape_tattered_cloak.png",
]
G_MASTER_FILES = [
    "inkfall-weapons-sheet.jpg", "inkfall-2k-cinnabar-loot-sheet.jpg",
    "inkfall-armor-sheet.jpg", "inkfall-accessories-sheet.jpg",
    "inkfall-2k-hero-weapons-sheet.jpg",
]


# ---------------------------------------------------------------------------
# 工具
# ---------------------------------------------------------------------------
def sha256(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as f:
        for chunk in iter(lambda: f.read(65536), b""):
            h.update(chunk)
    return h.hexdigest()


def _equipment_items() -> list[dict]:
    doc = json.loads(ITEMS_JSON.read_text(encoding="utf-8"))
    return [it for it in doc["items"] if it.get("category") == "equipment"]


def _runtime_path(rel: str) -> Path:
    return SPRITES / rel


def _key_crop_sheet(box: tuple[int, int, int, int], thresh: float = 30.0) -> tuple[np.ndarray, np.ndarray]:
    """G 26 武器立绘区域 → 四边泛洪去底 → 去小碎点 → 裁 alpha bbox → (rgb float, alpha float)。"""
    im = Image.open(WEAPON_SHEET).convert("RGB")
    sub = np.array(im.crop(box)).astype(np.float32)
    dist = np.sqrt(((sub - SHEET_BG[None, None, :]) ** 2).sum(axis=2))
    fg = dist > thresh
    h, w = fg.shape
    bgmask = np.zeros((h, w), dtype=bool)
    dq: deque[tuple[int, int]] = deque()
    for x in range(w):
        for y in (0, h - 1):
            if not fg[y, x] and not bgmask[y, x]:
                bgmask[y, x] = True
                dq.append((y, x))
    for y in range(h):
        for x in (0, w - 1):
            if not fg[y, x] and not bgmask[y, x]:
                bgmask[y, x] = True
                dq.append((y, x))
    while dq:
        y, x = dq.popleft()
        for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            ny, nx = y + dy, x + dx
            if 0 <= ny < h and 0 <= nx < w and not fg[ny, nx] and not bgmask[ny, nx]:
                bgmask[ny, nx] = True
                dq.append((ny, nx))
    fg = ~bgmask
    # 去小碎点（<12px）
    vis = np.zeros((h, w), dtype=bool)
    for sy, sx in zip(*np.where(fg)):
        if vis[sy, sx]:
            continue
        st = [(int(sy), int(sx))]
        vis[sy, sx] = True
        pts = []
        while st:
            y, x = st.pop()
            pts.append((y, x))
            for dy in (-1, 0, 1):
                for dx in (-1, 0, 1):
                    ny, nx = y + dy, x + dx
                    if 0 <= ny < h and 0 <= nx < w and fg[ny, nx] and not vis[ny, nx]:
                        vis[ny, nx] = True
                        st.append((ny, nx))
        if len(pts) < 12:
            for y, x in pts:
                fg[y, x] = False
    ys, xs = np.where(fg)
    y0, y1, x0, x1 = int(ys.min()), int(ys.max()) + 1, int(xs.min()), int(xs.max()) + 1
    rgb = sub[y0:y1, x0:x1].copy()
    a = fg[y0:y1, x0:x1].astype(np.float32)
    rgb[~fg[y0:y1, x0:x1]] = 0.0
    return rgb, a


def _load_weapon_source(kind: str, spec: object) -> tuple[np.ndarray, np.ndarray]:
    if kind == "sheet":
        return _key_crop_sheet(spec)  # type: ignore[arg-type]
    if kind == "cinnabar":
        im = Image.open(CINNABAR / str(spec)).convert("RGBA")
        arr = np.array(im).astype(np.float32)
        rgb = arr[..., :3]
        a = (arr[..., 3] >= 128).astype(np.float32)
        rgb *= a[..., None]
        ys, xs = np.where(a > 0)
        return (
            rgb[ys.min():ys.max() + 1, xs.min():xs.max() + 1].copy(),
            a[ys.min():ys.max() + 1, xs.min():xs.max() + 1].copy(),
        )
    raise ValueError(f"bad weapon source {kind}")


def _grade_color(rgb: tuple[int, int, int], luma_cap: float = 205.0) -> tuple[int, int, int]:
    r, g, b = (float(v) for v in rgb)
    h, s, v = colorsys.rgb_to_hsv(r / 255.0, g / 255.0, b / 255.0)
    warm = (h <= 0.115) or (h >= 0.915)
    if s < 0.20:
        luma = 0.299 * r + 0.587 * g + 0.114 * b
        nl = max(22.0, min(luma_cap, 16.0 + luma * 0.78))
        rr, gg, bb = nl * 0.92, nl * 0.99, nl * 1.05
    elif warm:
        ns = min(0.82, s * 0.92)
        nv = min(0.84, v * 0.92)
        rr, gg, bb = (c * 255.0 for c in colorsys.hsv_to_rgb(h, ns, nv))
    else:
        ns = min(0.62, s * 0.70)
        nv = min(0.82, v * 0.88)
        rr, gg, bb = (c * 255.0 for c in colorsys.hsv_to_rgb(h, ns, nv))
    luma = 0.299 * rr + 0.587 * gg + 0.114 * bb
    if luma > luma_cap and luma > 1.0:
        k = luma_cap / luma
        rr *= k
        gg *= k
        bb *= k
    return (
        max(20, min(255, int(round(rr)))),
        max(22, min(255, int(round(gg)))),
        max(24, min(255, int(round(bb)))),
    )


def _grade_image(im: Image.Image, luma_cap: float = 205.0) -> Image.Image:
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


def _finalize_body(canvas: Image.Image, luma_cap: float = 205.0) -> Image.Image:
    quant = quantize_shared_palette([canvas], max_colors=27)[0]
    graded = _grade_image(quant, luma_cap)
    return add_ink_outline_inplace(graded, OUTLINE_RGB)


# ---------------------------------------------------------------------------
# 武器 2× 构建
# ---------------------------------------------------------------------------
def _slim_spear_shaft(canvas: Image.Image, x_offset: int, bw: int) -> Image.Image:
    """T-043 Batch4：2× 长枪枪杆必须极细（老 1× 3~4 行 → 2× 5~8 行）。

    仅当枪杆区中位厚度 > 5px（薄水墨枪杆）时，将枪杆段列居中收窄到 5px 实体
    （描边后 7px）；枪头/枪缨区域（>55% 长轴）保持原精细母版不动。
    """
    arr = np.array(canvas)
    x0 = max(0, x_offset + int(bw * 0.10))
    x1 = min(arr.shape[1], x_offset + int(bw * 0.55))
    heights = [int((arr[:, x, 3] > 0).sum()) for x in range(x0, x1)]
    if not heights or float(np.median(heights)) <= 5.0:
        return canvas
    for x in range(x0, x1):
        ys = np.where(arr[:, x, 3] > 0)[0]
        if ys.size <= 5:
            continue
        cy = int(round(float(ys.min() + ys.max()) * 0.5))
        for y in ys:
            if int(y) < cy - 2 or int(y) > cy + 2:
                arr[int(y), x] = 0
    return Image.fromarray(arr, mode="RGBA")


def build_weapon_2x(item: dict) -> tuple[Image.Image, tuple[int, int]]:
    wid = str(item["id"])
    wtype = str(item["weapon_type"])
    kind, spec = WEAPON_MASTERS[wid]
    rgb, a = _load_weapon_source(kind, spec)
    tw = TARGET_W[wtype]
    th = max(4, int(round(a.shape[0] * tw / a.shape[1])))
    body = box_downsample_premul(rgb, a, tw, th)
    bb = body.getchannel("A").getbbox()
    if bb is not None:
        body = body.crop(bb)
    bw, bh = body.size
    arr = np.array(body)
    # 握柄行：手柄区（左 4%~26% 长度）不透明像素最多的一簇行的加权中心（避开垂穗/枪缨）
    x0 = int(0.04 * bw)
    x1 = max(x0 + 2, int(0.26 * bw))
    rows = arr[:, x0:x1, 3].sum(axis=1).astype(np.float32)
    mx = float(rows.max()) if rows.size else 0.0
    if mx <= 0.0:
        hy = bh // 2
    else:
        idx = np.where(rows >= 0.8 * mx)[0]
        hy = int(round(float(idx.mean())))
    # 握柄列：名义比例附近、在握柄行上实心的最近列
    gx_nom = int(round(GRIP_FRAC[wtype] * (bw - 1)))
    cand = [x for x in range(max(0, gx_nom - 4), min(bw, gx_nom + 5)) if arr[hy, x, 3] > 0]
    if not cand:
        cand = [x for x in range(max(0, gx_nom - 10), min(bw, gx_nom + 11)) if arr[hy, x, 3] > 0]
    if not cand:
        cand = [int(np.argmax(arr[hy, :, 3]))]
    gx = min(cand, key=lambda x: abs(x - gx_nom))
    px, py = PIVOT_2X[wtype]
    cw = max(bw + 2, px + (bw - gx) + 1)
    ch = max(bh + 2, py + (bh - hy) + 1)
    canvas = Image.new("RGBA", (cw, ch), (0, 0, 0, 0))
    canvas.alpha_composite(body, (px - gx, py - hy))
    if wtype == "spear":
        canvas = _slim_spear_shaft(canvas, px - gx, bw)
    out = _finalize_body(canvas, 205.0)
    if out.getpixel((px, py))[3] != 255:
        raise RuntimeError(f"{wid}: 2x grip pivot {(px, py)} not opaque")
    return out, (px, py)


# ---------------------------------------------------------------------------
# 图标源（全部同源 2× 母版）
# ---------------------------------------------------------------------------
def load_trinket_source(item: dict) -> Image.Image:
    kind, rel = TRINKET_SOURCES[str(item["id"])]
    path = GAP / rel if kind == "gap" else SOURCES / rel
    return Image.open(path).convert("RGBA")


def garment_icon_source(item: dict) -> Image.Image:
    iid = str(item["id"])
    if iid in gp.P0_GARMENT_SPECS:
        return Image.open(GAP / gp.P0_GARMENT_SPECS[iid][0]).convert("RGBA")
    if iid in gp.EXTRACTED_LAYERS_MAP:
        # 与运行期纸娃娃 idle[0] 完全同源（含靴履/头饰的贴身裁剪），保证图标与实机造型一致
        frames = pd.load_frames()
        return gp.garment(iid, frames["idle"][0], 0)
    raise RuntimeError(f"no 2x icon source for garment {iid}")


def build_icon(item: dict) -> tuple[Image.Image, list[int] | None]:
    slot = str(item["slot"])
    if slot == "weapon":
        src, _ = build_weapon_2x(item)
        it = dict(item)
        it["pixel_grip_pivot_px"] = list(PIVOT_2X[str(item["weapon_type"])])
        return gp.icon_for(it, src)
    if slot == "trinket":
        return gp.icon_for(item, load_trinket_source(item))
    return gp.icon_for(item, garment_icon_source(item))


# ---------------------------------------------------------------------------
# 数据同步
# ---------------------------------------------------------------------------
def update_data_docs(outputs: dict[str, dict]) -> tuple[dict, dict]:
    items_doc = json.loads(ITEMS_JSON.read_text(encoding="utf-8"))
    tpl_doc = json.loads(TEMPLATES_JSON.read_text(encoding="utf-8"))
    for it in items_doc["items"]:
        if it.get("category") != "equipment":
            continue
        iid = str(it["id"])
        icon_rel = f"res://assets/sprites/{ICON_DIR_REL}/{iid}.png"
        it["icon_path"] = icon_rel
        if it.get("slot") == "weapon":
            wtype = str(it["weapon_type"])
            it["pixel_source_icon"] = icon_rel
            it["pixel_grip_pivot_px"] = list(PIVOT_2X[wtype])
            grip = outputs[f"{ICON_DIR_REL}/{iid}.png"]["grip"]
            if grip is None:
                raise RuntimeError(f"{iid}: icon grip pivot unmapped")
            it["grip_pivot_px"] = [int(grip[0]), int(grip[1])]
            wrel = f"res://assets/sprites/{WEAPON_DIR_REL}/{iid}_pixel.png"
            it["pixel_sprite_path"] = wrel
            it["mount_sprite_path"] = wrel
            it["paperdoll_sheet"] = wrel
            wimg = outputs[f"{WEAPON_DIR_REL}/{iid}_pixel.png"]["image"]
            it["mount_used_rect"] = [0, 0, wimg.width, wimg.height]
    for tpl in tpl_doc["templates"]:
        tid = str(tpl["type_id"])
        if tid in PIVOT_2X:
            tpl.setdefault("mount", {})["grip_pivot"] = list(PIVOT_2X[tid])
    return items_doc, tpl_doc


def _dump_json(doc: dict) -> str:
    return json.dumps(doc, ensure_ascii=False, indent=2) + "\n"


# ---------------------------------------------------------------------------
# 构建
# ---------------------------------------------------------------------------
def build_all() -> tuple[dict[str, dict], list[dict]]:
    items = _equipment_items()
    outputs: dict[str, dict] = {}
    for it in items:
        if it.get("slot") == "weapon":
            img, pivot = build_weapon_2x(it)
            rel = f"{WEAPON_DIR_REL}/{it['id']}_pixel.png"
            outputs[rel] = {"kind": "weapon", "image": img, "target": img.size, "pivot": pivot}
    for it in items:
        icon, grip = build_icon(it)
        rel = f"{ICON_DIR_REL}/{it['id']}.png"
        outputs[rel] = {"kind": "icon", "image": icon, "target": (ICON_SIZE, ICON_SIZE), "grip": grip}
    frames = pd.load_frames()
    for iid in gp.P0_GARMENT_SPECS:
        sheet = pd.build_for_item(iid, frames)
        rel = f"paperdoll/{iid}.png"
        outputs[rel] = {"kind": "paperdoll", "image": sheet, "target": (pd.CELL * pd.COLS, pd.CELL * pd.ROWS)}
    return outputs, items


# ---------------------------------------------------------------------------
# 校验辅助
# ---------------------------------------------------------------------------
def _body_mask(im: Image.Image, size: int = 64) -> set[int]:
    """独立剪影：剔除统一 #161b22 外描边后的实体轮廓（bbox 归一化 64×64）。"""
    arr = np.array(im.convert("RGBA"))
    m = (arr[..., 3] > 0) & ~((arr[..., 0] == OUTLINE_HEX[0]) & (arr[..., 1] == OUTLINE_HEX[1]) & (arr[..., 2] == OUTLINE_HEX[2]))
    ys, xs = np.where(m)
    if len(xs) == 0:
        return set()
    sub = m[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
    a = Image.fromarray((sub * 255).astype(np.uint8), "L").resize((size, size), 0)
    return {i for i, v in enumerate(a.tobytes()) if v}


def _check_pixels(im: Image.Image) -> list[str]:
    reasons: list[str] = []
    px = im.load()
    w, h = im.size
    colors: set[tuple[int, int, int]] = set()
    alpha_ok = True
    dead_black = 0
    white_fringe = 0
    magenta_fringe = 0
    boundary = 0
    boundary_bad = 0
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a not in (0, 255):
                alpha_ok = False
            if a != 255:
                continue
            colors.add((r, g, b))
            if r < 10 and g < 10 and b < 10:
                dead_black += 1
            if r > 232 and g > 232 and b > 232:
                white_fringe += 1
            if r > 170 and b > 170 and g < 120:
                magenta_fringe += 1
            edge = (x == 0 or y == 0 or x == w - 1 or y == h - 1
                    or px[x - 1, y][3] == 0 or px[x + 1, y][3] == 0
                    or px[x, y - 1][3] == 0 or px[x, y + 1][3] == 0)
            if edge:
                boundary += 1
                if (r, g, b) != OUTLINE_HEX:
                    boundary_bad += 1
    if not alpha_ok:
        reasons.append("non_hard_alpha")
    if len(colors) > 28:
        reasons.append(f"colors>28:{len(colors)}")
    if dead_black > 0:
        reasons.append(f"dead_black:{dead_black}")
    if white_fringe > 0:
        reasons.append(f"white_fringe:{white_fringe}")
    if magenta_fringe > 0:
        reasons.append(f"magenta_fringe:{magenta_fringe}")
    if boundary <= 0 or boundary_bad > 0:
        reasons.append(f"outline_bad:{boundary_bad}/{boundary}")
    return reasons


def _verify_seams(key: str, sheet: Image.Image, frames: dict[str, list[Image.Image]]) -> int:
    index = 0
    counts: list[int] = []
    rad = 10
    for row, (anim, _fn, count) in enumerate(pd.ANIMS):
        for col in range(count):
            body = frames[anim][col]
            pose = gp.POSES[index]
            if key.startswith("head_"):
                centers = [(pose[0], pose[1] + 2)]
            else:
                centers = [(pose[i], pose[i + 1] + 2) for i in (6, 12)]
            for x, y in centers:
                overlap = sum(
                    body.getpixel((u, v))[3] > 0
                    and sheet.getpixel((u + col * pd.CELL, v + row * pd.CELL))[3] > 0
                    for u in range(max(0, x - rad), min(pd.CELL, x + rad + 1))
                    for v in range(max(0, y - rad), min(pd.CELL, y + rad + 1))
                )
                min_req = 12 if key in ("head_ch1_ink_crown", "head_ch1_jade_crown") else 32
                if overlap < min_req:
                    raise AssertionError(f"seam {key} {anim}[{col}] ({x},{y}) overlap={overlap} < {min_req}")
                counts.append(overlap)
            index += 1
    if index != len(gp.POSES):
        raise AssertionError(f"pose count mismatch {index} != {len(gp.POSES)}")
    return min(counts)


def check() -> int:
    outputs, items = build_all()
    failures: list[str] = []

    # 1) 运行期字节一致
    for rel, spec in outputs.items():
        runtime = _runtime_path(rel)
        img: Image.Image = spec["image"]
        if not runtime.exists():
            failures.append(f"missing runtime {rel}")
            continue
        cur = Image.open(runtime)
        if cur.size != img.size or cur.mode != img.mode or cur.tobytes() != img.tobytes():
            failures.append(f"differs from deterministic rebuild {rel} runtime={cur.size}/{cur.mode} built={img.size}/{img.mode}")
    # 2) 数据同步
    items_doc, tpl_doc = update_data_docs(outputs)
    if json.loads(ITEMS_JSON.read_text(encoding="utf-8")) != items_doc:
        failures.append("data/items.json not in sync")
    if json.loads(TEMPLATES_JSON.read_text(encoding="utf-8")) != tpl_doc:
        failures.append("data/weapon_templates.json not in sync")
    # 3) 53 图标
    icons = {rel: spec for rel, spec in outputs.items() if spec["kind"] == "icon"}
    if len(icons) != 53:
        failures.append(f"icon count {len(icons)} != 53")
    hashes: dict[str, str] = {}
    masks: dict[str, set[int]] = {}
    for rel, spec in icons.items():
        img = spec["image"]
        if img.size != (ICON_SIZE, ICON_SIZE):
            failures.append(f"{rel} size {img.size}")
        reasons = _check_pixels(img)
        if reasons:
            failures.append(f"{rel} pixels: {','.join(reasons)}")
        h = hashlib.md5(img.tobytes()).hexdigest()
        if h in hashes:
            failures.append(f"{rel} duplicate icon hash with {hashes[h]}")
        hashes[h] = rel
        masks[rel] = _body_mask(img)
    # 图标两两独立（IoU < 0.85）
    icon_keys = list(masks.keys())
    worst_icon = (0.0, "", "")
    for i in range(len(icon_keys)):
        for j in range(i + 1, len(icon_keys)):
            a, b = masks[icon_keys[i]], masks[icon_keys[j]]
            if not a or not b:
                continue
            ov = len(a & b) / len(a | b)
            if ov > worst_icon[0]:
                worst_icon = (ov, icon_keys[i], icon_keys[j])
            if ov >= 0.85:
                failures.append(f"icon IoU {icon_keys[i]} vs {icon_keys[j]} = {ov:.3f} >= 0.85")
    # 4) 26 武器
    weapons = {rel: spec for rel, spec in outputs.items() if spec["kind"] == "weapon"}
    if len(weapons) != 26:
        failures.append(f"weapon count {len(weapons)} != 26")
    wmasks: dict[str, dict[str, set[int]]] = {}
    for it in items:
        if it.get("slot") != "weapon":
            continue
        wid = str(it["id"])
        wtype = str(it["weapon_type"])
        rel = f"{WEAPON_DIR_REL}/{wid}_pixel.png"
        spec = weapons.get(rel)
        if spec is None:
            failures.append(f"missing weapon output {wid}")
            continue
        img = spec["image"]
        lo, hi = WEAPON_SIZE_RANGE[wtype]
        if not (lo <= max(img.size) <= hi):
            failures.append(f"{wid} size {img.size} not in {lo}~{hi}")
        reasons = _check_pixels(img)
        if reasons:
            failures.append(f"{wid} pixels: {','.join(reasons)}")
        px, py = PIVOT_2X[wtype]
        if img.getpixel((px, py))[3] != 255:
            failures.append(f"{wid} pivot {(px, py)} not opaque")
        wmasks.setdefault(wtype, {})[wid] = _body_mask(img)
    for wtype, ms in wmasks.items():
        keys = list(ms.keys())
        for i in range(len(keys)):
            for j in range(i + 1, len(keys)):
                a, b = ms[keys[i]], ms[keys[j]]
                ov = len(a & b) / len(a | b)
                if ov >= 0.85:
                    failures.append(f"weapon IoU {keys[i]} vs {keys[j]} = {ov:.3f} >= 0.85")
    # 5) 6 件 P0 衣装纸娃娃层 + 接缝 + 全 17 件 IoU
    frames = pd.load_frames()
    p0_sheets = {rel: spec for rel, spec in outputs.items() if spec["kind"] == "paperdoll"}
    if len(p0_sheets) != len(gp.P0_GARMENT_SPECS):
        failures.append(f"P0 paperdoll count {len(p0_sheets)}")
    seam_min: dict[str, int] = {}
    for iid in gp.P0_GARMENT_SPECS:
        rel = f"paperdoll/{iid}.png"
        spec = p0_sheets.get(rel)
        if spec is None:
            failures.append(f"missing P0 paperdoll {iid}")
            continue
        sheet = spec["image"]
        if sheet.size != (pd.CELL * pd.COLS, pd.CELL * pd.ROWS):
            failures.append(f"{rel} size {sheet.size}")
        reasons = _check_pixels(sheet)
        if reasons:
            failures.append(f"{rel} pixels: {','.join(reasons)}")
        for row, (anim, _fn, count) in enumerate(pd.ANIMS):
            for col in range(count):
                cell = sheet.crop((col * pd.CELL, row * pd.CELL, (col + 1) * pd.CELL, (row + 1) * pd.CELL))
                if cell.getchannel("A").getbbox() is None:
                    failures.append(f"{rel} empty frame {anim}[{col}]")
        if iid.startswith(("head_", "boot_")):
            try:
                seam_min[iid] = _verify_seams(iid, sheet, frames)
            except AssertionError as exc:
                failures.append(str(exc))
    # 全 17 件纸娃娃独立剪影 IoU < 0.85（按槽位分组）
    groups: dict[str, dict[str, set[int]]] = {}
    for it in items:
        slot = str(it.get("slot", ""))
        if slot not in ("armor", "boots", "head", "cloak"):
            continue
        iid = str(it["id"])
        p = SPRITES / "paperdoll" / f"{iid}.png"
        if not p.exists():
            failures.append(f"missing paperdoll {iid}")
            continue
        sheet = Image.open(p).convert("RGBA")
        groups.setdefault(slot, {})[iid] = _body_mask(sheet.crop((0, 0, pd.CELL, pd.CELL)))
    for slot, ms in groups.items():
        keys = list(ms.keys())
        for i in range(len(keys)):
            for j in range(i + 1, len(keys)):
                a, b = ms[keys[i]], ms[keys[j]]
                ov = len(a & b) / len(a | b)
                if ov >= 0.85:
                    failures.append(f"garment IoU {keys[i]} vs {keys[j]} = {ov:.3f} >= 0.85")
    # 6) 母版入仓
    for fn in P0_GAP_FILES:
        if not (GAP / fn).exists():
            failures.append(f"missing P0 master {fn}")
    manifest = json.loads((GAP / "manifest.json").read_text(encoding="utf-8"))
    for fn in P0_GAP_FILES:
        key = fn[:-4]
        if key not in manifest:
            failures.append(f"P0 manifest missing {key}")
    for fn in G_MASTER_FILES:
        if not (MASTERS / fn).exists():
            failures.append(f"missing G master {fn}")
    # 7) 五端路径映射
    for it in items:
        iid = str(it["id"])
        icon_rel = f"res://assets/sprites/{ICON_DIR_REL}/{iid}.png"
        if str(it.get("icon_path", "")) != icon_rel:
            failures.append(f"{iid} icon_path {it.get('icon_path')} != {icon_rel}")
        if not (SPRITES / ICON_DIR_REL / f"{iid}.png").exists():
            failures.append(f"{iid} icon file missing")
        if it.get("slot") == "weapon":
            wtype = str(it["weapon_type"])
            if str(it.get("pixel_source_icon", "")) != icon_rel:
                failures.append(f"{iid} pixel_source_icon != icon_path")
            if list(it.get("pixel_grip_pivot_px", [])) != list(PIVOT_2X[wtype]):
                failures.append(f"{iid} pixel_grip_pivot_px {it.get('pixel_grip_pivot_px')} != {PIVOT_2X[wtype]}")
            grip = outputs[f"{ICON_DIR_REL}/{iid}.png"]["grip"]
            if list(it.get("grip_pivot_px", [])) != list(grip or []):
                failures.append(f"{iid} grip_pivot_px {it.get('grip_pivot_px')} != {grip}")
            wrel = f"res://assets/sprites/{WEAPON_DIR_REL}/{iid}_pixel.png"
            for k in ("pixel_sprite_path", "mount_sprite_path", "paperdoll_sheet"):
                if str(it.get(k, "")) != wrel:
                    failures.append(f"{iid} {k} != {wrel}")
        elif it.get("slot") in ("armor", "boots", "head", "cloak"):
            p = str(it.get("paperdoll_sheet", ""))
            if not p or not (ROOT / p.removeprefix("res://")).exists():
                failures.append(f"{iid} paperdoll_sheet missing {p}")
    for tpl in tpl_doc["templates"]:
        tid = str(tpl["type_id"])
        if tid in PIVOT_2X and list(tpl.get("mount", {}).get("grip_pivot", [])) != list(PIVOT_2X[tid]):
            failures.append(f"template {tid} grip_pivot mismatch")

    if failures:
        for f in failures:
            print(f"[FAIL] {f}")
        print(f"SUMMARY: {len(outputs)} items, FAILED ({len(failures)} failures)")
        return 1
    print(f"[PASS] 26 weapons 2x (5 types, pivot {PIVOT_2X})")
    print(f"[PASS] 53 equipment icons 64x64 (unique hashes, worst IoU {worst_icon[0]:.3f} {worst_icon[1]} vs {worst_icon[2]})")
    print(f"[PASS] 6 P0 garment paperdoll sheets (seams {seam_min}, 17 garments IoU<0.85)")
    print(f"[PASS] data/items.json + data/weapon_templates.json in sync; P0/G masters archived")
    print(f"SUMMARY: {len(outputs)} items, ALL PASS")
    return 0


def main() -> int:
    ap = argparse.ArgumentParser(description="Build T-043 Batch 3 2x weapons, 53 equipment icons, 6 P0 paperdoll layers")
    ap.add_argument("--check", action="store_true", help="verify runtime PNGs/data byte-match deterministic rebuild")
    args = ap.parse_args()
    if args.check:
        return check()
    outputs, _items = build_all()
    for rel, spec in outputs.items():
        runtime = _runtime_path(rel)
        runtime.parent.mkdir(parents=True, exist_ok=True)
        spec["image"].save(runtime, format="PNG", optimize=False)
        print(f"[WRITE] {rel} {spec['image'].width}x{spec['image'].height} kind={spec['kind']}")
    items_doc, tpl_doc = update_data_docs(outputs)
    ITEMS_JSON.write_text(_dump_json(items_doc), encoding="utf-8")
    TEMPLATES_JSON.write_text(_dump_json(tpl_doc), encoding="utf-8")
    print(f"[WRITE] data/items.json + data/weapon_templates.json ({len(outputs)} assets)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
