"""Original flight HUD and small effects. Run offline, never during play."""
from PIL import Image, ImageDraw, ImageFont, ImageFilter
from pathlib import Path
from math import sin,cos,pi
import random
import sys
out=Path(__file__).resolve().parents[1]/'media'
S=3
green=(106,255,157,244)
dark=(8,55,45,186)
alert='--alert' in sys.argv
if alert:
    green,dark=(255,116,103,248),(65,15,19,186)
def start(w,h):
    global img,d
    img=Image.new('RGBA',(w*S,h*S))
    d=ImageDraw.Draw(img)
def line(points,col=green,width=1.6):
    xy=[(int(u*S),int(v*S)) for u,v in points]
    d.line(xy,fill=dark,width=round((width+1.3)*S),joint='curve')
    d.line(xy,fill=col,width=round(width*S),joint='curve')
def text(s,x,y,size=29,color=green):
    d.text((S*x,S*y),s,font=ImageFont.truetype('consolab.ttf',size*S),anchor='rm',
           fill=color,stroke_width=2,stroke_fill=dark)
def save(name):
    if '--reload' in sys.argv: return
    if '--barto' in sys.argv and not name.startswith('barto_lost') and name not in ("f14","watch","gate","pillbox","armory","barracks","antenna","water","bridge","train","gunpost","radar4","tunnel","radome","flak","snake","saker","blizzard"): return
    if '--seekers' in sys.argv and name not in ('next','seeker_diamond','seeker_cross','lock','special','secondary','ground_sp','ground_lock','gpb_lock'): return
    if '--new-aircraft' in sys.argv:
        if not name.startswith(('lasm_', 'gpb_', 'sffs_', 'faeb_', 'xagm_', 'mir_xma4_', 'a10_rcl_')): return
        if '--esm' in sys.argv:
            if not name.endswith(('_mssl','_sp')): return
            name='esm_'+name
        if alert: name='alert_'+name
        img.save(out/('hud_w_'+name+'.png'),optimize=True)
        return
    if '--strike' in sys.argv:
        if not name.startswith(('ugb_', 'rcl_', 'ccip')): return
        if '--esm' in sys.argv:
            if not name.endswith(('_mssl','_sp')): return
            name='esm_'+name
        if alert: name='alert_'+name
        img.save(out/('hud_w_'+name+'.png'),optimize=True)
        return
    if '--sipli' in sys.argv and name not in ('tank','launcher','aaa','howitzer','sam','tent','apc','tower','sub','container','storage','vehicle','radar','warlock','quox','steel','yellow','avalanche') and not name.startswith('sipli'):return
    if '--esm' in sys.argv:
        if name not in ('mssl','xma4'): return
        dest=('alert_' if alert else '')+'esm_'+name
        img.save(out/('hud_w_'+dest+'.png'),optimize=True)
        return
    if "--orders" in sys.argv and name not in ("ground","ground_lock","blocked","assigned","windhover"):return
    if "--airlift" in sys.argv and name not in ("c17","abn","ifv"):return
    if alert:
        if name not in ('wpn1','wpn2','mssl','xma4','ready','empty','level','high_g','gunsight','hit','kill'):return
        name='alert_'+name
    img.save(out/('hud_w_'+name+'.png'),optimize=True)
def seekerCross(x,y):
    for sign in (-1,1):
        line([(x+sign*6,y),(x+sign*18,y)],'white',1.6)
        line([(x,y+sign*6),(x,y+sign*18)],'white',1.6)
    d.ellipse(((x-5)*S,(y-5)*S,(x+5)*S,(y+5)*S),outline='white',width=5)
