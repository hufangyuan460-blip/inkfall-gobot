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
import colorsys
import hashlib
import json
import math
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
    # V8.1 引魂灯：像素化到 56px 主角同款 texel 密度（52~58），暖琥珀高对比
    # 兜底：由现有 shrine-lamp-prop.png 亮灯半幅派生（不冒充 v2）；v2 到图后热替换覆写
    "props/shrine-lamp-fallback-lit.png": {
        "target": 56, "tol": 2, "luma_cap": 250, "desat": 0.04, "shadow": 0.10, "warm": True,
    },
    "props/shrine-lamp-v2.png": {
        "target": 56, "tol": 3, "luma_cap": 250, "desat": 0.05, "shadow": 0.10, "warm": True,
        "optional": True,
    },
    # ---- T-041 方案 A：第一章 5 类新机关道具（1:1 480×270 逻辑像素硬标尺） ----
    "props/mechanics/prop_bell_beam.png": {
        "target": 16, "tol": 2, "luma_cap": 182, "desat": 0.34, "shadow": 0.40,
    },
    "props/mechanics/prop_bell_small.png": {
        "target": 24, "tol": 2, "luma_cap": 188, "desat": 0.30, "shadow": 0.38,
    },
    "props/mechanics/prop_bell_mid.png": {
        "target": 29, "tol": 2, "luma_cap": 188, "desat": 0.30, "shadow": 0.38,
    },
    "props/mechanics/prop_bell_large.png": {
        "target": 34, "tol": 2, "luma_cap": 188, "desat": 0.30, "shadow": 0.38,
    },
    "props/mechanics/prop_hanging_lantern.png": {
        "target": 24, "tol": 2, "luma_cap": 220, "desat": 0.14, "shadow": 0.22, "warm": True,
    },
    "props/mechanics/prop_cracked_wall.png": {
        "target": 64, "tol": 2, "luma_cap": 186, "desat": 0.32, "shadow": 0.40,
    },
    "props/mechanics/prop_sluice_winch.png": {
        "target": 34, "tol": 2, "luma_cap": 184, "desat": 0.34, "shadow": 0.40,
    },
    "props/mechanics/prop_bridge_pillar.png": {
        "target": 64, "tol": 2, "luma_cap": 186, "desat": 0.32, "shadow": 0.40,
    },
    # ---- T-041 方案 A：10 种机制新怪（52~56px，对齐 main 普通小怪 55px 标尺） ----
    "enemies_ch1/enemy_fire_puppet.png": {
        "target": 54, "tol": 2, "luma_cap": 202, "desat": 0.26, "shadow": 0.36,
    },
    "enemies_ch1/enemy_chain_ferryman.png": {
        "target": 55, "tol": 2, "luma_cap": 194, "desat": 0.30, "shadow": 0.38,
    },
    "enemies_ch1/enemy_kite_child.png": {
        "target": 54, "tol": 2, "luma_cap": 196, "desat": 0.28, "shadow": 0.36,
    },
    "enemies_ch1/enemy_bamboo_spear_corpse.png": {
        "target": 56, "tol": 2, "luma_cap": 194, "desat": 0.30, "shadow": 0.38,
    },
    "enemies_ch1/enemy_lantern_mimic.png": {
        "target": 54, "tol": 2, "luma_cap": 198, "desat": 0.28, "shadow": 0.38,
    },
    "enemies_ch1/enemy_cinnabar_beetle.png": {
        "target": 52, "tol": 2, "luma_cap": 198, "desat": 0.22, "shadow": 0.36,
    },
    "enemies_ch1/enemy_weeping_scroll.png": {
        "target": 54, "tol": 2, "luma_cap": 196, "desat": 0.30, "shadow": 0.38,
    },
    "enemies_ch1/enemy_bronze_drummer.png": {
        "target": 55, "tol": 2, "luma_cap": 196, "desat": 0.28, "shadow": 0.38,
    },
    "enemies_ch1/enemy_drowned_oarsman.png": {
        "target": 56, "tol": 2, "luma_cap": 192, "desat": 0.32, "shadow": 0.40,
    },
    "enemies_ch1/enemy_forbidden_page_wraith.png": {
        "target": 55, "tol": 2, "luma_cap": 196, "desat": 0.28, "shadow": 0.38,
    },
    # ---- T-041 方案 A：4 名隐藏精英（68~74px，对齐 main 重甲精英 68px 标尺） ----
    "enemies_ch1/elite_faceless_bellringer.png": {
        "target": 72, "tol": 2, "luma_cap": 194, "desat": 0.28, "shadow": 0.38,
    },
    "enemies_ch1/elite_well_warden.png": {
        "target": 72, "tol": 2, "luma_cap": 192, "desat": 0.30, "shadow": 0.40,
    },
    "enemies_ch1/elite_marsh_helmsman.png": {
        "target": 70, "tol": 2, "luma_cap": 194, "desat": 0.28, "shadow": 0.38,
    },
    "enemies_ch1/elite_stele_deacon_ex.png": {
        "target": 74, "tol": 2, "luma_cap": 194, "desat": 0.28, "shadow": 0.38,
    },
    # ---- T-041 方案 A：5 件新绝世朱砂防具/饰品图标（32px 硬边像素） ----
    "ui/icons/gear/icon_cinnabar_cloud_cloak.png": {
        "target": 32, "tol": 2, "luma_cap": 208, "desat": 0.18, "shadow": 0.28,
    },
    "ui/icons/gear/icon_cinnabar_dragon_jade.png": {
        "target": 32, "tol": 2, "luma_cap": 212, "desat": 0.16, "shadow": 0.26,
    },
    "ui/icons/gear/icon_cinnabar_iron_greaves.png": {
        "target": 32, "tol": 2, "luma_cap": 204, "desat": 0.22, "shadow": 0.30,
    },
    "ui/icons/gear/icon_cinnabar_jade_crown.png": {
        "target": 32, "tol": 2, "luma_cap": 212, "desat": 0.16, "shadow": 0.26,
    },
    "ui/icons/gear/icon_cinnabar_wraps.png": {
        "target": 32, "tol": 2, "luma_cap": 212, "desat": 0.16, "shadow": 0.26,
    },
    # ---- T-041 方案 A：四级宝箱（24~28px 世界与图标同源）+ 赤印钥 ----
    "props/chests/chest_wood.png": {
        "target": 24, "tol": 2, "luma_cap": 192, "desat": 0.26, "shadow": 0.34,
    },
    "props/chests/chest_cyan.png": {
        "target": 24, "tol": 2, "luma_cap": 198, "desat": 0.22, "shadow": 0.32,
    },
    "props/chests/chest_amber.png": {
        "target": 25, "tol": 2, "luma_cap": 210, "desat": 0.16, "shadow": 0.26,
    },
    "props/chests/chest_vermilion.png": {
        "target": 28, "tol": 2, "luma_cap": 216, "desat": 0.12, "shadow": 0.22,
    },
    "ui/icons/key_cinnabar_seal_pixel.png": {
        "target": 24, "tol": 2, "luma_cap": 216, "desat": 0.12, "shadow": 0.22,
    },
}

