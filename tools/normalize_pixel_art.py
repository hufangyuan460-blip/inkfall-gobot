#!/usr/bin/env python3
"""《墨劫》V7.1 像素统一预处理工具（Pillow）。

硬标尺（480x270 Nearest 逻辑像素 = 最终 PNG alpha bbox 高度）：
  · 主角站姿基准 56px（Idle 四帧统一到 56）
  · 坐姿 NPC（失名铸匠 / 断琴盲女）44px
  · 普通小怪 55px；持碑盾卫 / 重甲墨卫 68px
  · Boss / 大精英 96~100px（墨蛟 4 帧 sheet 逐帧 100px）
  · 探索道具按主角身高反推（陶罐 20 / 木栅 36 / 残剑 44 / 火盆 24 /
    石碑 58 / 告示 44 / 裂墙 68 / 捷径门 60 / 残幡 52）

设计：
  - 首次运行时把当前运行期高清单图复制到只读源目录 `assets/sprite_sources/`；
  - 之后始终只读源文件 → 裁剪 alpha bbox → NEAREST 缩放到目标高度 →
    24~32 色中位切分量化 + 冷墨灰暗部 tint / 压白 → 覆盖写回运行期路径；
  - 原始 `*-sheet.png` 永不修改（墨蛟原 sheet 只读复制为 boss-mojia-source.png，
    输出新的运行期 `assets/sprites/boss/boss-mojia-pixel.png`）；
  - 幂等：重复执行结果字节级一致；`--check` 只校验不写文件。
"""
from __future__ import annotations

import argparse
import hashlib
import shutil
import sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
SPRITES = ROOT / "assets" / "sprites"
SOURCES = ROOT / "assets" / "sprite_sources"

PALETTE_COLORS = 28
SHADOW_RGB = (26, 32, 36)  # #1a2024 冷墨灰

