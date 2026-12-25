"""Inkfall native pixel patterns. All coordinates are in the 1:1 gameplay grid.
Weapon +X points from the pommel to the striking end, +Y is the cutting edge.
"""
from PIL import Image, ImageDraw, ImageFilter

INK, DARK, BLUE, IRON, STEEL, SILVER = '#0d1014','#202630','#404b51','#637381','#91a3ad','#bdcdd4'
BROWN, GOLD, HONEY = '#583936','#aa7446','#d4ad70'
JADE, ICE, RED, ROSE = '#478c83','#7cb7bc','#ae443b','#d47a5c'
BONE, MOSS, VIOLET = '#d7caaa','#939957','#907296'

# Grip in source pixels, offset from the animated shoulder, signed rotation in Godot.
MOUNTS = {
    'sword': ((9, 8), (7, 3), 133),
    'greatsword': ((11, 10), (6, 4), 135),
    'hammer': ((11, 12), (9, 3), 128),
    'spear': ((32, 7), (-2, 10), -45),
    'ranged_dart': ((4, 10), (-7, 17), 131),
}


def outline(im):
    mask = im.getchannel('A')
    rim = Image.new('RGBA', im.size, INK)
    rim.putalpha(mask.filter(ImageFilter.MaxFilter(3)))
    rim.alpha_composite(im)
    return rim


