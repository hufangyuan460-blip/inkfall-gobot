#!/usr/bin/env python3
"""《墨劫》T-042 2× 精绘清瘦侠客动作帧 + 骨架锚点 + 三套核心装备拆层构建管线（幂等）。

从 5 张纯 #ff00ff 品红底像素手绘母版提取：
  1. assets/sprites/player_cn/{Idle,Run,Jump,Fall,Attack1,Attack2,TakeHit,Death,Parry}.png
     - 单帧 256×256，站立身高严格 112px，脚底基线锁定 y=222（原 128×128 y=111 的精确 2×）
     - 全局品红去底（含臂下/腿间封闭区域）+ 2 轮边缘去紫边（despill）
     - 预乘 alpha BOX 下采样 + 硬边 alpha (0/255) + 共享 ≤27 色中位切分量化（保护肤色/青带）+ #161b22 深墨灰 1px 轮廓（总 ≤28 色）
  2. data/skins.json 中 hero_chinese_swordsman 的 2× 帧数、256×256 尺寸、sprite_scale=0.5、foot_offset_y=-96.0 及逐帧 hand_sockets / back_sockets
  3. assets/sprite_sources/hero_t042/extracted_layers/*.png 与 hero_poses_2x.json
     - 供 gear_patterns.py / gen_paperdoll_assets.py 确定性生成全套 256×256 纸娃娃贴图
"""
from __future__ import annotations

import argparse
import json
import math
import shutil
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
TEMP_SRC_DIR = Path(r"C:\Users\xyz\AppData\Local\Temp\inkfall-t042-hero-sources")
REPO_SRC_DIR = ROOT / "assets" / "sprite_sources" / "hero_t042"
LAYER_SRC_DIR = REPO_SRC_DIR / "extracted_layers"
PLAYER_DIR = ROOT / "assets" / "sprites" / "player_cn"
SKINS_PATH = ROOT / "data" / "skins.json"
POSES_JSON = REPO_SRC_DIR / "hero_poses_2x.json"
DEBUG_DIR = ROOT / "artifacts" / "screenshots" / "t042_debug"

CELL = 256
FOOT_Y = 222
STANDING_H = 112
OUTLINE_RGB = (22, 27, 34)  # #161b22 深墨灰（禁死黑）
SPINE_X = 132  # 对应原 128×128 的 x=66

SOURCE_FILES = [
    "hero_base_ref.jpg",
    "hero_idle_run_sheet.jpg",
    "hero_combat_sheet.jpg",
    "hero_states_sheet.jpg",
    "hero_3_outfits_sheet.jpg",
]


def ensure_sources() -> Path:
    REPO_SRC_DIR.mkdir(parents=True, exist_ok=True)
    for fn in SOURCE_FILES:
        dst = REPO_SRC_DIR / fn
        if not dst.exists():
            src = TEMP_SRC_DIR / fn
            if not src.exists():
                raise FileNotFoundError(f"Missing hero source: {src}")
            shutil.copy2(src, dst)
    return REPO_SRC_DIR


def _dilate_bool(mask: np.ndarray, iters: int = 1) -> np.ndarray:
    out = mask.copy()
    for _ in range(iters):
        p = np.pad(out, 1, mode="constant", constant_values=False)
        out = (
            p[:-2, 1:-1] | p[2:, 1:-1] | p[1:-1, :-2] | p[1:-1, 2:]
            | p[:-2, :-2] | p[:-2, 2:] | p[2:, :-2] | p[2:, 2:]
            | out
        )
    return out


def _dilate4_bool(mask: np.ndarray) -> np.ndarray:
    p = np.pad(mask, 1, mode="constant", constant_values=False)
    return mask | p[:-2, 1:-1] | p[2:, 1:-1] | p[1:-1, :-2] | p[1:-1, 2:]


def key_and_despill(im_rgb: Image.Image) -> tuple[np.ndarray, np.ndarray]:
    """全局品红去底（含封闭空洞）+ 2 轮边缘去紫边，返回 (rgb uint8 HxWx3, alpha float32 HxW in [0,1])."""
    rgb = np.array(im_rgb.convert("RGB"), dtype=np.float32)
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    m_exc = np.minimum(r, b) - g

    # 1) 核心品红背景（含臂下/腿间封闭区域）
    bg = (m_exc > 42.0) & (r > 95.0) & (b > 95.0)
    # 2) JPEG 边界泛紫清除（紧贴背景的半紫像素直接剔除）
    for thresh in (16.0, 10.0):
        near_bg = _dilate_bool(bg, 1) & (~bg)
        fringe = near_bg & ((m_exc > thresh) | ((r > g + 22.0) & (b > g + 22.0)))
        bg = bg | fringe

    # 剔除极小的孤立背景噪点（防止前景内部被误删）与孤立前景 1px 碎点
    fg = ~bg
    # 3) 2 轮边缘 despill：清除紧贴透明边的紫偏色
    out_rgb = rgb.copy()
    for _pass in range(2):
        edge = fg & _dilate_bool(bg, 2)
        er, eg, eb = out_rgb[..., 0], out_rgb[..., 1], out_rgb[..., 2]
        em = np.minimum(er, eb) - eg
        need = edge & (em > 4.0)
        if np.any(need):
            # 将 R 和 B 中超出 G 的共同紫色分量压回中性墨灰
            # 若像素较暗则收向 OUTLINE_RGB，否则压低共有的紫溢
            luma = 0.299 * er + 0.587 * eg + 0.114 * eb
            dark_need = need & (luma < 72.0)
            light_need = need & (~dark_need)
            if np.any(dark_need):
                out_rgb[dark_need, 0] = OUTLINE_RGB[0]
                out_rgb[dark_need, 1] = OUTLINE_RGB[1]
                out_rgb[dark_need, 2] = OUTLINE_RGB[2]
            if np.any(light_need):
                excess = np.maximum(0.0, np.minimum(er[light_need], eb[light_need]) - eg[light_need])
                out_rgb[light_need, 0] = np.clip(er[light_need] - excess * 0.92, 0, 255)
                out_rgb[light_need, 2] = np.clip(eb[light_need] - excess * 0.92, 0, 255)
    # 全局兜底：任何残留强品红溢色像素也去紫
    rem = fg & ((np.minimum(out_rgb[..., 0], out_rgb[..., 2]) - out_rgb[..., 1]) > 18.0)
    if np.any(rem):
        exc = np.minimum(out_rgb[rem, 0], out_rgb[rem, 2]) - out_rgb[rem, 1]
        out_rgb[rem, 0] = np.clip(out_rgb[rem, 0] - exc, 0, 255)
        out_rgb[rem, 2] = np.clip(out_rgb[rem, 2] - exc, 0, 255)

    out_rgb[bg] = 0.0
    alpha = fg.astype(np.float32)
    return out_rgb, alpha


def find_sprite_boxes(alpha: np.ndarray) -> list[list[tuple[int, int, int, int]]]:
    """按行/列投影切分出每排全部精灵的紧致 bbox (x0, y0, x1, y1)。"""
    fg = alpha > 0.5
    H, W = fg.shape
    row_has = fg.sum(axis=1) > 16
    bands: list[tuple[int, int]] = []
    in_b = False
    y0 = 0
    for y in range(H):
        if row_has[y] and not in_b:
            y0 = y
            in_b = True
        elif not row_has[y] and in_b:
            if y - y0 > 30:
                bands.append((y0, y))
            in_b = False
    if in_b and H - y0 > 30:
        bands.append((y0, H))

    rows_out: list[list[tuple[int, int, int, int]]] = []
    for by0, by1 in bands:
        col_has = fg[by0:by1, :].sum(axis=0) > 8
        cols: list[tuple[int, int]] = []
        in_c = False
        x0 = 0
        for x in range(W):
            if col_has[x] and not in_c:
                x0 = x
                in_c = True
            elif not col_has[x] and in_c:
                if x - x0 > 20:
                    cols.append((x0, x))
                in_c = False
        if in_c and W - x0 > 20:
            cols.append((x0, W))
        boxes: list[tuple[int, int, int, int]] = []
        for cx0, cx1 in cols:
            ys = np.where(fg[by0:by1, cx0:cx1].any(axis=1))[0]
            ty0, ty1 = by0 + int(ys[0]), by0 + int(ys[-1]) + 1
            boxes.append((cx0, ty0, cx1, ty1))
        rows_out.append(boxes)
    return rows_out