if '--seekers' in sys.argv or '--orders' in sys.argv or len(sys.argv)==1:
    start(58,23)
    text("NEXT",56,11,24)
    save("next")
    # Single masks keep the centre and the frame concentric at every scale.
    start(40,40)
    line([(20,3),(37,20),(20,37),(3,20),(20,3)],'white',2)
    save('seeker_diamond')
    start(40,40)
    seekerCross(20,20)
    save('seeker_cross')
    # The renderer draws pixel-aligned square edges independently. These
    # monochrome centres take their lock colour and range fade at runtime.
    start(50,50)
    line([(25,8),(42,25),(25,42),(8,25),(25,8)],'white',2)
    save('lock')
    start(50,50)
    seekerCross(25,25)
    save('special')
    save('secondary')
    start(50,50)
    line([(2,25),(13,5),(37,5),(48,25),(37,45),(13,45),(2,25)],'white',1.7)
    frame=img.copy()
    seekerCross(25,25)
    save('ground_sp')
    img=frame
    d=ImageDraw.Draw(img)
    line([(25,9),(41,25),(25,41),(9,25),(25,9)],'white',2)
    save('ground_lock')
    start(74,74)
    # The GPB ring is a deeper red than the inner hexagon after HUD tinting.
    for r,ink,w in [(36,(39,9,9,181),3.3),(35,(255,107,112,255),1.8)]:
        d.ellipse(((37-r)*S,(37-r)*S,(37+r)*S-1,(37+r)*S-1),outline=ink,width=round(w*S))
    line([(17,37),(27,20),(47,20),(57,37),(47,54),(27,54),(17,37)],(255,189,181,255),1.7)
    d.ellipse((35*S,35*S,39*S-1,39*S-1),fill='white')
    save('gpb_lock')
    if '--seekers' in sys.argv: sys.exit(0)
for mode,label in enumerate(('WPN1 :MISSILE','WPN2 :XMA4'),1):
    start(300,40)
    text(label,150+len(label)*8.8,19,32)
    save('wpn'+str(mode))
def panel(mode,weapon,plane=1):
    start(470,184)
    # Wing planform, centre spine, canopy, tailplanes and inlet.
    for sign in (-1,1):
        def shape(coords):
            line([(112+sign*u, y) for u,y in coords],width=1.35)
        if plane==2:
            # Mirage's low-set delta and port/starboard intake lips.
            shape([(0,12),(3,22),(5,45),(8,55),(12,61),(14,82),(48,127),
                   (49,144),(11,144),(8,150),(7,160),(0,160)])
            shape([(0,26),(3,42),(3,52),(0,61)])
            shape([(6,51),(8,83),(8,143),(5,157)])
            shape([(8,77),(14,70),(12,92),(9,100)])
            shape([(13,88),(46,130),(12,130),(11,143)])
            shape([(23,132),(23,142)])
            shape([(0,103),(2,119),(0,154)])
            shape([(4,57),(4,107),(1,115)])
            shape([(0,151),(7,151)])
            continue
        if plane==3:
            # Wide straight wings, wheel blisters, twin nacelles and fins.
            shape([(0,17),(4,21),(7,34),(8,76),(56,79),(75,83),(77,101),
                   (10,103),(7,130),(25,133),(27,149),(5,146),(0,157)])
            shape([(0,29),(4,38),(3,48),(0,54)])
            shape([(7,56),(5,107),(2,135),(0,147)])
            shape([(10,94),(75,93)])
            shape([(22,102),(23,75),(26,70),(29,76),(30,102),(26,106),(22,102)])
            shape([(33,94),(33,102)])
            shape([(9,100),(19,102),(20,127),(10,128),(8,122),(9,100)])
            shape([(9,106),(19,106),(19,120),(10,120)])
            shape([(25,126),(26,153),(22,153),(23,128),(25,126)])
            shape([(6,142),(22,143)])
            continue
        shape([(0,15),(3,20),(5,42),(9,53),(13,77),(44,100),(46,92),
               (47,113),(12,111),(11,126),(27,141),(26,153),(7,151),(6,159),(0,159)])
        shape([(0,27),(3,40),(0,56)])
        shape([(6,52),(7,123),(4,148),(4,157)])
        shape([(10,85),(36,103),(10,103)])
        shape([(13,110),(38,110)])
        shape([(0,98),(2,108),(0,151)])
        shape([(12,116),(18,116)])
    for i,(title,value) in enumerate([('ESM','LV.00'),('GUN',''),('MSSL',''),(weapon,''),('DMG','%')]):
        y=15+37*i
        text(title+':',359,y)
        if value and not (title=='ESM' and '--esm' in sys.argv): text(value,455,y)
    y=15+37*(mode+1)
    line([(363,y-16),(464,y-16),(464,y+16),(363,y+16),(363,y-16)],width=2)
    if plane!=1:
        name={'XMA4':'mir_xma4','RCL':'a10_rcl'}.get(weapon,weapon.lower())
        save(name+('_mssl' if mode==1 else '_sp'))
    elif weapon=='XMA4': save('mssl' if mode==1 else 'xma4')
    else: save(weapon.lower()+('_mssl' if mode==1 else '_sp'))
