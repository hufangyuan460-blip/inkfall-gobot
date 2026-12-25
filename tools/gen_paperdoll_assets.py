#!/usr/bin/env python3
"""《墨劫》V9.7 2D 像素纸娃娃分层贴图生成器（确定性、源自主角既有水墨像素素材）。

以 assets/sprites/player_cn/*.png（8 套动画 20 帧，128×128 画布，脚底基准线 y=111）为唯一母版，
派生：
  - paperdoll/base_body.png        素体（同网格打包，供校验/扩展）
  - paperdoll/<item_id>.png        护甲 / 靴子 / 头饰 / 披风 同网格透明层
打包布局：8 行（idle/run/jump/fall/attack1/attack2/hurt/death）× 4 列，单格 128×128 → 512×1024。
所有像素保持硬边 alpha（0/255）与主角 1:1 像素密度；禁止几何纯色块占位，均由母版像素区域
按部位重着色/叠纹/延展派生（保持原有衣褶明暗与轮廓）。
"""
from __future__ import annotations

import json
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
PLAYER_DIR = ROOT / "assets" / "sprites" / "player_cn"
OUT_DIR = ROOT / "assets" / "sprites" / "paperdoll"

ANIMS = [
    ("idle", "Idle.png", 4),
    ("run", "Run.png", 4),
    ("jump", "Jump.png", 1),
    ("fall", "Fall.png", 1),
    ("attack1", "Attack1.png", 4),
    ("attack2", "Attack2.png", 4),
    ("hurt", "TakeHit.png", 1),
    ("death", "Death.png", 1),
]
CELL = 128
COLS = 4
ROWS = 8
BASELINE_Y = 111
OUTLINE_RGB = (13, 16, 20)

# 5 阶明暗色带（暗 → 亮）+ 点缀色
PALETTES = {
    "arm_ch1_grey_shirt": ([(22, 26, 30), (38, 44, 50), (56, 64, 72), (80, 90, 98), (112, 124, 132), (150, 160, 166)], (62, 104, 116)),
    "arm_ch1_stop_raincoat": ([(34, 28, 18), (60, 46, 26), (90, 66, 32), (124, 92, 44), (160, 122, 62), (198, 162, 94)], (214, 180, 108)),
    "arm_ch1_night_vest": ([(12, 16, 24), (22, 30, 46), (36, 50, 72), (56, 76, 102), (88, 112, 138), (132, 158, 180)], (86, 170, 192)),
    "arm_ch1_old_guard_armor": ([(18, 18, 20), (34, 34, 38), (58, 60, 66), (90, 94, 100), (134, 138, 142), (184, 188, 190)], (176, 54, 42)),
    "arm_ch1_ink_heavy_armor": ([(10, 12, 14), (22, 26, 30), (38, 44, 50), (64, 72, 80), (102, 110, 118), (152, 152, 144)], (198, 142, 72)),
    "boot_ch1_cloth_wraps": ([(22, 22, 24), (42, 40, 38), (66, 62, 56), (94, 88, 78), (126, 118, 104), (158, 148, 132)], (150, 136, 112)),
    "boot_ch1_ink_treads": ([(10, 14, 20), (22, 30, 42), (38, 52, 70), (62, 82, 106), (96, 122, 144), (140, 164, 182)], (92, 186, 206)),
    "boot_ch1_iron_greaves": ([(18, 20, 24), (40, 44, 50), (68, 74, 82), (106, 112, 118), (154, 158, 160), (198, 200, 200)], (206, 144, 70)),
    "head_ch1_cloth_band": ([(26, 30, 34), (54, 62, 68), (92, 102, 106), (136, 146, 148), (172, 180, 180)], (84, 124, 134)),
    "head_ch1_bamboo_hat": ([(36, 28, 16), (64, 50, 26), (96, 76, 38), (130, 106, 58), (164, 138, 84), (206, 182, 120)], (120, 92, 48)),
    "head_ch1_ink_crown": ([(10, 12, 16), (26, 30, 38), (52, 58, 70), (94, 102, 114), (158, 166, 174), (204, 210, 214)], (206, 78, 54)),
    "clk_ch1_tattered_cloak": ([(14, 16, 20), (28, 32, 38), (44, 50, 58), (66, 74, 82), (98, 106, 112)], (70, 92, 100)),
    "clk_ch1_ink_cloak": ([(10, 12, 16), (22, 26, 32), (36, 42, 50), (58, 66, 76), (92, 102, 112)], (168, 56, 44)),
    # T-041 第一章绝世朱砂套装（4 部位同网格 512×1024 纸娃娃层）
    "arm_ch1_cinnabar_wraps": ([(24, 14, 14), (48, 22, 20), (84, 34, 28), (126, 48, 38), (168, 66, 48), (206, 98, 66)], (218, 166, 84)),
    "boot_ch1_cinnabar_greaves": ([(22, 16, 16), (44, 28, 26), (76, 42, 36), (114, 62, 50), (156, 92, 68), (196, 138, 92)], (196, 58, 44)),
    "head_ch1_jade_crown": ([(14, 24, 22), (26, 48, 44), (44, 82, 74), (72, 126, 112), (116, 168, 152), (172, 208, 194)], (212, 72, 52)),
    "clk_ch1_cloud_cloak": ([(18, 22, 26), (34, 42, 48), (58, 70, 78), (92, 108, 118), (138, 154, 162)], (192, 64, 48)),
}