def box_downsample_premul(rgb: np.ndarray, alpha: np.ndarray, out_w: int, out_h: int, alpha_thresh: float = 0.45) -> Image.Image:
    """预乘 alpha BOX 区域下采样 + 硬边 alpha (0/255)，杜绝边缘发黑/溢紫。"""
    # rgb: float32 (H,W,3) already zeroed where alpha==0; alpha: float32 (H,W)
    rgba_premul = np.zeros((rgb.shape[0], rgb.shape[1], 4), dtype=np.float32)
    rgba_premul[..., :3] = rgb * alpha[..., None]
    rgba_premul[..., 3] = alpha * 255.0

    # 用 PIL float/uint8 BOX 对每通道分别区域平均（精确面积加权）
    chs = []
    for c in range(4):
        ch_im = Image.fromarray(np.clip(rgba_premul[..., c], 0, 255).astype(np.uint8), mode="L")
        chs.append(np.array(ch_im.resize((out_w, out_h), Image.Resampling.BOX), dtype=np.float32))
    a_avg = chs[3] / 255.0
    fg = a_avg >= alpha_thresh
    out = np.zeros((out_h, out_w, 4), dtype=np.uint8)
    safe_a = np.where(fg, np.maximum(a_avg, 1e-4), 1.0)
    for c in range(3):
        unpremul = np.where(fg, chs[c] / safe_a, 0.0)
        out[..., c] = np.clip(np.round(unpremul), 0, 255).astype(np.uint8)
    out[..., 3] = np.where(fg, 255, 0).astype(np.uint8)

    # 清除小连通孤立碎点（如发带最末端下采样断裂形成的 1~7px 孤岛），保持剪影干净利落
    mask = out[..., 3] > 0
    visited = np.zeros_like(mask)
    H, W = mask.shape
    for sy, sx in zip(*np.where(mask)):
        if visited[sy, sx]:
            continue
        stack = [(int(sy), int(sx))]
        visited[sy, sx] = True
        comp = []
        while stack:
            cy, cx = stack.pop()
            comp.append((cy, cx))
            for dy in (-1, 0, 1):
                for dx in (-1, 0, 1):
                    ny, nx = cy + dy, cx + dx
                    if 0 <= ny < H and 0 <= nx < W and mask[ny, nx] and not visited[ny, nx]:
                        visited[ny, nx] = True
                        stack.append((ny, nx))
        if len(comp) < 8:
            for cy, cx in comp:
                out[cy, cx] = (0, 0, 0, 0)
    return Image.fromarray(out, mode="RGBA")


def detect_face_center(rgba: Image.Image, top_frac: float = 0.35) -> tuple[float, float] | None:
    arr = np.array(rgba)
    r, g, b, a = arr[..., 0].astype(int), arr[..., 1].astype(int), arr[..., 2].astype(int), arr[..., 3]
    skin = (a > 128) & (r > 150) & (g > 90) & (g < 215) & (b < 145) & (r > g + 14) & (g > b + 12)
    h = max(1, int(rgba.height * top_frac))
    ys, xs = np.where(skin[:h, :])
    if len(xs) < 6:
        return None
    # 使用连通分量或中位数避开举起的手臂
    # 在顶部 28% 寻找面积紧凑的脸部簇
    h2 = max(1, int(rgba.height * 0.28))
    ys2, xs2 = np.where(skin[:h2, :])
    if len(xs2) >= 6:
        ys, xs = ys2, xs2
    return float(np.median(xs)), float(np.median(ys))


def add_ink_outline_inplace(rgba: Image.Image, outline_rgb: tuple[int, int, int] = OUTLINE_RGB) -> Image.Image:
    """在透明边缘外描 1px 深墨灰 #161b22 轮廓，同时将过暗死黑(<14)提至深墨灰。"""
    arr = np.array(rgba, dtype=np.uint8)
    mask = arr[..., 3] >= 128
    # 将内部接近死黑的暗描边像素柔和提至深墨灰，防止纯黑死块
    r, g, b = arr[..., 0].astype(int), arr[..., 1].astype(int), arr[..., 2].astype(int)
    too_dark = mask & (r < 18) & (g < 22) & (b < 28)
    arr[too_dark, 0] = outline_rgb[0]
    arr[too_dark, 1] = outline_rgb[1]
    arr[too_dark, 2] = outline_rgb[2]

    # 4 邻域外描边（仅当外扩不会导致已满边界越界）
    dil = _dilate4_bool(mask)
    rim = dil & (~mask)
    arr[rim, 0] = outline_rgb[0]
    arr[rim, 1] = outline_rgb[1]
    arr[rim, 2] = outline_rgb[2]
    arr[rim, 3] = 255
    return Image.fromarray(arr, mode="RGBA")


def quantize_shared_palette(images: list[Image.Image], max_colors: int = 27) -> list[Image.Image]:
    """对多帧共享 ≤max_colors 色中位切分量化（保护肤色与青玉腰带不丢失色阶），确定性无抖动。"""
    # 分离三类像素：肤色(5色)、青带/点缀(4色)、主体深墨衣甲发靴(max_colors - 9 色)
    skin_pts: list[tuple[int, int, int]] = []
    accent_pts: list[tuple[int, int, int]] = []
    body_pts: list[tuple[int, int, int]] = []

    for im in images:
        arr = np.array(im)
        mask = arr[..., 3] >= 128
        pts = arr[mask, :3]
        if len(pts) == 0:
            continue
        r, g, b = pts[:, 0].astype(int), pts[:, 1].astype(int), pts[:, 2].astype(int)
        is_skin = (r > 135) & (g > 80) & (r > g + 14) & (g > b + 10) & (b < 155)
        is_accent = (~is_skin) & (
            ((g > r + 14) & (b > r + 10))  # teal/jade sash
            | ((r > 110) & (r > b + 35) & (g < 95))  # cinnabar/red
        )
        is_body = (~is_skin) & (~is_accent)
        for p in pts[is_skin]:
            skin_pts.append((int(p[0]), int(p[1]), int(p[2])))
        for p in pts[is_accent]:
            accent_pts.append((int(p[0]), int(p[1]), int(p[2])))
        for p in pts[is_body]:
            body_pts.append((int(p[0]), int(p[1]), int(p[2])))

    def _mediancut_centers(pts: list[tuple[int, int, int]], k: int) -> list[tuple[int, int, int]]:
        if not pts or k <= 0:
            return []
        uniq = list(dict.fromkeys(pts))
        if len(uniq) <= k:
            return uniq
        strip = Image.new("RGB", (len(pts), 1))
        strip.putdata(pts)
        q = strip.quantize(colors=k, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE)
        pal = q.getpalette() or []
        used = sorted({px for _, px in (q.getcolors(maxcolors=256) or [])})
        return [(pal[i * 3], pal[i * 3 + 1], pal[i * 3 + 2]) for i in used if i * 3 + 2 < len(pal)]

    k_skin = 5 if skin_pts else 0
    k_acc = 4 if accent_pts else 0
    k_body = max(4, max_colors - k_skin - k_acc)
    palette = []
    for c in _mediancut_centers(body_pts, k_body) + _mediancut_centers(skin_pts, k_skin) + _mediancut_centers(accent_pts, k_acc):
        if c not in palette:
            palette.append(c)
    palette = palette[:max_colors]
    # 压住纯死黑，防止轮廓以外出现纯黑死块
    palette = [
        OUTLINE_RGB if (c[0] < 18 and c[1] < 22 and c[2] < 28) else c
        for c in palette
    ]
    pal_arr = np.array(palette, dtype=np.float32)  # (K, 3)

    out_imgs: list[Image.Image] = []
    for im in images:
        arr = np.array(im, dtype=np.uint8)
        mask = arr[..., 3] >= 128
        res = np.zeros_like(arr)
        if np.any(mask):
            pts = arr[mask, :3].astype(np.float32)  # (N, 3)
            # 感知加权欧氏距离找最近色板色
            w = np.array([0.30, 0.59, 0.11], dtype=np.float32)
            diff = pts[:, None, :] - pal_arr[None, :, :]
            dist = (diff * diff * w[None, None, :]).sum(axis=2)
            idx = np.argmin(dist, axis=1)
            mapped = np.clip(np.round(pal_arr[idx]), 0, 255).astype(np.uint8)
            res[mask, :3] = mapped
            res[mask, 3] = 255
        out_imgs.append(Image.fromarray(res, mode="RGBA"))
    return out_imgs