edges={
        'UGB':[(12,2),(16,7),(19,18),(20,33),(20,65),(17,80),(21,96),(21,98)],

        'LASM':[(12,2),(16,7),(17,16),(17,46),(23,60),(23,66),(17,64),(17,86),(21,94),(21,98)],
        'GPB': [(12,2),(15,3),(15,9),(20,15),(20,20),(16,19),(19,31),(19,67),(16,81),(21,91),(21,98)],
        'SFFS':[(12,2),(16,4),(19,12),(19,85),(22,94),(22,98)],
        'FAEB':[(12,2),(18,4),(22,14),(22,69),(17,82),(21,85),(21,97)],
        'XAGM':[(12,2),(18,5),(19,15),(19,53),(23,78),(23,88),(20,88),(20,98)]}
# One outline per store, shared with the full and empty rack icons.
# Missile art uses 26 units, all other stores use 24.
def rack_shape(weapon):
    if weapon=='MSSL':
        return 26,[(13,2),(17,13),(17,19),(25,26),(17,25),(17,77),(22,88),
                   (22,96),(16,96),(16,99),(10,99),(10,96),(4,96),(4,88),(9,77),
                   (9,25),(1,26),(9,19),(9,13)]
    if weapon=='RCL':return 24,[(2,2),(22,2),(22,98),(2,98)]
    right=edges[weapon]
    return 24,right+[(24-x,y) for x,y in right[::-1]]

def rack_icon(weapon,full):
    # Keep the dark contrast stroke outside the silhouette. Painting
    # it last used to cut another thin groove into the filled icon.
    missile=weapon=='MSSL'
    w,poly=rack_shape(weapon)
    start(w,100)
    xy=[(int(x*S),int(y*S)) for x,y in poly]
    pts=xy+[xy[0]]
    width=1.25 if missile else 1.4
    edge=green
    fill=(255,113,95,210) if alert else (93,243,152,199)
    if not full:
        fill=(10,30,22,60)
        if missile:
            fill=(68,16,16,80) if alert else (9,67,59,80)
            edge=(193,92,85,200) if alert else (94,176,134,200)
    d.line(pts,fill=dark,width=round((width+1.3)*S),joint='curve')
    d.polygon(xy,fill=fill)
    d.line(pts,fill=edge,width=round(width*S),joint='curve')
    if missile: return 'ready' if full else 'empty'
    return weapon.lower()+('_ready' if full else '_dry')

if '--reload' in sys.argv:
    # A single anti-aliased, tintable mask covers the inside of the dry
    # outline, including all fin tips. No adjacent quads to round apart.
    dest=out/'hud_reload'
    dest.mkdir(exist_ok=True)
    for code in ('MSSL','RCL',*edges):
        for full in (False,True):
            name=rack_icon(code,full)
            img.save(out/(('hud_w_alert_' if alert else 'hud_w_')+name+'.png'),optimize=True)
        if alert: continue
        w,poly=rack_shape(code)
        mask=Image.new('L',(w*8,800))
        dr=ImageDraw.Draw(mask)
        points=[(x*8,y*8) for x,y in poly]
        dr.polygon(points,fill=255)
        # Meet the middle of the existing bright stroke. Do not expose
        # the dark keyline on the inside, even at fractional HUD scales.
        dr.line(points+[points[0]],fill=0,width=5,joint='curve')
        mask=mask.resize((w*2,200),Image.Resampling.BOX)
        for level in range(1,48):
            alpha=mask.copy()
            alpha.paste(0,(0,0,alpha.width,196-level*4))
            im=Image.new('RGBA',alpha.size,'white')
            im.putalpha(alpha)
            im.save(dest/(code.lower()+str(level)+'.png'),optimize=True)
    sys.exit(0)