def load_frames() -> dict[str, list[Image.Image]]:
    out: dict[str, list[Image.Image]] = {}
    for anim, fn, count in ANIMS:
        sheet = Image.open(PLAYER_DIR / fn).convert("RGBA")
        frames = []
        for i in range(count):
            cell = sheet.crop((i * CELL, 0, (i + 1) * CELL, CELL))
            # 硬边 alpha
            px = cell.load()
            for y in range(CELL):
                for x in range(CELL):
                    r, g, b, a = px[x, y]
                    px[x, y] = (r, g, b, 255) if a >= 128 else (0, 0, 0, 0)
            frames.append(cell)
        out[anim] = frames
    return out


def ramp_pick(ramp: list[tuple[int, int, int]], luma: float, bias: float = 0.0) -> tuple[int, int, int]:
    idx = int(round((luma / 255.0) * (len(ramp) - 1) + bias))
    idx = max(0, min(len(ramp) - 1, idx))
    return ramp[idx]


def pixel_luma(c: tuple[int, int, int]) -> float:
    return 0.299 * c[0] + 0.587 * c[1] + 0.114 * c[2]


def frame_body_bottom(frame: Image.Image) -> int:
    bb = frame.getchannel("A").getbbox()
    return bb[3] - 1 if bb else BASELINE_Y


def make_armor(frame: Image.Image, ramp, accent) -> Image.Image:
    out = Image.new("RGBA", (CELL, CELL), (0, 0, 0, 0))
    src = frame.load()
    dst = out.load()
    bottom = frame_body_bottom(frame)
    y_top = bottom - 40
    y_bot = bottom - 14
    # 躯干中心 x（用于中缝/腰带）
    xs = []
    for y in range(y_top, y_bot + 1):
        for x in range(CELL):
            if src[x, y][3] >= 128:
                xs.append(x)
    cx = int(round(sum(xs) / len(xs))) if xs else 64
    for y in range(y_top, y_bot + 1):
        for x in range(CELL):
            r, g, b, a = src[x, y]
            if a < 128:
                continue
            luma = pixel_luma((r, g, b))
            bias = 0.0
            # 肩甲高光（躯干上段靠外缘） / 腰带点缀 / 中缝暗线
            if y <= y_top + 3 and abs(x - cx) >= 3:
                bias = 0.6
            if y == bottom - 22 or y == bottom - 21:
                dst[x, y] = (accent[0], accent[1], accent[2], 255)
                continue
            if abs(x - cx) <= 0 and y > y_top + 4 and y < y_bot - 2:
                bias = -0.5
            # 细密甲片横纹（每 4 行压暗）
            if (y - y_top) % 4 == 0 and abs(x - cx) > 2:
                bias -= 0.25
            c = ramp_pick(ramp, luma, bias)
            dst[x, y] = (c[0], c[1], c[2], 255)
    return out


def make_boots(frame: Image.Image, ramp, accent) -> Image.Image:
    out = Image.new("RGBA", (CELL, CELL), (0, 0, 0, 0))
    src = frame.load()
    dst = out.load()
    bottom = frame_body_bottom(frame)
    y_top = bottom - 13
    for y in range(y_top, bottom + 1):
        for x in range(CELL):
            r, g, b, a = src[x, y]
            if a < 128:
                continue
            luma = min(255.0, pixel_luma((r, g, b)) * 1.15 + 58.0)
            bias = 0.25 if y <= y_top + 1 else 0.0
            if y >= bottom - 1:
                # 鞋底冷墨压边
                dst[x, y] = (OUTLINE_RGB[0], OUTLINE_RGB[1], OUTLINE_RGB[2], 255)
                continue
            if y == y_top + 3 and (x + y) % 3 == 0:
                dst[x, y] = (accent[0], accent[1], accent[2], 255)
                continue
            if y == y_top + 7:
                bias += 0.35
            c = ramp_pick(ramp, luma, bias)
            dst[x, y] = (c[0], c[1], c[2], 255)
    return out


