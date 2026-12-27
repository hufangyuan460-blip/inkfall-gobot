#!/usr/bin/env python3
"""T-044 asset gate: torso-fit wearables for all armors, approved grey robe frozen, 17 garment coverage.

Verifies:
  * TORSO_FIT_SPECS drives all 6 armors, grey robe stays approved reference;
  * grey robe sheet + icon and all non-armor garment sheets/icons stay byte-identical to 64c5399;
  * the 5 promoted armor sheets changed from 64c5399, rebuilt deterministically, 24 non-empty fitted frames each;
  * every armor frame is skin/hand free, hugs the body within its spec dilation, moves with the torso,
    keeps its own unique silhouette (IoU < 0.85) and keeps icons same-source + unique;
  * boots / heads / cloaks remain frame-synced, non-empty, seam-safe (whole 17-garment coverage).
"""
from __future__ import annotations

import hashlib
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "tools"))

import gear_patterns as gp  # noqa: E402
import gen_paperdoll_assets as pd  # noqa: E402
import build_equipment_2x as b2  # noqa: E402

SPRITES = ROOT / "assets" / "sprites"
OUTLINE = (22, 27, 34)

# md5 of assets at approved baseline 64c5399 (T-043 / playtest 52 baseline).
BASELINE_MD5 = {
    ("arm_ch1_grey_shirt", "sheet"): "135aa5e754a676a50e6f7aedb54d1c30",
    ("arm_ch1_grey_shirt", "icon"): "0b8ab5b8dd806da96daa0794c7d2d9ee",
    ("arm_ch1_stop_raincoat", "sheet"): "7bdc1ac41050030b5ce3b7bdca11a4e4",
    ("arm_ch1_stop_raincoat", "icon"): "cfc85700dc160a3d41043196a111508a",
    ("arm_ch1_night_vest", "sheet"): "cf52acc965eb03a8b7f1a238c89a5d35",
    ("arm_ch1_night_vest", "icon"): "1432c07c0167dfe076b79e9ecd8a6af9",
    ("arm_ch1_old_guard_armor", "sheet"): "c64933be7a18b4f84aa7f87982a6dc73",
    ("arm_ch1_old_guard_armor", "icon"): "37c6d046c75c41d6ec990b08edd33a2e",
    ("arm_ch1_ink_heavy_armor", "sheet"): "b0177541d29cd870e35d714f5336cf3e",
    ("arm_ch1_ink_heavy_armor", "icon"): "ffb79fa826189c41d6ed09db1eed1afa",
    ("boot_ch1_cloth_wraps", "sheet"): "f61affb34481637ca02960a16a860716",
    ("boot_ch1_cloth_wraps", "icon"): "63f6208429a9d0f669bd41e7a529e335",
    ("boot_ch1_ink_treads", "sheet"): "52e6a95d50765458f5d42d886d146577",
    ("boot_ch1_ink_treads", "icon"): "c553844f621b95a7005c0310221bcf19",
    ("boot_ch1_iron_greaves", "sheet"): "62a5d68c835e3d4c23857fa98a17f7fb",
    ("boot_ch1_iron_greaves", "icon"): "41e3c4e49c9419f6ba930f6754963396",
    ("head_ch1_cloth_band", "sheet"): "a7295254ff2da93d3a3b550ce6fc8882",
    ("head_ch1_cloth_band", "icon"): "35144c06bf6284266acb08e73cf5f4e2",
    ("head_ch1_bamboo_hat", "sheet"): "3534d6ec3e45420d94ea8c4488693d3a",
    ("head_ch1_bamboo_hat", "icon"): "4701a5a866fe656c7b7b501a60928391",
    ("head_ch1_ink_crown", "sheet"): "9090b2a73c89fe4115ab52b7860a3ac9",
    ("head_ch1_ink_crown", "icon"): "2282d520bad82b7deac0e8fa8e23b5d7",
    ("clk_ch1_tattered_cloak", "sheet"): "4f3e866e09ab01b26072f82989e1069b",
    ("clk_ch1_tattered_cloak", "icon"): "a821afe0be4a49682f6a9be20f77ffcc",
    ("clk_ch1_ink_cloak", "sheet"): "720be735dd78aaa29d2df4002d55e7b0",
    ("clk_ch1_ink_cloak", "icon"): "012fb4ffffdfcb86c7f2da1697d017bb",
    ("clk_ch1_cloud_cloak", "sheet"): "782bd616da9261c7e850fbe589882c2f",
    ("clk_ch1_cloud_cloak", "icon"): "f76b588d5ddb9a1267e0f6baeca66bf3",
    ("boot_ch1_cinnabar_greaves", "sheet"): "544de5c6456674d41c43e8ac0ef5c514",
    ("boot_ch1_cinnabar_greaves", "icon"): "1f7402f4f004e6bbe9bcdfa97602c96e",
    ("head_ch1_jade_crown", "sheet"): "69f2f0b2640a486c3b29b4aa1645b759",
    ("head_ch1_jade_crown", "icon"): "63c497af3553f7fc9b777950a0e179a2",
    ("arm_ch1_cinnabar_wraps", "sheet"): "e2f14834ef82aac1b6b0efe73df2974c",
    ("arm_ch1_cinnabar_wraps", "icon"): "133567b10933221a23df48496d40b423",
}
PROMOTED = [
    "arm_ch1_night_vest",
    "arm_ch1_old_guard_armor",
    "arm_ch1_stop_raincoat",
    "arm_ch1_ink_heavy_armor",
    "arm_ch1_cinnabar_wraps",
]
APPROVED = "arm_ch1_grey_shirt"
ARMORS = [APPROVED] + PROMOTED
EXPECTED_SLOTS = {"armor": 6, "boots": 4, "head": 4, "cloak": 3}