def place_in_cell(
    spr: Image.Image,
    foot_y: int = FOOT_Y,
    spine_x: int = SPINE_X,
    anchor_x_offset: float = 0.0,
    use_body_median_x: bool = True,
) -> Image.Image:
    """将已下采样精灵放入 256×256 画布，精确锁死脚底基线 y=foot_y 与躯干脊柱 x=spine_x。"""
    bb = spr.getchannel("A").getbbox()
    if bb is None:
        return Image.new("RGBA", (CELL, CELL), (0, 0, 0, 0))
    crop = spr.crop(bb)
    arr = np.array(crop)
    fg = arr[..., 3] >= 128
    # 用躯干中上部(20%..65%高度)的像素 x 中位数确定躯干中心，避免飘带/前伸手臂导致左右跳动
    h, w = fg.shape
    if use_body_median_x:
        y_lo, y_hi = int(h * 0.18), max(int(h * 0.18) + 1, int(h * 0.62))
        _, xs = np.where(fg[y_lo:y_hi, :])
        body_cx = float(np.median(xs)) if len(xs) > 0 else w * 0.5
    else:
        body_cx = w * 0.5
    dx = int(round(spine_x + anchor_x_offset - body_cx))
    dy = int(round(foot_y + 1 - h))
    canvas = Image.new("RGBA", (CELL, CELL), (0, 0, 0, 0))
    canvas.alpha_composite(crop, (dx, dy))
    return canvas


def extract_hero_animations(src_dir: Path) -> tuple[dict[str, list[Image.Image]], dict[str, tuple[np.ndarray, np.ndarray]]]:
    """提取全部 9 套动画 24 帧，返回 (frames_by_anim, raw_sheets_cache)。"""
    raw_cache: dict[str, tuple[np.ndarray, np.ndarray]] = {}
    for fn in SOURCE_FILES:
        rgb, alpha = key_and_despill(Image.open(src_dir / fn))
        raw_cache[fn] = (rgb, alpha)

    # 1) Idle (4f) & Run (6f) from hero_idle_run_sheet.jpg
    ir_rgb, ir_a = raw_cache["hero_idle_run_sheet.jpg"]
    ir_rows = find_sprite_boxes(ir_a)
    assert len(ir_rows) == 2 and len(ir_rows[0]) == 4 and len(ir_rows[1]) == 6, f"Unexpected idle_run layout: {[len(r) for r in ir_rows]}"
    # 站立身高 112px（含 1px 描边预留：主体先压到 110px，外描边后精确 112px！）
    idle_src_h = float(np.mean([b[3] - b[1] for b in ir_rows[0]]))
    scale_ir = (STANDING_H - 2) / idle_src_h

    # 2) Attack1 (4f) & Attack2 (4f) from hero_combat_sheet.jpg
    cb_rgb, cb_a = raw_cache["hero_combat_sheet.jpg"]
    cb_rows = find_sprite_boxes(cb_a)
    assert len(cb_rows) == 2 and len(cb_rows[0]) == 4 and len(cb_rows[1]) == 4, f"Unexpected combat layout: {[len(r) for r in cb_rows]}"
    # 脸高 49 vs 48 → 保持与 Idle 完全一致的头身比
    scale_cb = scale_ir * (48.0 / 49.0)

    # 3) Jump / Fall / Parry / Hurt / Death(2f) from hero_states_sheet.jpg
    st_rgb, st_a = raw_cache["hero_states_sheet.jpg"]
    st_rows = find_sprite_boxes(st_a)
    assert len(st_rows) == 2 and len(st_rows[0]) == 3 and len(st_rows[1]) == 3, f"Unexpected states layout: {[len(r) for r in st_rows]}"
    scale_st = scale_ir * (48.0 / 50.0)

    def _extract_one(rgb: np.ndarray, a: np.ndarray, box: tuple[int, int, int, int], scale: float, exact_h: int | None = None) -> Image.Image:
        x0, y0, x1, y1 = box
        sub_rgb = rgb[y0:y1, x0:x1]
        sub_a = a[y0:y1, x0:x1]
        sh, sw = sub_a.shape
        th = exact_h if exact_h is not None else max(8, int(round(sh * scale)))
        tw = max(8, int(round(sw * (th / float(sh)))))
        return box_downsample_premul(sub_rgb, sub_a, tw, th)

    raw_frames: dict[str, list[Image.Image]] = {}
    # Idle: 精确 110px 主体 → 描边后精确 112px
    raw_frames["idle"] = [_extract_one(ir_rgb, ir_a, b, scale_ir, exact_h=STANDING_H - 2) for b in ir_rows[0]]
    raw_frames["run"] = [_extract_one(ir_rgb, ir_a, b, scale_ir) for b in ir_rows[1]]
    raw_frames["attack1"] = [_extract_one(cb_rgb, cb_a, b, scale_cb) for b in cb_rows[0]]
    raw_frames["attack2"] = [_extract_one(cb_rgb, cb_a, b, scale_cb) for b in cb_rows[1]]
    raw_frames["jump"] = [_extract_one(st_rgb, st_a, st_rows[0][0], scale_st)]
    raw_frames["fall"] = [_extract_one(st_rgb, st_a, st_rows[0][1], scale_st)]
    raw_frames["parry"] = [_extract_one(st_rgb, st_a, st_rows[0][2], scale_st)]
    raw_frames["hurt"] = [_extract_one(st_rgb, st_a, st_rows[1][0], scale_st)]
    raw_frames["death"] = [
        _extract_one(st_rgb, st_a, st_rows[1][1], scale_st),
        _extract_one(st_rgb, st_a, st_rows[1][2], scale_st),
    ]

    # 共享 ≤27 色量化（全部 24 帧色板统一，无帧间闪烁）
    flat_order: list[tuple[str, int]] = []
    flat_imgs: list[Image.Image] = []
    for anim, flist in raw_frames.items():
        for i, im in enumerate(flist):
            flat_order.append((anim, i))
            flat_imgs.append(im)

    quant_imgs = quantize_shared_palette(flat_imgs, max_colors=27)

    # 放入 256×256 画布 + 1px 深墨灰 #161b22 外描边（描边后 Idle 严格 112px、脚底严格 y=222）
    frames_by_anim: dict[str, list[Image.Image]] = {k: [] for k in raw_frames}
    for (anim, idx), qim in zip(flat_order, quant_imgs):
        # 空中跳跃/下落脚底稍悬空 4px 更自然；其余地面动作严格脚底 y=222
        if anim == "jump":
            fy = FOOT_Y - 4
        elif anim == "fall":
            fy = FOOT_Y - 2
        else:
            fy = FOOT_Y
        # Death 第 2 帧倒地横卧，用完整几何中心居中
        use_med = not (anim == "death" and idx == 1)
        # 先在留白足够的小画布描边，再精确贴入 256×256 使底边严格对齐 fy
        pad = Image.new("RGBA", (qim.width + 4, qim.height + 4), (0, 0, 0, 0))
        pad.alpha_composite(qim, (2, 2))
        outlined = add_ink_outline_inplace(pad, OUTLINE_RGB)
        # 裁剪外框，确保底边精确等于 fy
        bb = outlined.getchannel("A").getbbox()
        if bb is not None:
            outlined = outlined.crop(bb)
        # 若 Idle 偶差 1px，微调保证严格 112px
        if anim == "idle" and outlined.height != STANDING_H:
            nw = max(1, int(round(outlined.width * STANDING_H / float(outlined.height))))
            outlined = outlined.resize((nw, STANDING_H), Image.Resampling.NEAREST)
        cell = place_in_cell(outlined, foot_y=fy, spine_x=SPINE_X, use_body_median_x=use_med)
        frames_by_anim[anim].append(cell)

    return frames_by_anim, raw_cache