def head_metrics(frame: Image.Image) -> tuple[int, int, int, int]:
    bb = frame.getchannel("A").getbbox()
    if bb is None:
        return (64, 56, 6, 10)
    top = bb[1]
    xs = []
    for y in range(top, min(CELL, top + 15)):
        for x in range(CELL):
            if frame.getpixel((x, y))[3] >= 128:
                xs.append(x)
    cx = int(round(sum(xs) / len(xs))) if xs else (bb[0] + bb[2]) // 2
    return (cx, top, max(1, max(xs) - min(xs) + 1) if xs else 8, 52)


def make_head(frame: Image.Image, item_id: str, ramp, accent) -> Image.Image:
    out = Image.new("RGBA", (CELL, CELL), (0, 0, 0, 0))
    src = frame.load()
    dst = out.load()
    bottom = frame_body_bottom(frame)
    cx, top, head_w, _h = head_metrics(frame)
    top_limit = top + 6
    if item_id == "head_ch1_bamboo_hat":
        # 斗笠：自头顶点向上收尖的像素锥帽 + 宽帽檐，水墨竹编明暗
        hat_top = max(0, top - 7)
        brim_y = min(top_limit + 1, top + 5)
        for y in range(hat_top, brim_y + 1):
            t = float(y - hat_top) / float(max(1, brim_y - hat_top))
            half = int(round(2.0 + t * 10.5))
            for x in range(cx - half, cx + half + 1):
                if x < 0 or x >= CELL:
                    continue
                rel = abs(x - cx) / float(max(1, half))
                luma = 200.0 - rel * 70.0 - (1.0 - t) * 20.0
                if (x + y * 2) % 5 == 0:
                    luma -= 26.0
                if y == hat_top or abs(x - cx) == half:
                    dst[x, y] = (OUTLINE_RGB[0], OUTLINE_RGB[1], OUTLINE_RGB[2], 255)
                elif y == brim_y and abs(x - cx) <= half - 1:
                    c = ramp[1]
                    dst[x, y] = (c[0], c[1], c[2], 255)
                else:
                    c = ramp_pick(ramp, luma)
                    dst[x, y] = (c[0], c[1], c[2], 255)
        # 帽顶收束与防风系带
        for dx in (-1, 0, 1):
            if 0 <= cx + dx < CELL and hat_top - 1 >= 0:
                dst[cx + dx, hat_top - 1] = (accent[0], accent[1], accent[2], 255)
        for y in range(top + 6, top + 12):
            for sx in (cx - 5, cx + 5):
                if 0 <= sx < CELL and src[sx, y][3] >= 128:
                    dst[sx, y] = (OUTLINE_RGB[0], OUTLINE_RGB[1], OUTLINE_RGB[2], 255)
        return out
    if item_id in ("head_ch1_ink_crown", "head_ch1_jade_crown"):
        # 玄墨束冠：覆盖头顶发髻的墨冠 + 冠顶赤珠与双翼
        band_top = max(0, top - 3)
        band_bot = min(top_limit, top + 6)
        for y in range(band_top, band_bot + 1):
            for x in range(cx - 7, cx + 8):
                if x < 0 or x >= CELL or src[x, y][3] < 128:
                    continue
                luma = pixel_luma(src[x, y][:3])
                bias = 0.55 if y == band_top else (0.15 if y == band_bot else 0.0)
                c = ramp_pick(ramp, luma, bias)
                dst[x, y] = (c[0], c[1], c[2], 255)
        # 冠顶小翼与朱砂珠
        for y, half, col in [(band_top - 1, 3, ramp[3]), (band_top - 2, 2, ramp[4]), (band_top - 3, 1, accent)]:
            for x in range(cx - half, cx + half + 1):
                if 0 <= x < CELL and 0 <= y < CELL:
                    dst[x, y] = (col[0], col[1], col[2], 255)
        for dx in (-6, 6):
            if 0 <= cx + dx < CELL and band_top - 1 >= 0:
                dst[cx + dx, band_top - 1] = (accent[0], accent[1], accent[2], 255)
        return out
    # 素布头巾：覆盖头顶发带的缠绕布带
    band_top = max(0, top + 1)
    band_bot = min(CELL - 1, top + 6)
    for y in range(band_top, band_bot + 1):
        for x in range(CELL):
            if src[x, y][3] < 128:
                continue
            luma = pixel_luma(src[x, y][:3])
            bias = 0.35 if y == band_top else 0.0
            if y == band_top + 2 and (x + y) % 4 == 0:
                dst[x, y] = (accent[0], accent[1], accent[2], 255)
                continue
            c = ramp_pick(ramp, luma, bias)
            dst[x, y] = (c[0], c[1], c[2], 255)
    # 头巾垂带（后脑/侧垂 3px）
    for y in range(band_bot + 1, min(bottom - 32, band_bot + 7)):
        for x in (cx - 7, cx - 6):
            if 0 <= x < CELL and src[x, y][3] >= 128:
                dst[x, y] = (accent[0], accent[1], accent[2], 255)
    return out