# ---- V9.6 手持/背负武器统一像素化管线 ----
# 唯一来源：assets/sprites/ui/icons/gear/<背包 icon_path>（保留轮廓/标志色相），
# 旋转到统一水平朝向（握柄 -x / 尖端与武器头 +x）、NEAREST 硬缩放到 1:1 主角世界像素比例、
# 冷灰水墨色板量化（保留标志色相）+ 1px 深墨外描边 → assets/sprites/weapons_pixel/<weapon_id>_pixel.png
WEAPON_PIXEL_OUTLINE = (13, 16, 20)  # #0d1014 深墨外描边
WEAPON_PIXEL_BASE_COLORS = 23        # + 1 描边色 = ≤24 色（≤ PALETTE_COLORS 28）
WEAPON_PIXEL_SPECS = [
    # (weapon_id, source rel to assets/sprites, target long-axis px, tol, source diagonal->horizontal cw deg)
    ("wpn_ch1_nameless_sword", "ui/icons/gear/icon_iron_sword.png", 38, 1, 45),
    ("wpn_ch1_bamboo_blade", "ui/icons/gear/icon_bamboo_blade.png", 38, 1, 45),
    ("wpn_ch1_xuanmo_greatsword", "ui/icons/gear/icon_heavy_sword.png", 52, 1, 45),
    ("wpn_ch1_bridge_remnant", "ui/icons/gear/icon_bridge_remnant.png", 52, 1, 45),
    ("wpn_ch1_patrol_spear", "ui/icons/gear/weapon_sheet_r1_c3.png", 62, 1, 0, 205.0),
    ("wpn_ch1_halberd", "ui/icons/gear/weapon_sheet_r2_c1.png", 62, 1, 0, 205.0),
    ("wpn_ch1_warhammer", "ui/icons/gear/weapon_sheet_r2_c3.png", 42, 1, 0),
    ("wpn_v9_iron_greatsword", "ui/icons/gear/weapon_sheet_r1_c1.png", 52, 1, 0),
    ("wpn_v9_mountain_hammer", "ui/icons/gear/icon_hammer_mountain.png", 44, 1, 0),
    ("wpn_v9_iron_hammer", "ui/icons/gear/weapon_sheet_r2_c3.png", 42, 1, 0),
    ("wpn_v9_breaker_hammer", "ui/icons/gear/icon_hammer_breaker.png", 44, 1, 0),
    ("wpn_v9_crimson_hammer", "ui/icons/gear/icon_hammer_crimson.png", 44, 1, 0),
    ("wpn_v9_bamboo_dart", "ui/icons/gear/weapon_sheet_r2_c4.png", 20, 1, 0),
    ("wpn_v9_ink_dart", "ui/icons/gear/icon_dart_ink.png", 20, 1, 0),
    ("wpn_v9_frost_dart", "ui/icons/gear/icon_dart_frost.png", 20, 1, 0),
    ("wpn_v9_crimson_dart", "ui/icons/gear/icon_dart_crimson.png", 20, 1, 0),
    ("wpn_v9_crimson_sword", "ui/icons/gear/weapon_sheet_r1_c2.png", 38, 1, 0),
    ("wpn_v9_crimson_spear", "ui/icons/gear/weapon_sheet_r1_c4.png", 62, 1, 0, 205.0),
]