def weapon(item):
    name = item['id'].split('_', 2)[2]
    kind = item['weapon_type']
    gx, y = MOUNTS[kind][0]
    w = dict(sword=42, greatsword=54, hammer=46, spear=68, ranged_dart=22)[kind]
    im = Image.new('RGBA', (w, y*2+1))
    d = ImageDraw.Draw(im)

    def line(color, *points, width=1):
        d.line([(x, y+v) for x,v in zip(points[::2],points[1::2])], color, width)

    def face(color, *points):
        d.polygon([(x, y+v) for x,v in zip(points[::2],points[1::2])], color)

    def stud(x, v, r, c):
        d.ellipse((x-r,y+v-r,x+r,y+v+r), c)
        d.point((x,y+v-r+1), BONE)

    if kind == 'spear':
        # Five heads: willow leaf, crescent hook, fork, reed lance, barbed harpoon.
        accent = dict(patrol_spear=JADE, halberd="#bc913d", crimson_spear=RED,
                      reed_spear=MOSS, ferry_spear=ICE)[name]
        line(IRON if name=='ferry_spear' else BLUE,1,0,60,0)
        line(IRON,12,0,45,0)
        line(STEEL,6,0,9,0)
        line(STEEL,1,0,4,0)
        for x in [5,26,28,30,32,34,36,50,51]:
            line(accent,x,0,x,0)
        if name == 'patrol_spear':
            # Willow point: sharpen both bevels independently. A one-pixel
            # white rim alone is lost at 45 degrees under nearest sampling.
            face(JADE,43,4,47,1,45,-1,50,-2,52,0,50,2,47,2)
            line(BLUE,46,2,50,0)
            line(IRON,50,-1,52,-1,52,1,50,1,50,-1)
            line('#799797',51,-1,51,1)
            for x,r in enumerate((1,2,3,3,3,3,2,2,2,1,1,1,0,0),53):
                line(BLUE,x,-r,x,r)
                if r:
                    line(IRON,x,-r,x,-1)
                    line(STEEL if x>53 else IRON,x,r,x,r)
            line(SILVER,54,0,64,0)
            line(BONE,65,0,66,0)
            line(ICE,55,2,60,1)
        elif name == 'halberd':
            face(BLUE,50,0,55,-3,60,-4,57,-2,54,0,56,3,60,4,55,4)
            line(IRON,52,-1,56,-4,61,-5)
            line(IRON,53,1,55,4,60,5)
            face(IRON,55,-1,59,-2,66,0,59,2,55,1)
            line(SILVER,55,0,66,0)
            line(STEEL,56,1,60,2)
            line(accent,45,3,51,0,46,-2,width=2)
        elif name == 'crimson_spear':
            face(IRON,52,0,57,-2,62,-2,59,0,62,2,57,2)
            face(IRON,56,-2,61,-1,66,0,61,1,56,2)
            line(SILVER,54,0,66,0)
            line(accent,42,-4,48,-3,53,0,49,3,44,4,width=2)
            line(accent,46,0,51,0)
        elif name == 'reed_spear':
            for x in range(7,48,7):
                line(MOSS,x,-1,x,1)
            face(MOSS,47,0,54,-3,66,0,55,2)
            line(BONE,49,0,65,0)
            line(IRON,55,1,62,1)
            line(MOSS,48,-1,43,-4,37,-5,42,-3,48,-1)
        else:
            face(IRON,48,0,55,-1,57,-4,59,-2,66,0,57,2,52,5,54,1)
            line(SILVER,49,0,65,0)
            line(STEEL,55,-1,61,-1)
            line(ICE,52,5,57,1,61,1)
            line(ICE,48,0,44,3,40,3,42,1,46,1)
        return outline(im)

    accent = {
        'nameless_sword':GOLD, 'bamboo_blade':MOSS, 'frost_sword':ICE, 'xuanmo_sword':JADE,
        'xuanmo_greatsword':JADE, 'stone_greatsword':HONEY, 'iron_greatsword':IRON,
        'bell_greatsword':GOLD, 'warhammer':HONEY, 'mountain_hammer':GOLD,
        'iron_hammer':ICE, 'breaker_hammer':JADE, 'bell_hammer':GOLD,
        'bamboo_dart':MOSS, 'ink_dart':JADE, 'frost_dart':ICE, 'shadow_dart':VIOLET
    }.get(name,RED)
    guard = gx+4
    line(BLUE,1,0,guard+2,0,width=3)
    line(IRON,2,-1,guard,-1)
    for x in range(4,guard,3):
        line(accent,x,1,x+1,-1)
    if kind in ('sword','greatsword','hammer'):
        # Filigree, a flat end cap and a threaded toggled pommel remain visible
        # above the shoulder even when the guard is covered by the body.
        line(DARK,1,0,6,0)
        line(accent,2,-1,2,1)
        line(STEEL,1,-1,1,1)
        line(accent,5,-1,5,1)
        if kind=='hammer':
            line(IRON,2,-2,3,-2,3,2,2,2)
            line(ICE if name=='iron_hammer' else HONEY,2,-1,2,0)
        elif kind=='greatsword':
            stud(3,0,2,accent)
            stud(3,0,1,DARK)
        else:
            line(accent,3,-1,3,-3,6,-5)
            line(accent,4,-2,6,-3)
    else:
        stud(3,0,2,accent)
    if kind in ('sword','greatsword'):
        # Each point describes a distinct spine, bevel, break or fuller.
        profiles = {
            'nameless_sword': (13,-2,32,-2,35,-1,40,0,35,1,31,2,13,2),
            'bamboo_blade': (13,0,31,-1,40,-4,37,0,28,2,13,2),
            'frost_sword': (13,-2,17,-3,20,-1,29,-1,33,-2,40,0,32,3,29,1,19,1,16,3,13,2),
            'xuanmo_sword': (13,-1,20,-2,25,0,33,-1,40,-4,35,1,24,3,18,1,13,2),
            'crimson_sword': (13,-2,22,-2,27,-4,25,-1,35,-1,40,1,28,2,20,2,16,4,13,2),
            'iron_greatsword': (15,-3,45,-3,52,2,47,3,15,3),
            'xuanmo_greatsword': (15,-3,21,-5,24,-3,40,-3,45,-5,52,0,43,5,22,5,15,3),
            'stone_greatsword': (15,-2,19,-6,48,-6,52,-3,52,5,39,5,36,3,35,5,18,5),
            'bridge_remnant': (15,-4,24,-4,29,-2,31,-4,48,-4,44,0,52,-1,47,4,26,4,22,6,15,4),
            'bell_greatsword': (15,-1,25,-2,33,-4,42,-7,47,-6,52,0,46,6,36,5,30,3,15,2),
        }
        face(BLUE,*profiles[name])
        for x in range(guard+1,w-1):
            ys = [v for v in range(-y,y+1) if im.getpixel((x,y+v))[3]]
            if not ys:
                continue
            lo,hi=min(ys),max(ys)
            line(IRON,x,lo,x,lo)
            if hi-lo>=4:
                line(STEEL,x,hi-1,x,hi-1)
            line(SILVER if name!='bamboo_blade' else HONEY,x,hi,x,hi)
        if name=='bamboo_blade':
            for x in (18,24,30):
                line(MOSS,x,0,x+1,1)
            line(MOSS,10,0,6,4,1,5,6,2)
            line(STEEL,15,-1,30,0,36,-1)
        elif name=='nameless_sword':
            # Explicit stepped bevels prevent polygon scan conversion from
            # dropping the last four columns down to an equal-width stick.
            for x,(lo,hi) in enumerate([(2,2)]*3+[(1,2)]*2+[(1,1)]*2+[(0,1)]*2+[(0,0)]*2,30):
                line((0,0,0,0),x,-2,x,2)
                line(BLUE,x,-lo,x,hi)
                line(SILVER,x,hi,x,hi)
            line(IRON,14,-1,36,-1)
            line(STEEL,15,0,37,0)
            line(DARK,15,1,34,1)
            line(GOLD,13,-4,13,4)
            line(HONEY,14,0,16,0)
        elif name=='frost_sword':
            line(ICE,14,0,33,0,40,0)
            line(ICE,9,-6,14,-3,15,0,13,4,9,6)
        elif name in ('xuanmo_sword','xuanmo_greatsword'):
            line(JADE,guard-4,-6,guard,0,guard+5,5,width=2)
            if kind=='sword':
                line(STEEL,27,0,35,-1,40,-4)
            line(JADE,guard+2,0,guard+7,0,guard+10,1,guard+15,1)
            stud(guard+6,0,2,JADE)
            if kind=='greatsword':
                line(DARK,27,0,39,0,44,-2,width=2)
                line(ICE,28,0,38,0)
        elif name=='stone_greatsword':
            for x in [22,29,41]:
                line(DARK,x,-5,x+2,-3,x,-1,x+3,1)
            line(GOLD,22,2,31,2)
            line(BROWN,16,-6,16,5,width=3)
        elif name=='bridge_remnant':
            line(RED,6,1,4,6,1,8,5,7,8,1)
            line(RED,17,-2,30,1,35,-2,34,0,43,1)
            face(ROSE,11,-7,18,-3,15,0,18,4,12,7,14,2,14,-2)
        elif name=='bell_greatsword':
            for x,r in ((27,1),(36,2),(44,3)):
                stud(x,0,r,GOLD)
                stud(x,0,r-1,DARK)
            line(GOLD,15,-4,19,-2,19,2,15,4)
        elif name=='crimson_sword':
            line(RED,1,6,6,4,9,0)
            line(STEEL,28,-1,36,0,40,1)
            line(RED,15,0,23,-1,20,1,29,0)
            face(RED,10,-5,17,-3,13,0,16,4,19,5,12,4)
        else:
            radius = 4 if kind=='sword' else 7
            line(accent,guard,-radius,guard,radius,width=2)
            line(STEEL,guard-1,-radius,guard-1,radius)
            if kind=='greatsword':
                line(DARK,17,-1,40,-1)
                for x in (20,23,26):
                    line(IRON,x,-2,x+1,0)
        stud(guard,0,1,accent)
    elif kind=='hammer':
        line(BLUE if name=='iron_hammer' else BROWN,12,0,40,0,width=3)
        line(IRON,12,-1,40,-1)
        line(accent,13,-1,13,1,width=2)
        line(accent,28,-2,28,2,width=2)
        heads = {
            'warhammer':(29,-6,32,-9,42,-9,44,-6,42,-3,42,3,44,6,42,9,32,9,29,6,32,2,32,-2),
            'mountain_hammer':(30,-4,33,-6,42,-6,44,-4,44,3,41,5,30,5),
            'iron_hammer':(34,-10,39,-10,39,-6,42,-4,42,4,44,5,44,9,30,9,30,5,33,4,33,-4,35,-6),
            'breaker_hammer':(30,-1,34,-5,42,-10,40,-4,38,-2,44,1,42,7,37,9,29,6,32,1),
            'crimson_hammer':(28,-5,33,-11,37,-7,42,-10,44,-7,40,-3,42,1,44,8,39,7,35,11,29,8,32,4,30,1),
            'bell_hammer':(29,0,30,-5,35,-8,40,-6,40,-9,42,-9,44,-5,44,10,42,10,42,7,35,8,30,5),
        }
        shape = heads[name]
        face(BLUE,*shape)
        line(STEEL,*shape,shape[0],shape[1])
        if name=='bell_hammer':
            for x in (34,39,42):
                line(GOLD,x,-6,x,6,width=2)
            for v in (-4,0,4):
                stud(37,v,1,HONEY)
        elif name=='mountain_hammer':
            line(GOLD,32,2,35,-2,37,1,40,-4,43,2)
            line(IRON,31,3,42,3)
        elif name=='iron_hammer':
            for v in (-8,5,8):
                line(SILVER,35 if v<0 else 31,v,38 if v<0 else 43,v)
            line(DARK,36,-5,36,4,width=2)
        elif name=='breaker_hammer':
            line(ICE,31,5,37,2,41,5,width=2)
            line(JADE,34,5,38,6,41,5)
            line(JADE,29,-2,24,-5,18,-4,24,-3)
        else:
            for v in (-1,1):
                line(accent,32,6*v,37,4*v,41,6*v,width=2)
                line(SILVER,34,8*v,40,8*v)
            stud(37,0,3,accent)
            stud(37,0,1,DARK)
            if name=='crimson_hammer':
                line(RED,30,0,26,5,20,7,23,5,24,3,28,0,width=2)
                line(RED,31,-4,39,3,37,0,41,-2)
        # Insert eight native shaft pixels between the grip and head.
        # Do not scale the engraved head or the pommel.
        long_haft = Image.new('RGBA',(54,im.height))
        long_haft.paste(im.crop((0,0,16,im.height)))
        long_haft.paste(im.crop((15,0,16,im.height)).resize((8,im.height),0),(16,0))
        long_haft.paste(im.crop((16,0,46,im.height)),(24,0))
        im = long_haft
    else:
        if name=='bamboo_dart':
            face(MOSS,1,-4,8,-1,14,-2,20,0,13,2,8,1,1,4,3,0)
            line(BONE,8,0,20,0)
        elif name=='shadow_dart':
            for v in (-5,0,5):
                face(VIOLET,5,0,13,v-2,20,v,13,v+1)
                line(STEEL,6,0,19,v)
        elif name=='ink_dart':
            face(BLUE,1,-3,9,-4,13,0,9,5,1,3)
            for v in (-5,-2,2):
                line(JADE,9,v+2,18,v,width=2)
                line(SILVER,14,v+1,20,v)
            line(ICE,7,-4,7,4)
        elif name=='frost_dart':
            # Half-open folding fan, scalloped ice edge and three exposed ribs.
            face(BLUE,3,0,10,-8,17,-6,19,0,16,4,9,2)
            face(ICE,9,-7,10,-9,14,-7,17,-8,18,-4,20,0,16,4,15,1,16,-3,13,-5)
            for x,v in [(10,-8),(16,-6),(19,0),(16,4)]:
                line(SILVER,5,0,x,v)
            line(JADE,5,1,4,4,1,6)
        elif name=='crimson_dart':
            for v in range(-8,9,4):
                tip=20-abs(v)//2
                face(accent,3,0,tip-3,v-1,tip,v,tip-4,min(9,v+2))
                line(ROSE,6,0,tip,v)
            line(RED,4,1,2,6,6,8,5,5,3,4,width=2)
            line(GOLD,9,-3,11,0,9,3)
        else:
            raise ValueError(name)
        stud(4,0,1,accent)
    return outline(im)

