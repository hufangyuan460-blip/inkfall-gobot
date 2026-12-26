#!/usr/bin/env python3
"""《墨劫》V8.1 云盘 UI 套表 / 引魂灯 v2 热替换导入工具。

用法：
  python tools/import_v81_ui_assets.py
  python tools/import_v81_ui_assets.py --source-dir "G:/我的云端硬盘"
  python tools/import_v81_ui_assets.py --source-dir <临时模拟源目录> --project-root <临时工程根>
  python tools/import_v81_ui_assets.py --check-only

行为：
  1) 检测 <source-dir>/ui-indie-kit-sheet.png 与 <source-dir>/shrine-lamp-v2.png；
  2) 两张均缺失：不报错、不伪造素材，退出码 0（运行时自动使用
     UiThemeFactory 程序化暗墨古铜九宫格 + shrine-lamp-fallback-lit.png 兜底）；
  3) shrine-lamp-v2.png 存在：无损拷入 assets/sprite_sources/props/，
     并按 normalize_pixel_art.py 的 "props/shrine-lamp-v2.png" 规则
     （NEAREST 收紧到 56px、暖琥珀调色、≤28 色）写出运行期像素图；
  4) ui-indie-kit-sheet.png 存在：无损拷入 assets/sprite_sources/ui/，
     按 tools/v81_ui_slice.json 的分数区域切出九宫格 PNG 到
     assets/sprites/ui/v8_1/ 并写出 kit_manifest.json；UiThemeFactory 自动热替换。
"""
from __future__ import annotations

import argparse
import json
import shutil
import sys
from pathlib import Path

from PIL import Image

TOOLS_DIR = Path(__file__).resolve().parent
DEFAULT_ROOT = TOOLS_DIR.parent
LAMP_NAME = "shrine-lamp-v2.png"
SHEET_NAME = "ui-indie-kit-sheet.png"
SLICE_CONFIG = TOOLS_DIR / "v81_ui_slice.json"

DEFAULT_SLICES = {
    "slice_mode": "fraction",
    "textures": {
        "panel": {"rect": [0.0, 0.0, 0.5, 0.5], "size": [32, 32], "margin": [10, 10, 10, 10]},
        "slot": {"rect": [0.5, 0.0, 1.0, 0.5], "size": [32, 32], "margin": [10, 10, 10, 10]},
        "button_normal": {"rect": [0.0, 0.5, 0.5, 0.75], "size": [32, 18], "margin": [6, 5, 6, 5]},
        "button_focus": {"rect": [0.5, 0.5, 1.0, 0.75], "size": [32, 18], "margin": [6, 5, 6, 5]},
        "button_hover": {"alias_of": "button_focus"},
        "button_pressed": {"alias_of": "button_normal"},
        "button_disabled": {"alias_of": "button_normal"},
        "slot_focus": {"alias_of": "slot"},
        "divider": {"rect": [0.0, 0.75, 0.5, 1.0], "size": [48, 9], "margin": [6, 2, 6, 2]},
        "inset": {"rect": [0.5, 0.75, 1.0, 1.0], "size": [24, 24], "margin": [6, 6, 6, 6]},
    },
}


def load_slices() -> dict:
    if SLICE_CONFIG.exists():
        try:
            data = json.loads(SLICE_CONFIG.read_text(encoding="utf-8"))
            if isinstance(data, dict) and isinstance(data.get("textures"), dict):
                return data
        except Exception as exc:  # noqa: BLE001
            print(f"[WARN] invalid slice config, using defaults: {exc}")
    return DEFAULT_SLICES