def measure_frame_landmarks(cell: Image.Image, anim: str, idx: int) -> dict:
    """从 256×256 精绘主角帧自动测量头部/颈部/腰部/双腿/前手拳心/后背背负点。"""
    arr = np.array(cell)
    fg = arr[..., 3] >= 128
    r, g, b = arr[..., 0].astype(int), arr[..., 1].astype(int), arr[..., 2].astype(int)
    skin = fg & (r > 135) & (g > 80) & (r > g + 14) & (g > b + 10) & (b < 155)
    ys, xs = np.where(fg)
    y_min, y_max = int(ys.min()), int(ys.max())
    x_min, x_max = int(xs.min()), int(xs.max())
    h = max(1, y_max - y_min + 1)

    # 连通分量找全部肤色团块（脸部 + 两只手）
    visited = np.zeros_like(skin)
    blobs: list[dict] = []
    H, W = skin.shape
    for sy, sx in zip(*np.where(skin)):
        if visited[sy, sx]:
            continue
        stack = [(int(sy), int(sx))]
        visited[sy, sx] = True
        pts = []
        while stack:
            cy, cx = stack.pop()
            pts.append((cx, cy))
            for dy in (-1, 0, 1):
                for dx in (-1, 0, 1):
                    ny, nx = cy + dy, cx + dx
                    if 0 <= ny < H and 0 <= nx < W and skin[ny, nx] and not visited[ny, nx]:
                        visited[ny, nx] = True
                        stack.append((ny, nx))
        if len(pts) >= 4:
            pxs = [p[0] for p in pts]
            pys = [p[1] for p in pts]
            blobs.append({
                "area": len(pts),
                "cx": float(np.mean(pxs)),
                "cy": float(np.mean(pys)),
                "min_x": min(pxs), "max_x": max(pxs),
                "min_y": min(pys), "max_y": max(pys),
            })

    # 倒地死亡帧特殊处理
    if anim == "death" and idx == 1:
        # 头部在左侧，躯干平躺
        face_blob = min(blobs, key=lambda bl: bl["cx"]) if blobs else {"cx": x_min + 16, "cy": y_min + 12}
        hx, hy = face_blob["cx"] - 4.0, face_blob["cy"] - 6.0
        nx, ny = face_blob["cx"] + 12.0, face_blob["cy"] + 6.0
        wx, wy = (x_min + x_max) * 0.5 + 4.0, y_max - 14.0
        hand_x, hand_y = wx + 8.0, y_max - 6.0
        back_x, back_y = nx + 12.0, ny + 4.0
        # 双腿在右侧
        l_leg = [int(wx + 24), int(y_max - 16), int(x_max - 14), int(y_max - 8), int(x_max - 6), int(y_max - 4)]
        r_leg = [int(wx + 20), int(y_max - 12), int(x_max - 18), int(y_max - 4), int(x_max - 10), int(y_max - 2)]
        return {
            "head": [round(hx, 1), round(hy, 1)],
            "neck": [round(nx, 1), round(ny, 1)],
            "waist": [round(wx, 1), round(wy, 1)],
            "hand": [round(hand_x, 1), round(hand_y, 1)],
            "back": [round(back_x, 1), round(back_y, 1)],
            "legs": [l_leg, r_leg],
            "bbox": [x_min, y_min, x_max, y_max],
        }

    # 正常/半跪姿势：脸部是位于上半身(top 38%)面积最大的肤色团块
    top_blobs = [bl for bl in blobs if bl["cy"] < y_min + h * 0.42]
    if top_blobs:
        # 优先选面积较大且位置偏上的作为脸
        face = max(top_blobs, key=lambda bl: bl["area"] * (1.2 if bl["cy"] < y_min + h * 0.30 else 0.7))
    elif blobs:
        face = min(blobs, key=lambda bl: bl["cy"])
    else:
        face = {"cx": float(SPINE_X), "cy": float(y_min + h * 0.16), "min_y": y_min + 8, "max_y": y_min + 24, "area": 100}

    # 头顶发髻中心：在脸部上方、略偏后(左 -3px)
    # 实测头发顶部在 y_min，发髻在 y_min + 4..6
    hx = face["cx"] - 3.0
    hy = float(y_min) + 5.0
    # 颈部中心：在脸部下巴下方、略偏左回躯干脊柱
    nx = face["cx"] - 3.5
    ny = float(min(face["max_y"], y_min + 26)) + 4.0

    # 腰部中心：优先找躯干脊柱附近(|x - nx| <= 16)的青玉腰带像素（避开左侧飘飞带尾）
    XX_g = np.arange(W)[None, :]
    YY_g = np.arange(H)[:, None]
    sash = fg & (g > r + 10) & (b > r + 6) & (YY_g > ny + 6) & (YY_g < y_max - 14) & (np.abs(XX_g - nx) <= 16)
    sy_idx, sx_idx = np.where(sash)
    if len(sx_idx) >= 8:
        wx = float(np.median(sx_idx))
        wy = float(np.median(sy_idx))
    else:
        wx = nx - 1.5
        wy = ny + h * 0.28

    # 背负点（BackSocket）：肩顶背负锚点，严格对齐原 128×128 back_sockets.idle=[64,67] 的精确 2× [128,134]
    # 保证长剑/大剑/战锤柄端露肩高度、锤头离地与离脸净空、暗器腰侧高度 100% 沿袭 f8aeabe 几何契约
    back_x = round(nx - 5.5, 1)
    back_y = round(ny - 7.0, 1)

    # 手部锚点（HandSocket）：从非脸部肤色团块中选择前手（最靠右 / 攻击挥砍握拳手）
    hand_blobs = [bl for bl in blobs if bl is not face and (abs(bl["cx"] - face["cx"]) > 6 or bl["cy"] > face["max_y"] + 4)]
    if anim == "idle":
        # 站立时人物面向右，右(前)手自然垂于右侧或腰侧，选最右侧或前侧手
        if hand_blobs:
            front_hand = max(hand_blobs, key=lambda bl: bl["cx"])
            hand_x, hand_y = front_hand["cx"], front_hand["cy"]
        else:
            hand_x, hand_y = wx + 15.0, wy + 16.0
    elif anim in ("attack1", "attack2"):
        # 攻击帧：最靠前(+x)或高举的拳头就是主握剑手！
        if anim == "attack1" and idx == 0:
            # 蓄力双手握持于胸前：取上拳握柄中心（落在拳头 146..167 上三分之一处，对齐自然举剑高度）
            if hand_blobs:
                min_y_h = min(bl["min_y"] for bl in hand_blobs)
                max_y_h = max(bl["max_y"] for bl in hand_blobs)
                front_hand = {
                    "cx": float(np.mean([bl["cx"] for bl in hand_blobs])),
                    "cy": min(152.4, min_y_h + (max_y_h - min_y_h) * 0.28),
                }
            else:
                front_hand = None
        elif anim == "attack2" and idx == 0:
            # 下蹲蓄力双手收于腰前
            front_hand = max(hand_blobs, key=lambda bl: bl["area"]) if hand_blobs else None
        elif anim == "attack2" and idx == 1:
            # 上挑高举拳头：最靠右上的拳
            front_hand = min(hand_blobs, key=lambda bl: bl["cy"] - bl["cx"] * 0.4) if hand_blobs else None
        else:
            front_hand = max(hand_blobs, key=lambda bl: bl["cx"]) if hand_blobs else None
        if front_hand is not None:
            hand_x, hand_y = front_hand["cx"], front_hand["cy"]
        else:
            hand_x, hand_y = wx + 24.0, ny + 12.0
    elif anim == "parry":
        # 弹反架势：前方抬起的手
        front_hand = max(hand_blobs, key=lambda bl: bl["cx"]) if hand_blobs else None
        hand_x, hand_y = (front_hand["cx"], front_hand["cy"]) if front_hand else (wx + 20.0, ny + 8.0)
    elif anim == "run":
        front_hand = max(hand_blobs, key=lambda bl: bl["cx"]) if hand_blobs else None
        hand_x, hand_y = (front_hand["cx"], front_hand["cy"]) if front_hand else (wx + 22.0, ny + 18.0)
    elif anim in ("jump", "fall", "hurt"):
        front_hand = max(hand_blobs, key=lambda bl: bl["cx"]) if hand_blobs else None
        hand_x, hand_y = (front_hand["cx"], front_hand["cy"]) if front_hand else (wx + 22.0, ny + 14.0)
    else:  # death[0] kneel
        front_hand = max(hand_blobs, key=lambda bl: bl["cx"]) if hand_blobs else None
        hand_x, hand_y = (front_hand["cx"], front_hand["cy"]) if front_hand else (wx + 12.0, wy + 18.0)

    # 双腿测量（利用皮靴暖褐像素连通簇，精准找到跳跃/奔跑中高低错落的双腿！）
    boot_y0 = int(round(wy + 10))
    # 皮靴暖褐：在下半身且 R 明显高于 B（剔除冷墨衣摆）
    is_boot = fg & (YY_g >= boot_y0) & (r > b + 5) & (r < 120) & (g < 105)
    b_vis = np.zeros_like(is_boot)
    boot_blobs: list[dict] = []
    for sy, sx in zip(*np.where(is_boot)):
        if b_vis[sy, sx]:
            continue
        st = [(int(sy), int(sx))]
        b_vis[sy, sx] = True
        pts = []
        while st:
            cy, cx = st.pop()
            pts.append((cx, cy))
            for dy in (-2, -1, 0, 1, 2):
                for dx in (-2, -1, 0, 1, 2):
                    nny, nnx = cy + dy, cx + dx
                    if 0 <= nny < H and 0 <= nnx < W and is_boot[nny, nnx] and not b_vis[nny, nnx]:
                        b_vis[nny, nnx] = True
                        st.append((nny, nnx))
        if len(pts) >= 18:
            pxs = np.array([q[0] for q in pts])
            pys = np.array([q[1] for q in pts])
            boot_blobs.append({
                "area": len(pts),
                "cx": float(np.median(pxs)),
                "pxs": pxs,
                "pys": pys,
            })
    boot_blobs.sort(key=lambda bl: bl["area"], reverse=True)
    legs = []
    if len(boot_blobs) >= 2:
        chosen = sorted(boot_blobs[:2], key=lambda bl: bl["cx"])
        for bl in chosen:
            lxs_abs, lys_abs = bl["pxs"], bl["pys"]
            y_top = int(np.percentile(lys_abs, 10))
            top_xs = lxs_abs[lys_abs <= y_top + 4]
            kx = int(round(float(np.median(top_xs))))
            ky = y_top
            y_bot = int(lys_abs.max())
            ank_mask = (lys_abs >= y_bot - 8) & (lys_abs <= y_bot - 2)
            ax = int(round(float(np.median(lxs_abs[ank_mask])))) if np.any(ank_mask) else int(round(float(np.median(lxs_abs))))
            ay = max(ky + 4, y_bot - 4)
            toe_mask = lys_abs >= y_bot - 3
            tx = int(lxs_abs[toe_mask].max()) if np.any(toe_mask) else ax + 5
            ty = y_bot
            legs.append([kx, ky, ax, ay, tx, ty])
    else:
        leg_y_start = int(round(wy + (y_max - wy) * 0.46))
        split_x = int(round(wx))
        for side_idx, (lx0, lx1) in enumerate([(x_min, split_x), (split_x + 1, x_max)]):
            sub = fg[leg_y_start:y_max + 1, lx0:lx1 + 1]
            lys, lxs = np.where(sub)
            if len(lxs) < 6:
                cx_f = wx - 10 if side_idx == 0 else wx + 12
                legs.append([int(cx_f), int(wy + 30), int(cx_f), int(y_max - 3), int(cx_f + 6), int(y_max)])
                continue
            lys_abs = lys + leg_y_start
            lxs_abs = lxs + lx0
            y_top = int(np.percentile(lys_abs, 12))
            top_xs = lxs_abs[lys_abs <= y_top + 4]
            kx = int(round(float(np.median(top_xs))))
            ky = y_top
            y_bot = int(lys_abs.max())
            ax = int(round(float(np.median(lxs_abs))))
            ay = max(ky + 4, y_bot - 4)
            tx = int(lxs_abs[lys_abs >= y_bot - 3].max()) if np.any(lys_abs >= y_bot - 3) else ax + 5
            ty = y_bot
            legs.append([kx, ky, ax, ay, tx, ty])

    return {
        "head": [round(hx, 1), round(hy, 1)],
        "neck": [round(nx, 1), round(ny, 1)],
        "waist": [round(wx, 1), round(wy, 1)],
        "hand": [round(hand_x, 1), round(hand_y, 1)],
        "back": [round(back_x, 1), round(back_y, 1)],
        "legs": legs,
        "bbox": [x_min, y_min, x_max, y_max],
    }