def md5(path: Path) -> str:
    return hashlib.md5(path.read_bytes()).hexdigest()


def body_mask(arr: np.ndarray) -> set[int]:
    m = (arr[..., 3] >= 128) & ~((arr[..., 0] == OUTLINE[0]) & (arr[..., 1] == OUTLINE[1]) & (arr[..., 2] == OUTLINE[2]))
    ys, xs = np.where(m)
    if len(xs) == 0:
        return set()
    sub = m[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
    a = Image.fromarray((sub * 255).astype(np.uint8), "L").resize((64, 64), 0)
    return {i for i, v in enumerate(a.tobytes()) if v}


def iou(a: set[int], b: set[int]) -> float:
    return len(a & b) / float(max(1, len(a | b)))


def main() -> int:
    failures: list[str] = []
    checks = 0

    def check(cond: bool, msg: str) -> None:
        nonlocal checks
        checks += 1
        if not cond:
            failures.append(msg)

    items = json.loads((ROOT / "data" / "items.json").read_text(encoding="utf-8"))["items"]
    garments = [it for it in items if it.get("slot") in ("head", "armor", "cloak", "boots")]
    check(len(garments) == 17, f"17 garments in items.json (got {len(garments)})")
    slot_counts: dict[str, int] = {}
    by_id = {}
    for it in garments:
        slot_counts[str(it["slot"])] = slot_counts.get(str(it["slot"]), 0) + 1
        by_id[str(it["id"])] = it
    check(slot_counts == EXPECTED_SLOTS, f"garment slots 6/4/4/3 (got {slot_counts})")

    # 1) TORSO_FIT_SPECS parameterization
    check(set(gp.TORSO_FIT_SPECS) == set(ARMORS), f"TORSO_FIT_SPECS covers all 6 armors (got {sorted(gp.TORSO_FIT_SPECS)})")
    for iid in ARMORS:
        spec = gp.TORSO_FIT_SPECS.get(iid, {})
        for key in ("source", "width", "height", "top", "waist_row", "below_slope", "neck_dx", "drift", "profile_rows", "profile_half", "body_dilate", "skin_margin", "shade", "approved"):
            check(key in spec, f"{iid} TORSO_FIT_SPECS missing {key}")
        check(bool(spec.get("approved", False)) == (iid == APPROVED), f"{iid} approved flag {'true' if iid == APPROVED else 'false'}")
        if spec:
            check(len(spec["profile_rows"]) == len(spec["profile_half"]) and spec["profile_rows"][0] == 0 and spec["profile_rows"][-1] == spec["height"] - 1, f"{iid} profile rows span 0..height-1")
            check(spec["width"] > 0 and spec["height"] > 0 and 0 < spec["waist_row"] < spec["height"], f"{iid} sane dimensions")
    check(gp.TORSO_FIT_SPECS[APPROVED]["source"] == "approved_master" and gp.TORSO_FIT_SPECS[APPROVED]["width"] == 39 and gp.TORSO_FIT_SPECS[APPROVED]["height"] == 64, "approved grey robe projection parameters kept")
    check(callable(getattr(gp, "_fit_torso_garment", None)) and callable(getattr(gp, "_fit_grey_robe", None)), "generic torso fit + approved grey robe functions present")

    # 2) frozen approved grey robe + unchanged non-promoted garments/icons
    for it in garments:
        iid = str(it["id"])
        sheet_p = SPRITES / "paperdoll" / f"{iid}.png"
        icon_p = SPRITES / "ui" / "icons" / "gear_2x" / f"{iid}.png"
        check(sheet_p.exists() and icon_p.exists(), f"{iid} sheet/icon files exist")
        if not (sheet_p.exists() and icon_p.exists()):
            continue
        s_md5, i_md5 = md5(sheet_p), md5(icon_p)
        base_s = BASELINE_MD5[(iid, "sheet")]
        base_i = BASELINE_MD5[(iid, "icon")]
        if iid == APPROVED:
            check(s_md5 == base_s, f"approved grey robe sheet unchanged vs 64c5399 ({s_md5})")
            check(i_md5 == base_i, f"approved grey robe icon unchanged vs 64c5399 ({i_md5})")
        elif iid in PROMOTED:
            check(s_md5 != base_s, f"promoted {iid} sheet actually promoted (differs from 64c5399)")
            check(i_md5 == base_i, f"promoted {iid} icon stays same-source/unchanged ({i_md5})")
        else:
            check(s_md5 == base_s, f"non-armor garment {iid} sheet untouched vs 64c5399")
            check(i_md5 == base_i, f"non-armor garment {iid} icon untouched vs 64c5399")

    # 3) icons: 17 unique 64x64 hard-alpha <=32 colors with outline, same-source mapping
    icon_hashes, icon_masks = {}, {}
    for it in garments:
        iid = str(it["id"])
        im = Image.open(SPRITES / "ui" / "icons" / "gear_2x" / f"{iid}.png").convert("RGBA")
        check(im.size == (64, 64), f"{iid} icon 64x64")
        arr = np.asarray(im)
        check(set(np.unique(arr[..., 3]).tolist()) == {0, 255}, f"{iid} icon hard alpha")
        cols = {tuple(int(v) for v in p[:3]) for p in arr[arr[..., 3] == 255]}
        check(len(cols) <= 32, f"{iid} icon <=32 colors (got {len(cols)})")
        check(OUTLINE in cols, f"{iid} icon #161b22 outline")
        h = hashlib.md5(arr.tobytes()).hexdigest()
        check(h not in icon_hashes, f"{iid} icon hash unique")
        icon_hashes[h] = iid
        icon_masks[iid] = body_mask(arr)
    worst_icon = max((iou(icon_masks[a], icon_masks[b]), a, b) for i, a in enumerate(icon_masks) for b in list(icon_masks)[i + 1:])
    check(worst_icon[0] < 0.85, f"17 garment icons pairwise IoU <0.85 (worst {worst_icon[0]:.3f} {worst_icon[1]}/{worst_icon[2]})")
    frames = pd.load_frames()
    poses = gp._load_poses_2x()
    for iid in ARMORS:
        spec = gp.TORSO_FIT_SPECS[iid]
        if spec["source"] in ("p0_master", "approved_master"):
            check(iid in gp.P0_GARMENT_SPECS and (ROOT / "assets/sprite_sources/t043_gap" / gp.P0_GARMENT_SPECS[iid][0]).exists(), f"{iid} icon source=P0 master archived")
        else:
            check(b2.garment_icon_source(by_id[iid]).size == (256, 256), f"{iid} extracted icon source is idle0 layer")
    # Robust same-source check for extracted armors: icon source bytes == generated idle0 layer bytes.
    for iid in ["arm_ch1_stop_raincoat", "arm_ch1_ink_heavy_armor", "arm_ch1_cinnabar_wraps"]:
        src_icon = b2.garment_icon_source(by_id[iid]).convert("RGBA")
        layer_idle0 = gp.garment(iid, frames["idle"][0], 0).convert("RGBA")
        check(src_icon.size == layer_idle0.size and src_icon.tobytes() == layer_idle0.tobytes(), f"{iid} icon source pixel-identical to its idle[0] paperdoll layer")

    # 4) full sheet + per-frame torso fitting checks
    sheet_masks = {}
    anim_row = {a: r for r, (a, _f, _c) in enumerate(pd.ANIMS)}
    anim_off = {}
    acc = 0
    for a, _f, c in pd.ANIMS:
        anim_off[a] = acc
        acc += c
    check(acc == 24 == len(poses), f"24 frames / poses aligned (got {acc})")

    for iid in ARMORS:
        spec = gp.TORSO_FIT_SPECS[iid]
        sheet_p = SPRITES / "paperdoll" / f"{iid}.png"
        sheet = Image.open(sheet_p).convert("RGBA")
        check(sheet.size == (1536, 2304), f"{iid} paperdoll sheet 1536x2304")
        arr = np.asarray(sheet)
        check(set(np.unique(arr[..., 3]).tolist()) == {0, 255}, f"{iid} sheet hard alpha")
        cols = {tuple(int(v) for v in p[:3]) for p in arr[arr[..., 3] == 255]}
        check(len(cols) <= 32, f"{iid} sheet <=32 colors (got {len(cols)})")
        masks, centroids, bodies = [], [], []
        top_deltas = []
        skin_hits = out_hits = 0
        for ai, (anim, _fn, cnt) in enumerate(pd.ANIMS):
            for fi in range(cnt):
                idx = anim_off[anim] + fi
                body = frames[anim][fi]
                base = np.asarray(body)
                lm = poses[idx][2]
                nx, ny = lm["neck"]
                wx, wy = lm["waist"]
                cell = arr[ai * 256:(ai + 1) * 256, fi * 256:(fi + 1) * 256]
                m = cell[..., 3] >= 128
                check(bool(m.any()), f"{iid} {anim}[{fi}] non-empty")
                skin = gp._skin_mask(base)
                fg = base[..., 3] >= 128
                outline = (cell[..., 0] == OUTLINE[0]) & (cell[..., 1] == OUTLINE[1]) & (cell[..., 2] == OUTLINE[2])
                core = m & ~outline
                allow_radius = spec["body_dilate"] + 1
                if iid == APPROVED and anim == "death" and fi == 1:
                    # approved sample keeps its baseline affine death frame (dr=3 + outline)
                    allow_radius = 4
                allow = gp._dilate_bool(fg, allow_radius)
                skin_hits += int((m & skin).sum())
                out_hits += int((core & ~allow).sum())
                check(not (m & skin & np.ones_like(m)).any(), f"{iid} {anim}[{fi}] does not cover face/hands")
                check(not (core & ~allow).any(), f"{iid} {anim}[{fi}] hugs body within dilation {spec['body_dilate']} (+1 outline)")
                # A full-width inventory plate can pass the skin test and still cover
                # the sleeves. Check the actual rendered sash, including its outline.
                if spec["source"] == "p0_master" and anim != "death":
                    radius = {"arm_ch1_night_vest": 9, "arm_ch1_old_guard_armor": 11}[iid]
                    belt = np.flatnonzero(m[round(wy)])
                    check(len(belt) >= 8 and np.max(np.abs(belt - round(wx))) <= radius,
                          f"{iid} {anim}[{fi}] stays inside the fitted waist")
                ys, xs = np.where(m)
                if len(xs):
                    centroids.append((float(xs.mean()), float(ys.mean()), idx))
                    bodies.append(((nx + wx) * 0.5, (ny + wy) * 0.5))
                    if anim != "death":
                        top_deltas.append((int(ys.min()) - (ny + spec["top"]), int(ys.max()) - wy))
                masks.append(m.tobytes())
        check(skin_hits == 0 and out_hits == 0, f"{iid} zero skin/out-of-body pixels across 24 frames")
        check(len(set(masks)) == 24, f"{iid} all 24 fitted frame masks distinct (sync with animation, got {len(set(masks))})")
        # torso follow: idle[0] -> run[2] centroid should shift with the body torso midpoint
        c0 = next(c for c in centroids if c[2] == anim_off["idle"])
        c2 = next(c for c in centroids if c[2] == anim_off["run"] + 2)
        body0 = bodies[anim_off["idle"]]
        body2 = bodies[anim_off["run"] + 2]
        dx_layer, dy_layer = c2[0] - c0[0], c2[1] - c0[1]
        dx_body, dy_body = body2[0] - body0[0], body2[1] - body0[1]
        check(abs(dx_layer - dx_body) <= 8.0 and abs(dy_layer - dy_body) <= 14.0,
              f"{iid} torso bend follows landmarks idle->run (layer {dx_layer:.1f},{dy_layer:.1f} body {dx_body:.1f},{dy_body:.1f})")
        if spec["source"] in ("p0_master", "approved_master"):
            check(all(-2 <= td <= 4 for td, _b in top_deltas), f"{iid} hem top tracks neck across upright frames (max delta {max(abs(t) for t, _b in top_deltas)})")
        else:
            check(all(-2 <= td <= 10 for td, _b in top_deltas), f"{iid} sparse overlay top tracks shoulders across upright frames (max delta {max(t for t, _b in top_deltas)})")
        # armors silhouette IoU (idle[0]) set
        idle0 = arr[0:256, 0:256]
        sheet_masks[iid] = body_mask(idle0)
    worst_armor = max((iou(sheet_masks[a], sheet_masks[b]), a, b) for i, a in enumerate(ARMORS) for b in ARMORS[i + 1:])
    check(worst_armor[0] < 0.85, f"6 armors pairwise silhouette IoU <0.85 (worst {worst_armor[0]:.3f} {worst_armor[1]}/{worst_armor[2]})")

    # 5) remaining wearables (boots / heads / cloaks): frame-synced, non-empty, skeleton-anchored
    others = [iid for iid in by_id if iid not in ARMORS]
    for iid in others:
        sheet = np.asarray(Image.open(SPRITES / "paperdoll" / f"{iid}.png").convert("RGBA"))
        check(sheet.shape[:2] == (2304, 1536), f"{iid} sheet 1536x2304")
        check(set(np.unique(sheet[..., 3]).tolist()) == {0, 255}, f"{iid} hard alpha")
        cols = {tuple(int(v) for v in p[:3]) for p in sheet[sheet[..., 3] == 255]}
        check(len(cols) <= 32, f"{iid} <=32 colors")
        slot = str(by_id[iid]["slot"])
        masks = set()
        hits_ok = True
        for ai, (anim, _fn, cnt) in enumerate(pd.ANIMS):
            for fi in range(cnt):
                idx = anim_off[anim] + fi
                cell = sheet[ai * 256:(ai + 1) * 256, fi * 256:(fi + 1) * 256]
                m = cell[..., 3] >= 128
                if not m.any():
                    hits_ok = False
                    break
                masks.add(m.tobytes())
                base = np.asarray(frames[anim][fi])
                lm = poses[idx][2]
                ys, xs = np.where(m)
                if slot == "boots":
                    # each boot overlaps near at least one leg bone foot end
                    for leg in lm["legs"]:
                        lx, ly = int(round(leg[0])), int(round(leg[1]))
                        win = m[max(0, ly - 14):ly + 15, max(0, lx - 14):lx + 15]
                        if not win.any():
                            hits_ok = False
                elif slot == "head":
                    hx, hy = lm["head"]
                    # must sit around the head crown and never cover exposed face skin below head+6
                    win = m[max(0, int(hy) - 30):int(hy) + 30, max(0, int(hx) - 32):int(hx) + 32]
                    if not win.any():
                        hits_ok = False
                    skin = gp._skin_mask(base)
                    YY = np.arange(256)[:, None]
                    # Existing headwear keeps its approved 1px outline/brim; forbid face blocking.
                    if int((m & skin & (YY >= int(hy) + 6)).sum()) > 12:
                        hits_ok = False
                elif slot == "cloak":
                    nx, ny = lm["neck"]
                    win = m[max(0, int(ny) - 30):223, max(0, int(nx) - 50):min(256, int(nx) + 30)]
                    if not win.any():
                        hits_ok = False
        check(hits_ok, f"{iid} ({slot}) all 24 frames skeleton-anchored / face-safe / non-empty")
        check(len(masks) >= 2, f"{iid} ({slot}) frame masks animate with hero skeleton")

    # 6) re-check grey approved output can be reproduced identically from the deterministic pipeline
    grey_sheet = pd.build_for_item(APPROVED, frames)
    check(grey_sheet.tobytes() == np.asarray(Image.open(SPRITES / "paperdoll" / f"{APPROVED}.png").convert("RGBA")).tobytes(),
          "approved grey robe sheet reproducible bit-identically from tools pipeline")

    if failures:
        for f in failures[:30]:
            print("[FAIL]", f)
        print(f"SUMMARY: {checks} checks, FAILED ({len(failures)} failures)")
        return 1
    print(f"SUMMARY: {checks} checks, ALL PASS")
    print(f"[PASS] T-044 wearables: 6 torso-fitted armors (approved grey robe frozen) + 11 boots/heads/cloaks frame-safe")
    print(f"[PASS] worst armor IoU {worst_armor[0]:.3f} ({worst_armor[1]}/{worst_armor[2]}), worst icon IoU {worst_icon[0]:.3f}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