def process_lamp(source_dir: Path, root: Path) -> str:
    src = source_dir / LAMP_NAME
    if not src.exists():
        return "missing"
    source_dst = root / "assets" / "sprite_sources" / "props" / LAMP_NAME
    source_dst.parent.mkdir(parents=True, exist_ok=True)
    shutil.copy2(src, source_dst)
    # T-043 Batch2：引魂灯运行期为 2× 画布 56×112（scale=0.5 → 逻辑 56px；硬边 alpha / ≤28 色 / #161b22 描边）
    sys.path.insert(0, str(TOOLS_DIR))
    import numpy as np  # type: ignore
    from build_refined_hero_2x import (  # type: ignore
        OUTLINE_RGB, add_ink_outline_inplace, box_downsample_premul, quantize_shared_palette,
    )

    im = Image.open(source_dst).convert("RGBA")
    bb = im.getchannel("A").getbbox()
    crop = im.crop(bb) if bb is not None else im
    tw, th = 56, 112
    scale = min(float(tw - 4) / float(max(1, crop.width)), float(th - 4) / float(max(1, crop.height)))
    nw = max(2, int(round(crop.width * scale)))
    nh = max(2, int(round(crop.height * scale)))
    arr = np.array(crop).astype(np.float32)
    rgb = arr[..., :3]
    a = arr[..., 3] / 255.0
    rgb[a < 0.01] = 0.0
    body = box_downsample_premul(rgb, a, nw, nh)
    canvas = Image.new("RGBA", (tw, th), (0, 0, 0, 0))
    canvas.alpha_composite(body, ((tw - nw) // 2, (th - nh) // 2))
    quant = quantize_shared_palette([canvas], max_colors=27)[0]
    final = add_ink_outline_inplace(quant, OUTLINE_RGB)
    runtime = root / "assets" / "sprites" / "props" / LAMP_NAME
    runtime.parent.mkdir(parents=True, exist_ok=True)
    final.save(runtime, format="PNG", optimize=False)
    used = final.getchannel("A").getbbox()
    used_h = (used[3] - used[1]) if used is not None else 0
    print(f"[LAMP] imported -> {runtime} ({final.size} used_h={used_h})")
    return "imported"


def process_ui_sheet(source_dir: Path, root: Path) -> str:
    src = source_dir / SHEET_NAME
    if not src.exists():
        return "missing"
    source_dst = root / "assets" / "sprite_sources" / "ui" / SHEET_NAME
    source_dst.parent.mkdir(parents=True, exist_ok=True)
    shutil.copy2(src, source_dst)
    sheet = Image.open(source_dst).convert("RGBA")
    sw, sh = sheet.size
    out_dir = root / "assets" / "sprites" / "ui" / "v8_1"
    out_dir.mkdir(parents=True, exist_ok=True)
    cfg = load_slices()
    textures = cfg.get("textures", {})
    manifest: dict = {}
    made: dict[str, str] = {}
    for key, item in textures.items():
        if not isinstance(item, dict):
            continue
        if "alias_of" in item:
            continue
        rect = item.get("rect", [0, 0, 1, 1])
        if len(rect) != 4:
            continue
        x0 = int(round(float(rect[0]) * sw))
        y0 = int(round(float(rect[1]) * sh))
        x1 = int(round(float(rect[2]) * sw))
        y1 = int(round(float(rect[3]) * sh))
        x0 = max(0, min(sw - 1, x0))
        y0 = max(0, min(sh - 1, y0))
        x1 = max(x0 + 1, min(sw, x1))
        y1 = max(y0 + 1, min(sh, y1))
        crop = sheet.crop((x0, y0, x1, y1))
        size = item.get("size", [32, 32])
        target_w = max(1, int(size[0]))
        target_h = max(1, int(size[1]))
        pixel = crop.resize((target_w, target_h), Image.Resampling.NEAREST)
        filename = f"{key}.9.png"
        pixel.save(out_dir / filename, format="PNG", optimize=False)
        margin = item.get("margin", [8, 8, 8, 8])
        manifest[key] = {
            "file": filename,
            "margin_left": float(margin[0]),
            "margin_top": float(margin[1]),
            "margin_right": float(margin[2]),
            "margin_bottom": float(margin[3]),
        }
        made[key] = filename
    for key, item in textures.items():
        if not isinstance(item, dict) or "alias_of" not in item:
            continue
        alias = str(item.get("alias_of", ""))
        if alias in made:
            filename = f"{key}.9.png"
            shutil.copy2(out_dir / made[alias], out_dir / filename)
            entry = dict(manifest[alias])
            entry["file"] = filename
            manifest[key] = entry
            made[key] = filename
    manifest_path = out_dir / "kit_manifest.json"
    manifest_path.write_text(json.dumps(manifest, ensure_ascii=False, indent=2), encoding="utf-8")
    print(f"[UI] imported {len(manifest)} nine-patch textures -> {out_dir}")
    return "imported"


def main() -> int:
    ap = argparse.ArgumentParser(description="Import Inkfall V8.1 UI kit & shrine lamp v2 from cloud drive")
    ap.add_argument("--source-dir", default="G:/我的云端硬盘", help="cloud drive source directory")
    ap.add_argument("--project-root", default=str(DEFAULT_ROOT), help="project root to write into")
    ap.add_argument("--check-only", action="store_true", help="only detect source availability")
    args = ap.parse_args()
    source_dir = Path(args.source_dir)
    root = Path(args.project_root)
    has_sheet = (source_dir / SHEET_NAME).exists()
    has_lamp = (source_dir / LAMP_NAME).exists()
    print(f"[V8.1-ASSETS] source_dir={source_dir}")
    print(f"[V8.1-ASSETS] {SHEET_NAME}: {'FOUND' if has_sheet else 'MISSING'} | {LAMP_NAME}: {'FOUND' if has_lamp else 'MISSING'}")
    if args.check_only:
        print("[V8.1-ASSETS] check-only done (fallback stays active for missing assets)")
        return 0
    if not has_sheet and not has_lamp:
        print("[V8.1-ASSETS] both assets missing -> keep procedural dark-ink/bronze UI + fallback lamp active")
        return 0
    if has_lamp:
        process_lamp(source_dir, root)
    if has_sheet:
        process_ui_sheet(source_dir, root)
    print("[V8.1-ASSETS] hot-replace import done; run Godot --headless --import to refresh textures")
    return 0


if __name__ == "__main__":
    sys.exit(main())