def _skin_mask_arr(arr: np.ndarray) -> np.ndarray:
    fg = arr[..., 3] >= 128
    r, g, b = arr[..., 0].astype(int), arr[..., 1].astype(int), arr[..., 2].astype(int)
    return fg & (r > 130) & (g > 72) & (r > g + 12) & (g > b + 8) & (b < 160)


def _align_to_idle_mask(spr_out: Image.Image, idle0: Image.Image, target_fx: float, foot_y: int) -> Image.Image:
    """将 256×256 外的套装精灵与 idle0 做精确 (dx, dy) 轮廓 IoU 配准，实现亚像素零错位贴合。"""
    idle_fg = np.array(idle0)[..., 3] >= 128
    roi_y0, roi_y1 = 130, 223
    roi_x0, roi_x1 = 108, 158
    ref_roi = idle_fg[roi_y0:roi_y1, roi_x0:roi_x1]

    ofc = detect_face_center(spr_out)
    init_dx = int(round(target_fx - ofc[0])) if ofc is not None else int(round(SPINE_X - spr_out.width * 0.5))
    init_dy = int(round(foot_y + 1 - spr_out.height))

    best_score = -1.0
    best_dx, best_dy = init_dx, init_dy
    for ddx in range(-6, 7):
        for ddy in range(-2, 3):
            dx = init_dx + ddx
            dy = init_dy + ddy
            cand = Image.new("RGBA", (CELL, CELL), (0, 0, 0, 0))
            cand.alpha_composite(spr_out, (dx, dy))
            mfg = np.array(cand)[roi_y0:roi_y1, roi_x0:roi_x1, 3] >= 128
            inter = float((mfg & ref_roi).sum())
            union = float((mfg | ref_roi).sum()) + 1e-6
            score = inter / union - abs(ddy) * 0.008
            if score > best_score:
                best_score = score
                best_dx, best_dy = dx, dy

    canvas = Image.new("RGBA", (CELL, CELL), (0, 0, 0, 0))
    canvas.alpha_composite(spr_out, (best_dx, best_dy))
    return canvas