# Topknot, neck, waist and the two pairs of (shin, heel, toe) per pose.
# Separate foreshortened/suspended feet are important on the contact transitions.
POSES = [
    *((66,56,66,67+b,66,82+b, 61,101,60,109,58,111, 69,100,69,107,73,109) for b in (0,-1,-1,0)),
    (73,58,70,70,65,85, 54,99,46,103,45,107, 74,99,78,110,84,108),
    (79,59,75,71,69,85, 61,99,54,108,57,111, 79,94,72,103,75,107),
    (74,58,71,70,65,85, 53,99,46,103,45,107, 75,99,79,110,85,108),
    (79,59,75,71,69,85, 61,99,56,108,59,111, 78,94,71,103,74,107),
    (74,54,70,66,67,80, 59,100,54,109,56,111, 77,93,72,99,75,103),
    (69,52,67,64,65,79, 70,89,72,98,75,100, 66,100,69,108,71,111),
    (66,56,64,68,65,83, 54,100,54,108,49,110, 75,99,80,109,82,111),
    (71,58,69,70,66,85, 53,100,46,109,44,111, 80,100,79,108,85,110),
    (66,55,65,67,66,84, 56,100,50,109,48,111, 77,99,76,107,82,109),
    (66,53,65,65,65,81, 57,100,53,109,51,111, 74,99,75,107,80,109),
    (66,56,64,68,65,83, 54,100,52,108,47,110, 75,100,78,109,81,111),
    (72,56,69,68,66,84, 54,100,48,109,46,111, 78,100,79,108,84,110),
    (70,59,68,70,66,85, 54,100,48,109,46,111, 76,100,78,108,84,110),
    (66,54,65,66,66,82, 58,100,54,109,52,111, 76,100,77,108,83,110),
    (59,55,61,67,64,82, 57,100,53,109,51,111, 75,100,75,107,80,109),
    (73,76,69,87,64,99, 60,105,56,109,51,110, 77,103,77,108,80,110),
]


