"""Build/verify all equipment from the native drawings. Run at the project root."""
import json
import sys
from pathlib import Path
from PIL import Image
import numpy as np
from gear_patterns import icon_for, POSES
import gen_paperdoll_assets as pd
import build_equipment_2x as b2

ROOT = pd.ROOT
OUT = ROOT / 'artifacts/screenshots/equipment'
GEAR = [i for i in json.loads((ROOT / 'data/items.json').read_text(encoding='utf8'))['items']
        if i['category'] == 'equipment']


def asset(path, image, write):
    dest = ROOT / path.removeprefix('res://')
    if write:
        image.save(dest)
    with Image.open(dest) as file:
        assert file.size == image.size and file.convert('RGBA').tobytes() == image.tobytes(), path
    assert {a for _, a in image.getchannel('A').getcolors()} == {0, 255}, path
    cols = image.getcolors(maxcolors=65536) or []
    assert len(cols) <= 29, (path, len(cols))


def mask(im):
    # Align bounding boxes, ignoring palette, translation and uniform scale.
    # T-043 Batch3: compare the body silhouette without the uniform #161b22 rim.
    arr = np.array(im.convert('RGBA'))
    m = (arr[..., 3] > 0) & ~((arr[..., 0] == 22) & (arr[..., 1] == 27) & (arr[..., 2] == 34))
    ys, xs = np.where(m)
    if len(xs) == 0:
        return set()
    sub = m[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
    a = Image.fromarray((sub * 255).astype(np.uint8), 'L').resize((64, 64), 0)
    return {i for i, v in enumerate(a.tobytes()) if v}


def verify_seams(key, sheet, frames):
    """Test the exported 256x256 cells against the body around the crown and both shins."""
    index = 0
    counts = []
    rad = 10  # 2x equivalent of old 4px radius around landmark
    for row, (anim, _, count) in enumerate(pd.ANIMS):
        for col in range(count):
            body = frames[anim][col]
            pose = POSES[index]
            if key.startswith('head_'):
                centers = [(pose[0], pose[1] + 2)]
            else:
                centers = [(pose[i], pose[i + 1] + 2) for i in (6, 12)]
            for x, y in centers:
                overlap = sum(
                    body.getpixel((u, v))[3] > 0 and
                    sheet.getpixel((u + col * pd.CELL, v + row * pd.CELL))[3] > 0
                    for u in range(max(0, x - rad), min(pd.CELL, x + rad + 1))
                    for v in range(max(0, y - rad), min(pd.CELL, y + rad + 1))
                )
                min_req = 12 if key in ('head_ch1_ink_crown', 'head_ch1_jade_crown') else 32
                assert overlap >= min_req, (key, anim, col, x, y, overlap)
                counts.append(overlap)
            index += 1
    assert index == len(POSES)
    print(f'{key}: {len(counts)} seam checks, minimum {min(counts)}/{(2 * rad + 1) ** 2}')


def generate(write=False):
    frames = pd.load_frames()
    atlas = Image.new('RGBA', (8 * 96, 7 * 70), '#25313c')
    groups = {}
    used = set()
    lines = ['id,slot,type,source,icon,closest_id,mask_iou']
    manifest = {}
    for index, item in enumerate(sorted(GEAR, key=lambda i: (i.get('weapon_type', i['slot']), i['id']))):
        key, slot = item['id'], item['slot']
        group = item.get('weapon_type', slot)
        path = item.get('paperdoll_sheet', '')
        if slot == 'weapon':
            source, _pivot = b2.build_weapon_2x(item)
            assert item['pixel_sprite_path'] == path == item['mount_sprite_path']
            assert item['pixel_source_icon'] == item['icon_path']
            gp = item['pixel_grip_pivot_px']
            assert tuple(gp) == b2.PIVOT_2X[group] and source.getpixel(tuple(gp))[3] == 255
            asset(path, source, write)
            silhouette = source
            icon_source = source
        elif slot == 'trinket':
            source = b2.load_trinket_source(item)
            silhouette = source
            icon_source = source
        else:
            sheet = pd.build_for_item(key, frames)
            asset(path, sheet, write)
            if slot in ('head', 'boots'):
                verify_seams(key, sheet, frames)
            silhouette = sheet.crop((0, 0, pd.CELL, pd.CELL))
            icon_source = b2.garment_icon_source(item)
        icon, gp = icon_for(item, icon_source)
        asset(item['icon_path'], icon, write)
        if gp:
            assert gp == item['grip_pivot_px'] and icon.getpixel(tuple(gp))[3] == 255
        assert item['icon_path'] not in used and path not in used
        used.add(item['icon_path'])
        if path:
            used.add(path)
        groups.setdefault(group, {})[key] = mask(silhouette)
        x, y = index % 8 * 96, index // 8 * 70
        preview = silhouette.crop(silhouette.getbbox())
        if slot == 'trinket' and preview.height > 62:
            nw = max(1, round(preview.width * 62 / preview.height))
            preview = preview.resize((nw, 62), 0)
        if slot in ('armor', 'cloak', 'head', 'boots'):
            preview = frames['idle'][0].copy()
            if slot == 'cloak':
                preview = Image.alpha_composite(silhouette, preview)
            else:
                preview.alpha_composite(silhouette)
            preview = preview.crop(preview.getbbox())
            # Fit 112px 2x preview neatly into the 96x70 atlas cell
            if preview.height > 62:
                nw = max(1, round(preview.width * 62 / preview.height))
                preview = preview.resize((nw, 62), 0)
        atlas.alpha_composite(preview, (x + 35 - preview.width // 2, y + 35 - preview.height // 2))
        atlas.alpha_composite(icon.resize((24, 24), 0), (x + 71, y + 23))
        manifest[key] = [key, slot, group, path or 'charm()', item['icon_path']]
    for group, masks in groups.items():
        for key, a in masks.items():
            overlap, near = max((len(a & b) / len(a | b), other) for other, b in masks.items() if other != key)
            lines.append(','.join(manifest[key] + [near, f'{overlap:.4f}']))
            assert overlap < .85, (key, near, overlap)
    if write:
        OUT.mkdir(parents=True, exist_ok=True)
        atlas.resize((2304, 1470), 0).save(OUT / 'atlas.png')
        (OUT / 'coverage.csv').write_text('\n'.join(lines) + '\n', encoding='utf8')
    else:
        assert (OUT / 'coverage.csv').read_text().splitlines() == lines
    print('Equipment source, icon and silhouettes OK:', len(GEAR))


if __name__ == '__main__':
    generate('--write' in sys.argv)