def extract_3_core_outfits(
    raw_cache: dict[str, tuple[np.ndarray, np.ndarray]],
    idle0: Image.Image,
    idle0_lm: dict,
) -> None:
    """从 hero_3_outfits_sheet.jpg 与 hero_base_ref.jpg 精准对齐并拆出 3 套核心去臃肿装备层（256×256）。"""
    LAYER_SRC_DIR.mkdir(parents=True, exist_ok=True)
    br_rgb, br_a = raw_cache["hero_base_ref.jpg"]
    br_box = find_sprite_boxes(br_a)[0][0]
    bx0, by0, bx1, by1 = br_box
    br_h, br_w = by1 - by0, bx1 - bx0
    br_tw = max(8, int(round(br_w * (STANDING_H - 2) / float(br_h))))
    br_small = box_downsample_premul(br_rgb[by0:by1, bx0:bx1], br_a[by0:by1, bx0:bx1], br_tw, STANDING_H - 2)
    br_pad = Image.new("RGBA", (br_small.width + 4, br_small.height + 4), (0, 0, 0, 0))
    br_pad.alpha_composite(br_small, (2, 2))
    br_out = add_ink_outline_inplace(br_pad, OUTLINE_RGB)
    br_out = br_out.crop(br_out.getchannel("A").getbbox())
    idle_face = detect_face_center(idle0)
    target_fx = idle_face[0] if idle_face else float(SPINE_X + 2)
    base_cell = _align_to_idle_mask(br_out, idle0, target_fx, FOOT_Y)
    base_cell.save(LAYER_SRC_DIR / "_ref_base.png")

    o3_rgb, o3_a = raw_cache["hero_3_outfits_sheet.jpg"]
    o3_boxes = find_sprite_boxes(o3_a)[0]
    assert len(o3_boxes) == 3, f"Expected 3 outfits in hero_3_outfits_sheet.jpg, got {len(o3_boxes)}"
    ref_h = float(o3_boxes[1][3] - o3_boxes[1][1])
    scale_o3 = (STANDING_H - 2) / ref_h

    outfits: list[Image.Image] = []
    for idx, box in enumerate(o3_boxes):
        x0, y0, x1, y1 = box
        sh, sw = y1 - y0, x1 - x0
        th = max(8, int(round(sh * scale_o3)))
        tw = max(8, int(round(sw * scale_o3)))
        spr = box_downsample_premul(o3_rgb[y0:y1, x0:x1], o3_a[y0:y1, x0:x1], tw, th)
        pad = Image.new("RGBA", (spr.width + 4, spr.height + 4), (0, 0, 0, 0))
        pad.alpha_composite(spr, (2, 2))
        spr_out = add_ink_outline_inplace(pad, OUTLINE_RGB)
        spr_out = spr_out.crop(spr_out.getchannel("A").getbbox())
        canvas = _align_to_idle_mask(spr_out, idle0, target_fx, FOOT_Y)
        outfits.append(canvas)
        canvas.save(LAYER_SRC_DIR / f"_ref_outfit_{idx}.png")

    base_fg = np.array(base_cell)[..., 3] >= 128
    idle_arr = np.array(idle0)
    idle_fg = idle_arr[..., 3] >= 128
    body_union = base_fg | idle_fg

    hx, hy = idle0_lm["head"]
    nx, ny = idle0_lm["neck"]
    wx, wy = idle0_lm["waist"]
    l_leg, r_leg = idle0_lm["legs"]
    YY, XX = np.mgrid[0:CELL, 0:CELL]

    idle_skin = _skin_mask_arr(idle_arr)
    face_protect = _dilate_bool(idle_skin & (YY <= ny + 3), 1)

    def _leg_capsule(leg: list[int], half_w: float = 6.5) -> np.ndarray:
        kx, ky, ax, ay, tx, ty = leg
        m = np.zeros((CELL, CELL), dtype=bool)
        for (x1, y1, x2, y2, hw) in [(kx, ky - 4, ax, ay, half_w), (ax - 2, ay, tx + 2, ty + 1, half_w + 1.5)]:
            vx, vy = float(x2 - x1), float(y2 - y1)
            l2 = max(1.0, vx * vx + vy * vy)
            t = np.clip(((XX - x1) * vx + (YY - y1) * vy) / l2, 0.0, 1.0)
            px = x1 + t * vx
            py = y1 + t * vy
            dist = np.hypot(XX - px, YY - py)
            m |= dist <= hw
        return m & (YY >= min(l_leg[1], r_leg[1]) - 4)

    legs_roi = _leg_capsule(l_leg, 6.0) | _leg_capsule(r_leg, 7.0)

    def _clean_layer(arr_rgba: np.ndarray, max_c: int = 20, min_comp: int = 4) -> Image.Image:
        m = arr_rgba[..., 3] >= 128
        visited = np.zeros_like(m)
        for sy, sx in zip(*np.where(m)):
            if visited[sy, sx]:
                continue
            stack = [(int(sy), int(sx))]
            visited[sy, sx] = True
            comp = []
            while stack:
                cy, cx = stack.pop()
                comp.append((cy, cx))
                for dy in (-1, 0, 1):
                    for dx in (-1, 0, 1):
                        nny, nnx = cy + dy, cx + dx
                        if 0 <= nny < CELL and 0 <= nnx < CELL and m[nny, nnx] and not visited[nny, nnx]:
                            visited[nny, nnx] = True
                            stack.append((nny, nnx))
            if len(comp) < min_comp:
                for cy, cx in comp:
                    arr_rgba[cy, cx] = (0, 0, 0, 0)
        im = Image.fromarray(arr_rgba, mode="RGBA")
        return quantize_shared_palette([im], max_colors=max_c)[0]

    def _save_layer(name: str, arr_rgba: np.ndarray, max_c: int = 20, min_comp: int = 4) -> None:
        _clean_layer(arr_rgba, max_c=max_c, min_comp=min_comp).save(LAYER_SRC_DIR / f"{name}.png")

    # ---- Outfit 0 (左：蓑衣竹笠) ----
    o0 = np.array(outfits[0])
    o0_fg = o0[..., 3] >= 128
    o0_r, o0_g, o0_b = o0[..., 0].astype(int), o0[..., 1].astype(int), o0[..., 2].astype(int)
    # 1) 精致竹笠：完整锥形斗笠（YY <= hy + 9 且绝不误伤草色！仅用 idle0 脸区下方护脸）
    hat_m = o0_fg & (YY <= hy + 9) & (~(face_protect & (YY >= hy + 7)))
    hat_arr = np.zeros_like(o0)
    hat_arr[hat_m] = o0[hat_m]
    _save_layer("outfit0_bamboo_hat", hat_arr, max_c=18, min_comp=8)

    # 2) 贴肩细编草蓑：肩胸完整草蓑 + 红系带（严格保留全部草色，只避开 idle0 脸区和低位手掌区）
    o0_straw = (o0_r > o0_b + 12) & (o0_r > 52)
    o0_red_tie = (o0_r > o0_g + 22) & (o0_r > o0_b + 22) & (YY <= ny + 18) & (np.abs(XX - nx) <= 9)
    hands0_prot = _dilate_bool(idle_skin & (YY > wy + 2), 1)
    rc_core = o0_fg & (YY >= ny - 4) & (YY <= wy + 2) & (o0_straw | o0_red_tie) & (~face_protect) & (~hands0_prot)
    o0_luma = 0.299 * o0_r + 0.587 * o0_g + 0.114 * o0_b
    rc_rim = _dilate4_bool(rc_core) & o0_fg & (o0_luma < 64) & (YY >= ny - 4) & (YY <= wy + 3) & (~face_protect) & (~hands0_prot)
    rc_m = rc_core | rc_rim
    rc_arr = np.zeros_like(o0)
    rc_arr[rc_m] = o0[rc_m]
    _save_layer("outfit0_stop_raincoat", rc_arr, max_c=20, min_comp=12)

    b0_m = o0_fg & legs_roi
    b0_arr = np.zeros_like(o0)
    b0_arr[b0_m] = o0[b0_m]
    _save_layer("outfit0_cloth_wraps", b0_arr, max_c=14, min_comp=10)

    # ---- Outfit 1 (中：玄墨轻甲) ----
    o1 = np.array(outfits[1])
    o1_fg = o1[..., 3] >= 128
    o1_skin = _skin_mask_arr(o1)
    o1_r, o1_g, o1_b = o1[..., 0].astype(int), o1[..., 1].astype(int), o1[..., 2].astype(int)
    body_dil = _dilate_bool(body_union, 1)
    cloak1_ext = o1_fg & (~body_dil) & (~o1_skin) & (XX < wx - 5) & (YY >= ny - 1) & (YY <= FOOT_Y - 26)
    cloak1_bridge = o1_fg & (~o1_skin) & (XX >= wx - 34) & (XX <= nx - 4) & (YY >= ny + 2) & (YY <= wy + 18) & _dilate_bool(cloak1_ext, 8)
    c1_arr = np.zeros_like(o1)
    c1_arr[cloak1_ext | cloak1_bridge] = o1[cloak1_ext | cloak1_bridge]
    _save_layer("outfit1_ink_cloak", c1_arr, max_c=14, min_comp=16)

    # 极简玉束发环：仅发髻顶部的青玉束环 (YY <= hy + 3)
    jade_px = o1_fg & (YY <= hy + 3) & (XX >= hx - 8) & (XX <= hx + 7) & ((o1_g > o1_r + 3) | (o1_b > o1_r + 4))
    h1_m = jade_px | (_dilate4_bool(jade_px) & o1_fg & (YY <= hy + 4) & (XX >= hx - 9) & (XX <= hx + 8))
    h1_arr = np.zeros_like(o1)
    h1_arr[h1_m] = o1[h1_m]
    _save_layer("outfit1_ink_crown", h1_arr, max_c=10, min_comp=4)

    is_sash_1 = (o1_g > o1_r + 8) & (o1_b > o1_r + 4) & (YY >= wy - 6) & (YY <= wy + 8)
    is_collar_1 = (YY <= ny + 7) & (np.abs(XX - (nx + 4)) <= 6) & (o1_r > 135) & (o1_g > 125)
    hands1_prot = _dilate_bool((o1_skin | idle_skin) & (YY > ny + 14), 1)
    collar_v = YY >= (ny - 7 + np.abs(XX - (nx + 1)) * 0.25 + np.maximum(0.0, 5.0 - np.abs(XX - (nx + 4))) * 1.1)
    armor1_chest = o1_fg & collar_v & (YY <= wy - 2) & (~cloak1_ext) & (~face_protect) & (~hands1_prot) & (~is_sash_1) & (~is_collar_1) & (XX >= nx - 21) & (XX <= nx + 20)
    wrist1 = o1_fg & (YY >= wy - 3) & (YY <= wy + 12) & (~cloak1_ext) & (~hands1_prot) & (~is_sash_1) & (
        ((XX >= wx - 21) & (XX <= wx - 9)) | ((XX >= wx + 12) & (XX <= wx + 22))
    )
    a1_arr = np.zeros_like(o1)
    a1_arr[armor1_chest | wrist1] = o1[armor1_chest | wrist1]
    _save_layer("outfit1_ink_heavy_armor", a1_arr, max_c=18, min_comp=12)

    b1_m = o1_fg & legs_roi
    b1_arr = np.zeros_like(o1)
    b1_arr[b1_m] = o1[b1_m]
    _save_layer("outfit1_iron_greaves", b1_arr, max_c=14, min_comp=10)

    # ---- Outfit 2 (右：朱砂战衣) ----
    o2 = np.array(outfits[2])
    o2_fg = o2[..., 3] >= 128
    o2_skin = _skin_mask_arr(o2)
    o2_r, o2_g, o2_b = o2[..., 0].astype(int), o2[..., 1].astype(int), o2[..., 2].astype(int)
    cloak2_ext = o2_fg & (~body_dil) & (~o2_skin) & (XX < wx - 5) & (YY >= ny - 1) & (YY <= FOOT_Y - 22)
    cloak2_bridge = o2_fg & (~o2_skin) & (XX >= wx - 36) & (XX <= nx - 4) & (YY >= ny + 2) & (YY <= wy + 22) & _dilate_bool(cloak2_ext, 8)
    c2_arr = np.zeros_like(o2)
    c2_arr[cloak2_ext | cloak2_bridge] = o2[cloak2_ext | cloak2_bridge]
    _save_layer("outfit2_cloud_cloak", c2_arr, max_c=16, min_comp=16)

    # 低矮青铜发簪冠：发髻顶部全部青铜冠与发簪（不依赖 o2_skin 误删青铜暖金色）
    bronze_px = o2_fg & (YY <= hy + 3) & (XX >= hx - 13) & (XX <= hx + 9) & (~face_protect) & (o2_r > o2_b + 12) & (o2_r > 70)
    h2_m = bronze_px | (_dilate4_bool(bronze_px) & o2_fg & (YY <= hy + 4) & (~face_protect))
    h2_arr = np.zeros_like(o2)
    h2_arr[h2_m] = o2[h2_m]
    _save_layer("outfit2_jade_crown", h2_arr, max_c=12, min_comp=4)

    is_collar_2 = (YY <= ny + 7) & (np.abs(XX - (nx + 4)) <= 5) & (o2_r > 155) & (o2_g > 140) & (o2_b > 115)
    hands2_prot = _dilate_bool((o2_skin | idle_skin) & (YY > ny + 14), 1)
    o2_crimson = (o2_r > o2_b + 18) & (o2_r > 62) & (~o2_skin)
    armor2_upper = o2_fg & collar_v & (YY <= wy + 11) & (~cloak2_ext) & (~face_protect) & (~hands2_prot) & (~is_collar_2) & (XX >= nx - 21) & (XX <= nx + 20)
    armor2_skirt_core = o2_fg & (YY > wy + 10) & (YY <= FOOT_Y - 14) & (~cloak2_ext) & (~hands2_prot) & (XX >= wx - 4) & (XX <= wx + 18) & o2_crimson
    armor2_skirt = armor2_skirt_core | (_dilate4_bool(armor2_skirt_core) & o2_fg & (YY > wy + 10) & (YY <= FOOT_Y - 13) & (~hands2_prot))
    a2_arr = np.zeros_like(o2)
    a2_arr[armor2_upper | armor2_skirt] = o2[armor2_upper | armor2_skirt]
    _save_layer("outfit2_cinnabar_wraps", a2_arr, max_c=20, min_comp=12)

    b2_m = o2_fg & legs_roi
    b2_arr = np.zeros_like(o2)
    b2_arr[b2_m] = o2[b2_m]
    _save_layer("outfit2_cinnabar_greaves", b2_arr, max_c=16, min_comp=10)