def garment(item_id, body, frame):
    hx,hy,nx,ny,wx,wy,*feet = POSES[frame]
    slot, _, name = item_id.split('_',2)
    im = Image.new('RGBA',body.size)
    d = ImageDraw.Draw(im)
    if slot == 'head':
        def poly(c,*points):
            d.polygon([(hx+x,hy+y) for x,y in zip(points[::2],points[1::2])],c)
        def stitch(c,*points):
            d.line([(hx+x,hy+y) for x,y in zip(points[::2],points[1::2])],c)
        if name=='cloth_band':
            poly(BLUE,-4,2,3,3,5,4,-5,5,-11,9,-18,8,-12,7,-5,3)
            stitch(BONE,-15,8,-10,8,-5,4,4,3)
            stitch(STEEL,-5,5,-7,10,-12,14,-10,11)
            stitch(RED,-5,3,-4,5,-3,4)
        elif name=='bamboo_hat':
            hy -= 2
            poly(BROWN,-14,5,-2,-3,1,-3,14,5,5,6,-6,6)
            for x in range(-11,12,3):
                stitch(GOLD,x,4,x//4,-1,0,-2)
            stitch(HONEY,-13,5,-5,4,7,4,13,5)
            stitch(BONE,0,-2,5,1)
            stitch(GOLD,-7,6,-5,10,-2,12)
            stitch(RED,-10,6,-11,12,-12,14)
        elif name=='ink_crown':
            poly(BLUE,-6,-3,-3,-1,-2,-6,0,-4,2,-6,3,0,5,-2,3,3,-4,3)
            stitch(HONEY,-4,2,3,2,4,1)
            stitch(GOLD,-2,-4,-1,0,1,0,2,-4)
            stitch(RED,-8,0,6,0)
            stitch(BONE,0,-1,0,1)
        else:
            poly(JADE,-7,-2,-2,0,0,-6,1,-1,6,-5,4,1,2,3,-4,3)
            stitch(ICE,-6,-2,-2,2,1,1,5,-4)
            stitch(GOLD,-9,2,5,2)
            stitch(HONEY,-7,2,-7,8,-8,10)
            stitch(JADE,-8,9,-7,12,-6,9)
            stitch(BONE,1,1,2,0)
        return outline(im)
    if slot=='clk':
        # Curves in local coordinates trail farther on airborne and running poses.
        speed=1 if 4<=frame<=9 else 0
        length=[0,-1,0,1][frame%4]
        def drape(c,points,stroke=False):
            pts=[(nx+x-int(y*.18)-speed*(y//2),ny+y*(1-.38*speed-.43*(frame==19))+length*y/30)
                 for x,y in zip(points[::2],points[1::2])]
            if stroke:
                d.line(pts,c)
            else:
                d.polygon(pts,c)
        if name=='tattered_cloak':
            drape(BLUE,[-1,1,-8,0,-12,7,-19,11,-16,11,-22,17,-15,15,-17,20,-12,17,-13,23,-5,18])
            drape(IRON,[-6,2,-12,10,-19,15,-13,13,-9,8])
            drape(DARK,[-4,4,-11,14,-14,17,-10,15,-8,16])
            drape(RED,[-9,3,-14,10,-22,12],True)
        elif name=='ink_cloak':
            drape(DARK,[-1,2,-8,-2,-10,1,-9,9,-13,19,-16,28,-23,36,-11,35,-6,39,-3,31])
            drape(BLUE,[-6,0,-10,12,-12,23,-20,34,-12,30,-9,21])
            drape(IRON,[-8,2,-10,13,-15,26,-21,34],True)
            drape(GOLD,[-21,35,-14,33,-10,34,-7,36],True)
            drape(JADE,[-11,17,-14,30,-9,26])
        else:
            drape(BLUE,[-1,1,-7,-2,-13,4,-16,12,-24,22,-31,23,-28,26,-21,26,-16,22,-19,27,-25,31,-16,30,-10,26,-8,32,-3,23])
            drape(IRON,[-5,1,-11,4,-16,15,-23,22,-18,20,-11,14])
            drape(ICE,[-11,6,-15,15,-20,20,-22,20,-22,18,-19,17],True)
            drape(BONE,[-30,24,-25,25,-20,24,-15,20,-13,20,-13,23,-15,22],True)
            drape(RED,[-21,30,-15,28,-10,21,-12,26])
            drape(JADE,[-11,8,-12,15,-7,21,-9,16])
        return outline(im)

    if slot=='boot':
        for i in (0,6):
            x0,y0,x,y,tx,ty=feet[i:i+6]
            def pt(t,side=0):
                return round(x+(x0-x)*t+side),min(110,round(y+(y0-y)*t))
            def band(t,c,r=2):
                d.line((pt(t,-r),pt(t+.12,r)),c)
            d.line([pt(.76),pt(0),(tx,min(110,ty))],DARK,3)
            d.line([pt(.15),(tx,min(109,ty-1))],IRON)
            if name=='cloth_wraps':
                d.line([pt(.82),pt(.23)],BLUE,3)
                for t in (.20,.42,.64,.82):
                    band(t,STEEL,1)
                d.line([pt(.62,-2),pt(.36,1)],BROWN)
            elif name=='ink_treads':
                d.line([pt(.1),pt(.8)],BLUE,3)
                d.line([pt(.5,-2),pt(.87,-4),pt(.66),pt(.9,2)],JADE,2)
                d.line([pt(.34,1),(tx,ty-2),(tx+1,ty-3)],ICE)
            elif name=='iron_greaves':
                d.line([pt(.12),pt(1)],BLUE,4)
                for t in (.32,.61,.95):
                    band(t,STEEL)
                d.line([pt(.18,1),pt(.85,1)],IRON)
                d.line([pt(0),(tx,min(109,ty-1))],STEEL,2)
            else:
                d.polygon([pt(.1),pt(.94,-2),pt(1.35,2),pt(.92,3),pt(.42,1)],IRON)
                d.line([pt(.1),pt(1.23,2)],HONEY)
                band(.87,RED,3)
                d.line([pt(.78,-1),pt(.45,-3),pt(.33,-4)],RED)
                d.line([pt(.22),(tx,ty-2)],GOLD)
        return outline(im).crop((0,0,128,112)).crop((0,0,128,128))

    # Seam paths follow the torso lean above the sash. Leave exposed the
    # underlying hair, face, hands, sword arm and folds between open panels.
    def seam(c,points,width=0):
        pts=[(round(wx+x+(nx-wx)*min(1,max(0,-y/(wy-ny)))),wy+y)
             for x,y in zip(points[::2],points[1::2])]
        if width:
            d.line(pts,c,width)
        else:
            d.polygon(pts,c)
    if name=='grey_shirt':
        seam(BLUE,[-6,-14,-2,-15,2,-10,5,-13,5,-6,2,-1,6,11,3,15,0,4,-5,16,-9,14,-4,1,-5,-7,-9,-8])
        seam(IRON,[-5,-13,-3,-14,1,-9,-2,-4,-4,-8,-8,-9])
        seam(STEEL,[-2,-14,2,-9,4,-13],1)
        seam(IRON,[3,-9,-3,0,-5,8,-8,14],2)
        seam(STEEL,[2,-9,-3,0,-5,9],1)
        seam(IRON,[1,1,4,12],1)
        seam(DARK,[0,3,-2,11,-5,15,-3,8])
        seam(BLUE,[-4,-9,-3,-2,-1,-6])
        seam(BLUE,[-7,-11,-4,-12,-2,-8,-5,-10])
        seam(STEEL,[-7,-10,-5,-11,-4,-10],1)
        seam(DARK,[-1,-6,-4,0,-4,4],1)
        seam(STEEL,[-8,-10,-5,-12],1)
        seam(BROWN,[-4,-1,3,-2,4,0,0,1,-4,0])
        seam(HONEY,[2,0,2,2],1)
    elif name=='stop_raincoat':
        for j in range(3):
            for x in range(-10+j,8-j,2):
                yy=-13+4*j+abs(x)//3
                seam(BROWN,[x,yy,x+2,yy,x+1,yy+5,x-2,yy+7])
                seam([GOLD,IRON,HONEY][(x+j)%3],[x,yy,x-1,yy+4+(x%3)],1)
        seam(GOLD,[-11,-10,-5,-15,0,-13,4,-14,8,-9],2)
        seam(HONEY,[-10,-11,-4,-14,0,-12,5,-13],1)
        for x in (-7,-4,-1,3,5):
            seam(BROWN,[x,-1,x+2,-2,x+1,8,x-3,13-abs(x)])
            seam(GOLD,[x,0,x-2,9-abs(x)//2],1)
    elif name=='night_vest':
        seam(DARK,[-4,-14,-1,-13,2,-9,4,-14,6,-12,4,0,-2,4,-6,3,-4,-4])
        seam(VIOLET,[-6,-14,-3,-16,4,-12,5,-9,-2,-12,-6,-10])
        seam(IRON,[4,-10,-3,-4,-6,2],2)
        seam(RED,[-4,-2,4,0,1,1,-8,7,-5,2])
        seam(ROSE,[-3,1,4,-1],1)
        for j in range(3):
            seam(GOLD,[1,-8+j*2,3,-9+j*2],1)
    elif name=='old_guard_armor':
        seam(BROWN,[-6,-12,1,-9,6,-13,4,1,-4,2])
        for j in range(4):
            for x in range(-4,5,3):
                yy=-10+j*3+(x+4)//4
                seam(IRON,[x,yy,x+2,yy,x+1,yy+2,x,yy+2])
                seam(STEEL,[x,yy,x+1,yy],1)
        seam(BLUE,[-11,-10,-8,-14,-4,-14,-2,-9,-7,-6,-11,-7])
        seam(GOLD,[-11,-9,-6,-10,-3,-12],2)
        for x in (-5,1):
            seam(BROWN,[x,1,x+4,1,x+4,9,x,12,x-3,10])
            for j in (3,6,9):
                seam(GOLD,[x-1,j,x+3,j-1],1)
    elif name=='ink_heavy_armor':
        seam(BLUE,[-6,-14,2,-11,7,-15,6,-6,3,2,-5,2])
        for j in (0,4,8):
            seam(DARK,[-5,-12+j,1,-9+j,6,-12+j,5,-8+j,1,-6+j,-5,-9+j])
            seam(STEEL,[-4,-12+j,1,-9+j,5,-11+j],1)
        for side in (-1,1):
            s=side
            seam(BLUE,[s*3,-13,s*6,-16,s*12,-18,s*10,-12,s*12,-8,s*6,-6])
            seam(IRON,[s*4,-13,s*11,-17,s*8,-13,s*11,-10,s*7,-10])
            seam(STEEL,[s*5,-14,s*11,-17],1)
            seam(JADE,[s*6,-8,s*10,-10],1)
            seam(BLUE,[s*2,0,s*6,0,s*10,12,s*6,17,s*2,13])
            for j in (4,8,12):
                seam(IRON,[s*3,j,s*(5+j//3),j-2],2)
            seam(GOLD,[s*2,2,s*4,13],1)
        seam(IRON,[-3,-13,1,-11,4,-14,4,-12,1,-10])
        seam(GOLD,[-4,-14,-1,-12],1)
        for j in (-8,-4):
            seam(IRON,[-4,j,-1,j+1,-1,j+2,-4,j+1])
            seam(IRON,[4,j,2,j+1,2,j+2,4,j+1])
        seam(JADE,[-2,0,1,-2,4,0,1,3])
        seam(BONE,[1,0,1,1],1)
    elif name=='cinnabar_wraps':
        seam(BROWN,[-6,-14,-2,-12,2,-8,5,-13,4,-3,-2,1,-5,-2])
        seam(RED,[-9,-12,-5,-16,2,-11,5,-14,6,-11,-2,-6,-6,-7])
        seam(ROSE,[-8,-12,-4,-14,1,-10,4,-12],1)
        seam(BROWN,[-8,-11,-5,-12,0,-9,-3,-9])
        seam(ROSE,[-5,-9,-2,-8,-4,-5],1)
        seam(HONEY,[4,-11,-4,-2],2)
        seam(GOLD,[4,-8,-1,-3],1)
        seam(ROSE,[3,-6,4,-5,3,-4],1)
        seam(RED,[5,-3,3,1,-4,4,-9,13,-16,16,-10,10,-5,1])
        seam(ROSE,[-4,2,-11,13,-15,15],1)
        seam(RED,[1,1,5,2,4,14,2,18])
        seam(GOLD,[2,2,3,14],1)
        seam(IRON,[-9,-10,-6,-9,-6,-2,-10,0])
        for j in (-8,-5,-2):
            seam(HONEY,[-9,j,-6,j-1],1)
    else:
        raise ValueError(item_id)
    for x in range(wx-17,wx+14):
        for y in range(ny-3,wy+19):
            r,g,b,a=body.getpixel((x,y))
            if (a and r>90 and r>b+18) or (y>wy+1 and not a and name=='grey_shirt'):
                im.putpixel((x,y),(0,0,0,0))
    # Pick out interrupted side seams without painting over the wearer.
    for x in range(wx-14,wx+13):
        for y in range(ny-2,wy+16):
            if im.getpixel((x,y))[3] and not im.getpixel((x+1,y))[3] and y%4!=0:
                if im.getpixel((x,y))[:3] in [(56,70,81),(64,75,81),(88,57,54)]:
                    d.point((x,y),IRON)
    return im


def charm(item):
    key = item['id'].split('_',2)[2]
    im = Image.new('RGBA',(24,24))
    d = ImageDraw.Draw(im)
    d.line((10,7,9,4,12,2,15,4,14,7),GOLD,2)
    if key=='blank_tag':
        d.polygon([6,6,17,6,17,17,11,20,6,17],BROWN,HONEY)
        d.rectangle((8,8,15,16),GOLD)
        d.line((10,9,13,9),BONE)
        d.line((11,18,10,21),RED,2)
    elif key=='cangqing_jade_ring':
        d.ellipse((4,5,19,20),JADE,ICE)
        d.ellipse((8,9,15,16),(0,0,0,0),DARK)
        d.arc((6,6,18,18),185,265,BONE,2)
        d.line((10,5,14,6),HONEY,3)
    elif key=='ink_jade_ring':
        for x,y in [(5,7),(4,12),(6,17),(11,19),(16,17),(19,12),(18,7),(14,5),(10,5)]:
            d.ellipse((x-2,y-2,x+2,y+2),BLUE,STEEL)
            d.point((x-1,y-1),BONE)
        d.line((11,12,10,6,14,4),RED,2)
    elif key=='broken_stele_charm':
        d.polygon([6,3,18,5,15,12,12,11,14,15,10,20,5,17],IRON,STEEL)
        d.line((9,6,14,7,10,10,11,15),BONE,2)
        d.line((6,8,16,12,20,10,18,6),RED,2)
    elif key=='lone_lamp_shard':
        d.polygon([3,4,10,7,20,5,13,12,16,14,7,21,8,11],BROWN,GOLD)
        d.polygon([10,9,15,7,11,12,12,15,9,17],ROSE)
        d.line((9,8,11,12),BONE,2)
    elif key=='bridge_bell':
        d.ellipse((5,5,18,18),GOLD,HONEY)
        d.line((5,11,3,16,20,16,18,11),HONEY,2)
        d.line((7,13,17,13),BROWN,2)
        d.ellipse((10,17,13,20),RED)
        d.line((8,10,10,7),BONE,2)
    elif key=='bell_echo_charm':
        for x,y in [(6,10),(16,6)]:
            d.line((12,4,x,y),HONEY)
            d.polygon([x-3,y,x+2,y,x+4,y+7,x-4,y+7],BLUE,GOLD)
            d.rectangle((x-1,y+2,x+1,y+4),HONEY)
            d.line((x,y+7,x+1,y+10),RED,2)
    elif key=='dragon_jade_pendant':
        d.arc((4,5,19,19),320,250,JADE,4)
        d.line((5,12,2,6,8,8,11,5,10,10,15,11,8,13),ICE,2)
        d.point((9,10),RED)
        d.polygon([14,8,20,3,19,10],HONEY)
        d.line((13,14,11,20,5,21),GOLD,2)
    elif key=='ferry_lantern_jade':
        d.polygon([3,8,11,4,20,8,16,9,15,17,8,17,6,9],BLUE,JADE)
        d.rectangle((8,9,15,15),ICE)
        d.line((11,8,11,16),JADE,2)
        d.line((6,17,17,17),HONEY,2)
        d.line((12,18,10,21),JADE,2)
    elif key=='broken_string_pendant':
        d.arc((4,4,20,20),25,310,VIOLET,4)
        d.arc((5,5,19,19),90,245,SILVER,2)
        d.line((6,12,13,9),HONEY)
        d.line((7,14,12,14,15,12),GOLD)
        d.line((16,6,19,2),RED,2)
    else:
        raise ValueError(key)
    return outline(im)


def icon_for(item, source):
    # Preserve transverse detail on small weapons by foreshortening the axis
    # before diagonal projection. Quantise once; no anisotropic runtime filter.
    grip = None
    if item['slot']=='weapon':
        gx,gy = MOUNTS[item['weapon_type']][0]
        small = source.resize((36, min(24,source.height+3)),0)
        small = small.rotate(42, expand=True)
        b=small.getbbox()
        angle_x=(gx+.5)/source.width*36-18
        px=small.width/2 + angle_x*.743 - b[0]
        py=small.height/2 - angle_x*.669 - b[1]
        small=small.crop(b)
    else:
        small=source.crop(source.getbbox())
    scale=30/max(small.size)
    size=tuple(round(v*scale) for v in small.size)
    x,y=((32-v)//2 for v in size)
    icon=Image.new('RGBA',(32,32))
    icon.alpha_composite(small.resize(size,0),(x,y))
    # For the 16-dot slot, select a real highlight from each 2x2 footprint.
    # This prevents a thin spine or tassel landing between nearest samples.
    if item['slot']=='weapon':
        for j in range(0,32,2):
            for i in range(0,32,2):
                pixels=[icon.getpixel((i+u,j+v)) for v in (0,1) for u in (0,1)]
                pixel=max(pixels,key=lambda rgba:sum(rgba[:3]))
                if pixel[3] and max(pixel[:3])>25:
                    icon.paste(pixel,(i,j,i+2,j+2))
        grip=list(min(((i,j) for i in range(32) for j in range(32) if icon.getpixel((i,j))[3]),
                      key=lambda q:(q[0]-x-px*scale+.5)**2+(q[1]-y-py*scale+.5)**2))
    return icon,grip
