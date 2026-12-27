"""Inkfall native pixel patterns.
Weapons remain in 1:1 gameplay grid (matching f8aeabe geometry & mount contracts).
Paperdoll garments run on the 2x 256x256 hero grid (112px standing hero, foot y=222):
- 3 core showcase outfits use authentic hand-drawn layers extracted from hero_3_outfits_sheet.jpg
  with per-frame skeleton tracking, affine torso/head alignment, cloth trail flow, and silhouette hugging.
- Remaining 6 garments are slimmed, clean 2x silhouettes (no wide spiky pauldrons, no louvered bars,
  no boxy crowns, no stiff triangular capes, #161b22 deep-ink outlines, distinct mask IoU < 0.85).
"""
from __future__ import annotations

import json
import math
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
HERO_T042_DIR = ROOT / "assets" / "sprite_sources" / "hero_t042"
LAYER_SRC_DIR = HERO_T042_DIR / "extracted_layers"
POSES_JSON = HERO_T042_DIR / "hero_poses_2x.json"
GAP_DIR = ROOT / "assets" / "sprite_sources" / "t043_gap"

# T-043 Batch3：6 件原程序衣装改用架构师 P0 补绘母版（128×128 透明硬边）驱动 2× 纸娃娃层。
# (母版文件, 目标像素宽高, 槽位, 贴身裁剪膨胀半径)
P0_GARMENT_SPECS = {
    'arm_ch1_grey_shirt': ('armor_old_grey_robe.png', (46, 62), 'armor', 3),
    'arm_ch1_night_vest': ('armor_night_vest.png', (40, 46), 'armor', 2),
    'arm_ch1_old_guard_armor': ('armor_old_guard.png', (48, 44), 'armor', 3),
    'boot_ch1_ink_treads': ('boots_ink_treads.png', (42, 42), 'boots', 3),
    'head_ch1_cloth_band': ('head_cloth_band.png', (40, 22), 'head', 3),
    'clk_ch1_tattered_cloak': ('cape_tattered_cloak.png', (40, 56), 'cloak', 4),
}

# T-044: Grey-robe torso-fitted projection promoted to all remaining armors.
# Each fitted armor keeps its own silhouette/profile and source art; grey_shirt stays the approved reference
# (routed through _fit_grey_robe untouched). All coordinates are in the 256x256 hero grid / canonical torso strip.
TORSO_FIT_SPECS = {
    # Approved sample (T-043 / 64c5399): kept bit-identical via _fit_grey_robe.
    'arm_ch1_grey_shirt': {
        'source': 'approved_master', 'width': 39, 'height': 64, 'top': -11, 'waist_row': 35,
        'below_slope': 0.9, 'neck_dx': 2.0, 'drift': 0.13,
        'profile_rows': [0, 8, 18, 31, 36, 46, 63], 'profile_half': [5, 13, 10, 8, 9, 10, 13],
        'body_dilate': 0, 'skin_margin': 1, 'shade': 1.0, 'approved': True,
    },
    'arm_ch1_night_vest': {
        # Keep the crossed lapels and sash between the moving sleeves.
        'source': 'p0_master', 'width': 40, 'height': 46, 'top': -8, 'waist_row': 31,
        'below_slope': 1.3, 'neck_dx': 1.5, 'drift': 0.15,
        'profile_rows': [0, 7, 14, 24, 31, 41, 45], 'profile_half': [5, 12, 11, 9, 8, 10, 7],
        'body_dilate': 0, 'skin_margin': 1, 'shade': 1.0, 'approved': False,
    },
    'arm_ch1_old_guard_armor': {
        # Leave room for the shoulder caps, taper before the upper arms swing forward.
        'source': 'p0_master', 'width': 48, 'height': 44, 'top': -7, 'waist_row': 34,
        'below_slope': 1.2, 'neck_dx': 1.0, 'drift': 0.1,
        'profile_rows': [0, 6, 10, 16, 25, 34, 39, 43], 'profile_half': [7, 19, 18, 13, 12, 10, 12, 9],
        'body_dilate': 0, 'skin_margin': 1, 'shade': 1.0, 'approved': False,
    },
    'arm_ch1_stop_raincoat': {
        'source': 'extracted', 'width': 44, 'height': 30, 'top': -4, 'waist_row': 27,
        'below_slope': 1.0, 'neck_dx': 0.0, 'drift': 0.0,
        'profile_rows': [0, 29], 'profile_half': [24, 24],
        'body_dilate': 5, 'skin_margin': 1, 'shade': 0.0, 'approved': False,
    },
    'arm_ch1_ink_heavy_armor': {
        'source': 'extracted', 'width': 42, 'height': 42, 'top': -6, 'waist_row': 29,
        'below_slope': 1.0, 'neck_dx': 0.0, 'drift': 0.0,
        'profile_rows': [0, 41], 'profile_half': [23, 23],
        'body_dilate': 2, 'skin_margin': 1, 'shade': 0.0, 'approved': False,
    },
    'arm_ch1_cinnabar_wraps': {
        'source': 'extracted', 'width': 40, 'height': 75, 'top': -6, 'waist_row': 29,
        'below_slope': 1.0, 'neck_dx': 0.0, 'drift': 0.0,
        'profile_rows': [0, 74], 'profile_half': [22, 22],
        'body_dilate': 2, 'skin_margin': 1, 'shade': 0.0, 'approved': False,
    },
}

INK, DARK, BLUE, IRON, STEEL, SILVER = '#0d1014', '#202630', '#404b51', '#637381', '#91a3ad', '#bdcdd4'
OUTLINE_2X = '#161b22'
OUTLINE_2X_RGB = (22, 27, 34)
BROWN, GOLD, HONEY = '#583936', '#aa7446', '#d4ad70'
JADE, ICE, RED, ROSE = '#478c83', '#7cb7bc', '#ae443b', '#d47a5c'
BONE, MOSS, VIOLET = '#d7caaa', '#939957', '#907296'

# Grip in source pixels, offset from the animated shoulder, signed rotation in Godot.
MOUNTS = {
    'sword': ((9, 8), (7, 3), 133),
    'greatsword': ((11, 10), (6, 4), 135),
    'hammer': ((11, 12), (9, 3), 128),
    'spear': ((32, 7), (-2, 10), -45),
    'ranged_dart': ((4, 10), (-7, 17), 131),
}

ANIM_SPEC_2X = [
    ("idle", "Idle.png", 4),
    ("run", "Run.png", 6),
    ("jump", "Jump.png", 1),
    ("fall", "Fall.png", 1),
    ("attack1", "Attack1.png", 4),
    ("attack2", "Attack2.png", 4),
    ("hurt", "TakeHit.png", 1),
    ("death", "Death.png", 2),
    ("parry", "Parry.png", 1),
]


def outline(im, color=INK):
    mask = im.getchannel('A')
    rim = Image.new('RGBA', im.size, color)
    rim.putalpha(mask.filter(ImageFilter.MaxFilter(3)))
    rim.alpha_composite(im)
    return rim


def outline4(im: Image.Image, rgb: tuple[int, int, int] = OUTLINE_2X_RGB) -> Image.Image:
    """Crisp 1px 4-neighborhood ink outline for 2x garments."""
    arr = np.array(im, dtype=np.uint8)
    m = arr[..., 3] >= 128
    p = np.pad(m, 1, mode='constant', constant_values=False)
    dil = m | p[:-2, 1:-1] | p[2:, 1:-1] | p[1:-1, :-2] | p[1:-1, 2:]
    rim = dil & (~m)
    out = arr.copy()
    out[rim, 0] = rgb[0]
    out[rim, 1] = rgb[1]
    out[rim, 2] = rgb[2]
    out[rim, 3] = 255
    return Image.fromarray(out, mode='RGBA')