if '--new-aircraft' in sys.argv:
    for plane,weapons in [(2,('LASM','XMA4','GPB','SFFS')),(3,('RCL','FAEB','XAGM'))]:
        for weapon in weapons:
            for mode in (1,2): panel(mode,weapon,plane)
            if weapon not in edges or '--esm' in sys.argv: continue
            start(300,40)
            title='WPN2 :'+weapon
            text(title,150+len(title)*8.8,19,32)
            save(weapon.lower()+'_switch')
            for full in (False,True):
                save(rack_icon(weapon,full))
    sys.exit(0)
if '--strike' in sys.argv:
    # Match the existing plate, including its ESM overlay and warning colours.
    for weapon in ('UGB','RCL'):
        for mode in (1,2): panel(mode,weapon)
        start(300,40)
        text('WPN2 :'+weapon,150+9*8.8,19,32)
        save(weapon.lower()+'_switch')
        for full in (False,True):
            save(rack_icon(weapon,full))
    start(84,84)
    d.ellipse((2*S,2*S,82*S,82*S),outline=dark,width=3*S)
    d.ellipse((3*S,3*S,81*S,81*S),outline=green,width=4)
    # Both sights use this same impact ring. A four-pixel pip with a
    # fine outline stays visible on snow without another HUD control.
    for radius,ink in ((3,dark),(2,green)):
        lo,hi=(42-radius)*S,(42+radius)*S-1
        d.ellipse((lo,lo,hi,hi),fill=ink)
    save('ccip')
    sys.exit(0)
for mode in (1,2): panel(mode,'XMA4')
if '--esm' in sys.argv:
    if not alert:
        for level in range(1,4):
            start(102,34)
            text('LV.%02d'%level,97,17,29,(70,163,255,250))
            img.save(out/f'hud_w_esm_lv{level}.png',optimize=True)
        start(58,26)
        text('ESM',54,13,23)
        img.save(out/'hud_w_esm.png',optimize=True)
        start(28,28)
        for angle in range(45,360,90):
            d.arc((2,2,28*S-3,28*S-3),angle-20,angle+20,fill='white',width=2*S)
        img.save(out/'hud_r_esm_bracket.png',optimize=True)
        start(64,64)
        d.ellipse((1,1,64*S-2,64*S-2),fill='white')
        img.save(out/'hud_r_esm.png',optimize=True)
    sys.exit(0)
for ready in (0,1):
    save(rack_icon('MSSL',ready))
red=(255,255,255,255)
start(50,50)
d.rectangle((2*S,2*S,48*S,48*S),outline=(0,255,0,255),width=5)
save('target')
start(26,26)
d.rectangle((S,S,25*S,25*S),outline=(69,170,255,218),width=5)
save('friendly_air')
start(26,24)
line([(1,12),(7,2),(19,2),(25,12),(19,22),(7,22),(1,12)],(69,170,255,189),1.6)
save('friend')
start(14,8)
line([(1,7),(7,1),(13,7)],width=2)
save('primary')
start(36,36)
d.rectangle((S,S,35*S,35*S),fill=(48,150,236,86),outline=(99,197,255,250),width=2*S)
d.line([(S*x,S*y) for x,y in [(2,2),(9,33),(18,3),(27,33),(34,2)]],fill=(113,206,255,248),width=2*S)
save('wingman')
start(128,26)
text('SHAMROCK',122,12,26,(98,193,255,255))
save('garuda2')
start(144,26)
text('WINDHOVER',140,12,26,(98,193,255,255))
save('windhover')
start(14,25)
d.polygon([(7*S,S),(13*S,24*S),(S,24*S)],fill=green,outline=dark,width=2)
save('assigned')
start(36,36)
for a,b in ((2,34),(34,2)):
    line([(a,2),(b,34)],(25,246,55,232),1.8)