# ---- T-041 方案 A：3 张新子区 480×270 统一像素背景 + 5 把绝世朱砂武器像素化规范 ----
BG_DIR = ROOT / "assets" / "bg"
BG_PIXEL_TARGETS = [
    ("bg_broken_bell_corridor.png", {"luma_cap": 176.0, "desat": 0.28, "shadow": 0.34}),
    ("bg_dry_well_cavern.png", {"luma_cap": 168.0, "desat": 0.30, "shadow": 0.38}),
    ("bg_sunken_reed_marsh.png", {"luma_cap": 174.0, "desat": 0.26, "shadow": 0.34}),
]

CINNABAR_WEAPON_PIXEL_SPECS = [
    # (out_stem, source rel to assets/sprite_sources, target long-axis px, tol, src_grip_pivot, light_cap)
    ("cinnabar_sword", "weapons_cinnabar/weapon_cinnabar_sword.png", 38, 1, [16, 12], 188.0),
    ("cinnabar_spear", "weapons_cinnabar/weapon_cinnabar_spear.png", 62, 1, [70, 11], 205.0),
    ("cinnabar_greatsword", "weapons_cinnabar/weapon_cinnabar_greatsword.png", 52, 1, [24, 26], 188.0),
    ("cinnabar_hammer", "weapons_cinnabar/weapon_cinnabar_hammer.png", 44, 1, [37, 27], 188.0),
    ("cinnabar_dart", "weapons_cinnabar/weapon_cinnabar_dart.png", 20, 1, [10, 15], 188.0),
]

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


def _weapon_items_by_id() -> dict:
    """读取 data/items.json 用于强校验 _pixel.png 与背包图标/装备字段的一致性（只读）。"""
    path = ROOT / "data" / "items.json"
    if not path.exists():
        return {}
    try:
        doc = json.loads(path.read_text(encoding="utf-8"))
    except Exception:
        return {}
    out = {}
    for it in doc.get("items", []):
        if isinstance(it, dict) and str(it.get("slot", "")) == "weapon":
            out[str(it.get("id", ""))] = it
    return out


def _weapon_fit_max_exact(rgba: Image.Image, target_max: int) -> Image.Image:
    """裁剪透明边后以 NEAREST 硬缩放到 max(w,h) == target_max（迭代收紧边界）。"""
    work = binarize_alpha(rgba)
    for _ in range(6):
        bb = work.getchannel("A").getbbox()
        if bb is None:
            return work
        work = work.crop(bb)
        m = max(work.size)
        if m == target_max:
            break
        scale = float(target_max) / float(max(1, m))
        nw = max(1, int(round(work.width * scale)))
        nh = max(1, int(round(work.height * scale)))
        work = work.resize((nw, nh), Image.Resampling.NEAREST)
    work = binarize_alpha(work)
    bb = work.getchannel("A").getbbox()
    if bb is not None and bb != (0, 0, work.width, work.height):
        work = work.crop(bb)
    return work