def weapon(item):
    name = item['id'].split('_', 2)[2]
    kind = item['weapon_type']
    gx, y = MOUNTS[kind][0]
    w = dict(sword=42, greatsword=54, hammer=46, spear=68, ranged_dart=22)[kind]
    im = Image.new('RGBA', (w, y * 2 + 1))
    d = ImageDraw.Draw(im)

    def line(color, *points, width=1):
        d.line([(x, y + v) for x, v in zip(points[::2], points[1::2])], color, width)

    def face(color, *points):
        d.polygon([(x, y + v) for x, v in zip(points[::2], points[1::2])], color)

    def stud(x, v, r, c):
        d.ellipse((x - r, y + v - r, x + r, y + v + r), c)
        d.point((x, y + v - r + 1), BONE)

    if kind == 'spear':
        accent = dict(patrol_spear=JADE, halberd="#bc913d", crimson_spear=RED,
                      reed_spear=MOSS, ferry_spear=ICE)[name]
        line(IRON if name == 'ferry_spear' else BLUE, 1, 0, 60, 0)
        line(IRON, 12, 0, 45, 0)
        line(STEEL, 6, 0, 9, 0)
        line(STEEL, 1, 0, 4, 0)
        for x in [5, 26, 28, 30, 32, 34, 36, 50, 51]:
            line(accent, x, 0, x, 0)
        if name == 'patrol_spear':
            face(JADE, 43, 4, 47, 1, 45, -1, 50, -2, 52, 0, 50, 2, 47, 2)
            line(BLUE, 46, 2, 50, 0)
            line(IRON, 50, -1, 52, -1, 52, 1, 50, 1, 50, -1)
            line('#799797', 51, -1, 51, 1)
            for x, r in enumerate((1, 2, 3, 3, 3, 3, 2, 2, 2, 1, 1, 1, 0, 0), 53):
                line(BLUE, x, -r, x, r)
                if r:
                    line(IRON, x, -r, x, -1)
                    line(STEEL if x > 53 else IRON, x, r, x, r)
            line(SILVER, 54, 0, 64, 0)
            line(BONE, 65, 0, 66, 0)
            line(ICE, 55, 2, 60, 1)
        elif name == 'halberd':
            face(BLUE, 50, 0, 55, -3, 60, -4, 57, -2, 54, 0, 56, 3, 60, 4, 55, 4)
            line(IRON, 52, -1, 56, -4, 61, -5)
            line(IRON, 53, 1, 55, 4, 60, 5)
            face(IRON, 55, -1, 59, -2, 66, 0, 59, 2, 55, 1)
            line(SILVER, 55, 0, 66, 0)
            line(STEEL, 56, 1, 60, 2)
            line(accent, 45, 3, 51, 0, 46, -2, width=2)
        elif name == 'crimson_spear':
            face(IRON, 52, 0, 57, -2, 62, -2, 59, 0, 62, 2, 57, 2)
            face(IRON, 56, -2, 61, -1, 66, 0, 61, 1, 56, 2)
            line(SILVER, 54, 0, 66, 0)
            line(accent, 42, -4, 48, -3, 53, 0, 49, 3, 44, 4, width=2)
            line(accent, 46, 0, 51, 0)
        elif name == 'reed_spear':
            for x in range(7, 48, 7):
                line(MOSS, x, -1, x, 1)
            face(MOSS, 47, 0, 54, -3, 66, 0, 55, 2)
            line(BONE, 49, 0, 65, 0)
            line(IRON, 55, 1, 62, 1)
            line(MOSS, 48, -1, 43, -4, 37, -5, 42, -3, 48, -1)
        else:
            face(IRON, 48, 0, 55, -1, 57, -4, 59, -2, 66, 0, 57, 2, 52, 5, 54, 1)
            line(SILVER, 49, 0, 65, 0)
            line(STEEL, 55, -1, 61, -1)
            line(ICE, 52, 5, 57, 1, 61, 1)
            line(ICE, 48, 0, 44, 3, 40, 3, 42, 1, 46, 1)
        return outline(im)

    accent = {
        'nameless_sword': GOLD, 'bamboo_blade': MOSS, 'frost_sword': ICE, 'xuanmo_sword': JADE,
        'xuanmo_greatsword': JADE, 'stone_greatsword': HONEY, 'iron_greatsword': IRON,
        'bell_greatsword': GOLD, 'warhammer': HONEY, 'mountain_hammer': GOLD,
        'iron_hammer': ICE, 'breaker_hammer': JADE, 'bell_hammer': GOLD,
        'bamboo_dart': MOSS, 'ink_dart': JADE, 'frost_dart': ICE, 'shadow_dart': VIOLET
    }.get(name, RED)
    guard = gx + 4
    line(BLUE, 1, 0, guard + 2, 0, width=3)
    line(IRON, 2, -1, guard, -1)
    for x in range(4, guard, 3):
        line(accent, x, 1, x + 1, -1)
    if kind in ('sword', 'greatsword', 'hammer'):
        line(DARK, 1, 0, 6, 0)
        line(accent, 2, -1, 2, 1)
        line(STEEL, 1, -1, 1, 1)
        line(accent, 5, -1, 5, 1)
        if kind == 'hammer':
            line(IRON, 2, -2, 3, -2, 3, 2, 2, 2)
            line(ICE if name == 'iron_hammer' else HONEY, 2, -1, 2, 0)
        elif kind == 'greatsword':
            stud(3, 0, 2, accent)
            stud(3, 0, 1, DARK)
        else:
            line(accent, 3, -1, 3, -3, 6, -5)
            line(accent, 4, -2, 6, -3)
    else:
        stud(3, 0, 2, accent)
    if kind in ('sword', 'greatsword'):
        profiles = {
            'nameless_sword': (13, -2, 32, -2, 35, -1, 40, 0, 35, 1, 31, 2, 13, 2),
            'bamboo_blade': (13, 0, 31, -1, 40, -4, 37, 0, 28, 2, 13, 2),
            'frost_sword': (13, -2, 17, -3, 20, -1, 29, -1, 33, -2, 40, 0, 32, 3, 29, 1, 19, 1, 16, 3, 13, 2),
            'xuanmo_sword': (13, -1, 20, -2, 25, 0, 33, -1, 40, -4, 35, 1, 24, 3, 18, 1, 13, 2),
            'crimson_sword': (13, -2, 22, -2, 27, -4, 25, -1, 35, -1, 40, 1, 28, 2, 20, 2, 16, 4, 13, 2),
            'iron_greatsword': (15, -3, 45, -3, 52, 2, 47, 3, 15, 3),
            'xuanmo_greatsword': (15, -3, 21, -5, 24, -3, 40, -3, 45, -5, 52, 0, 43, 5, 22, 5, 15, 3),
            'stone_greatsword': (15, -2, 19, -6, 48, -6, 52, -3, 52, 5, 39, 5, 36, 3, 35, 5, 18, 5),
            'bridge_remnant': (15, -4, 24, -4, 29, -2, 31, -4, 48, -4, 44, 0, 52, -1, 47, 4, 26, 4, 22, 6, 15, 4),
            'bell_greatsword': (15, -1, 25, -2, 33, -4, 42, -7, 47, -6, 52, 0, 46, 6, 36, 5, 30, 3, 15, 2),
        }
        face(BLUE, *profiles[name])
        for x in range(guard + 1, w - 1):
            ys = [v for v in range(-y, y + 1) if im.getpixel((x, y + v))[3]]
            if not ys:
                continue
            lo, hi = min(ys), max(ys)
            line(IRON, x, lo, x, lo)
            if hi - lo >= 4:
                line(STEEL, x, hi - 1, x, hi - 1)
            line(SILVER if name != 'bamboo_blade' else HONEY, x, hi, x, hi)
        if name == 'bamboo_blade':
            for x in (18, 24, 30):
                line(MOSS, x, 0, x + 1, 1)
            line(MOSS, 10, 0, 6, 4, 1, 5, 6, 2)
            line(STEEL, 15, -1, 30, 0, 36, -1)
        elif name == 'nameless_sword':
            for x, (lo, hi) in enumerate([(2, 2)] * 3 + [(1, 2)] * 2 + [(1, 1)] * 2 + [(0, 1)] * 2 + [(0, 0)] * 2, 30):
                line((0, 0, 0, 0), x, -2, x, 2)
                line(BLUE, x, -lo, x, hi)
                line(SILVER, x, hi, x, hi)
            line(IRON, 14, -1, 36, -1)
            line(STEEL, 15, 0, 37, 0)
            line(DARK, 15, 1, 34, 1)
            line(GOLD, 13, -4, 13, 4)
            line(HONEY, 14, 0, 16, 0)
        elif name == 'frost_sword':
            line(ICE, 14, 0, 33, 0, 40, 0)
            line(ICE, 9, -6, 14, -3, 15, 0, 13, 4, 9, 6)
        elif name in ('xuanmo_sword', 'xuanmo_greatsword'):
            line(JADE, guard - 4, -6, guard, 0, guard + 5, 5, width=2)
            if kind == 'sword':
                line(STEEL, 27, 0, 35, -1, 40, -4)
            line(JADE, guard + 2, 0, guard + 7, 0, guard + 10, 1, guard + 15, 1)
            stud(guard + 6, 0, 2, JADE)
            if kind == 'greatsword':
                line(DARK, 27, 0, 39, 0, 44, -2, width=2)
                line(ICE, 28, 0, 38, 0)
        elif name == 'stone_greatsword':
            for x in [22, 29, 41]:
                line(DARK, x, -5, x + 2, -3, x, -1, x + 3, 1)
            line(GOLD, 22, 2, 31, 2)
            line(BROWN, 16, -6, 16, 5, width=3)
        elif name == 'bridge_remnant':
            line(RED, 6, 1, 4, 6, 1, 8, 5, 7, 8, 1)
            line(RED, 17, -2, 30, 1, 35, -2, 34, 0, 43, 1)
            face(ROSE, 11, -7, 18, -3, 15, 0, 18, 4, 12, 7, 14, 2, 14, -2)
        elif name == 'bell_greatsword':
            for x, r in ((27, 1), (36, 2), (44, 3)):
                stud(x, 0, r, GOLD)
                stud(x, 0, r - 1, DARK)
            line(GOLD, 15, -4, 19, -2, 19, 2, 15, 4)
        elif name == 'crimson_sword':
            line(RED, 1, 6, 6, 4, 9, 0)
            line(STEEL, 28, -1, 36, 0, 40, 1)
            line(RED, 15, 0, 23, -1, 20, 1, 29, 0)
            face(RED, 10, -5, 17, -3, 13, 0, 16, 4, 19, 5, 12, 4)
        else:
            radius = 4 if kind == 'sword' else 7
            line(accent, guard, -radius, guard, radius, width=2)
            line(STEEL, guard - 1, -radius, guard - 1, radius)
            if kind == 'greatsword':
                line(DARK, 17, -1, 40, -1)
                for x in (20, 23, 26):
                    line(IRON, x, -2, x + 1, 0)
        stud(guard, 0, 1, accent)
    elif kind == 'hammer':
        line(BLUE if name == 'iron_hammer' else BROWN, 12, 0, 40, 0, width=3)
        line(IRON, 12, -1, 40, -1)
        line(accent, 13, -1, 13, 1, width=2)
        line(accent, 28, -2, 28, 2, width=2)
        heads = {
            'warhammer': (29, -6, 32, -9, 42, -9, 44, -6, 42, -3, 42, 3, 44, 6, 42, 9, 32, 9, 29, 6, 32, 2, 32, -2),
            'mountain_hammer': (30, -4, 33, -6, 42, -6, 44, -4, 44, 3, 41, 5, 30, 5),
            'iron_hammer': (34, -10, 39, -10, 39, -6, 42, -4, 42, 4, 44, 5, 44, 9, 30, 9, 30, 5, 33, 4, 33, -4, 35, -6),
            'breaker_hammer': (30, -1, 34, -5, 42, -10, 40, -4, 38, -2, 44, 1, 42, 7, 37, 9, 29, 6, 32, 1),
            'crimson_hammer': (28, -5, 33, -11, 37, -7, 42, -10, 44, -7, 40, -3, 42, 1, 44, 8, 39, 7, 35, 11, 29, 8, 32, 4, 30, 1),
            'bell_hammer': (29, 0, 30, -5, 35, -8, 40, -6, 40, -9, 42, -9, 44, -5, 44, 10, 42, 10, 42, 7, 35, 8, 30, 5),
        }
        shape = heads[name]
        face(BLUE, *shape)
        line(STEEL, *shape, shape[0], shape[1])
        if name == 'bell_hammer':
            for x in (34, 39, 42):
                line(GOLD, x, -6, x, 6, width=2)
            for v in (-4, 0, 4):
                stud(37, v, 1, HONEY)
        elif name == 'mountain_hammer':
            line(GOLD, 32, 2, 35, -2, 37, 1, 40, -4, 43, 2)
            line(IRON, 31, 3, 42, 3)
        elif name == 'iron_hammer':
            for v in (-8, 5, 8):
                line(SILVER, 35 if v < 0 else 31, v, 38 if v < 0 else 43, v)
            line(DARK, 36, -5, 36, 4, width=2)
        elif name == 'breaker_hammer':
            line(ICE, 31, 5, 37, 2, 41, 5, width=2)
            line(JADE, 34, 5, 38, 6, 41, 5)
            line(JADE, 29, -2, 24, -5, 18, -4, 24, -3)
        else:
            for v in (-1, 1):
                line(accent, 32, 6 * v, 37, 4 * v, 41, 6 * v, width=2)
                line(SILVER, 34, 8 * v, 40, 8 * v)
            stud(37, 0, 3, accent)
            stud(37, 0, 1, DARK)
            if name == 'crimson_hammer':
                line(RED, 30, 0, 26, 5, 20, 7, 23, 5, 24, 3, 28, 0, width=2)
                line(RED, 31, -4, 39, 3, 37, 0, 41, -2)
        long_haft = Image.new('RGBA', (54, im.height))
        long_haft.paste(im.crop((0, 0, 16, im.height)))
        long_haft.paste(im.crop((15, 0, 16, im.height)).resize((8, im.height), 0), (16, 0))
        long_haft.paste(im.crop((16, 0, 46, im.height)), (24, 0))
        im = long_haft
    else:
        if name == 'bamboo_dart':
            face(MOSS, 1, -4, 8, -1, 14, -2, 20, 0, 13, 2, 8, 1, 1, 4, 3, 0)
            line(BONE, 8, 0, 20, 0)
        elif name == 'shadow_dart':
            for v in (-5, 0, 5):
                face(VIOLET, 5, 0, 13, v - 2, 20, v, 13, v + 1)
                line(STEEL, 6, 0, 19, v)
        elif name == 'ink_dart':
            face(BLUE, 1, -3, 9, -4, 13, 0, 9, 5, 1, 3)
            for v in (-5, -2, 2):
                line(JADE, 9, v + 2, 18, v, width=2)
                line(SILVER, 14, v + 1, 20, v)
            line(ICE, 7, -4, 7, 4)
        elif name == 'frost_dart':
            face(BLUE, 3, 0, 10, -8, 17, -6, 19, 0, 16, 4, 9, 2)
            face(ICE, 9, -7, 10, -9, 14, -7, 17, -8, 18, -4, 20, 0, 16, 4, 15, 1, 16, -3, 13, -5)
            for x, v in [(10, -8), (16, -6), (19, 0), (16, 4)]:
                line(SILVER, 5, 0, x, v)
            line(JADE, 5, 1, 4, 4, 1, 6)
        elif name == 'crimson_dart':
            for v in range(-8, 9, 4):
                tip = 20 - abs(v) // 2
                face(accent, 3, 0, tip - 3, v - 1, tip, v, tip - 4, min(9, v + 2))
                line(ROSE, 6, 0, tip, v)
            line(RED, 4, 1, 2, 6, 6, 8, 5, 5, 3, 4, width=2)
            line(GOLD, 9, -3, 11, 0, 9, 3)
        else:
            raise ValueError(name)
        stud(4, 0, 1, accent)
    return outline(im)