# key: runtime path relative to assets/sprites (mirrors source path)
# target = desired alpha bbox height (logical px), tol = allowed ± px
SINGLE_TARGETS = {
    # 主角基准：仅 Idle 四帧收紧到 56px（其余动作本身 53~61px 自然动作幅度）
    "player_cn/Idle.png": {
        "target": 56, "tol": 1, "player_sheet": True, "cell": 128, "frames": 4,
        "quantize": False, "luma_cap": 255, "desat": 0.0, "shadow": 0.0,
    },
    # 坐姿 NPC（明显矮于 56px 站立主角）；V8 对比度强化：1px 深墨外描边 + 边缘高光 + 局部明暗反差
    "bosses_npcs/npc_blacksmith.png": {
        "target": 44, "tol": 2, "luma_cap": 172, "desat": 0.34, "shadow": 0.42,
        "npc_contrast": {
            "contrast": 1.24, "lift": 0.07, "outline": True, "outline_rgb": [14, 18, 22],
            "highlight_rgb": [255, 188, 106], "highlight_strength": 0.46, "contact_shadow": True,
        },
    },
    "bosses_npcs/npc_blind_musician.png": {
        "target": 44, "tol": 2, "luma_cap": 136, "desat": 0.44, "shadow": 0.42,
        "npc_contrast": {
            "contrast": 1.20, "lift": 0.06, "outline": True, "outline_rgb": [14, 18, 24],
            "highlight_rgb": [206, 226, 255], "highlight_strength": 0.44, "contact_shadow": True,
        },
    },
    # 普通小怪 52~58
    "enemies_ch1/sweep_servant.png": {
        "target": 55, "tol": 2, "luma_cap": 196, "desat": 0.30, "shadow": 0.38,
    },
    "enemies_ch1/red_blade_soldier.png": {
        "target": 55, "tol": 2, "luma_cap": 196, "desat": 0.30, "shadow": 0.38,
    },
    "enemies_ch1/talisman_archer.png": {
        "target": 55, "tol": 2, "luma_cap": 196, "desat": 0.30, "shadow": 0.38,
    },
    "enemies_ch1/eave_ink_shadow.png": {
        "target": 55, "tol": 2, "luma_cap": 190, "desat": 0.32, "shadow": 0.42,
    },
    "enemies_ch1/miasma_lantern_wraith.png": {
        "target": 55, "tol": 2, "luma_cap": 190, "desat": 0.32, "shadow": 0.42,
    },
    # 持碑盾卫 / 重甲墨卫 64~72
    "enemies_ch1/tablet_shield_guard.png": {
        "target": 68, "tol": 2, "luma_cap": 192, "desat": 0.30, "shadow": 0.40,
    },
    # Boss / 大精英 92~104（硬标尺 86~110）
    "bosses_npcs/pro_boss_gatekeeper.png": {
        "target": 100, "tol": 2, "luma_cap": 190, "desat": 0.30, "shadow": 0.40,
    },
    "bosses_npcs/elite_duanbei_zhishi.png": {
        "target": 96, "tol": 2, "luma_cap": 190, "desat": 0.30, "shadow": 0.40,
    },
    # 序章 / 探索道具比例
    "props/prologue/celadon_jar.png": {
        "target": 20, "tol": 2, "luma_cap": 188, "desat": 0.32, "shadow": 0.38,
    },
    "props/prologue/broken_fence.png": {
        "target": 36, "tol": 2, "luma_cap": 184, "desat": 0.32, "shadow": 0.38,
    },
    "props/prologue/stone_sword.png": {
        "target": 44, "tol": 2, "luma_cap": 196, "desat": 0.30, "shadow": 0.36,
    },
    "props/prologue/charcoal_brazier.png": {
        "target": 24, "tol": 2, "luma_cap": 190, "desat": 0.32, "shadow": 0.38,
    },
    "props/exploration/old_stele.png": {
        "target": 58, "tol": 2, "luma_cap": 182, "desat": 0.34, "shadow": 0.38,
    },
    # V9.2 双态传送石碑（由 old_stele.png 经 tools/gen_warp_stele_assets.py 离散色板派生，硬边 alpha ≤28 色）
    "props/exploration/warp_stele_locked.png": {
        "target": 58, "tol": 2, "quantize": False,
    },
    "props/exploration/warp_stele_lit.png": {
        "target": 58, "tol": 2, "quantize": False,
    },
    "props/exploration/broken_notice.png": {
        "target": 44, "tol": 2, "luma_cap": 184, "desat": 0.34, "shadow": 0.38,
    },
    "props/exploration/cracked_wall.png": {
        "target": 68, "tol": 2, "luma_cap": 186, "desat": 0.30, "shadow": 0.38,
    },
    "props/exploration/shortcut_gate.png": {
        "target": 60, "tol": 2, "luma_cap": 184, "desat": 0.34, "shadow": 0.38,
    },
    "props/exploration/tattered_banner.png": {
        "target": 52, "tol": 2, "luma_cap": 184, "desat": 0.34, "shadow": 0.38,
    },
    # V9.4 手持武器像素贴图（透明硬边 alpha ≤28 色，握持比例经 WeaponMount 缩放到主角）
    "weapons/mount_sword.png": {
        "target": 43, "tol": 1, "quantize": False,
    },
    "weapons/mount_spear.png": {
        "target": 83, "tol": 1, "quantize": False,
    },
    "weapons/mount_greatsword.png": {
        "target": 65, "tol": 1, "quantize": False,
    },
    "weapons/mount_axe.png": {
        "target": 44, "tol": 1, "quantize": False,
    },
    "weapons/mount_hammer.png": {
        "target": 58, "tol": 1, "quantize": False,
    },
    "weapons/mount_dart.png": {
        "target": 28, "tol": 1, "quantize": False,
    },
    # V8.1 引魂灯：像素化到 56px 主角同款 texel 密度（52~58），暖琥珀高对比
    # 兜底：由现有 shrine-lamp-prop.png 亮灯半幅派生（不冒充 v2）；v2 到图后热替换覆写
    "props/shrine-lamp-fallback-lit.png": {
        "target": 56, "tol": 2, "luma_cap": 250, "desat": 0.04, "shadow": 0.10, "warm": True,
    },
    "props/shrine-lamp-v2.png": {
        "target": 56, "tol": 3, "luma_cap": 250, "desat": 0.05, "shadow": 0.10, "warm": True,
        "optional": True,
    },
}

# 墨蛟 4 帧横向 sheet：只读源（原 sheet 的只读副本）→ 输出新的运行期像素 sheet
MOJIA_SOURCE = SOURCES / "boss" / "boss-mojia-source.png"
MOJIA_RUNTIME_ORIGIN = SPRITES / "boss" / "boss-mojia-sheet.png"
MOJIA_OUTPUT = SPRITES / "boss" / "boss-mojia-pixel.png"
MOJIA_CELL_W = 192
MOJIA_CELL_H = 160
MOJIA_FRAMES = 4
MOJIA_TARGET_H = 100
MOJIA_TOL = 2
MOJIA_BOTTOM_Y = 152


