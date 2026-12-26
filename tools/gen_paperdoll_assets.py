#!/usr/bin/env python3
"""《墨劫》T-042 2× 精绘 2D 像素纸娃娃分层贴图生成器（确定性、源自 2× 清瘦侠客母版）。

以 assets/sprites/player_cn/*.png（9 套动画 24 帧，256×256 画布，脚底基准线 y=222）为唯一母版，
派生：
  - paperdoll/base_body.png        素体（同网格打包，供校验/扩展）
  - paperdoll/<item_id>.png        护甲 / 靴子 / 头饰 / 披风 同网格透明层
打包布局：9 行（idle/run/jump/fall/attack1/attack2/hurt/death/parry）× 6 列，单格 256×256 → 1536×2304。
所有装备由 gear_patterns 中的拆层母版与独立去臃肿 2× 版型按 24 帧骨架生成。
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
    ("run", "Run.png", 6),
    ("jump", "Jump.png", 1),
    ("fall", "Fall.png", 1),
    ("attack1", "Attack1.png", 4),
    ("attack2", "Attack2.png", 4),
    ("hurt", "TakeHit.png", 1),
    ("death", "Death.png", 2),
    ("parry", "Parry.png", 1),
]
CELL = 256
COLS = 6
ROWS = 9
BASELINE_Y = 222

from gear_patterns import garment, P0_GARMENT_SPECS

LAYERS = [
    item["id"]
    for item in json.loads((ROOT / "data/items.json").read_text(encoding="utf8"))["items"]
    if item.get("slot") in ("head", "armor", "cloak", "boots")
]


def load_frames() -> dict[str, list[Image.Image]]:
    out: dict[str, list[Image.Image]] = {}
    for anim, fn, count in ANIMS:
        sheet = Image.open(PLAYER_DIR / fn).convert("RGBA")
        frames = []
        for i in range(count):
            cell = sheet.crop((i * CELL, 0, (i + 1) * CELL, CELL))
            # 硬边 alpha
            alpha = cell.getchannel("A").point(lambda a: 255 if a >= 128 else 0)
            r, g, b, _ = cell.split()
            cell = Image.merge("RGBA", (r, g, b, alpha))
            frames.append(cell)
        out[anim] = frames
    return out


def pack_sheet(frames_by_anim: dict[str, list[Image.Image]]) -> Image.Image:
    sheet = Image.new("RGBA", (CELL * COLS, CELL * ROWS), (0, 0, 0, 0))
    for row, (anim, _fn, count) in enumerate(ANIMS):
        frames = frames_by_anim.get(anim, [])
        for col in range(count):
            if col < len(frames):
                sheet.alpha_composite(frames[col], (col * CELL, row * CELL))
    return sheet


def _finalize_p0_sheet(sheet: Image.Image) -> Image.Image:
    """T-043 Batch3：6 件 P0 母版衣装纸娃娃层统一 ≤27 色量化 + #161b22 1px 外描边（总 ≤28 色），
    并逐格裁去脚底基准线 y>=223 的描边溢出（保持 256×256 同网格 / 脚底 y=222）。"""
    import numpy as np
    from build_refined_hero_2x import quantize_shared_palette, add_ink_outline_inplace, OUTLINE_RGB
    arr = np.array(sheet)
    for row in range(ROWS):
        for col in range(COLS):
            arr[row * CELL + 222:(row + 1) * CELL, col * CELL:(col + 1) * CELL, :] = 0
    sheet = Image.fromarray(arr, mode='RGBA')
    q = quantize_shared_palette([sheet], max_colors=27)[0]
    q = add_ink_outline_inplace(q, OUTLINE_RGB)
    return q


def build_for_item(item_id: str, frames: dict[str, list[Image.Image]]) -> Image.Image:
    out = {}
    index = 0
    for anim, _, count in ANIMS:
        out[anim] = [garment(item_id, body, index + i) for i, body in enumerate(frames[anim])]
        index += count
    sheet = pack_sheet(out)
    if item_id in P0_GARMENT_SPECS:
        sheet = _finalize_p0_sheet(sheet)
    return sheet


def build_base_sheet(frames: dict[str, list[Image.Image]]) -> Image.Image:
    """素体同网格打包（24 帧已共享 ≤28 色，保留硬边 alpha）。"""
    base_sheet = pack_sheet(frames)
    colors = {c[:3] for _n, c in (base_sheet.getcolors(maxcolors=65536) or []) if c[3] >= 128}
    if len(colors) <= 28:
        return base_sheet
    alpha_mask = base_sheet.getchannel("A").point(lambda a: 255 if a >= 128 else 0)
    rgb = base_sheet.convert("RGB").quantize(colors=28, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE).convert("RGB")
    return Image.merge("RGBA", (*rgb.split(), alpha_mask))


def main() -> None:
    frames = load_frames()
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    build_base_sheet(frames).save(OUT_DIR / "base_body.png", format="PNG", optimize=False)
    for item_id in LAYERS:
        sheet = build_for_item(item_id, frames)
        sheet.save(OUT_DIR / f"{item_id}.png", format="PNG", optimize=False)
    print("generated 2x paperdoll sheets:", 1 + len(LAYERS))


if __name__ == "__main__":
    main()