# ==================== 2x (256x256) Paperdoll Poses & Extracted Layers ====================
_POSES_CACHE: list[tuple[str, int, dict]] | None = None
_LAYER_CACHE: dict[str, Image.Image] = {}


def _load_poses_2x() -> list[tuple[str, int, dict]]:
    global _POSES_CACHE
    if _POSES_CACHE is None:
        doc = json.loads(POSES_JSON.read_text(encoding='utf-8'))
        flat: list[tuple[str, int, dict]] = []
        for anim, _fn, count in ANIM_SPEC_2X:
            plist = doc[anim]
            for i in range(count):
                flat.append((anim, i, plist[i]))
        _POSES_CACHE = flat
    return _POSES_CACHE


def get_poses_2x() -> list[tuple]:
    """Compatibility helper returning flat tuples:
    (hx, hy, nx, ny, wx, wy, lkx, lky, lax, lay, ltx, lty, rkx, rky, rax, ray, rtx, rty) for all 24 frames.
    """
    out = []
    for _anim, _fi, lm in _load_poses_2x():
        hx, hy = lm['head']
        nx, ny = lm['neck']
        wx, wy = lm['waist']
        l_leg, r_leg = lm['legs']
        out.append((
            int(round(hx)), int(round(hy)),
            int(round(nx)), int(round(ny)),
            int(round(wx)), int(round(wy)),
            *(int(round(v)) for v in l_leg),
            *(int(round(v)) for v in r_leg),
        ))
    return out


# Export POSES lazily / directly for build_equipment.py verify_seams
POSES = get_poses_2x() if POSES_JSON.exists() else []

EXTRACTED_LAYERS_MAP = {
    'head_ch1_bamboo_hat': 'outfit0_bamboo_hat.png',
    'arm_ch1_stop_raincoat': 'outfit0_stop_raincoat.png',
    'boot_ch1_cloth_wraps': 'outfit0_cloth_wraps.png',
    'head_ch1_ink_crown': 'outfit1_ink_crown.png',
    'arm_ch1_ink_heavy_armor': 'outfit1_ink_heavy_armor.png',
    'clk_ch1_ink_cloak': 'outfit1_ink_cloak.png',
    'boot_ch1_iron_greaves': 'outfit1_iron_greaves.png',
    'head_ch1_jade_crown': 'outfit2_jade_crown.png',
    'arm_ch1_cinnabar_wraps': 'outfit2_cinnabar_wraps.png',
    'clk_ch1_cloud_cloak': 'outfit2_cloud_cloak.png',
    'boot_ch1_cinnabar_greaves': 'outfit2_cinnabar_greaves.png',
}


def _get_extracted(item_id: str) -> Image.Image:
    if item_id not in _LAYER_CACHE:
        fn = EXTRACTED_LAYERS_MAP[item_id]
        _LAYER_CACHE[item_id] = Image.open(LAYER_SRC_DIR / fn).convert('RGBA')
    return _LAYER_CACHE[item_id]


def _dilate_bool(mask: np.ndarray, iters: int = 1) -> np.ndarray:
    out = mask.copy()
    for _ in range(iters):
        p = np.pad(out, 1, mode='constant', constant_values=False)
        out = (
            out | p[:-2, 1:-1] | p[2:, 1:-1] | p[1:-1, :-2] | p[1:-1, 2:]
            | p[:-2, :-2] | p[:-2, 2:] | p[2:, :-2] | p[2:, 2:]
        )
    return out


def _skin_mask(body_arr: np.ndarray) -> np.ndarray:
    fg = body_arr[..., 3] >= 128
    r, g, b = body_arr[..., 0].astype(int), body_arr[..., 1].astype(int), body_arr[..., 2].astype(int)
    return fg & (r > 130) & (g > 72) & (r > g + 12) & (g > b + 8) & (b < 160)


def _affine_warp_nearest(
    src: Image.Image,
    src_pivot: tuple[float, float],
    dst_pivot: tuple[float, float],
    angle_rad: float = 0.0,
    sx: float = 1.0,
    sy: float = 1.0,
    shear_x: float = 0.0,
) -> Image.Image:
    """Deterministic NEAREST affine warp (no blur, exact palette preservation).
    Maps src point (u, v) -> dst point (x, y):
      du, dv = u - px, v - py
      du1 = sx * du + shear_x * dv
      dv1 = sy * dv
      x = dx + cos*du1 - sin*dv1
      y = dy + sin*du1 + cos*dv1
    PIL AFFINE takes inverse mapping (x, y) -> (u, v).
    """
    px, py = src_pivot
    dx, dy = dst_pivot
    c, s = math.cos(angle_rad), math.sin(angle_rad)
    # Forward linear matrix M = R * [[sx, shear_x], [0, sy]]
    m00 = c * sx
    m01 = c * shear_x - s * sy
    m10 = s * sx
    m11 = s * shear_x + c * sy
    det = m00 * m11 - m01 * m10
    if abs(det) < 1e-6:
        return Image.new('RGBA', src.size, (0, 0, 0, 0))
    inv00 = m11 / det
    inv01 = -m01 / det
    inv10 = -m10 / det
    inv11 = m00 / det
    tx = px - (inv00 * dx + inv01 * dy)
    ty = py - (inv10 * dx + inv11 * dy)
    return src.transform(
        src.size,
        Image.Transform.AFFINE,
        (inv00, inv01, tx, inv10, inv11, ty),
        resample=Image.Resampling.NEAREST,
    )


