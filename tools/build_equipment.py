"""Build/verify all equipment from the native drawings. Run at the project root."""
import json
import sys
from pathlib import Path
from PIL import Image
from gear_patterns import weapon, charm, icon_for, MOUNTS
import gen_paperdoll_assets as pd

ROOT = pd.ROOT
OUT = ROOT/'artifacts/screenshots/equipment'
GEAR = [i for i in json.loads((ROOT/'data/items.json').read_text(encoding='utf8'))['items']
        if i['category']=='equipment']


def asset(path, image, write):
    dest = ROOT / path.removeprefix('res://')
    if write:
        image.save(dest)
    with Image.open(dest) as file:
        assert file.size == image.size and file.convert('RGBA').tobytes()==image.tobytes(), path
    assert {a for _,a in image.getchannel('A').getcolors()} == {0,255}
    assert len(image.getcolors())<=29, path


def mask(im):
    # Align bounding boxes, ignoring palette, translation and uniform scale.
    a=im.getchannel('A')
    a=a.crop(a.getbbox()).resize((64,64),0)
    return {i for i,v in enumerate(a.tobytes()) if v}


def generate(write=False):
    frames=pd.load_frames()
    atlas=Image.new('RGBA',(8*96,7*70),'#25313c')
    groups={}
    used=set()
    lines=['id,slot,type,source,icon,closest_id,mask_iou']
    manifest={}
    for index,item in enumerate(sorted(GEAR,key=lambda i:(i.get('weapon_type',i['slot']),i['id']))):
        key,slot=item['id'],item['slot']
        group=item.get('weapon_type',slot)
        path=item.get('paperdoll_sheet','')
        if slot=='weapon':
            source=weapon(item)
            assert item['pixel_sprite_path']==path==item['mount_sprite_path']
            assert item['pixel_source_icon']==item['icon_path']
            gp=item['pixel_grip_pivot_px']
            assert tuple(gp)==MOUNTS[group][0] and source.getpixel(tuple(gp))[3]==255
            asset(path,source,write)
        elif slot=='trinket':
            source=charm(item)
        else:
            sheet=pd.build_for_item(key,frames)
            asset(path,sheet,write)
            source=sheet.crop((0,0,128,128))
        icon,gp=icon_for(item,source)
        asset(item['icon_path'],icon,write)
        if gp:
            assert gp==item['grip_pivot_px'] and icon.getpixel(tuple(gp))[3]==255
        assert item['icon_path'] not in used and path not in used
        used.add(item['icon_path'])
        if path:
            used.add(path)
        groups.setdefault(group,{})[key]=mask(source)
        x,y=index%8*96,index//8*70
        preview=source.crop(source.getbbox())
        if slot in ('armor','cloak','head','boots'):
            preview=frames['idle'][0].copy()
            if slot=='cloak':
                preview=Image.alpha_composite(source,preview)
            else:
                preview.alpha_composite(source)
            preview=preview.crop(preview.getbbox())
        atlas.alpha_composite(preview,(x+35-preview.width//2,y+35-preview.height//2))
        atlas.alpha_composite(icon.resize((24,24),0),(x+71,y+23))
        manifest[key]=[key,slot,group,path or 'charm()',item['icon_path']]
    for group,masks in groups.items():
        for key,a in masks.items():
            overlap,near=max((len(a&b)/len(a|b),other) for other,b in masks.items() if other!=key)
            lines.append(','.join(manifest[key]+[near,f'{overlap:.4f}']))
            assert overlap<.85,(key,near,overlap)
    if write:
        atlas.resize((2304,1470),0).save(OUT/'atlas.png')
        (OUT/'coverage.csv').write_text('\n'.join(lines)+'\n',encoding='utf8')
    else:
        assert (OUT/'coverage.csv').read_text().splitlines()==lines
    print('Equipment source, icon and silhouettes OK:',len(GEAR))


if __name__=='__main__':
    generate('--write' in sys.argv)