def save_player_sheets(frames_by_anim: dict[str, list[Image.Image]]) -> None:
    mapping = [
        ("idle", "Idle.png"),
        ("run", "Run.png"),
        ("jump", "Jump.png"),
        ("fall", "Fall.png"),
        ("attack1", "Attack1.png"),
        ("attack2", "Attack2.png"),
        ("hurt", "TakeHit.png"),
        ("death", "Death.png"),
        ("parry", "Parry.png"),
    ]
    PLAYER_DIR.mkdir(parents=True, exist_ok=True)
    for anim, fn in mapping:
        flist = frames_by_anim[anim]
        sheet = Image.new("RGBA", (CELL * len(flist), CELL), (0, 0, 0, 0))
        for i, f in enumerate(flist):
            sheet.alpha_composite(f, (i * CELL, 0))
        sheet.save(PLAYER_DIR / fn, format="PNG", optimize=False)


def update_skins_json(poses: dict[str, list[dict]]) -> None:
    doc = json.loads(SKINS_PATH.read_text(encoding="utf-8"))
    hero = doc["skins"]["hero_chinese_swordsman"]
    hero["display_name"] = "墨劫 · 2×精绘清瘦侠客（T-042）"
    hero["frame_width"] = CELL
    hero["frame_height"] = CELL
    hero["sprite_scale"] = 0.5
    hero["foot_offset_y"] = -96.0
    hero["animations"] = {
        "idle": {"path": "res://assets/sprites/player_cn/Idle.png", "frames": 4, "fps": 6.5, "loop": True},
        "run": {"path": "res://assets/sprites/player_cn/Run.png", "frames": 6, "fps": 11.5, "loop": True},
        "jump": {"path": "res://assets/sprites/player_cn/Jump.png", "frames": 1, "fps": 8.0, "loop": False},
        "fall": {"path": "res://assets/sprites/player_cn/Fall.png", "frames": 1, "fps": 8.0, "loop": True},
        "attack1": {"path": "res://assets/sprites/player_cn/Attack1.png", "frames": 4, "fps": 14.5, "loop": False},
        "attack2": {"path": "res://assets/sprites/player_cn/Attack2.png", "frames": 4, "fps": 14.0, "loop": False},
        "hurt": {"path": "res://assets/sprites/player_cn/TakeHit.png", "frames": 1, "fps": 10.0, "loop": False},
        "death": {"path": "res://assets/sprites/player_cn/Death.png", "frames": 2, "fps": 7.0, "loop": False},
        "parry": {"path": "res://assets/sprites/player_cn/Parry.png", "frames": 1, "fps": 10.0, "loop": False},
    }
    hero["hand_sockets"] = {anim: [p["hand"] for p in plist] for anim, plist in poses.items()}
    hero["back_sockets"] = {anim: [p["back"] for p in plist] for anim, plist in poses.items()}
    hero["weapon_hand_z"] = {
        "idle": [4, 4, 4, 4],
        "run": [4, 4, 4, 4, 4, 4],
        "jump": [4],
        "fall": [4],
        "attack1": [-1, 4, 4, 4],
        "attack2": [-1, 4, 4, 4],
        "hurt": [4],
        "death": [4, 4],
        "parry": [4],
    }
    SKINS_PATH.write_text(json.dumps(doc, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


def render_debug_sheets(frames_by_anim: dict[str, list[Image.Image]], poses: dict[str, list[dict]]) -> None:
    DEBUG_DIR.mkdir(parents=True, exist_ok=True)
    # 1) 全部 24 帧动作 + 锚点标定检查图
    anim_order = ["idle", "run", "jump", "fall", "attack1", "attack2", "parry", "hurt", "death"]
    cols = 6
    rows = 4
    # 排布 24 帧到 6×4 网格（每格 160×150 裁剪主角周围）
    gw, gh = 160, 150
    sheet = Image.new("RGBA", (cols * gw, rows * gh), (34, 42, 52, 255))
    draw = ImageDraw.Draw(sheet)
    idx = 0
    for anim in anim_order:
        for fi, cell in enumerate(frames_by_anim[anim]):
            r, c = divmod(idx, cols)
            ox, oy = c * gw, r * gh
            crop = cell.crop((128 - gw // 2, FOOT_Y - gh + 16, 128 + gw // 2, FOOT_Y + 16))
            sheet.alpha_composite(crop, (ox, oy))
            # 脚底基准线
            foot_local_y = oy + gh - 16
            draw.line([(ox, foot_local_y), (ox + gw, foot_local_y)], fill=(70, 95, 110, 180))
            lm = poses[anim][fi]
            def _dot(pt, color):
                px = ox + pt[0] - (128 - gw // 2)
                py = oy + pt[1] - (FOOT_Y - gh + 16)
                draw.ellipse((px - 2, py - 2, px + 2, py + 2), fill=color)
            _dot(lm["head"], (255, 230, 80, 255))   # 黄：发髻
            _dot(lm["back"], (80, 220, 255, 255))   # 青：背负点
            _dot(lm["waist"], (120, 255, 120, 255)) # 绿：腰带
            _dot(lm["hand"], (255, 70, 70, 255))    # 红：前手握点
            draw.text((ox + 4, oy + 3), f"{anim}[{fi}]", fill=(235, 230, 215, 255))
            idx += 1
    sheet.save(DEBUG_DIR / "debug_hero_24f_sockets.png")

    # 2) 三套提取装备层对比检查图（背景 + 拆层拼合）
    layers_preview = Image.new("RGBA", (180 * 4, 150 * 3), (36, 44, 54, 255))
    ldraw = ImageDraw.Draw(layers_preview)
    idle0 = frames_by_anim["idle"][0]
    sets = [
        ("蓑衣竹笠", None, "outfit0_cloth_wraps", "outfit0_stop_raincoat", "outfit0_bamboo_hat", "_ref_outfit_0"),
        ("玄墨轻甲", "outfit1_ink_cloak", "outfit1_iron_greaves", "outfit1_ink_heavy_armor", "outfit1_ink_crown", "_ref_outfit_1"),
        ("朱砂战衣", "outfit2_cloud_cloak", "outfit2_cinnabar_greaves", "outfit2_cinnabar_wraps", "outfit2_jade_crown", "_ref_outfit_2"),
    ]
    for row, (label, clk, bt, arm, hd, ref_n) in enumerate(sets):
        # Col 0: 原图 ref; Col 1: idle0 + 拆层合成; Col 2: 护甲+头饰单独; Col 3: 披风+靴履单独
        ref_im = Image.open(LAYER_SRC_DIR / f"{ref_n}.png").convert("RGBA")
        comp = Image.new("RGBA", (CELL, CELL), (0, 0, 0, 0))
        if clk:
            comp.alpha_composite(Image.open(LAYER_SRC_DIR / f"{clk}.png").convert("RGBA"))
        comp.alpha_composite(idle0)
        for ln in (bt, arm, hd):
            if ln:
                comp.alpha_composite(Image.open(LAYER_SRC_DIR / f"{ln}.png").convert("RGBA"))
        only_ah = Image.new("RGBA", (CELL, CELL), (0, 0, 0, 0))
        if arm:
            only_ah.alpha_composite(Image.open(LAYER_SRC_DIR / f"{arm}.png").convert("RGBA"))
        if hd:
            only_ah.alpha_composite(Image.open(LAYER_SRC_DIR / f"{hd}.png").convert("RGBA"))
        only_cb = Image.new("RGBA", (CELL, CELL), (0, 0, 0, 0))
        if clk:
            only_cb.alpha_composite(Image.open(LAYER_SRC_DIR / f"{clk}.png").convert("RGBA"))
        if bt:
            only_cb.alpha_composite(Image.open(LAYER_SRC_DIR / f"{bt}.png").convert("RGBA"))
        for col, im_c in enumerate([ref_im, comp, only_ah, only_cb]):
            cr = im_c.crop((128 - 90, FOOT_Y - 134, 128 + 90, FOOT_Y + 16))
            layers_preview.alpha_composite(cr, (col * 180, row * 150))
        ldraw.text((4, row * 150 + 4), f"{label} (ref | comp | armor+head | cloak+boots)", fill=(240, 232, 210, 255))
    layers_preview.save(DEBUG_DIR / "debug_3outfits_layers.png")


def main() -> None:
    ap = argparse.ArgumentParser(description="Build 2x refined Inkfall hero sheets and extracted outfit layers")
    ap.add_argument("--debug", action="store_true", help="Write debug inspection contact sheets")
    args = ap.parse_args()

    src_dir = ensure_sources()
    frames_by_anim, raw_cache = extract_hero_animations(src_dir)
    save_player_sheets(frames_by_anim)

    poses: dict[str, list[dict]] = {}
    for anim, flist in frames_by_anim.items():
        poses[anim] = [measure_frame_landmarks(cell, anim, i) for i, cell in enumerate(flist)]

    # 微调 Idle[0..3] 呼吸微幅垂直浮动，保证回背呼吸自然且零抖动
    idle_base_back = poses["idle"][0]["back"]
    for i, dy in enumerate((0.0, -1.0, -1.0, 0.0)):
        poses["idle"][i]["back"] = [idle_base_back[0], round(idle_base_back[1] + dy, 1)]

    POSES_JSON.write_text(json.dumps(poses, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    update_skins_json(poses)
    extract_3_core_outfits(raw_cache, frames_by_anim["idle"][0], poses["idle"][0])

    if args.debug:
        render_debug_sheets(frames_by_anim, poses)

    # 校验统计
    idle_hs = []
    for f in frames_by_anim["idle"]:
        bb = f.getchannel("A").getbbox()
        idle_hs.append((bb[3] - bb[1], bb[3] - 1) if bb else (0, 0))
    all_colors = set()
    for flist in frames_by_anim.values():
        for f in flist:
            for _n, c in (f.getcolors(maxcolors=65536) or []):
                if c[3] > 0:
                    all_colors.add(c[:3])
    print(f"Built 2x hero sheets: {sum(len(v) for v in frames_by_anim.values())} frames, "
          f"idle (h,foot_y)={idle_hs}, shared_colors={len(all_colors)}")


if __name__ == "__main__":
    main()