def _warp_cloak_dynamic(src: Image.Image, nx0: float, ny0: float, nx: float, ny: float, anim: str, fi: int) -> Image.Image:
    """Flowing row-wise cloth warp for extracted capes across all 24 frames."""
    if anim == 'death' and fi == 1:
        # Fallen on back: cape spreads softly under the hero near ground y<=222
        warped = _affine_warp_nearest(src, (nx0, ny0), (nx + 4, ny + 4), angle_rad=math.radians(-78), sx=0.85, sy=0.72)
        arr = np.array(warped)
        arr[223:, :, :] = 0
        return Image.fromarray(arr, mode='RGBA')

    src_arr = np.array(src)
    H, W = src_arr.shape[:2]
    out = np.zeros_like(src_arr)
    # Motion parameters
    if anim == 'idle':
        trail = 0.0
        sy = 1.0
        wave_amp = 1.2
        phase = fi * math.pi * 0.5
    elif anim == 'run':
        trail = 0.42 + 0.05 * math.sin(fi * math.pi / 3.0)
        sy = 0.84
        wave_amp = 2.6
        phase = fi * math.pi / 3.0
    elif anim == 'jump':
        trail = 0.28
        sy = 1.06
        wave_amp = 2.0
        phase = 0.4
    elif anim == 'fall':
        trail = 0.48
        sy = 0.72
        wave_amp = 2.5
        phase = 1.2
    elif anim in ('attack1', 'attack2'):
        trail = [0.12, 0.36, 0.44, 0.20][fi % 4]
        sy = [0.96, 0.90, 0.88, 0.95][fi % 4]
        wave_amp = 2.2
        phase = fi * 0.9
    elif anim == 'parry':
        trail = 0.16
        sy = 0.94
        wave_amp = 1.0
        phase = 0.3
    elif anim == 'hurt':
        trail = -0.14
        sy = 0.96
        wave_amp = 1.5
        phase = 0.8
    else:  # death[0] kneel
        trail = 0.10
        sy = 0.78
        wave_amp = 0.5
        phase = 0.0

    ys, xs = np.where(src_arr[..., 3] >= 128)
    if len(xs) == 0:
        return Image.fromarray(out, mode='RGBA')
    dy_src = ys.astype(np.float32) - ny0
    dx_src = xs.astype(np.float32) - nx0
    t_down = np.maximum(0.0, dy_src)
    wave = wave_amp * np.sin(t_down * 0.11 + phase) * np.minimum(1.0, t_down / 24.0)
    dst_x = np.round(nx + dx_src - trail * t_down + wave).astype(np.int32)
    dst_y = np.round(ny + dy_src * sy).astype(np.int32)
    valid = (dst_x >= 0) & (dst_x < W) & (dst_y >= 0) & (dst_y < min(H, 223))
    out[dst_y[valid], dst_x[valid]] = src_arr[ys[valid], xs[valid]]
    # Fill tiny 1px horizontal gaps caused by discrete shear
    m = out[..., 3] >= 128
    left_m = np.pad(m[:, :-1], ((0, 0), (1, 0)), constant_values=False)
    right_m = np.pad(m[:, 1:], ((0, 0), (0, 1)), constant_values=False)
    gap = (~m) & left_m & right_m
    if np.any(gap):
        gy, gx = np.where(gap)
        out[gy, gx] = out[gy, np.maximum(0, gx - 1)]
    return Image.fromarray(out, mode='RGBA')