save('blocked')
start(50,50)
line([(2,25),(13,5),(37,5),(48,25),(37,45),(13,45),(2,25)],(0,255,0,255),2)
save('ground')
for name,label,w in [('b52','B-52',60),('mir','MIR-2000-5',134),('f14','F-14D',73),('f18','F/A-18F',100),('rafale','RAFALE M',112),('uh9','UH-9',60),
                     ('ac130','AC-130',86),('ah64','AH-64',74),('f4e','F-4E',60),('f16','F-16C',73),('c17','C-17',60),('abn','ABN TANK',114),('ifv','IFV',48),
                     ('tank','TANK',60),('launcher','LAUNCHER',114),('aaa','AA GUN',86),('howitzer','HOWITZER',114),('sam','SAM',48),('tent','TENT',60),
                     ('apc','APC',48),('tower','ELEC. TOWER',156),('sub','SUB STATION',164),
                     ('container','CONTAINER',128),('storage','STORAGE',100),('vehicle','VEHICLE',100),
                     ('watch','WATCH TOWER',156),('gate','GATE',60),('pillbox','PILLBOX',100),('armory','ARMORY',87),('barracks','BARRACKS',113),('antenna','ANTENNA',100),('water','WATER TANK',140),('bridge','BRIDGE',87),('train','AMD TRAIN',140),('gunpost','GUN TOWER',126),('radar4','RADAR',73),('tunnel','TUNNEL',87),('radome','RADOME',87),('flak','FLAK GUN',114)]:
    start(w,24)
    text(label,2+13.2*len(label),11,24)
    save(name)
if not alert and not '--airlift' in sys.argv:
    for key,label in [('warlock','WARLOCK'),('steel','STEEL GUNNERS'),('quox','QUOX'),('yellow','YELLOW JACKET'),('avalanche','AVALANCHE'),('radar','RADAR'),
                      ('snake','SNAKE PIT'),('saker','SAKER'),('blizzard','BLIZZARD')]:
        start(14*len(label)+8,26)
        text(label,14*len(label)+4,12,24,(84,189,255,250))
        save(key)
    messages=['OPERATION '+c+' ACCOMPLISHED' for c in 'ABC']+['2 / 3 OPERATIONS COMPLETE']
    for key,label in enumerate(messages+['OPERATION '+c+' START' for c in 'ABC'],1):
        start(450,40)
        fill=(104,202,255,234) if key<4 else green
        w=round(len(label)*7.7+14)
        d.rectangle(((225-w)*S,0,(225+w)*S-1,40*S-1),fill=fill)
        text(label,225+len(label)*7.7,19,28,(10,51,59,255))
        save('sipli'+str(key))
    for key,c in enumerate('ABC',1):
        start(450,40)
        label='OPERATION '+c+' FAILED'
        w=round(len(label)*7.7+14)
        d.rectangle(((225-w)*S,0,(225+w)*S-1,40*S-1),fill=(255,106,84,245))
        text(label,225+len(label)*7.7,19,28,(59,17,15,255))
        save('barto_lost'+str(key))
if "--airlift" in sys.argv or "--sipli" in sys.argv or "--barto" in sys.argv:sys.exit(0)
red=(255,121,113,250)
start(44,22)
for i,c in enumerate('TGT'):
    text(c,13+15*i,10,21,(255,255,255,255))