def sha256(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as f:
        for chunk in iter(lambda: f.read(65536), b""):
            h.update(chunk)
    return h.hexdigest()


def ensure_source(rel: str) -> Path:
    src = SOURCES / rel
    runtime = SPRITES / rel
    if not src.exists():
        if not runtime.exists():
            raise FileNotFoundError(f"missing both source and runtime for {rel}")
        src.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(runtime, src)
    return src


def ensure_mojia_source() -> Path:
    if not MOJIA_SOURCE.exists():
        if not MOJIA_RUNTIME_ORIGIN.exists():
            raise FileNotFoundError("missing boss-mojia-sheet.png original")
        MOJIA_SOURCE.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(MOJIA_RUNTIME_ORIGIN, MOJIA_SOURCE)
    return MOJIA_SOURCE


def binarize_alpha(rgba: Image.Image) -> Image.Image:
    """像素风硬边 alpha：>=128 保留 255，否则全透明。"""
    src = rgba.load()
    w, h = rgba.size
    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    op = out.load()
    for y in range(h):
        for x in range(w):
            r, g, b, a = src[x, y]
            if a >= 128:
                op[x, y] = (r, g, b, 255)
    return out


def fit_nearest_exact(rgba: Image.Image, target_h: int) -> Image.Image:
    """裁剪透明边后以 NEAREST 缩放到精确 target_h 像素高（迭代收紧边界）。"""
    rgba = binarize_alpha(rgba)
    bbox = rgba.getchannel("A").getbbox()
    if bbox is None:
        return rgba
    work = rgba.crop(bbox)
    for _ in range(5):
        bbox = work.getchannel("A").getbbox()
        if bbox is None:
            return work
        work = work.crop(bbox)
        h = work.height
        if h == target_h:
            break
        new_w = max(1, int(round(work.width * target_h / float(h))))
        work = work.resize((new_w, target_h), Image.Resampling.NEAREST)
    bbox = work.getchannel("A").getbbox()
    if bbox is not None and bbox != (0, 0, work.width, work.height):
        work = work.crop(bbox)
    return work


def tint_rgb(rgb: tuple[int, int, int], luma_cap: float, desat: float, shadow: float, warm: bool = False) -> tuple[int, int, int]:
    r, g, b = (float(v) for v in rgb)
    luma = 0.299 * r + 0.587 * g + 0.114 * b
    if desat > 0.0:
        r = r * (1.0 - desat) + luma * desat
        g = g * (1.0 - desat) + luma * desat
        b = b * (1.0 - desat) + luma * desat
    if shadow > 0.0:
        # 暗部向冷墨灰 #1a2024 收敛，压住纯黑死块
        t = max(0.0, (0.55 - luma / 255.0) / 0.55) * shadow
        r = r * (1.0 - t) + SHADOW_RGB[0] * t
        g = g * (1.0 - t) + SHADOW_RGB[1] * t
        b = b * (1.0 - t) + SHADOW_RGB[2] * t
    if warm:
        # 暖琥珀灯火：向琥珀高亮提色，避免被冷墨 tint 压灰
        r = r * 1.14 + 10.0
        g = g * 1.03 + 4.0
        b = b * 0.78
    else:
        # 冷青灰偏移
        r *= 0.965
        g *= 1.002
        b *= 1.035
    # 压白：整体亮度不得突破 luma_cap
    luma2 = 0.299 * r + 0.587 * g + 0.114 * b
    if luma2 > luma_cap and luma2 > 1.0:
        k = luma_cap / luma2
        r *= k
        g *= k
        b *= k
    return (
        max(0, min(255, int(round(r)))),
        max(0, min(255, int(round(g)))),
        max(0, min(255, int(round(b)))),
    )


def quantize_and_tint(rgba: Image.Image, colors: int, luma_cap: float, desat: float, shadow: float, warm: bool = False) -> Image.Image:
    """硬边 alpha + 中位切分 ≤colors 色 + 暗部冷墨 tint。确定性（无抖动）。"""
    w, h = rgba.size
    src = rgba.load()
    opaque_colors: list[tuple[int, int, int]] = []
    coords: list[tuple[int, int]] = []
    for y in range(h):
        for x in range(w):
            r, g, b, a = src[x, y]
            if a >= 128:
                coords.append((x, y))
                opaque_colors.append((r, g, b))
    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    if not opaque_colors:
        return out
    k = max(1, min(colors, len(set(opaque_colors))))
    tmp = Image.new("RGB", (len(opaque_colors), 1))
    tmp.putdata(opaque_colors)
    q = tmp.quantize(colors=k, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE)
    qpx = q.load()
    pal = q.getpalette() or []
    tinted: dict[int, tuple[int, int, int]] = {}
    for idx in range(max(1, len(pal) // 3)):
        c = (pal[idx * 3], pal[idx * 3 + 1], pal[idx * 3 + 2])
        tinted[idx] = tint_rgb(c, luma_cap, desat, shadow, warm)
    out_px = out.load()
    for ordinal, (x, y) in enumerate(coords):
        pi = qpx[ordinal, 0]
        if pi in tinted:
            r, g, b = tinted[pi]
        else:
            r, g, b = opaque_colors[ordinal]
        out_px[x, y] = (r, g, b, 255)
    return out


def _apply_npc_contrast(rgba: Image.Image, cfg: dict) -> Image.Image:
    """V8 NPC 辨识度强化：局部对比提亮 + 边缘高光 + 1px 深墨外描边（再量化回 ≤28 色，幂等）。"""
    w, h = rgba.size
    src = rgba.load()
    contrast = float(cfg.get("contrast", 1.20))
    lift = float(cfg.get("lift", 0.06))
    outline = bool(cfg.get("outline", True))
    outline_rgb = tuple(int(v) for v in cfg.get("outline_rgb", [14, 18, 22]))
    hl_rgb = [float(v) for v in cfg.get("highlight_rgb", [255, 200, 128])]
    hl_strength = float(cfg.get("highlight_strength", 0.45))
    # 1) 主体局部明暗反差 + 轻度提亮
    work = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    wp = work.load()
    for y in range(h):
        for x in range(w):
            r, g, b, a = src[x, y]
            if a < 128:
                continue
            luma = 0.299 * r + 0.587 * g + 0.114 * b
            # 围绕中灰提高对比 + 抬亮度，保留冷墨暗部不压死
            nl = (luma - 112.0) * contrast + 112.0 + lift * 255.0
            if luma > 1.0:
                scale = max(0.25, nl / luma)
            else:
                scale = 1.0
            rr = min(255.0, max(0.0, r * scale))
            gg = min(255.0, max(0.0, g * scale))
            bb = min(255.0, max(0.0, b * scale))
            wp[x, y] = (int(round(rr)), int(round(gg)), int(round(bb)), 255)
    # 2) 边缘高光：对轮廓内沿（上/左/右靠透明侧）叠加微弱暖琥珀/冷月白
    hl = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    hp = hl.load()
    for y in range(h):
        for x in range(w):
            if wp[x, y][3] < 128:
                continue
            edge = False
            if y == 0 or wp[x, y - 1][3] < 128:
                edge = True
            elif x == 0 or wp[x - 1, y][3] < 128 or x >= w - 1 or wp[x + 1, y][3] < 128:
                edge = True
            if not edge:
                continue
            r, g, b, a = wp[x, y]
            # 顶部边缘更强，侧缘稍弱；离底部越近越轻（脚部保持接触阴影）
            fy = float(y) / max(1.0, float(h - 1))
            wgt = hl_strength * (0.95 if (y == 0 or wp[x, y - 1][3] < 128) else 0.62) * max(0.35, 1.0 - fy * 0.45)
            rr = r * (1.0 - wgt) + hl_rgb[0] * wgt
            gg = g * (1.0 - wgt) + hl_rgb[1] * wgt
            bb = b * (1.0 - wgt) + hl_rgb[2] * wgt
            hp[x, y] = (int(round(min(255.0, rr))), int(round(min(255.0, gg))), int(round(min(255.0, bb))), 255)
    work.alpha_composite(hl)
    # 3) 1px 深墨外描边（4 邻域，包住轮廓）
    if outline:
        out = Image.new("RGBA", (w + 2, h + 2), (0, 0, 0, 0))
        out.alpha_composite(work, (1, 1))
        base = out.copy()
        op = out.load()
        bp = base.load()
        ow, oh = out.size
        for y in range(oh):
            for x in range(ow):
                if bp[x, y][3] >= 128:
                    continue
                near = ((x > 0 and bp[x - 1, y][3] >= 128) or (x + 1 < ow and bp[x + 1, y][3] >= 128)
                        or (y > 0 and bp[x, y - 1][3] >= 128) or (y + 1 < oh and bp[x, y + 1][3] >= 128))
                if near:
                    op[x, y] = (outline_rgb[0], outline_rgb[1], outline_rgb[2], 255)
        work = out
    # 4) 量化回 ≤28 色（保留硬边 alpha，确保 --check 颜色数约束与幂等）
    return quantize_and_tint(work, PALETTE_COLORS, 255.0, 0.0, 0.0)


def process_single(rel: str, cfg: dict, write: bool) -> dict:
    runtime = SPRITES / rel
    if not runtime.exists() and bool(cfg.get("optional", False)):
        # 可选热替换素材（如 shrine-lamp-v2.png）尚未就位：check/run 均视为通过但不伪造文件
        if write:
            src_path = SOURCES / rel
            if src_path.exists():
                pass
        if not write or not (SOURCES / rel).exists():
            return {
                "path": rel, "size": "-", "actual": "optional-missing", "target": cfg["target"],
                "tol": cfg["tol"], "ok": True, "colors": 0, "skipped": True,
            }
    if write:
        src_path = ensure_source(rel)
        im = Image.open(src_path).convert("RGBA")
        if cfg.get("player_sheet"):
            cell = int(cfg["cell"])
            frames = int(cfg["frames"])
            out = Image.new("RGBA", im.size, (0, 0, 0, 0))
            for i in range(frames):
                frame = im.crop((i * cell, 0, (i + 1) * cell, im.height))
                bbox = frame.getchannel("A").getbbox()
                if bbox is None:
                    continue
                # 保留原始亮度/颜色，只做 NEAREST 像素收紧 (主角为调色参考基准)
                scaled = fit_nearest_exact(frame, int(cfg["target"]))
                spx = scaled.load()
                for yy in range(scaled.height):
                    for xx in range(scaled.width):
                        r, g, b, a = spx[xx, yy]
                        spx[xx, yy] = (r, g, b, 255 if a >= 128 else 0)
                cx = (bbox[0] + bbox[2]) // 2
                dx = i * cell + cx - scaled.width // 2
                dy = bbox[3] - scaled.height
                out.alpha_composite(scaled, (dx, dy))
            runtime.parent.mkdir(parents=True, exist_ok=True)
            out.save(runtime, format="PNG", optimize=False)
        else:
            crop_bbox = im.getchannel("A").getbbox()
            if crop_bbox is None:
                raise ValueError(f"empty alpha image: {rel}")
            crop = im.crop(crop_bbox)
            npc_cfg = cfg.get("npc_contrast", None)
            fit_target = int(cfg["target"])
            if isinstance(npc_cfg, dict) and bool(npc_cfg.get("outline", False)):
                # 外描边各占 1px：主体先收 2px，描边后最终仍精确 44px
                fit_target = max(8, fit_target - 2)
            fitted = fit_nearest_exact(crop, fit_target)
            if cfg.get("quantize", True):
                final = quantize_and_tint(
                    fitted,
                    PALETTE_COLORS,
                    float(cfg.get("luma_cap", 200)),
                    float(cfg.get("desat", 0.30)),
                    float(cfg.get("shadow", 0.38)),
                    bool(cfg.get("warm", False)),
                )
            else:
                final = fitted
            if isinstance(npc_cfg, dict):
                final = _apply_npc_contrast(final, npc_cfg)
            runtime.parent.mkdir(parents=True, exist_ok=True)
            final.save(runtime, format="PNG", optimize=False)
    # measurement
    im = Image.open(runtime).convert("RGBA")
    if cfg.get("player_sheet"):
        cell = int(cfg["cell"])
        heights = []
        for i in range(int(cfg["frames"])):
            frame = im.crop((i * cell, 0, (i + 1) * cell, im.height))
            b = frame.getchannel("A").getbbox()
            heights.append((b[3] - b[1]) if b else 0)
        actual = heights
        ok = all(abs(h - int(cfg["target"])) <= int(cfg["tol"]) for h in heights)
        color_count = len(im.getcolors(maxcolors=65536) or [])
    else:
        b = im.getchannel("A").getbbox()
        actual = (b[3] - b[1]) if b else 0
        ok = abs(int(actual) - int(cfg["target"])) <= int(cfg["tol"])
        cols = im.getcolors(maxcolors=65536) or []
        color_count = len([c for _n, c in cols if c[3] > 0])
        if color_count > PALETTE_COLORS:
            ok = False
    return {
        "path": rel, "size": im.size, "actual": actual, "target": cfg["target"],
        "tol": cfg["tol"], "ok": ok, "colors": color_count,
    }


def process_mojia(write: bool) -> dict:
    if write:
        src_path = ensure_mojia_source()
        sheet = Image.open(src_path).convert("RGBA")
        fitted_frames = []
        for i in range(MOJIA_FRAMES):
            cell = sheet.crop((i * MOJIA_CELL_W, 0, (i + 1) * MOJIA_CELL_W, MOJIA_CELL_H))
            fitted_frames.append(fit_nearest_exact(cell, MOJIA_TARGET_H))
        # 4 帧合并到同一调色板（整个 sheet 总色数 <= 28）
        strip_w = sum(f.width for f in fitted_frames)
        strip_h = MOJIA_TARGET_H
        strip = Image.new("RGBA", (strip_w, strip_h), (0, 0, 0, 0))
        cursor = 0
        for f in fitted_frames:
            strip.alpha_composite(f, (cursor, 0))
            cursor += f.width
        qstrip = quantize_and_tint(strip, PALETTE_COLORS, 190.0, 0.30, 0.40)
        out = Image.new("RGBA", (MOJIA_CELL_W * MOJIA_FRAMES, MOJIA_CELL_H), (0, 0, 0, 0))
        cursor = 0
        for i, f in enumerate(fitted_frames):
            piece = qstrip.crop((cursor, 0, cursor + f.width, strip_h))
            cursor += f.width
            dx = i * MOJIA_CELL_W + (MOJIA_CELL_W - piece.width) // 2
            dy = MOJIA_BOTTOM_Y - piece.height
            out.alpha_composite(piece, (dx, dy))
        MOJIA_OUTPUT.parent.mkdir(parents=True, exist_ok=True)
        out.save(MOJIA_OUTPUT, format="PNG", optimize=False)
    im = Image.open(MOJIA_OUTPUT).convert("RGBA")
    heights = []
    for i in range(MOJIA_FRAMES):
        cell = im.crop((i * MOJIA_CELL_W, 0, (i + 1) * MOJIA_CELL_W, MOJIA_CELL_H))
        b = cell.getchannel("A").getbbox()
        heights.append((b[3] - b[1]) if b else 0)
    ok = im.size == (MOJIA_CELL_W * MOJIA_FRAMES, MOJIA_CELL_H) and all(abs(h - MOJIA_TARGET_H) <= MOJIA_TOL for h in heights)
    cols = im.getcolors(maxcolors=65536) or []
    color_count = len([c for _n, c in cols if c[3] > 0])
    if color_count > PALETTE_COLORS:
        ok = False
    return {
        "path": "boss/boss-mojia-pixel.png", "size": im.size, "actual": heights,
        "target": MOJIA_TARGET_H, "tol": MOJIA_TOL, "ok": ok, "colors": color_count,
    }


def main() -> int:
    ap = argparse.ArgumentParser(description="Normalize Inkfall character/enemy/prop pixel art")
    ap.add_argument("--check", action="store_true", help="only verify runtime PNG heights/colors, do not write")
    args = ap.parse_args()
    write = not args.check

    results = []
    for rel, cfg in SINGLE_TARGETS.items():
        results.append(process_single(rel, cfg, write))
    results.append(process_mojia(write))

    print("== Inkfall V7.1 pixel normalize %s ==" % ("CHECK" if args.check else "RUN"))
    all_ok = True
    for r in results:
        status = "PASS" if r["ok"] else "FAIL"
        if r.get("skipped"):
            status = "PASS"
        if not r["ok"]:
            all_ok = False
        print("[%s] %-48s actual=%-10s target=%s±%s colors=%d size=%s" % (
            status, r["path"], str(r["actual"]), r["target"], r["tol"], r["colors"], r["size"]))
    print("SUMMARY: %d items, %s" % (len(results), "ALL PASS" if all_ok else "FAILED"))
    return 0 if all_ok else 1


if __name__ == "__main__":
    sys.exit(main())
