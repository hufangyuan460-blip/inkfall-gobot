#!/usr/bin/env python3
"""《墨劫》V9.7 2D 像素纸娃娃分层贴图生成器（确定性、源自主角既有水墨像素素材）。

以 assets/sprites/player_cn/*.png（8 套动画 20 帧，128×128 画布，脚底基准线 y=111）为唯一母版，
派生：
  - paperdoll/base_body.png        素体（同网格打包，供校验/扩展）
  - paperdoll/<item_id>.png        护甲 / 靴子 / 头饰 / 披风 同网格透明层
打包布局：8 行（idle/run/jump/fall/attack1/attack2/hurt/death）× 4 列，单格 128×128 → 512×1024。
所有装备由 gear_patterns 中的独立版型和 20 帧骨架绘制。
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
from gear_patterns import garment

LAYERS = [item["id"] for item in json.loads((ROOT/"data/items.json").read_text(encoding="utf8"))["items"]
          if item.get("slot") in ("head","armor","cloak","boots")]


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


def pack_sheet(frames_by_anim: dict[str, list[Image.Image]]) -> Image.Image:
    sheet = Image.new("RGBA", (CELL * COLS, CELL * ROWS), (0, 0, 0, 0))
    for row, (anim, _fn, count) in enumerate(ANIMS):
        frames = frames_by_anim.get(anim, [])
        for col in range(count):
            if col < len(frames):
                sheet.alpha_composite(frames[col], (col * CELL, row * CELL))
    return sheet


def build_for_item(item_id: str, frames: dict[str, list[Image.Image]]) -> Image.Image:
    out = {}
    index = 0
    for anim, _, count in ANIMS:
        out[anim] = [garment(item_id, body, index+i) for i,body in enumerate(frames[anim])]
        index += count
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
    for item_id in LAYERS:
        sheet = build_for_item(item_id, frames)
        sheet.save(OUT_DIR / f"{item_id}.png", format="PNG", optimize=False)
    print("generated paperdoll sheets:", 1 + len(LAYERS))


if __name__ == "__main__":
    main()