save('tgt')
for name,title,w,color in [('level','AUTO PILOT',210,green),('high_g','HIGH G',132,green),
                            ('caution','CAUTION',156,red)]:
    start(w,40)
    d.rectangle((S,S,(w-1)*S,39*S),outline=color,width=round(2.5*S))
    d.text((w*S//2,19*S),title,font=ImageFont.truetype('consolab.ttf',31*S),
           anchor='mm',fill=color)
    save(name)
# Fixed concentric reticle and twelve outer ticks.
start(80,80)
d.ellipse((5*S,5*S,75*S,75*S),outline=green,width=2*S)
d.arc((10*S,10*S,70*S,70*S),-90,202,fill=green,width=S)
for i in range(12):
    a=i*pi/6
    d.line([((40+r*cos(a))*S,(40+r*sin(a))*S) for r in (35,39)],fill=green,width=2*S)
d.ellipse((38*S,38*S,42*S,42*S),fill=green)
save('gunsight')
start(66,34)
d.polygon([(x*S,y*S) for x,y in [(1,19),(23,13),(19,1),(30,11),(33,7),(36,11),
          (47,1),(43,13),(65,19),(39,22),(45,29),(34,26),(21,29),(27,22)]],
          fill=(48,61,76,255),outline=(190,212,227,230),width=3)
d.ellipse((30*S,16*S,36*S,22*S),fill=(255,190,104,255))
save('drone')
tile=Image.new('RGBa',(66*S,66*S))
tile.paste(img.convert('RGBa'),(0,16*S))
for i in range(1,1 if alert else 36):
    tile.rotate(-10*i,Image.Resampling.BILINEAR).convert('RGBA').save(out/f'hud_w_drone{i}.png')
for n,title,w in [('hit','HIT',86),('kill','DESTROYED',188),('clear','STAGE CLEAR',220)]:
    start(w,40)
    d.rectangle((2*S,2*S,(w-2)*S,38*S),fill=(65,15,19,155) if alert else (5,55,37,155))
    line([(2,2),(w-2,2),(w-2,38),(2,38),(2,2)],green,2.5)
    text(title,w/2+len(title)*7.7,19,28)
    save(n)
if alert:sys.exit(0)
for rank in 'SAB':
    start(104,30)
    text('RANK '+rank,95,14,26)
    save('rank_'+rank.lower())
for angle in range(24):
    start(64,64)
    dx,dy=30*cos(angle*pi/24),30*sin(angle*pi/24)
    pts=[((32-dx)*S,(32-dy)*S),((32+dx)*S,(32+dy)*S)]
    d.line(pts,fill=(255,255,255,112),width=10)
    img=img.filter(ImageFilter.GaussianBlur(3))
    ImageDraw.Draw(img).line(pts,fill=(255,255,255,245),width=4)
    save('ray'+str(angle))
# Feathered smoke, with round caps to join segments in a turn.
for angle in range(48):
    start(48,48)
    dx,dy=19*cos(angle*pi/48),19*sin(angle*pi/48)
    pts=[((24-dx)*S,(24-dy)*S),((24+dx)*S,(24+dy)*S)]
    d.line(pts,fill=(255,255,255,228),width=11)
    img=img.filter(ImageFilter.GaussianBlur(5))
    img=Image.merge('RGBA',(*[Image.new('L',img.size,255)]*3,img.getchannel('A')))
    save('trail'+str(angle))
# Soft particles at the joins of medium-distance segments.
start(40,40)
for i in range(20,0,-1):
    d.ellipse(((20-i)*S,(20-i)*S,(20+i)*S,(20+i)*S),
              fill=(242,248,255,round(195*(1-(i/20)**2)**2)))
save('exhaust')
for name in ('spark','blast'):
    start(76,76)
    r=random.Random(249)
    for i in range(36,0,-1):
        col=(255,92+int(156*(1-i/36)),38+int(198*(1-i/36)**2),int(255*(1-i/36)**1.3))
        d.ellipse(((38-i)*S,(38-i)*S,(38+i)*S,(38+i)*S),fill=col)
    if name=='blast':
        for j in range(60):
            a=r.random()*2*pi
            b=r.random()*32
            d.line([(38*S,38*S),((38+cos(a)*b)*S,(38+sin(a)*b)*S)],fill=(255,189,95,210),width=2)
        img=img.filter(ImageFilter.GaussianBlur(2))
    ImageDraw.Draw(img).ellipse((33*S,33*S,43*S,43*S),fill=(255,255,224,255))
    save(name)