def _draw_boots_2x(name: str, body: Image.Image, lm: dict, anim: str, fi: int) -> Image.Image:
    """2x sleek fitted shin greaves / cloth wraps / cloud treads following exact leg bones."""
    # On upright idle frames, use the authentic extracted boots directly for the 3 core outfits!
    extracted_boot_ids = {
        'cloth_wraps': 'boot_ch1_cloth_wraps',
        'iron_greaves': 'boot_ch1_iron_greaves',
        'cinnabar_greaves': 'boot_ch1_cinnabar_greaves',
    }
    if anim == 'idle' and name in extracted_boot_ids:
        src = _get_extracted(extracted_boot_ids[name]).copy()
        arr = np.array(src)
        legs = lm['legs']
        if name == 'cloth_wraps':
            # Shorter ankle-wrap boots (exposed below hem, clearly shorter silhouette than full greaves)
            arr[:206, :, :] = 0
            src = Image.fromarray(arr, mode='RGBA')
            d_b = ImageDraw.Draw(src)
            for leg in legs:
                _kx, _ky, ax, _ay, _tx, _ty = [int(round(v)) for v in leg]
                d_b.line([(ax - 4, 207), (ax - 7, 211)], fill='#5c5044', width=2)
                d_b.line([(ax - 4, 207), (ax - 7, 211)], fill='#7a6a58', width=1)
            return src
        if name == 'iron_greaves':
            # Authentic extracted sleek dark-iron shin greaves (cleanly tucked under coat hem, zero pasted knee-ovals!)
            arr[:199, :, :] = 0
            return Image.fromarray(arr, mode='RGBA')
        # cinnabar_greaves: authentic extracted dark-iron + gold-trim greaves tucked under hem + sleek outer heel/ankle spur-trim
        arr[:198, :, :] = 0
        src = Image.fromarray(arr, mode='RGBA')
        d_b = ImageDraw.Draw(src)
        for leg in legs:
            _kx, _ky, ax, ay, _tx, _ty = [int(round(v)) for v in leg]
            # Subtle dark-gold rear ankle guard + crimson tie strictly below coat hem (y=206..216)
            d_b.polygon([(ax - 5, ay - 7), (ax - 9, ay - 4), (ax - 9, ay), (ax - 4, ay - 2)], fill='#8c302b')
            d_b.line([(ax - 5, ay - 7), (ax - 9, ay - 4), (ax - 5, ay - 1)], fill='#c89e52', width=1)
        return outline4(src)

    # Dynamic frames (or ink_treads on all frames): draw crisp 2x fitted boots directly on leg bones
    im = Image.new('RGBA', body.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    legs = lm['legs']
    for leg in legs:
        kx, ky, ax, ay, tx, ty = [float(v) for v in leg]
        ty = min(221.0, ty)
        ay = min(219.0, ay)

        def pt(t: float, side: float = 0.0) -> tuple[int, int]:
            return int(round(ax + (kx - ax) * t + side)), int(round(min(221.0, ay + (ky - ay) * t)))

        # Foot base
        d.line([pt(0.15), (int(round(tx)), int(round(ty)))], fill='#262b30', width=6)
        d.line([pt(0.20, 0), (int(round(tx - 1)), int(round(ty - 1)))], fill='#4a443d', width=3)

        if name == 'cloth_wraps':
            # Slim wrapped dark-brown cloth bindings
            d.line([pt(0.95), pt(0.05)], fill='#3b352f', width=7)
            d.line([pt(0.92, 1), pt(0.10, 1)], fill='#5c5044', width=3)
            for t in (0.20, 0.38, 0.56, 0.74, 0.90):
                d.line([pt(t, -3), pt(t + 0.06, 3)], fill='#7a6a58', width=1)
        elif name == 'ink_treads':
            # Sleek upturned cloud-step boots with jade-teal cuff and light cloud curl
            d.line([pt(0.85), pt(0.05)], fill='#2a333c', width=7)
            d.line([pt(0.82, 1), pt(0.15, 1)], fill='#465662', width=3)
            # Jade-teal ankle/calf cuff wing
            d.polygon([pt(0.82, -4), pt(1.06, -5), pt(0.96, 3), pt(0.68, 3)], fill=JADE)
            d.line([pt(0.86, -3), pt(1.00, -4), pt(0.90, 2)], fill=ICE, width=1)
            # Upturned cloud toe trim
            d.line([pt(0.18, 1), (int(round(tx + 1)), int(round(ty - 2))), (int(round(tx + 3)), int(round(ty - 5)))], fill=ICE, width=2)
        elif name == 'iron_greaves':
            # Fitted dark-iron shin plate matching hero_3_outfits_sheet center
            d.line([pt(0.98), pt(0.08)], fill='#363f48', width=8)
            d.line([pt(0.94, 1), pt(0.12, 1)], fill='#5d6b78', width=4)
            d.line([pt(0.90, 2), pt(0.16, 2)], fill='#8fa0ad', width=1)
            # Subtle knee rim
            d.line([pt(0.95, -4), pt(0.95, 4)], fill='#8fa0ad', width=2)
            d.line([pt(0.08), (int(round(tx)), int(round(ty - 1)))], fill='#4a443d', width=3)
        else:  # cinnabar_greaves
            # Dark-iron greave with crisp dark-gold vertical ridge & top knee trim (matching outfit 3)
            d.line([pt(0.98), pt(0.08)], fill='#2a2c32', width=8)
            d.line([pt(0.94, 1), pt(0.14, 1)], fill='#464a52', width=4)
            # Gold trim rim at knee & shin center + crimson strap
            d.line([pt(0.96, -4), pt(1.04, 0), pt(0.96, 4)], fill='#c89e52', width=2)
            d.line([pt(0.94, 1), pt(0.14, 1)], fill='#c89e52', width=1)
            d.line([pt(0.55, -3), pt(0.55, 3)], fill='#8c302b', width=1)
            d.line([pt(0.10), (int(round(tx)), int(round(ty - 1)))], fill='#52483f', width=3)

    # T-043 Batch3：脚底基准 y=222 —— 先裁实体至 y<=221 再描 1px 外描边（描边落 y=222，与既有纸娃娃层一致）
    arr_pre = np.array(im)
    arr_pre[222:, :, :] = 0
    im = Image.fromarray(arr_pre, mode='RGBA')
    im = outline4(im)
    # Clip cleanly to near body silhouette (prevent clipping past foot baseline y=222)
    arr = np.array(im)
    body_fg = np.array(body)[..., 3] >= 128
    allow = _dilate_bool(body_fg, 3)
    arr[~allow] = (0, 0, 0, 0)
    arr[223:, :, :] = 0
    return Image.fromarray(arr, mode='RGBA')


def _draw_slim_head_2x(name: str, body: Image.Image, lm: dict, anim: str, fi: int) -> Image.Image:
    """Refined 2x slim cloth headband (head_ch1_cloth_band) — zero blocky clutter."""
    hx, hy = lm['head']
    im = Image.new('RGBA', body.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    # Head tilt
    trail = 6 if anim == 'run' else (3 if anim in ('attack1', 'attack2') else 0)
    wave = [0, -1, 1, 0][fi % 4]
    # Narrow headband wrapping across upper forehead + two graceful trailing cloth tails behind topknot
    band_pts = [
        (hx - 6, hy + 4), (hx + 6, hy + 5), (hx + 8, hy + 8),
        (hx - 6, hy + 8), (hx - 9, hy + 6),
    ]
    d.polygon(band_pts, fill='#3b4a54')
    d.line([(hx - 5, hy + 5), (hx + 7, hy + 6)], fill='#8fa3ad', width=1)
    # Crimson knot on side of headband
    d.rectangle((hx - 8, hy + 5, hx - 6, hy + 7), fill=RED)
    # Two slender flowing ribbon tails behind head
    tail1 = [
        (hx - 8, hy + 6),
        (hx - 16 - trail, hy + 10 + wave),
        (hx - 24 - trail * 1.4, hy + 12 + wave * 2),
        (hx - 22 - trail * 1.4, hy + 15 + wave * 2),
        (hx - 14 - trail, hy + 12 + wave),
        (hx - 7, hy + 8),
    ]
    tail2 = [
        (hx - 7, hy + 7),
        (hx - 14 - trail * 0.8, hy + 15 - wave),
        (hx - 20 - trail * 1.1, hy + 20 - wave),
        (hx - 17 - trail * 1.1, hy + 21 - wave),
        (hx - 12 - trail * 0.8, hy + 16 - wave),
        (hx - 6, hy + 9),
    ]
    d.polygon(tail1, fill='#4e616e')
    d.line(tail1[:3], fill='#b8c7ce', width=1)
    d.polygon(tail2, fill='#2f3b44')
    if anim == 'death' and fi == 1:
        im = _affine_warp_nearest(im, (hx, hy + 6), (hx - 2, hy + 4), angle_rad=math.radians(-78))
    im = outline4(im)
    # Protect face skin
    body_arr = np.array(body)
    arr = np.array(im)
    arr[_skin_mask(body_arr)] = (0, 0, 0, 0)
    return Image.fromarray(arr, mode='RGBA')


def _draw_slim_cloak_2x(name: str, body: Image.Image, lm: dict, anim: str, fi: int) -> Image.Image:
    """Refined 2x slim tattered scarf-cape (clk_ch1_tattered_cloak) — soft, narrow, never cardboard triangle."""
    nx, ny = lm['neck']
    im = Image.new('RGBA', body.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    speed = 1.0 if anim in ('run', 'fall') else (0.6 if anim in ('jump', 'attack1', 'attack2') else 0.0)
    sway = [0.0, -1.5, -2.5, -1.0][fi % 4]

    def pt(x: float, y: float) -> tuple[int, int]:
        px = nx + x - y * (0.24 + 0.34 * speed) + sway * (y / 38.0)
        py = ny + y * (1.0 - 0.24 * speed)
        return int(round(px)), int(round(min(221.0, py)))

    # Soft multi-tatter slender ink scarf/shawl draping down behind back (narrow & organic)
    outer = [
        pt(-2, 0), pt(-10, 2), pt(-14, 14), pt(-22, 26), pt(-30, 36),
        pt(-24, 38), pt(-27, 46), pt(-18, 42), pt(-19, 52), pt(-11, 44),
        pt(-8, 49), pt(-3, 36), pt(-1, 16),
    ]
    mid = [
        pt(-5, 3), pt(-12, 16), pt(-20, 28), pt(-26, 36), pt(-19, 36), pt(-13, 24),
    ]
    fold = [
        pt(-3, 6), pt(-9, 22), pt(-14, 36), pt(-10, 34), pt(-6, 18),
    ]
    d.polygon(outer, fill='#2b343d')
    d.polygon(mid, fill='#45525d')
    d.polygon(fold, fill='#1d242b')
    # Subtle tattered crimson thread accent along shoulder edge
    d.line([pt(-8, 4), pt(-15, 16), pt(-22, 26)], fill='#8e3b35', width=1)
    if anim == 'death' and fi == 1:
        im = _affine_warp_nearest(im, (nx, ny), (nx + 4, ny + 4), angle_rad=math.radians(-78), sx=0.8, sy=0.7)
    im = outline4(im)
    arr = np.array(im)
    arr[223:, :, :] = 0
    return Image.fromarray(arr, mode='RGBA')


def _draw_slim_armor_2x(name: str, body: Image.Image, lm: dict, anim: str, fi: int) -> Image.Image:
    """Refined 2x slim armors (grey_shirt / night_vest / old_guard_armor) matching slender hero skeleton.
    Zero wide spiky pauldrons, zero louvered horizontal strips, clean 2-3 tone shading + #161b22 outline.
    """
    nx, ny = lm['neck']
    wx, wy = lm['waist']
    im = Image.new('RGBA', body.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(im)

    spine_dy = max(12.0, wy - ny)

    def seam_pts(coords: list[float]) -> list[tuple[int, int]]:
        pts = []
        for x, y in zip(coords[::2], coords[1::2]):
            # y is relative to waist (negative = up toward neck, positive = down toward hem)
            t = max(0.0, min(1.15, -y / max(12.0, spine_dy)))
            px = wx + x + (nx - wx) * t
            py = wy + y
            pts.append((int(round(px)), int(round(py))))
        return pts

    def poly(c, coords):
        d.polygon(seam_pts(coords), fill=c)

    def line(c, coords, w=2):
        d.line(seam_pts(coords), fill=c, width=w)

    if name == 'grey_shirt':
        # 旧观灰衫：清瘦青灰麻布交领道袍，素雅干净 3 色块，零杂点
        poly('#4a565e', [-12, -27, -5, -29, 3, -19, 10, -26, 11, -12, 7, -1, 13, 24, 5, 31, -1, 10, -9, 32, -17, 28, -9, 2, -12, -12])
        poly('#677680', [-10, -25, -5, -27, 2, -18, -3, -9, -9, -15])
        poly('#323b42', [2, -16, 9, -23, 9, -8, 3, -2, -4, 4, -8, 25, -13, 24, -6, 3])
        # Crisp cross-collar lapel & simple cloth sash
        line('#8fa0aa', [-5, -28, 3, -18, 9, -25], 2)
        line('#2a3138', [4, -18, -5, -1, -10, 20], 2)
        poly('#5c463b', [-9, -3, 8, -4, 9, 1, -10, 1])
        line('#c8a878', [-4, -2, 5, -2], 1)

    elif name == 'night_vest':
        # 巡夜短褐：紧身玄紫夜行无袖劲装马甲 + 朱砂暗扣束腰（明显短款修身剪影，与长袍 IoU 差异极大）
        poly('#2b2636', [-10, -27, -4, -28, 3, -18, 9, -27, 11, -18, 9, 2, 2, 7, -9, 5, -10, -10])
        poly('#473c57', [-9, -26, -4, -27, 2, -18, -2, -10, -8, -14])
        # Sleek high standing lapel + diagonal silver-grey clasp seams
        line('#7b6c8e', [-9, -25, -3, -29, 3, -21, 9, -26], 2)
        line('#6a7682', [5, -18, -5, -6, -8, 3], 2)
        # Fitted crimson night sash with short angled flap
        poly('#8e3330', [-9, -2, 9, -2, 8, 3, -11, 4, -15, 13, -18, 11, -12, 2])
        line('#c96a54', [-8, -1, 8, -1], 1)
        for j in range(3):
            line('#c8a45c', [2, -15 + j * 4, 6, -16 + j * 4], 1)

    elif name == 'old_guard_armor':
        # 守山旧铠：清瘦革甲肩护 + 贴身古铜鳞片胸甲 + 简洁单层膝裙（绝无宽尖肩甲、绝无百叶窗横条）
        # Dark leather under-cuirass
        poly('#4a3830', [-12, -26, -3, -24, 4, -19, 11, -26, 12, -14, 9, 1, -10, 2, -12, -12])
        # Contoured bronze-iron chest plate (smooth 2-panel breastplate, NO horizontal louvers)
        poly('#63544a', [-9, -22, -2, -20, 7, -23, 8, -7, 1, -4, -8, -6])
        poly('#857464', [-7, -21, -2, -19, 5, -21, 5, -13, -6, -13])
        line('#b59c72', [-8, -21, -1, -19, 7, -22], 2)
        # Fitted compact rounded leather-bronze shoulder caps (hugging the slim shoulders!)
        poly('#3e464d', [-16, -22, -11, -27, -5, -25, -6, -15, -14, -14])
        line('#9e8558', [-15, -22, -10, -26, -6, -24], 2)
        poly('#3e464d', [7, -25, 13, -26, 16, -19, 13, -13, 8, -14])
        line('#9e8558', [8, -24, 13, -25, 15, -19], 1)
        # Waist belt + clean tapered tasset plates (left & right hip guards)
        poly('#5c4132', [-10, -3, 10, -3, 10, 2, -10, 2])
        poly('#b59356', [-2, -3, 3, -3, 3, 2, -2, 2])
        poly('#4e3c33', [-10, 2, -2, 2, -3, 18, -11, 21, -14, 15])
        line('#9e8558', [-10, 17, -4, 17], 1)
        poly('#4e3c33', [2, 2, 10, 2, 12, 16, 6, 20, 2, 17])
        line('#9e8558', [3, 16, 10, 16], 1)
    else:
        raise ValueError(f"Unknown slim armor: {name}")

    if anim == 'death' and fi == 1:
        im = _affine_warp_nearest(im, (wx, wy), (wx, wy), angle_rad=math.radians(-82))

    im = outline4(im)
    # Protect face & hands + clip tightly to body silhouette
    body_arr = np.array(body)
    body_fg = body_arr[..., 3] >= 128
    skin = _skin_mask(body_arr)
    allow = _dilate_bool(body_fg, 3) & (~_dilate_bool(skin, 1))
    arr = np.array(im)
    arr[~allow] = (0, 0, 0, 0)
    return Image.fromarray(arr, mode='RGBA')


_P0_MASTER_CACHE: dict[str, tuple[np.ndarray, np.ndarray]] = {}
_P0_IDLE0_CACHE: dict[str, Image.Image] = {}
_P0_IDLE0_BODY: Image.Image | None = None
_TORSO_FIT_SOURCE_CACHE: dict[str, np.ndarray] = {}


def _load_p0_master(item_id: str) -> tuple[np.ndarray, np.ndarray]:
    """读取 P0 补绘母版（128×128 透明硬边）→ 裁 bbox → (rgb float, alpha float)。"""
    if item_id not in _P0_MASTER_CACHE:
        fn = P0_GARMENT_SPECS[item_id][0]
        im = Image.open(GAP_DIR / fn).convert('RGBA')
        arr = np.array(im).astype(np.float32)
        rgb = arr[..., :3]
        a = (arr[..., 3] >= 128).astype(np.float32)
        rgb *= a[..., None]
        ys, xs = np.where(a > 0)
        _P0_MASTER_CACHE[item_id] = (
            rgb[ys.min():ys.max() + 1, xs.min():xs.max() + 1].copy(),
            a[ys.min():ys.max() + 1, xs.min():xs.max() + 1].copy(),
        )
    return _P0_MASTER_CACHE[item_id]


def _p0_idle0_body() -> Image.Image:
    global _P0_IDLE0_BODY
    if _P0_IDLE0_BODY is None:
        sheet = Image.open(ROOT / 'assets' / 'sprites' / 'player_cn' / 'Idle.png').convert('RGBA')
        cell = sheet.crop((0, 0, 256, 256))
        alpha = cell.getchannel('A').point(lambda v: 255 if v >= 128 else 0)
        r, g, b, _ = cell.split()
        _P0_IDLE0_BODY = Image.merge('RGBA', (r, g, b, alpha))
    return _P0_IDLE0_BODY


def _p0_idle0_layer(item_id: str) -> Image.Image:
    """P0 母版 → 256×256 同网格 idle[0] 层（未量化，供 24 帧变形/裁剪）。"""
    if item_id in _P0_IDLE0_CACHE:
        return _P0_IDLE0_CACHE[item_id]
    from build_refined_hero_2x import box_downsample_premul
    _fn, (tw, th), slot, dr = P0_GARMENT_SPECS[item_id]
    rgb, a = _load_p0_master(item_id)
    b = box_downsample_premul(rgb, a, tw, th)
    lm = _load_poses_2x()[0][2]
    nx, ny = lm['neck']
    hx, hy = lm['head']
    if slot == 'armor':
        x = int(round(nx - tw / 2))
        y = int(round(ny - 4))
    elif slot == 'boots':
        x = int(round(nx - tw / 2))
        y = 183
    elif slot == 'head':
        x = int(round(hx - tw / 2))
        y = int(round(hy - 10))
    else:
        x = int(round(nx - 36))
        y = int(round(ny - 2))
    canvas = Image.new('RGBA', (256, 256), (0, 0, 0, 0))
    canvas.alpha_composite(b, (x, y))
    arr = np.array(canvas)
    body_arr = np.array(_p0_idle0_body())
    body_fg = body_arr[..., 3] >= 128
    skin = _skin_mask(body_arr)
    allow = _dilate_bool(body_fg, dr) & (~_dilate_bool(skin, 1))
    if slot == 'cloak':
        allow = _dilate_bool(body_fg, dr)
    arr[~allow] = 0
    if slot == 'head':
        YY = np.arange(256)[:, None]
        arr[skin & (YY >= hy + 6)] = 0
    arr[222:, :, :] = 0
    out = Image.fromarray(arr, mode='RGBA')
    _P0_IDLE0_CACHE[item_id] = out
    return out


def _load_torso_fit_source(item_id: str) -> np.ndarray:
    """Load the canonical art strip source for a torso-fitted armor (cached RGBA uint8)."""
    if item_id not in _TORSO_FIT_SOURCE_CACHE:
        spec = TORSO_FIT_SPECS[item_id]
        if spec['source'] == 'p0_master':
            from build_refined_hero_2x import box_downsample_premul
            rgb, alpha = _load_p0_master(item_id)
            tw, th = P0_GARMENT_SPECS[item_id][1]
            if (tw, th) != (spec['width'], spec['height']):
                raise ValueError(f'torso fit spec size mismatch for {item_id}')
            arr = np.asarray(box_downsample_premul(rgb, alpha, tw, th))
        elif spec['source'] == 'extracted':
            arr = np.asarray(_get_extracted(item_id))
        else:
            raise ValueError(f'unsupported torso fit source {spec["source"]}')
        _TORSO_FIT_SOURCE_CACHE[item_id] = arr.copy()
    return _TORSO_FIT_SOURCE_CACHE[item_id]


def _fit_torso_garment(item_id: str, body: Image.Image, lm: dict, anim: str = 'idle', fi: int = 0) -> Image.Image:
    """T-044: Generalised grey-robe torso fitting (row projection along neck→waist, body-hugging clip,
    skin/hand protection and body-shading) driven by per-item TORSO_FIT_SPECS.
    Master armors are sampled in canonical torso rows; extracted overlay armors use the exact inverse
    reference mapping so their artwork follows every pose while keeping unique silhouette/colours.
    Like the approved grey robe's death[1] exception, sideways death frames of extracted overlays use
    the existing landmark affine warp so no cell is ever left empty."""
    if item_id == 'arm_ch1_grey_shirt':
        return _fit_grey_robe(body, lm)
    spec = TORSO_FIT_SPECS[item_id]
    if spec['source'] == 'extracted' and anim == 'death' and fi == 1:
        ref0 = _load_poses_2x()[0][2]
        mid0 = ((ref0['neck'][0] + ref0['waist'][0]) * 0.5, (ref0['neck'][1] + ref0['waist'][1]) * 0.5)
        mid1 = ((lm['neck'][0] + lm['waist'][0]) * 0.5, (lm['neck'][1] + lm['waist'][1]) * 0.5)
        warped = _affine_warp_nearest(_get_extracted(item_id), mid0, mid1, angle_rad=math.radians(-82), sx=0.92, sy=0.90)
        arr = np.array(warped)
        base_death = np.array(body)
        allow = _dilate_bool(base_death[..., 3] >= 128, spec['body_dilate']) & ~_dilate_bool(_skin_mask(base_death), spec['skin_margin'])
        arr[~allow] = 0
        return Image.fromarray(arr, mode='RGBA')
    src = _load_torso_fit_source(item_id)
    ref = _load_poses_2x()[0][2]
    nx0, ny0 = ref['neck']
    wx0, wy0 = ref['waist']
    nx, ny = lm['neck']
    wx, wy = lm['waist']
    base = np.asarray(body)
    H, W = base.shape[:2]
    y, x = np.indices((H, W))
    top = ny + spec['top']
    h = max(20.0, wy - top)
    t = np.clip((y - top) / h, 0.0, 1.0)
    sy = np.where(y < wy, t * spec['waist_row'], spec['waist_row'] + (y - wy) * spec['below_slope'])
    center = (nx + spec['neck_dx']) * (1.0 - t) + wx * t - np.maximum(0.0, y - wy) * spec['drift']
    half_center = spec['width'] // 2
    sx = x - center + half_center
    profile = np.interp(sy, spec['profile_rows'], spec['profile_half'])
    keep = (y >= top) & (sy >= 0.0) & (sy < float(spec['height'])) & (np.abs(sx - half_center) <= profile)
    body_fg = base[..., 3] >= 128
    allow = body_fg if spec['body_dilate'] <= 0 else _dilate_bool(body_fg, spec['body_dilate'])
    keep &= allow & ~_dilate_bool(_skin_mask(base), spec['skin_margin'])
    out = np.zeros_like(base)
    if spec['source'] == 'p0_master':
        iy = np.rint(sy).astype(np.int32)
        ix = np.rint(sx).astype(np.int32)
        ok = keep & (iy >= 0) & (iy < src.shape[0]) & (ix >= 0) & (ix < src.shape[1])
        out[ok] = src[iy[ok], ix[ok]]
    else:
        # Inverse of the canonical reference mapping so idle[0] reproduces the extracted layer 1:1.
        top0 = ny0 + spec['top']
        ref_t = np.clip(sy / max(1.0, float(spec['waist_row'])), 0.0, 1.0)
        y_above = top0 + ref_t * max(1.0, wy0 - top0)
        y_below = wy0 + (sy - spec['waist_row']) / max(1e-6, spec['below_slope'])
        y0 = np.where(sy <= float(spec['waist_row']), y_above, y_below)
        center0 = (nx0 + spec['neck_dx']) * (1.0 - ref_t) + wx0 * ref_t - np.maximum(0.0, y0 - wy0) * spec['drift']
        x0 = center0 + (sx - half_center)
        iy = np.rint(y0).astype(np.int32)
        ix = np.rint(x0).astype(np.int32)
        ok = keep & (iy >= 0) & (iy < src.shape[0]) & (ix >= 0) & (ix < src.shape[1]) & (src[..., 3] >= 128)
        out[ok] = src[iy[ok], ix[ok]]
    if spec['shade'] > 0.0:
        opaque = out[..., 3] >= 128
        shade = np.clip(base[..., :3].mean(axis=2) / 55.0, 0.63, 1.08)
        sh = 1.0 + (shade[..., None] - 1.0) * spec['shade']
        out[..., :3] = np.where(opaque[..., None], np.clip(out[..., :3].astype(np.float32) * sh, 0, 255).astype(np.uint8), out[..., :3])
    if not np.any(out[..., 3] >= 128):
        # Safety net: never export an empty animation cell.
        return _affine_warp_nearest(_get_extracted(item_id), (nx0, ny0), (nx, ny), angle_rad=0.0) if spec['source'] == 'extracted' else Image.fromarray(base, mode='RGBA')
    return Image.fromarray(out, mode='RGBA')


def _fit_grey_robe(body: Image.Image, lm: dict) -> Image.Image:
    """Project the original lapels, belt and split skirt onto each pose, keeping live arms."""
    from build_refined_hero_2x import box_downsample_premul
    rgb, alpha = _load_p0_master('arm_ch1_grey_shirt')
    master = np.asarray(box_downsample_premul(rgb, alpha, 39, 64))
    base = np.asarray(body)
    nx, ny = lm['neck']
    wx, wy = lm['waist']
    # The neck landmark is inside the chest. Join the collar below the chin
    # and put the sash on the actual belt instead of one chest-length lower.
    y, x = np.indices(base.shape[:2])
    top = ny - 11
    h = max(20, wy - top)
    t = np.clip((y - top) / h, 0, 1)
    center = (nx + 2) * (1 - t) + wx * t - np.maximum(0, y - wy) * .13
    sy = np.rint(np.where(y < wy, t * 35, 35 + (y - wy) * .9)).astype(int)
    sx = np.rint(x - center + 19).astype(int)
    # The detached inventory sleeve silhouettes would duplicate the hero's arms.
    # Retain only the fitted bodice, taper to the sash and flare below it.
    half = np.interp(sy, [0, 8, 18, 31, 36, 46, 63], [5, 13, 10, 8, 9, 10, 13])
    keep = (y >= top) & (sy < 64) & (np.abs(sx - 19) <= half)
    keep &= (base[..., 3] >= 128) & ~_dilate_bool(_skin_mask(base), 1)
    out = np.zeros_like(base)
    out[keep] = master[sy[keep], sx[keep]]
    # Keep the underlying folds and shadows of the moving figure.
    shade = np.clip(base[..., :3].mean(axis=2) / 55, .63, 1.08)
    out[..., :3] = np.clip(out[..., :3] * shade[..., None], 0, 255).astype(np.uint8)
    return Image.fromarray(out)


def _p0_armor_layer(item_id: str, body: Image.Image, lm: dict, anim: str, fi: int) -> Image.Image:
    if item_id == 'arm_ch1_grey_shirt' and not (anim == 'death' and fi == 1):
        return _fit_grey_robe(body, lm)
    src = _p0_idle0_layer(item_id)
    if anim == 'idle' and fi == 0:
        return src.copy()
    ref = _load_poses_2x()[0][2]
    nx0, ny0 = ref['neck']
    wx0, wy0 = ref['waist']
    nx, ny = lm['neck']
    wx, wy = lm['waist']
    if anim == 'death' and fi == 1:
        mid0 = ((nx0 + wx0) * 0.5, (ny0 + wy0) * 0.5)
        mid1 = ((nx + wx) * 0.5, (ny + wy) * 0.5)
        warped = _affine_warp_nearest(src, mid0, mid1, angle_rad=math.radians(-82), sx=0.92, sy=0.90)
    else:
        l0 = max(12.0, math.hypot(wx0 - nx0, wy0 - ny0))
        l1 = max(12.0, math.hypot(wx - nx, wy - ny))
        a0 = math.atan2(wx0 - nx0, wy0 - ny0)
        a1 = math.atan2(wx - nx, wy - ny)
        dtheta = max(math.radians(-26.0), min(math.radians(26.0), -(a1 - a0)))
        sy = max(0.84, min(1.08, l1 / l0))
        warped = _affine_warp_nearest(src, (nx0, ny0), (nx, ny), angle_rad=dtheta, sx=1.0, sy=sy)
    arr = np.array(warped)
    body_arr = np.array(body)
    body_fg = body_arr[..., 3] >= 128
    skin = _skin_mask(body_arr)
    dr = P0_GARMENT_SPECS[item_id][3]
    allow = _dilate_bool(body_fg, dr) & (~_dilate_bool(skin, 1))
    arr[~allow] = 0
    return Image.fromarray(arr, mode='RGBA')


def _p0_head_layer(item_id: str, body: Image.Image, lm: dict, anim: str, fi: int) -> Image.Image:
    src = _p0_idle0_layer(item_id)
    if anim == 'idle' and fi == 0:
        return src.copy()
    ref = _load_poses_2x()[0][2]
    hx0, hy0 = ref['head']
    hx, hy = lm['head']
    tilt = 0.0
    if anim == 'run':
        tilt = 5.0
    elif anim == 'hurt':
        tilt = -12.0
    elif anim == 'death' and fi == 0:
        tilt = 12.0
    elif anim == 'death' and fi == 1:
        tilt = -82.0
    warped = _affine_warp_nearest(src, (hx0, hy0), (hx, hy), angle_rad=math.radians(tilt))
    arr = np.array(warped)
    body_arr = np.array(body)
    skin = _skin_mask(body_arr)
    YY = np.arange(256)[:, None]
    arr[skin & (YY >= hy + 6)] = 0
    return Image.fromarray(arr, mode='RGBA')


def _p0_cloak_layer(item_id: str, body: Image.Image, lm: dict, anim: str, fi: int) -> Image.Image:
    src = _p0_idle0_layer(item_id)
    if anim == 'idle' and fi == 0:
        return src.copy()
    ref = _load_poses_2x()[0][2]
    nx0, ny0 = ref['neck']
    nx, ny = lm['neck']
    return _warp_cloak_dynamic(src, nx0, ny0, nx, ny, anim, fi)


def _p0_boots_layer(item_id: str, body: Image.Image, lm: dict, anim: str, fi: int) -> Image.Image:
    # idle 四帧用 P0 母版；动态帧沿用同色板精修云靴（踏墨云靴：玄墨靴身 + 青玉靴口 + 云头翘尖）
    if anim == 'idle':
        return _p0_idle0_layer(item_id).copy()
    return _draw_boots_2x('ink_treads', body, lm, anim, fi)


def garment(item_id: str, body: Image.Image, frame: int) -> Image.Image:
    """Render one 256x256 paperdoll layer cell for `item_id` on `frame` (0..23)."""
    poses = _load_poses_2x()
    anim, fi, lm = poses[frame]
    ref_lm = poses[0][2]  # idle[0] reference landmarks

    slot, _, name = item_id.split('_', 2)
    hx0, hy0 = ref_lm['head']
    nx0, ny0 = ref_lm['neck']
    wx0, wy0 = ref_lm['waist']
    hx, hy = lm['head']
    nx, ny = lm['neck']
    wx, wy = lm['waist']

    body_arr = np.array(body)
    body_fg = body_arr[..., 3] >= 128
    body_skin = _skin_mask(body_arr)

    # ---- HEAD ----
    if slot == 'head':
        if item_id in P0_GARMENT_SPECS:
            return _p0_head_layer(item_id, body, lm, anim, fi)
        if item_id in EXTRACTED_LAYERS_MAP:
            src = _get_extracted(item_id)
            if anim == 'idle' and fi == 0:
                return src.copy()
            tilt_deg = 0.0
            if anim == 'run':
                tilt_deg = 5.0
            elif anim == 'hurt':
                tilt_deg = -12.0
            elif anim == 'death' and fi == 0:
                tilt_deg = 12.0
            elif anim == 'death' and fi == 1:
                tilt_deg = -82.0
            warped = _affine_warp_nearest(
                src,
                (hx0, hy0),
                (hx, hy),
                angle_rad=math.radians(tilt_deg),
            )
            arr = np.array(warped)
            # Never cover exposed face skin below hat brim
            YY = np.arange(body.height)[:, None]
            face_below = body_skin & (YY >= hy + 6)
            arr[face_below] = (0, 0, 0, 0)
            return Image.fromarray(arr, mode='RGBA')
        return _draw_slim_head_2x(name, body, lm, anim, fi)

    # ---- CLOAK ----
    if slot == 'clk':
        if item_id in P0_GARMENT_SPECS:
            return _p0_cloak_layer(item_id, body, lm, anim, fi)
        if item_id in EXTRACTED_LAYERS_MAP:
            src = _get_extracted(item_id)
            if anim == 'idle' and fi == 0:
                return src.copy()
            return _warp_cloak_dynamic(src, nx0, ny0, nx, ny, anim, fi)
        return _draw_slim_cloak_2x(name, body, lm, anim, fi)

    # ---- BOOTS ----
    if slot == 'boot':
        if item_id in P0_GARMENT_SPECS:
            return _p0_boots_layer(item_id, body, lm, anim, fi)
        return _draw_boots_2x(name, body, lm, anim, fi)

    # ---- ARMOR ----
    if item_id in TORSO_FIT_SPECS:
        if item_id == 'arm_ch1_grey_shirt':
            if not (anim == 'death' and fi == 1):
                return _fit_grey_robe(body, lm)
        else:
            return _fit_torso_garment(item_id, body, lm, anim, fi)
    if item_id in P0_GARMENT_SPECS:
        return _p0_armor_layer(item_id, body, lm, anim, fi)
    if item_id in EXTRACTED_LAYERS_MAP:
        src = _get_extracted(item_id)
        if anim == 'idle' and fi == 0:
            return src.copy()
        if anim == 'death' and fi == 1:
            mid0 = ((nx0 + wx0) * 0.5, (ny0 + wy0) * 0.5)
            mid1 = ((nx + wx) * 0.5, (ny + wy) * 0.5)
            warped = _affine_warp_nearest(src, mid0, mid1, angle_rad=math.radians(-82), sx=0.92, sy=0.90)
        else:
            l0 = max(12.0, math.hypot(wx0 - nx0, wy0 - ny0))
            l1 = max(12.0, math.hypot(wx - nx, wy - ny))
            a0 = math.atan2(wx0 - nx0, wy0 - ny0)
            a1 = math.atan2(wx - nx, wy - ny)
            # Note: screen +y is down, so leaning right means wx < nx -> positive a1 -> negative screen rotation
            dtheta = max(math.radians(-26.0), min(math.radians(26.0), -(a1 - a0)))
            sy = max(0.84, min(1.08, l1 / l0))
            warped = _affine_warp_nearest(src, (nx0, ny0), (nx, ny), angle_rad=dtheta, sx=1.0, sy=sy)
        arr = np.array(warped)
        # Protect face & hands + hug dynamic body silhouette so idle hanging sleeves never float during attacks/runs!
        dil_r = 5 if name == 'stop_raincoat' else 2
        allow = _dilate_bool(body_fg, dil_r) & (~_dilate_bool(body_skin, 1))
        arr[~allow] = (0, 0, 0, 0)
        return Image.fromarray(arr, mode='RGBA')

    return _draw_slim_armor_2x(name, body, lm, anim, fi)


def charm(item):
    key = item['id'].split('_', 2)[2]
    im = Image.new('RGBA', (24, 24))
    d = ImageDraw.Draw(im)
    d.line((10, 7, 9, 4, 12, 2, 15, 4, 14, 7), GOLD, 2)
    if key == 'blank_tag':
        d.polygon([6, 6, 17, 6, 17, 17, 11, 20, 6, 17], BROWN, HONEY)
        d.rectangle((8, 8, 15, 16), GOLD)
        d.line((10, 9, 13, 9), BONE)
        d.line((11, 18, 10, 21), RED, 2)
    elif key == 'cangqing_jade_ring':
        d.ellipse((4, 5, 19, 20), JADE, ICE)
        d.ellipse((8, 9, 15, 16), (0, 0, 0, 0), DARK)
        d.arc((6, 6, 18, 18), 185, 265, BONE, 2)
        d.line((10, 5, 14, 6), HONEY, 3)
    elif key == 'ink_jade_ring':
        for x, y in [(5, 7), (4, 12), (6, 17), (11, 19), (16, 17), (19, 12), (18, 7), (14, 5), (10, 5)]:
            d.ellipse((x - 2, y - 2, x + 2, y + 2), BLUE, STEEL)
            d.point((x - 1, y - 1), BONE)
        d.line((11, 12, 10, 6, 14, 4), RED, 2)
    elif key == 'broken_stele_charm':
        d.polygon([6, 3, 18, 5, 15, 12, 12, 11, 14, 15, 10, 20, 5, 17], IRON, STEEL)
        d.line((9, 6, 14, 7, 10, 10, 11, 15), BONE, 2)
        d.line((6, 8, 16, 12, 20, 10, 18, 6), RED, 2)
    elif key == 'lone_lamp_shard':
        d.polygon([3, 4, 10, 7, 20, 5, 13, 12, 16, 14, 7, 21, 8, 11], BROWN, GOLD)
        d.polygon([10, 9, 15, 7, 11, 12, 12, 15, 9, 17], ROSE)
        d.line((9, 8, 11, 12), BONE, 2)
    elif key == 'bridge_bell':
        d.ellipse((5, 5, 18, 18), GOLD, HONEY)
        d.line((5, 11, 3, 16, 20, 16, 18, 11), HONEY, 2)
        d.line((7, 13, 17, 13), BROWN, 2)
        d.ellipse((10, 17, 13, 20), RED)
        d.line((8, 10, 10, 7), BONE, 2)
    elif key == 'bell_echo_charm':
        for x, y in [(6, 10), (16, 6)]:
            d.line((12, 4, x, y), HONEY)
            d.polygon([x - 3, y, x + 2, y, x + 4, y + 7, x - 4, y + 7], BLUE, GOLD)
            d.rectangle((x - 1, y + 2, x + 1, y + 4), HONEY)
            d.line((x, y + 7, x + 1, y + 10), RED, 2)
    elif key == 'dragon_jade_pendant':
        d.arc((4, 5, 19, 19), 320, 250, JADE, 4)
        d.line((5, 12, 2, 6, 8, 8, 11, 5, 10, 10, 15, 11, 8, 13), ICE, 2)
        d.point((9, 10), RED)
        d.polygon([14, 8, 20, 3, 19, 10], HONEY)
        d.line((13, 14, 11, 20, 5, 21), GOLD, 2)
    elif key == 'ferry_lantern_jade':
        d.polygon([3, 8, 11, 4, 20, 8, 16, 9, 15, 17, 8, 17, 6, 9], BLUE, JADE)
        d.rectangle((8, 9, 15, 15), ICE)
        d.line((11, 8, 11, 16), JADE, 2)
        d.line((6, 17, 17, 17), HONEY, 2)
        d.line((12, 18, 10, 21), JADE, 2)
    elif key == 'broken_string_pendant':
        d.arc((4, 4, 20, 20), 25, 310, VIOLET, 4)
        d.arc((5, 5, 19, 19), 90, 245, SILVER, 2)
        d.line((6, 12, 13, 9), HONEY)
        d.line((7, 14, 12, 14, 15, 12), GOLD)
        d.line((16, 6, 19, 2), RED, 2)
    else:
        raise ValueError(key)
    return outline(im)


ICON_2X = 64
ICON_BODY_MAX = 60
ICON_OUTLINE_RGB = OUTLINE_2X_RGB
# 个别同型武器图标微调倾角，保证 64×64 图标剪影两两独立（IoU<0.85）
ICON_ROT_OVERRIDES = {'wpn_v9_mountain_hammer': 36.0}


def _grade_icon_color(rgb: tuple[int, int, int], luma_cap: float = 205.0) -> tuple[int, int, int]:
    """2× 装备图标统一调色：低饱和冷墨金属 + 保留朱砂/青玉/霜蓝/竹金标志色相，压白防死黑。"""
    import colorsys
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


def _finalize_icon(canvas: Image.Image, luma_cap: float = 205.0) -> Image.Image:
    """64×64 2× 图标统一收尾：≤27 色中位切分 + 冷墨调色 + #161b22 1px 外描边（总 ≤28 色）。"""
    from build_refined_hero_2x import quantize_shared_palette, add_ink_outline_inplace
    quant = quantize_shared_palette([canvas], max_colors=27)[0]
    arr = np.array(quant, dtype=np.uint8)
    mask = arr[..., 3] >= 128
    res = np.zeros_like(arr)
    if np.any(mask):
        pts = arr[mask, :3]
        uniq = {tuple(int(v) for v in p) for p in pts.tolist()}
        cache = {c: _grade_icon_color(c, luma_cap) for c in uniq}
        mapped = np.array([cache[tuple(int(v) for v in p)] for p in pts.tolist()], dtype=np.uint8)
        res[mask, :3] = mapped
        res[mask, 3] = 255
    graded = Image.fromarray(res, mode='RGBA')
    return add_ink_outline_inplace(graded, ICON_OUTLINE_RGB)


def _fit_icon_body(src_rgba: Image.Image, max_dim: int = ICON_BODY_MAX) -> Image.Image:
    """裁 alpha bbox → 预乘 BOX 下采样至 max_dim 内 → 居中于 64×64 透明画布（硬边 alpha）。"""
    from build_refined_hero_2x import box_downsample_premul
    arr = np.array(src_rgba.convert('RGBA')).astype(np.float32)
    rgb = arr[..., :3]
    a = (arr[..., 3] >= 128).astype(np.float32)
    rgb *= a[..., None]
    ys, xs = np.where(a > 0)
    canvas = Image.new('RGBA', (ICON_2X, ICON_2X), (0, 0, 0, 0))
    if len(xs) == 0:
        return canvas
    rgb = rgb[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
    a = a[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
    h, w = a.shape
    s = float(max_dim) / float(max(1, max(w, h)))
    bw = max(1, int(round(w * s)))
    bh = max(1, int(round(h * s)))
    body = box_downsample_premul(rgb, a, bw, bh)
    canvas.alpha_composite(body, ((ICON_2X - bw) // 2, (ICON_2X - bh) // 2))
    return canvas


def icon_for(item, source):
    """T-043 Batch3：由同一 2× 母版源派生 64×64 2× 图标（武器旋转 42° 并回算握点）。"""
    grip = None
    if item['slot'] == 'weapon':
        rot_deg = float(ICON_ROT_OVERRIDES.get(str(item.get('id', '')), 42.0))
        rot = source.rotate(rot_deg, expand=True, resample=Image.Resampling.NEAREST)
        rot_bb = rot.getchannel('A').getbbox()
        if rot_bb is None:
            return Image.new('RGBA', (ICON_2X, ICON_2X), (0, 0, 0, 0)), None
        pivot = item.get('pixel_grip_pivot_px', [0, 0])
        marker = Image.new('L', source.size, 0)
        mx, my = int(round(float(pivot[0]))), int(round(float(pivot[1])))
        if 0 <= mx < source.width and 0 <= my < source.height:
            marker.putpixel((mx, my), 255)
        mrot = marker.rotate(rot_deg, expand=True, resample=Image.Resampling.NEAREST)
        mbb = mrot.getbbox()
        rot_crop = rot.crop(rot_bb)
        canvas = _fit_icon_body(rot_crop)
        rw, rh = rot_crop.size
        s = float(ICON_BODY_MAX) / float(max(1, max(rw, rh)))
        bw = max(1, int(round(rw * s)))
        bh = max(1, int(round(rh * s)))
        dx = (ICON_2X - bw) // 2
        dy = (ICON_2X - bh) // 2
        if mbb is not None:
            mcx = (mbb[0] + mbb[2]) * 0.5
            mcy = (mbb[1] + mbb[3]) * 0.5
            px = dx + (mcx - rot_bb[0]) * s
            py = dy + (mcy - rot_bb[1]) * s
        else:
            px, py = ICON_2X * 0.5, ICON_2X * 0.5
        icon = _finalize_icon(canvas)
        arr = np.array(icon)
        best = None
        for rad in range(0, 7):
            for oy in range(-rad, rad + 1):
                for ox in range(-rad, rad + 1):
                    if max(abs(ox), abs(oy)) != rad:
                        continue
                    x = int(round(px)) + ox
                    y = int(round(py)) + oy
                    if 0 <= x < ICON_2X and 0 <= y < ICON_2X and arr[y, x, 3] == 255:
                        best = (x, y)
                        break
                if best is not None:
                    break
            if best is not None:
                break
        grip = list(best) if best is not None else None
        return icon, grip
    canvas = _fit_icon_body(source)
    icon = _finalize_icon(canvas)
    return icon, None