def _weapon_map_color(rgb: tuple[int, int, int], light_cap: float = 172.0) -> tuple[int, int, int]:
    """冷灰水墨色板映射：低饱和金属/石质向冷墨灰收敛（对齐 56px 主角），保留高饱和标志色相。
    light_cap 默认 172 保持既有全武器输出字节级不变；V9.7 精修长枪传入 205 让枪尖冷钢亮脊可读。"""
    r, g, b = (float(v) for v in rgb)
    h, s, v = colorsys.rgb_to_hsv(r / 255.0, g / 255.0, b / 255.0)
    if s < 0.20:
        luma = 0.299 * r + 0.587 * g + 0.114 * b
        nl = max(20.0, min(float(light_cap), 18.0 + luma * 0.74))
        rr, gg, bb = nl * 0.93, nl * 1.00, nl * 1.08
    else:
        rr, gg, bb = colorsys.hsv_to_rgb(h, min(0.82, s * 0.78), min(0.80, v * 0.84))
        rr *= 255.0
        gg *= 255.0
        bb *= 255.0
    return (
        max(0, min(255, int(round(rr)))),
        max(0, min(255, int(round(gg)))),
        max(0, min(255, int(round(bb)))),
    )


def _weapon_quantize(rgba: Image.Image, max_colors: int, light_cap: float = 172.0) -> Image.Image:
    """硬边 alpha + 中位切分 ≤max_colors + 冷灰水墨映射（保留标志色相），确定性无抖动。"""
    w, h = rgba.size
    src = rgba.load()
    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    coords = []
    colors = []
    for y in range(h):
        for x in range(w):
            r, g, b, a = src[x, y]
            if a >= 128:
                coords.append((x, y))
                colors.append((int(r), int(g), int(b)))
    if not colors:
        return out
    k = max(1, min(max_colors, len(set(colors))))
    tmp = Image.new("RGB", (len(colors), 1))
    tmp.putdata(colors)
    q = tmp.quantize(colors=k, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE)
    qpx = q.load()
    pal = q.getpalette() or []
    mapped = {}
    for idx in range(max(1, len(pal) // 3)):
        c = (pal[idx * 3], pal[idx * 3 + 1], pal[idx * 3 + 2])
        mapped[idx] = _weapon_map_color(c, light_cap)
    op = out.load()
    for n, (x, y) in enumerate(coords):
        pi = qpx[n, 0]
        rr, gg, bb = mapped.get(pi, colors[n])
        op[x, y] = (rr, gg, bb, 255)
    return out


def _weapon_add_outline(rgba: Image.Image, outline_rgb: tuple[int, int, int]) -> Image.Image:
    """统一 1px 深墨 4 邻域像素外描边。"""
    w, h = rgba.size
    out = Image.new("RGBA", (w + 2, h + 2), (0, 0, 0, 0))
    out.alpha_composite(rgba, (1, 1))
    base = out.copy()
    bp = base.load()
    op = out.load()
    ow, oh = out.size
    for y in range(oh):
        for x in range(ow):
            if bp[x, y][3] >= 128:
                continue
            near = ((x > 0 and bp[x - 1, y][3] >= 128) or (x + 1 < ow and bp[x + 1, y][3] >= 128)
                    or (y > 0 and bp[x, y - 1][3] >= 128) or (y + 1 < oh and bp[x, y + 1][3] >= 128))
            if near:
                op[x, y] = (outline_rgb[0], outline_rgb[1], outline_rgb[2], 255)
    return out


def _weapon_render(src_path: Path, target: int, rotate_cw: int, light_cap: float = 172.0) -> Image.Image:
    """源背包图标 -> 统一水平朝向（握柄 -x / 尖端 +x）-> NEAREST 硬缩放 -> 色板量化 -> 1px 深墨描边。"""
    im = Image.open(src_path).convert("RGBA")
    im = binarize_alpha(im)
    bb = im.getchannel("A").getbbox()
    if bb is None:
        raise ValueError(f"empty alpha icon: {src_path}")
    im = im.crop(bb)
    if rotate_cw:
        im = im.rotate(-int(rotate_cw), expand=True, resample=Image.Resampling.NEAREST)
        im = binarize_alpha(im)
        bb2 = im.getchannel("A").getbbox()
        if bb2 is None:
            raise ValueError(f"empty alpha after rotate: {src_path}")
        im = im.crop(bb2)
    body = _weapon_fit_max_exact(im, max(4, int(target) - 2))
    quant = _weapon_quantize(body, WEAPON_PIXEL_BASE_COLORS, light_cap)
    return _weapon_add_outline(quant, WEAPON_PIXEL_OUTLINE)


def _weapon_map_grip_pivot(src_path: Path, grip_src: list, rotate_cw: int, final_img: Image.Image):
    """把 items.json 的背包 grip_pivot_px 经同一裁边/旋转/缩放映射到 _pixel.png 像素坐标，并吸附到最近实心像素。"""
    im = Image.open(src_path).convert("RGBA")
    im = binarize_alpha(im)
    bb = im.getchannel("A").getbbox()
    if bb is None:
        return None
    crop = im.crop(bb)
    gx = int(round(float(grip_src[0]) - bb[0]))
    gy = int(round(float(grip_src[1]) - bb[1]))
    marker = Image.new("L", crop.size, 0)
    for dy in range(-2, 3):
        for dx in range(-2, 3):
            x = gx + dx
            y = gy + dy
            if 0 <= x < crop.width and 0 <= y < crop.height:
                marker.putpixel((x, y), 255)
    if rotate_cw:
        crop = binarize_alpha(crop.rotate(-int(rotate_cw), expand=True, resample=Image.Resampling.NEAREST))
        bb2 = crop.getchannel("A").getbbox()
        if bb2 is None:
            return None
        crop = crop.crop(bb2)
        marker = marker.rotate(-int(rotate_cw), expand=True, resample=Image.Resampling.NEAREST).crop(bb2)
    bb3 = crop.getchannel("A").getbbox()
    if bb3 is not None and bb3 != (0, 0, crop.width, crop.height):
        crop = crop.crop(bb3)
        marker = marker.crop(bb3)
    mw, mh = crop.size
    mp = marker.load()
    sx = 0.0
    sy = 0.0
    cnt = 0
    for y in range(mh):
        for x in range(mw):
            if mp[x, y] >= 128:
                sx += float(x)
                sy += float(y)
                cnt += 1
    if cnt <= 0:
        return None
    mx = sx / float(cnt)
    my = sy / float(cnt)
    bw = final_img.width - 2
    bh = final_img.height - 2
    fx = float(bw) / float(max(1, mw))
    fy = float(bh) / float(max(1, mh))
    bx = int(round(1.0 + mx * fx))
    by = int(round(1.0 + my * fy))
    fp = final_img.load()
    for rad in range(0, 5):
        for dy in range(-rad, rad + 1):
            for dx in range(-rad, rad + 1):
                if max(abs(dx), abs(dy)) != rad:
                    continue
                x = bx + dx
                y = by + dy
                if 0 <= x < final_img.width and 0 <= y < final_img.height and fp[x, y][3] >= 255:
                    return (x, y)
    return None


def _weapon_outline_ok(im: Image.Image, outline_rgb: tuple[int, int, int]) -> bool:
    """校验硬边 alpha + 轮廓边界 1px 全为深墨描边色。"""
    w, h = im.size
    px = im.load()
    outline_found = 0
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a not in (0, 255):
                return False
            if a == 0:
                continue
            edge = x == 0 or y == 0 or x == w - 1 or y == h - 1
            if not edge:
                edge = (px[x - 1, y][3] == 0 or px[x + 1, y][3] == 0
                        or px[x, y - 1][3] == 0 or px[x, y + 1][3] == 0)
            if edge:
                if (r, g, b) != outline_rgb:
                    return False
                outline_found += 1
    return outline_found > 0


def process_weapon_pixel(wid: str, source_rel: str, target: int, tol: int, rotate_cw: int, write: bool, light_cap: float = 172.0) -> dict:
    rel = f"weapons_pixel/{wid}_pixel.png"
    runtime = SPRITES / rel
    src_path = SPRITES / source_rel
    items_map = _weapon_items_by_id()
    item = items_map.get(wid, {})
    expected_icon = "res://assets/sprites/" + source_rel
    expected_pixel = "res://assets/sprites/" + rel
    reasons = []
    rendered = None
    if not src_path.exists():
        reasons.append(f"missing_source:{source_rel}")
    else:
        try:
            rendered = _weapon_render(src_path, target, rotate_cw, light_cap)
        except Exception as exc:
            reasons.append(f"render_error:{exc}")
    if write and rendered is not None:
        runtime.parent.mkdir(parents=True, exist_ok=True)
        rendered.save(runtime, format="PNG", optimize=False)
    pivot_expected = None
    if rendered is not None:
        grip_src = item.get("grip_pivot_px", None)
        if isinstance(grip_src, list) and len(grip_src) >= 2:
            pivot_expected = _weapon_map_grip_pivot(src_path, grip_src, rotate_cw, rendered)
    if not runtime.exists():
        return {
            "path": rel, "size": "-", "actual": "missing", "target": target, "tol": tol,
            "ok": False, "colors": 0, "reason": ",".join(reasons) or "missing_runtime",
            "pivot": pivot_expected,
        }
    im = Image.open(runtime).convert("RGBA")
    bb = im.getchannel("A").getbbox()
    actual = max(im.size) if bb is not None else 0
    opaque_colors = set()
    px = im.load()
    alpha_ok = True
    for y in range(im.height):
        for x in range(im.width):
            r, g, b, a = px[x, y]
            if a not in (0, 255):
                alpha_ok = False
            if a == 255:
                opaque_colors.add((r, g, b))
    color_count = len(opaque_colors)
    ok = abs(int(actual) - int(target)) <= int(tol)
    if color_count > PALETTE_COLORS:
        ok = False
        reasons.append(f"colors>{PALETTE_COLORS}:{color_count}")
    if not alpha_ok:
        ok = False
        reasons.append("non_hard_alpha")
    if not _weapon_outline_ok(im, WEAPON_PIXEL_OUTLINE):
        ok = False
        reasons.append("outline_invalid")
    # 确定性同源校验：_pixel.png 必须与源图标重新渲染的结果像素级一致
    if rendered is not None and (rendered.size != im.size or rendered.mode != im.mode or rendered.tobytes() != im.tobytes()):
        ok = False
        reasons.append("not_derived_from_source")
    # items.json 唯一来源字段 + 握点校验
    if str(item.get("icon_path", "")) != expected_icon:
        ok = False
        reasons.append("items_icon_path_mismatch")
    if str(item.get("pixel_sprite_path", "")) != expected_pixel:
        ok = False
        reasons.append("items_pixel_sprite_path_mismatch")
    if str(item.get("mount_sprite_path", "")) != expected_pixel:
        ok = False
        reasons.append("items_mount_sprite_path_mismatch")
    item_pivot = item.get("pixel_grip_pivot_px", None)
    if pivot_expected is None:
        ok = False
        reasons.append("pivot_unmapped")
    elif not (isinstance(item_pivot, list) and len(item_pivot) >= 2
              and int(round(float(item_pivot[0]))) == pivot_expected[0]
              and int(round(float(item_pivot[1]))) == pivot_expected[1]):
        ok = False
        reasons.append(f"pivot_mismatch:expect{pivot_expected}")
    elif not (0 <= pivot_expected[0] < im.width and 0 <= pivot_expected[1] < im.height
              and px[pivot_expected[0], pivot_expected[1]][3] == 255):
        ok = False
        reasons.append("pivot_not_opaque")
    return {
        "path": rel, "size": im.size, "actual": actual, "target": target, "tol": tol,
        "ok": ok, "colors": color_count,
        "reason": ",".join(reasons), "pivot": pivot_expected,
    }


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


# ---- V9.7 纸娃娃同网格层贴图（8 行动画 × 4 列 128×128 → 512×1024；硬边 alpha ≤28 色） ----
PAPERDOLL_ANIMS = [("idle", 4), ("run", 4), ("jump", 1), ("fall", 1), ("attack1", 4), ("attack2", 4), ("hurt", 1), ("death", 1)]
PAPERDOLL_CELL = 128
PAPERDOLL_COLS = 4
PAPERDOLL_ROWS = 8


def process_paperdoll_asset(name: str, expected: Image.Image | None, write: bool) -> dict:
    rel = f"paperdoll/{name}.png"
    runtime = SPRITES / rel
    reasons = []
    if write and expected is not None:
        runtime.parent.mkdir(parents=True, exist_ok=True)
        expected.save(runtime, format="PNG", optimize=False)
    if not runtime.exists():
        return {"path": rel, "size": "-", "actual": "missing", "target": "512x1024", "tol": 0,
                "ok": False, "colors": 0, "reason": "missing_runtime"}
    im = Image.open(runtime).convert("RGBA")
    ok = True
    if im.size != (PAPERDOLL_CELL * PAPERDOLL_COLS, PAPERDOLL_CELL * PAPERDOLL_ROWS):
        ok = False
        reasons.append(f"size:{im.size}")
    px = im.load()
    hard_alpha = True
    colors = set()
    for y in range(im.height):
        for x in range(im.width):
            r, g, b, a = px[x, y]
            if a not in (0, 255):
                hard_alpha = False
            if a == 255:
                colors.add((r, g, b))
    if not hard_alpha:
        ok = False
        reasons.append("non_hard_alpha")
    if len(colors) > PALETTE_COLORS:
        ok = False
        reasons.append(f"colors>{PALETTE_COLORS}:{len(colors)}")
    # 8 行动画 × 帧占用须与主角帧表一致（非空格数 > 0）
    for row, (anim, count) in enumerate(PAPERDOLL_ANIMS):
        for col in range(PAPERDOLL_COLS):
            cell = im.crop((col * PAPERDOLL_CELL, row * PAPERDOLL_CELL, (col + 1) * PAPERDOLL_CELL, (row + 1) * PAPERDOLL_CELL))
            has_px = cell.getchannel("A").getbbox() is not None
            if col < count and not has_px:
                ok = False
                reasons.append(f"empty_frame:{anim}:{col}")
            if col >= count and has_px:
                ok = False
                reasons.append(f"unexpected_frame:{anim}:{col}")
    if expected is not None and (expected.size != im.size or expected.tobytes() != im.tobytes()):
        ok = False
        reasons.append("not_derived_from_source")
    return {"path": rel, "size": im.size, "actual": im.size, "target": "512x1024", "tol": 0,
            "ok": ok, "colors": len(colors), "reason": ",".join(reasons)}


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


def process_bg_pixel(filename: str, cfg: dict, write: bool) -> dict:
    """将 3 张新子区背景压至 480×270 统一像素网格与 ≤28 色冷墨色板（无模糊/无拼贴）。"""
    rel = f"bg/{filename}"
    src_path = SOURCES / "bg" / filename
    runtime = BG_DIR / filename
    reasons = []
    if write:
        if not src_path.exists():
            return {"path": rel, "size": "-", "actual": "missing_source", "target": "480x270", "tol": 0, "ok": False, "colors": 0, "reason": "missing_source"}
        im = Image.open(src_path).convert("RGB")
        # 先 BOX 像素平均缩至 480×270（清晰边缘且无高频杂点），再中位切分 ≤28 色冷墨量化
        scaled = im.resize((480, 270), Image.Resampling.BOX).convert("RGBA")
        final_rgba = quantize_and_tint(
            scaled,
            PALETTE_COLORS,
            float(cfg.get("luma_cap", 174.0)),
            float(cfg.get("desat", 0.28)),
            float(cfg.get("shadow", 0.36)),
            False,
        )
        runtime.parent.mkdir(parents=True, exist_ok=True)
        final_rgba.convert("RGB").save(runtime, format="PNG", optimize=False)
    if not runtime.exists():
        return {"path": rel, "size": "-", "actual": "missing", "target": "480x270", "tol": 0, "ok": False, "colors": 0, "reason": "missing_runtime"}
    im = Image.open(runtime).convert("RGB")
    cols = im.getcolors(maxcolors=65536) or []
    color_count = len(cols)
    ok = (im.size == (480, 270)) and (color_count <= PALETTE_COLORS)
    if im.size != (480, 270):
        reasons.append(f"size:{im.size}")
    if color_count > PALETTE_COLORS:
        reasons.append(f"colors>{PALETTE_COLORS}:{color_count}")
    return {"path": rel, "size": im.size, "actual": f"{im.width}x{im.height}", "target": "480x270", "tol": 0, "ok": ok, "colors": color_count, "reason": ",".join(reasons)}


def process_cinnabar_weapon_pixel(stem: str, source_rel: str, target: int, tol: int, grip_src: list, light_cap: float, write: bool) -> dict:
    """将 5 把绝世朱砂武器压至与 main 原武器完全一致的 480×270 像素长度、1px 深墨描边、≤28 色与实心 grip_pivot_px。"""
    rel = f"weapons_pixel/{stem}_pixel.png"
    runtime = SPRITES / rel
    src_path = SOURCES / source_rel
    reasons = []
    rendered = None
    pivot_expected = None
    if not src_path.exists():
        reasons.append(f"missing_source:{source_rel}")
    else:
        try:
            rendered = _weapon_render(src_path, target, 0, light_cap)
            pivot_expected = _weapon_map_grip_pivot(src_path, grip_src, 0, rendered)
        except Exception as exc:
            reasons.append(f"render_error:{exc}")
    if write and rendered is not None:
        runtime.parent.mkdir(parents=True, exist_ok=True)
        rendered.save(runtime, format="PNG", optimize=False)
    if not runtime.exists():
        return {"path": rel, "size": "-", "actual": "missing", "target": target, "tol": tol, "ok": False, "colors": 0, "reason": ",".join(reasons) or "missing_runtime", "pivot": pivot_expected}
    im = Image.open(runtime).convert("RGBA")
    bb = im.getchannel("A").getbbox()
    actual = max(im.size) if bb is not None else 0
    px = im.load()
    opaque_colors = set()
    alpha_ok = True
    for y in range(im.height):
        for x in range(im.width):
            r, g, b, a = px[x, y]
            if a not in (0, 255):
                alpha_ok = False
            if a == 255:
                opaque_colors.add((r, g, b))
    color_count = len(opaque_colors)
    ok = abs(int(actual) - int(target)) <= int(tol)
    if color_count > PALETTE_COLORS:
        ok = False
        reasons.append(f"colors>{PALETTE_COLORS}:{color_count}")
    if not alpha_ok:
        ok = False
        reasons.append("non_hard_alpha")
    if not _weapon_outline_ok(im, WEAPON_PIXEL_OUTLINE):
        ok = False
        reasons.append("outline_invalid")
    if rendered is not None and (rendered.size != im.size or rendered.mode != im.mode or rendered.tobytes() != im.tobytes()):
        ok = False
        reasons.append("not_derived_from_source")
    if pivot_expected is None or not (0 <= pivot_expected[0] < im.width and 0 <= pivot_expected[1] < im.height and px[pivot_expected[0], pivot_expected[1]][3] == 255):
        ok = False
        reasons.append("pivot_not_opaque")
    return {"path": rel, "size": im.size, "actual": actual, "target": target, "tol": tol, "ok": ok, "colors": color_count, "reason": ",".join(reasons), "pivot": pivot_expected}


def main() -> int:
    ap = argparse.ArgumentParser(description="Normalize Inkfall character/enemy/prop pixel art")
    ap.add_argument("--check", action="store_true", help="only verify runtime PNG heights/colors, do not write")
    args = ap.parse_args()
    write = not args.check

    results = []
    for rel, cfg in SINGLE_TARGETS.items():
        results.append(process_single(rel, cfg, write))
    results.append(process_mojia(write))
    for bg_name, bg_cfg in BG_PIXEL_TARGETS:
        results.append(process_bg_pixel(bg_name, bg_cfg, write))
    for spec in WEAPON_PIXEL_SPECS:
        wid, source_rel, target, tol, rotate_cw = spec[:5]
        light_cap = float(spec[5]) if len(spec) > 5 else 172.0
        results.append(process_weapon_pixel(wid, source_rel, target, tol, rotate_cw, write, light_cap))
    for cspec in CINNABAR_WEAPON_PIXEL_SPECS:
        stem, csrc, ctgt, ctol, cgrip, clcap = cspec
        results.append(process_cinnabar_weapon_pixel(stem, csrc, ctgt, ctol, cgrip, clcap, write))
    # V9.7 纸娃娃同网格分层资源（由 tools/gen_paperdoll_assets.py 从主角母版确定性派生）
    try:
        sys.path.insert(0, str(ROOT / "tools"))
        import gen_paperdoll_assets as pd_gen
        pd_frames = pd_gen.load_frames()
        results.append(process_paperdoll_asset("base_body", pd_gen.build_base_sheet(pd_frames), write))
        for item_id in pd_gen.PALETTES.keys():
            results.append(process_paperdoll_asset(item_id, pd_gen.build_for_item(item_id, pd_frames), write))
    except Exception as exc:
        results.append({"path": "paperdoll/*", "size": "-", "actual": "error", "target": "512x1024", "tol": 0,
                        "ok": False, "colors": 0, "reason": f"paperdoll_error:{exc}"})

    print("== Inkfall V7.1 pixel normalize %s ==" % ("CHECK" if args.check else "RUN"))
    all_ok = True
    for r in results:
        status = "PASS" if r["ok"] else "FAIL"
        if r.get("skipped"):
            status = "PASS"
        if not r["ok"]:
            all_ok = False
        extra = ""
        if r.get("pivot") is not None:
            extra += " pivot=%s" % (str(r["pivot"]),)
        if not r["ok"] and r.get("reason"):
            extra += " reason=%s" % str(r["reason"])
        print("[%s] %-52s actual=%-10s target=%s±%s colors=%d size=%s%s" % (
            status, r["path"], str(r["actual"]), r["target"], r["tol"], r["colors"], r["size"], extra))
    print("SUMMARY: %d items, %s" % (len(results), "ALL PASS" if all_ok else "FAILED"))
    return 0 if all_ok else 1


if __name__ == "__main__":
    sys.exit(main())