def make_cloak(frame: Image.Image, ramp, accent) -> Image.Image:
    out = Image.new("RGBA", (CELL, CELL), (0, 0, 0, 0))
    src = frame.load()
    dst = out.load()
    bottom = frame_body_bottom(frame)
    y_top = bottom - 40
    y_bot = bottom - 4
    for y in range(y_top, y_bot + 1):
        # 行内躯干像素范围
        xs = [x for x in range(CELL) if src[x, y][3] >= 128]
        if not xs:
            continue
        lx = min(xs)
        rx = max(xs)
        # 披风主体：向左（背后）延展并拖曳，下摆随高度外摆
        t = float(y - y_top) / float(max(1, y_bot - y_top))
        trail = 4 + int(round(t * 5.0))
        x0 = max(0, lx - trail)
        x1 = min(CELL - 1, rx - 2)
        for x in range(x0, x1 + 1):
            luma = 150.0 - float(x1 - x) * 1.8 - t * 26.0
            if (x + y * 3) % 7 == 0:
                luma += 42.0
            if x == x0 or y == y_bot:
                dst[x, y] = (OUTLINE_RGB[0], OUTLINE_RGB[1], OUTLINE_RGB[2], 255)
                continue
            if y == y_top + 1:
                dst[x, y] = (accent[0], accent[1], accent[2], 255)
                continue
            c = ramp_pick(ramp, luma)
            dst[x, y] = (c[0], c[1], c[2], 255)
    return out


def pack_sheet(frames_by_anim: dict[str, list[Image.Image]]) -> Image.Image:
    sheet = Image.new("RGBA", (CELL * COLS, CELL * ROWS), (0, 0, 0, 0))
    for row, (anim, _fn, count) in enumerate(ANIMS):
        frames = frames_by_anim.get(anim, [])
        for col in range(count):
            if col < len(frames):
                sheet.alpha_composite(frames[col], (col * CELL, row * CELL))
    return sheet


def build_for_item(item_id: str, frames: dict[str, list[Image.Image]]) -> Image.Image:
    ramp, accent = PALETTES[item_id]
    out: dict[str, list[Image.Image]] = {}
    for anim, _fn, _count in ANIMS:
        arr = []
        for fr in frames[anim]:
            if item_id.startswith("arm_"):
                arr.append(make_armor(fr, ramp, accent))
            elif item_id.startswith("boot_"):
                arr.append(make_boots(fr, ramp, accent))
            elif item_id.startswith("head_"):
                arr.append(make_head(fr, item_id, ramp, accent))
            elif item_id.startswith("clk_"):
                arr.append(make_cloak(fr, ramp, accent))
            else:
                arr.append(Image.new("RGBA", (CELL, CELL), (0, 0, 0, 0)))
        out[anim] = arr
    return pack_sheet(out)


def build_base_sheet(frames: dict[str, list[Image.Image]]) -> Image.Image:
    """素体同网格打包 + 量化到 ≤28 色硬边水墨（保留母版明暗纹理）。"""
    base_sheet = pack_sheet(frames)
    alpha_mask = base_sheet.getchannel("A").point(lambda a: 255 if a >= 128 else 0)
    rgb = base_sheet.convert("RGB").quantize(colors=28, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE).convert("RGB")
    return Image.merge("RGBA", (*rgb.split(), alpha_mask))


def main() -> None:
    frames = load_frames()
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    # 素体同网格打包（用于校验/扩展；BaseBodyLayer 运行时仍由 skins.json 8 套原表驱动）
    build_base_sheet(frames).save(OUT_DIR / "base_body.png", format="PNG", optimize=False)
    for item_id in PALETTES.keys():
        sheet = build_for_item(item_id, frames)
        sheet.save(OUT_DIR / f"{item_id}.png", format="PNG", optimize=False)
    print("generated paperdoll sheets:", 1 + len(PALETTES))


if __name__ == "__main__":
    main()
