"""Build the hangar's layered 1920 x 1080 controls and Lua catalogue.
Run from AC6. All drawings, including aircraft plans and status diagrams,
are UI primitives. No scene, screen capture, movie frame or font file ships.
"""
from pathlib import Path
from functools import lru_cache
import math
import re
from PIL import Image, ImageDraw, ImageFont
import numpy as np
from hangar_data import FLEET, MARKS, SP
from hangar_pages import PAGES
from ui_text import pages

root=Path('media/menu/hangar_ui')
root.mkdir(exist_ok=True)
dest=root
lang=0
FG='#e5f1e9'
PALE='#b2d1ce'
CYAN='#82d1cb'
LINE='#729899'
DARK='#091b26'
WHITE='#ffffff'
languages=('zh','en','ru')

def catalog():
    assert len(FLEET)==len(MARKS)==15
    assert set(PAGES)==set(SP)|{p[0] for p in FLEET}
    assert all(len(group)>=2 and all(len(page)==3 and all(page) for page in group) for group in PAGES.values())
    assert {w[0] for p in FLEET for w in p[-1]}==set(SP)
    rows=['-- Generated from tools/hangar_data.py by tools/hangar_ui.py.',
          '-- First mounting is included. Optional stores belong to one airframe type.',
          'AC6HangarCatalog={']
    for code,_,_,price,missiles,_,items in FLEET:
        assert len({i[0] for i in items})==len(items)
        assert items[0][2]==0 and all(it[2]>0 for it in items[1:])
        rows.append('    {code="%s",price=%d,missiles=%d,pages=%d,weapons={'%(code,price,missiles,len(PAGES[code])))
        for weapon,n,cost in items:
            rows.append('        {code="%s",ammo=%d,price=%d,pages=%d},'%(weapon,n,cost,len(PAGES[weapon])))
        rows.append('    }},')
    Path('scripts/hangar_catalog.lua').write_text('\n'.join(rows+['}','']),encoding='ascii')

def start(w,h,bg=(0,0,0,0)):
    global im,d
    im=Image.new('RGBA',(w,h),bg)
    d=ImageDraw.Draw(im)

def save(name,folder=None):
    im.save((folder or dest)/(name+'.png'),compress_level=7)

def pick(txt):
    return txt.split('|')[lang] if '|' in txt else txt

@lru_cache(None)
def font(size,face):
    return ImageFont.truetype('C:/Windows/Fonts/'+face,size)

def face(c,sz,mono=False):
    if ord(c)>=0x3000 or c=='℃': name='msyh.ttc'
    elif mono or not lang: name='consola.ttf'
    else: name='segoeui.ttf'
    return font(sz,name)

@lru_cache(None)
def bounds(c,sz,mono,language):
    f=face(c,sz,mono)
    return f.getlength(c),f.getbbox(c)

def measured(txt,n,spacing,mono):
    return sum(bounds(c,n,mono,lang)[0] for c in txt)+spacing*max(0,len(txt)-1)

def text(x,y,txt,n=28,color=FG,width=None,spacing=1,align='left',mono=False):
    txt=pick(txt)
    if not txt:return
    requested=n
    width=width or im.width-x-1
    while measured(txt,n,spacing,mono)>width:
        if spacing>0: spacing=max(0,spacing-1)
        else:n-=1
        if n<max(13,requested*.64):raise ValueError((txt,n,width))
    advance=measured(txt,n,spacing,mono)
    if align=='center':x-=advance/2
    if align=='right':x-=advance
    metrics=[bounds(c,n,mono,lang) for c in txt]
    top=min(b[1] for _,b in metrics)
    bottom=max(b[3] for _,b in metrics)
    mid=(top+bottom)/2
    # The CJK and monospace faces do not share an ascent.
    mixed=not lang and any(ord(c)>=0x3000 for c in txt)
    if mixed:
        a=face('A',n,mono).getbbox('A')
        z=face('空',n,mono).getbbox('空')
        alphabet=(a[1]+a[3])/2
        ideograph=(z[1]+z[3])/2
    for c,(step,b) in zip(txt,metrics):
        if c!=' ':
            if mixed:mid=ideograph if ord(c)>=0x3000 else alphabet
            d.text((round(x),round(y-mid)),c,font=face(c,n,mono),fill=color)
        x+=step+spacing

def line(key,txt,w,h,n=28,col=WHITE,spacing=1,mono=False,folder=None):
    start(w,h)
    text(4,h/2,txt,n,col,w-8,spacing,mono=mono)
    save(key,folder)

def flow(txt,w,n,spacing):
    if not lang:
        words=re.findall(r"[A-Za-z0-9/-]+|.",txt)
        sep=''
    else:words,sep=txt.split(),' '
    result=[]
    row=''
    for word in words:
        row2=(row+sep+word).lstrip()
        if measured(row2,n,spacing,False)>w and row:
            if word in '，。；、！？）”」':row+=word;continue
            result.append(row)
            row=word
        else:row=row2
    if row:result.append(row)
    return result

def note(key,txt):
    start(1285,142)
    n=29
    gap=4 if not lang else 1
    while n>=21:
        rows=[]
        for para in pick(txt).split('\n'):rows.extend(flow(para,1245,n,gap))
        if len(rows)<=3:break
        n-=1
    assert len(rows)<=3,(key,rows)
    for i,row in enumerate(rows):text(2,23+47*i,row,n,WHITE,1277,gap)
    save(key)

def descriptions(key,code):
    for i,page in enumerate(PAGES[code],1):
        start(1285,142)
        # Chinese is already typeset in source order. Translations may wrap.
        n,gap=30,6 if not lang else 1
        rows=page[lang].split('\n')
        if lang:
            for n in range(29,18,-1):
                rows=flow(page[lang],1274,n,gap)
                if len(rows)<=3:break
        assert len(rows)<=3,(key,i,lang)
        for j,row in enumerate(rows):
            text(2,23+48*j,row,n,WHITE,1277,gap)
        save(f'desc{key}_{i}')

def insignia(marks):
    # Centres on the source screen start at x=170 for the large insignia.
    x=4
    for kind,(count,step) in enumerate(zip(marks,(29,18,15))):
        for _ in range(count):
            cx,cy=x+step//2,133
            if kind==2:
                for sign in (-1,1):
                    d.line((cx-4,cy-4*sign,cx+4,cy+4*sign),fill=FG,width=2)
            else:
                r=13 if kind==0 else 8
                points=[]
                for j in range(8):
                    radius=r if j%2==0 else r*(.49 if kind==0 else .72)
                    points.append((round(cx+radius*math.cos(j*math.pi/4)),
                                   round(cy+radius*math.sin(j*math.pi/4))))
                d.polygon(points,fill=FG)
                for a,b in [(0,1),(1,0),(0,-1),(-1,0)]:
                    u,v=cx+a*r*.4,cy+b*r*.4
                    s=2 if kind==0 else 1
                    d.ellipse((u-s,v-s,u+s,v+s),fill=DARK)
            x+=step

def label(x,y,txt,w=365):
    text(x,y,'[ '+pick(txt)+' ]',21,PALE,w,4 if not lang else 2)

def square(x,y,s,active=False):
    d.rectangle((x,y,x+s,y+s),fill=FG if active else None,outline=FG if active else WHITE,width=2)
    for a,b in [(0,s),(s,0)]:
        d.line((x,y+a,x+s,y+b),fill='#112738' if active else WHITE,width=2)

def backdrop():
    # The bottom section and header remain free of scene geometry.
    global im,d
    y,x=np.ogrid[0:1080,0:1920]
    pool=np.exp(-((y-544)/531)**2-((x-730)/981)**2)
    focus=np.exp(-((x-908)/395)**2-((y-396)/260)**2)
    band=np.exp(-((y-446)/353)**2)
    grain=(((x//3+y//3)%2)*2-1)*1.04
    color=np.stack([6+17*pool+6*focus,16+39*pool+24*focus,24+39*pool+26*focus],axis=2)
    color[:,1462:1784,:]=np.stack([6+16*band,11+35*band,25+80*band],axis=2)
    color+=grain[:,:,None]
    im=Image.fromarray(color.astype('uint8'))
    d=ImageDraw.Draw(im,'RGBA')
    for x in range(0,1462,48):d.line((x,0,x,828),(147,222,207,8))
    for y in range(12,824,48):d.line((0,y,1461,y),(147,222,207,8))
    for x in [1461,1784]:d.line((x,0,x,1080),(161,190,222,80))
    d.line((1476,160,1770,160),(139,176,221,68))
    d.line((1247,266,1410,266),(215,238,222,160),width=2)
    d.line((153,157,1410,157),(134,184,187,68))
    d.line((157,157,270,157),(159,226,214,160),width=2)
    for x in range(156,1411,48):d.line((x,157,x,162),(134,184,187,80))
    save('base')
    start(856,314,(3,12,23,246))
    d.rectangle((1,1,854,312),outline='#61828d',width=2)
    d.line((28,157,825,157),fill='#315061')
    for y in range(3,312,5):d.line((3,y,852,y),fill=(7,20,34,248))
    d.line((1,0,83,0),fill=CYAN,width=3)
    save('dialog')
    for i in range(10):
        start(18,31)
        text(9,15,str(i),27,WHITE,18,0,'center',True)
        save('n'+str(i))
    for key,char in [('minus','-'),('plus','+'),('percent','%')]:
        start(22 if key=='percent' else 18,31)
        text(im.width/2,15,char,26,WHITE,im.width,0,'center',True)
        save(key)
    line('dash','------',104,31,26,spacing=0,mono=True)
    start(320,39)
    d.rectangle((0,1,319,37),fill=(139,202,239,52))
    d.line((0,1,0,38),fill=CYAN,width=4)
    save('focus')
    for variant in [0,1]:
        start(38,38)
        square(0,0,37,variant)
        save('checkOn' if variant else 'check')
    start(11,11)
    d.polygon([(5,0),(10,5),(5,10),(0,5)],fill=WHITE)
    save('dot')
    for state in ('locked','available','owned'):
        start(24,24)
        if state=='owned':
            square(0,0,23,True)
        else:
            d.rectangle((0,0,23,23),outline='#000000' if state=='locked' else WHITE,width=2)
        save('paint_'+state)
    start(118,94)
    d.rectangle((18,5,99,86),fill='#d7ece1')
    d.polygon([(0,46),(11,33),(11,59)],fill=FG)
    d.polygon([(117,46),(106,33),(106,59)],fill=FG)
    save('choice')
    start(82,82)
    d.line((1,80,80,1),fill=WHITE,width=2)
    save('fixed')

def plot(points,stroke,fill=None,width=1):
    if fill:d.polygon(points,fill=fill)
    d.line(points+[points[0]],fill=stroke,width=width,joint='curve')

def aircraft(i,code,full,role,price,ammo,rates,weapons):
    line('short'+str(i),full,557,49,30,mono=True)
    start(288,37)
    text(37,18,code,27,WHITE,248,1,mono=True)
    save('row'+str(i))
    start(232,232)
    def vertex(j,r):
        a=math.pi*j/3
        return (round(116+102*math.sin(a)*r),round(116-102*math.cos(a)*r))
    for scale in [.25,.5,.75,1]:
        plot([vertex(j,scale) for j in range(6)],'#93b4b3' if scale==1 else '#395b63',DARK if scale==.25 else None)
    pts=[vertex(j,rates[j]/100) for j in range(6)]
    plot(pts,'#e3eee5',(211,234,221,189),2)
    for j in range(6):
        d.line(((116,116),vertex(j,1)),fill=(207,237,232,165))
    for x,y in pts:d.ellipse((x-2,y-2,x+2,y+2),fill=FG)
    save('radar'+str(i))
    # Span, root, tip, tip chord, trailing edge, tail span, engine spacing.
    values=[(107,-63,35,16,38,52,0),(142,-65,78,8,81,0,0),
        (196,-36,-24,44,24,82,39),(149,-58,36,18,46,70,15),
        (126,-52,10,28,48,75,17),(116,-71,25,21,38,52,0),
        (180,-46,45,20,40,83,29),(139,-61,34,18,63,75,22),
        (120,-65,13,19,47,69,17),(114,-69,71,15,85,0,13),
        (168,-103,105,8,58,58,21),(115,-69,65,14,81,0,17),
        (143,18,-55,28,66,77,19),(130,-69,20,11,69,82,17),
        (150,-82,48,16,83,68,20)]
    spread,rootY,tip,chord,aft,tail,twin=values[i-1]
    start(546,352)
    mid=273
    def xy(x,y):return (mid+x,176+y)
    edge=(197,246,242,194)
    hair=(161,230,225,105)
    fill=(81,164,181,47)
    for rad in (121,155):
        d.ellipse((mid-rad,176-rad,mid+rad,176+rad),outline=(121,195,204,54))
    for j in range(0,360,5):
        x,y=math.cos(math.radians(j)),math.sin(math.radians(j))
        t=149 if j%30==0 else 152
        d.line((xy(t*x,t*y),xy(156*x,156*y)),fill=hair)
    for r in range(-240,240,13):d.line((xy(r,0),xy(r+5,0)),fill=hair)
    for r in range(-168,166,12):d.line((xy(0,r),xy(0,r+6)),fill=hair)
    for side in (-1,1):
        def shape(points,outline=edge,inside=fill):
            plot([xy(side*x,y) for x,y in points],outline,inside)
        def stroke(points,col=hair):
            d.line([xy(side*x,y) for x,y in points],fill=col)
        if i==11:
            shape([(0,-147),(spread,tip),(78,76),(42,114),(0,90)])
            stroke([(0,-129),(85,57),(0,93)])
            stroke([(0,-82),(49,-3),(17,33),(0,-52)])
            shape([(25,66),(84,87),(63,123),(33,102)])
        else:
            shape([(15,rootY),(spread,tip),(spread-3,tip+chord),(25,aft),(15,aft-4)])
            stroke([(24,rootY+15),(spread-7,tip+6)])
            stroke([(30,aft-12),(spread-7,tip+chord-6)])
            stroke([(int(spread*.72),tip+chord-3),(int(spread*.72),tip+chord-12)])
            if tail:
                shape([(14,68),(tail,111),(tail-3,132),(14,119)])
                stroke([(21,89),(tail-4,123)])
            if i in (8,10,12,13,15):
                shape([(13,-73),(62,-39),(63,-30),(15,-40)])
            if i in (5,7,8,9,13,14,15):shape([(17,-75),(twin+21,-48),(twin+16,97),(14,117)])
            if twin:
                shape([(twin-11,2),(twin+12,-2),(twin+12,97),(twin+8,117),(twin-8,117),(twin-11,97)])
                stroke([(twin-11,99),(twin+11,99)])
                shape([(twin+6,48),(twin+18,91),(twin+19,107),(twin+9,97)],hair)
            for x in [42,63,80]:
                y=round(tip+(rootY-tip)*(spread-x)/(spread-15))+14
                stroke([(x,y-9),(x,y+9)])
                stroke([(x-3,y+4),(x+3,y+4)])
    if i!=11:
        half=[(0,-144),(5,-131),(11,-102),(14,-73),(19,-38),(20,46),(14,90),(10,117),(0,121)]
        plot([xy(x,y) for x,y in half]+[xy(-x,y) for x,y in reversed(half)],edge,(26,73,86,209))
        if not twin:
            plot([xy(x,y) for x,y in [(-13,92),(13,92),(11,121),(-11,121)]],edge,fill)
            d.line((xy(0,44),xy(0,121)),fill=edge,width=2)
        for x in [-1,1]:d.line((xy(x*9,-38),xy(x*13,44),xy(x*5,94)),fill=hair)
        d.line((xy(-14,44),xy(14,44)),fill=hair)
    plot([xy(x,y) for x,y in [(0,-111),(7,-91),(9,-71),(7,-49),(0,-38),(-7,-49),(-9,-71),(-7,-91)]],edge,(110,184,193,97))
    d.line((xy(-7,-78),xy(7,-78)),fill=edge)
    for s in [-1,1]:
        d.line((xy(s*218,-130),xy(s*218,-151),xy(s*196,-151)),fill=hair)
        d.line((xy(s*218,130),xy(s*218,151),xy(s*196,151)),fill=hair)
    save('plan'+str(i))

def weapon(code):
    line('short'+code,code,557,49,34,mono=True)
    start(108,31)
    text(2,16,code,26,WHITE,80,1,mono=True)
    text(87,15,':',25,WHITE)
    save('code'+code)
    # One silhouette definition serves the rack selector and the enlarged view.
    missile=code in ('XMA4','XMA6','XLAA','QAAM','SAAM','LASM','XAGM','ADMM')
    if code=='RCL':half=[(0,-31),(7,-31),(7,31),(0,31)]
    elif code=='ECMP':half=[(0,-31),(9,-16),(9,30),(0,30)]
    elif code in ('SOD','BDSP','SFFS','FAEB'):half=[(0,-32),(4,-29),(6,-22),(7,22),(10,29),(9,31),(0,31)]
    elif code=='EML':half=[(0,-32),(3,-32),(3,-17),(7,-14),(7,23),(10,30),(0,30)]
    elif missile:
        f={'XMA4':-7,'XMA6':-13,'XLAA':-4,'SAAM':-10,'QAAM':-22,'LASM':-8,'ADMM':-9,'XAGM':-3}[code]
        wing=6 if code in ('XMA4','XMA6','ADMM','QAAM') else 11
        half=[(0,-32),(3,-24),(3,f),(wing,f+10),(wing,f+14),(3,f+13),(3,18),(8,26),(8,29),(3,27),(3,31),(0,31)]
    else:half=[(0,-31),(4,-27),(7,-16),(7,9),(4,19),(9,28),(8,31),(0,31)]
    pts=half+[(-x,y) for x,y in reversed(half)]
    start(82,82)
    d.rectangle((0,0,81,81),outline=WHITE,width=2)
    plot([(41+x,41+y) for x,y in pts],WHITE,(255,255,255,36),2)
    save('icon'+code)
    start(520,220)
    plot([(260+y*6,106+x*5) for x,y in pts],(197,240,236,208),(109,202,208,46),2)
    for x in [151,216,265,359,401]:
        d.line((x,92,x,121),fill=(195,235,232,147))
    d.line((51,186,470,186),fill=(143,192,199,135))
    for x in [68,452]:d.line((x,174,x,196),fill=PALE)
    for x in range(25,504,16):d.line((x,106,x+6,106),fill=(159,209,213,121))
    for y in [72,140]:
        d.line((477,y,495,y),fill=CYAN)
    save('profile'+code)
    start(190,190,(5,19,26,149))
    d.rectangle((1,1,188,188),outline='#65858a',width=2)
    def arrow(x,y,size,full=True):
        plot([(x-size,y),(x+size,y-size//2),(x+size-3,y),(x+size,y+size//2)],PALE,FG if full else None)
    def wave(x,y,r=11):
        d.ellipse((x-r,y-r*.55,x+r,y+r*.55),outline=PALE,width=2)
    arrow(154,58 if SP[code][0][1]=='1' and code not in ('ADMM','EML') else 94,14,False)
    if code in ('XMA4','XMA6','XLAA','ADMM','XAGM'):
        targets={'XMA6':6,'ADMM':10}.get(code,4)
        for j in range(targets):
            y=int(31+128*j/(targets-1))
            x=28+22*(j%2)
            if code=='XAGM':
                x=30+j*33
                d.line((167,79+j*5,x+9,79+j*5,x,93+j*5,x,135),fill=PALE)
                d.rectangle((x-9,135,x+9,143),fill=FG)
            else:
                arrow(x,y,10)
                d.line((x+17,y,113,y,133,94),fill=PALE)
    elif code=='ECMP':
        for r in range(28,131,15):
            d.arc((136-r,94-r,136+r,94+r),145,215,fill=PALE,width=2)
        arrow(28,94,7)
    elif code in ('QAAM','SAAM','EML'):
        def yy(x):return 94+{'EML':6,'SAAM':17,'QAAM':44}[code]*math.sin((x-35)/14)
        d.line([(x,yy(x)) for x in range(35,140)],fill=PALE,width=2)
        if code=='SAAM':
            for x in range(34,135,6):d.line((x,94-(160-x)*.35,x,94+(160-x)*.35),fill=LINE)
        arrow(25,94,10)
    else:
        count={'SFFS':8,'BDSP':5,'SOD':4,'RCL':4}.get(code,1)
        d.line((10,112,180,112),fill=LINE)
        for j in range(count):
            x=39+24*(j%5)
            y=132+17*(j//5)
            wave(x,y,27 if code=='FAEB' else 12)
            d.line((138,66,x+21,87,x,y-3),fill=PALE)
    save('guide'+code)

def deployment_controls():
    global im
    start(82,82)
    d.rectangle((0,0,81,81),outline=WHITE,width=2)
    save('empty')
    # One small, reusable translucent gradient under all language variants.
    y,x=np.ogrid[0:270,0:480]
    alpha=81+75*np.clip((230-x)/143,0,1)+85*np.clip((61-y)/38,0,1)
    alpha=np.maximum(alpha,90+112*np.clip((y-161)/63,0,1))
    pixels=np.empty((270,480,4),dtype=np.uint8)
    pixels[:,:,:3]=(1,21,28)
    pixels[:,:,3]=np.minimum(alpha,222)
    im=Image.fromarray(pixels)
    save('shade')

def page(is_weapon,unknown=False,standby=False,mission=1):
    start(1920,1080)
    d.rectangle((156,53,253,151),outline=PALE,width=2)
    hull=[(0,-39),(3,-31),(5,-10),(20,8),(20,13),(6,7),(4,20),(11,31),(10,34),(0,30)]
    plot([(194+x,103+y) for x,y in hull]+[(194-x,103+y) for x,y in reversed(hull)],FG,None,2)
    d.line((194,70,194,138),fill=PALE,width=2)
    plot([(233,76),(236,81),(236,122),(240,130),(227,130),(231,122),(231,81)],FG,None,2)
    title=('»  任务  02/Vitoze 防空战|»  Mission 02 / Vitoze Aerial Defense|»  Задание 02 / Оборона Витозе'
           if mission==2 else '»  任务  01/Gracemeria(首都)侵攻作战|»  Mission 01 / Invasion of Gracemeria|»  Задание 01 / Вторжение в Грейсмэрию')
    if mission==3:
        title='»  任务  03/Sipli 平原战|»  Mission 03 / Sipli Field|»  Задание 03 / Битва на равнине Сипли'
    text(273,72,title,22,FG,1110,4 if not lang else 2)
    if standby:
        text(273,103,'»»  待机|»»  Standby|»»  Готовность',22,FG,640,3)
        label(155,183,'玩家|Player|Игрок')
        if standby=='formation':
            label(155,356,'僚机|Wingman|Ведомый')
        save('standby' if standby=='formation' else 'hangar' if mission in (2,3) else 'solo')
        return
    text(273,103,'»»  选择武器|»»  Select weapon|»»  Выбор вооружения' if is_weapon else '»»  机库|»»  Hangar|»»  Ангар',22,FG,640,3)
    label(155,183,'武器名称|Weapon name|Тип вооружения' if is_weapon else '飞机|Aircraft|Самолёт')
    label(1477,183,'飞机|Aircraft|Самолёт' if is_weapon else '选择|Select|Выбор',280)
    label(1230,183,'账户|Balance|Счёт',190)
    if unknown:
        text(155,232,'------',43,PALE,500,2,mono=True)
        save('unknown')
        return
    label(155,387,'选择|Select|Выбор' if is_weapon else '涂装|Livery|Окраска')
    if is_weapon:
        label(155,543,'状态|Status|Свойства')
    else:
        text(155,419,'EMMERIA',29,FG,340,3,mono=True)
        label(924,640,'信息|Record|Статистика',270)
        for j,row in enumerate(['出击|Sorties|Вылеты','使用率|Usage|Доля','摧毁|Kills|Сбито']):
            text(924,669+33*j,row,25,PALE,156,5 if not lang else 1)
            text(1080,669+33*j,':',25,PALE)
    label(1251,640,'武器|Arms|Оружие',190)
    text(1252,669,'导弹|MSSL|УР',25,PALE,80,2)
    text(1337,669,':',25,PALE)
    save('weapons' if is_weapon else 'aircraft')

def meter():
    start(610,326)
    label(2,17,'状态|Performance|Характеристики')
    fields=['机动性|Mobility|Манёвр','速度|Speed|Скорость','空对空|Air-to-air|Воздух','空对地|Air-to-ground|Земля',
            '稳定性|Stability|Устойчивость','防御性|Defence|Защита']
    for i,(x,y,w,a) in enumerate([(253,53,220,'center'),(356,119,228,'left'),(356,227,228,'left'),
                                    (253,300,240,'center'),(149,227,145,'right'),(149,119,145,'right')]):
        text(x,y,fields[i],21,PALE,w,4 if not lang else 1,a)
    save('meter')

def prompts(dialog):
    start(762,68)
    def key(x,txt,name,width):
        w=67 if txt=='TAB' else 94
        d.rounded_rectangle((x,17,x+w,51),radius=6,outline=CYAN,width=2)
        text(x+w/2,34,txt,21,FG,w-4,1,'center',True)
        text(x+w+11,34,name,23,FG,width,3 if not lang else 0)
    if not dialog:key(1,'TAB','描述|Details|Описание',148)
    key(220,pick('左键|LMB|ЛКМ'),'确认|Confirm|Выбор',127)
    key(475,pick('右键|RMB|ПКМ'),'取消|Back|Назад',166)
    save('buttons' if dialog else 'keys')

def localized():
    deployment_labels()
    page(False)
    page(True)
    page(False,unknown=True)
    meter()
    prompts(False)
    prompts(True)
    for i in range(4):
        start(143,39)
        d.rectangle((1,1,141,37),outline=WHITE,width=1)
        if i%2:
            d.polygon([(19,3),(23,9),(23,25),(27,32),(11,32),(15,25),(15,9)],fill=WHITE)
        else:
            h=[(0,-15),(2,-12),(3,-3),(12,4),(12,6),(3,4),(3,10),(7,13),(0,13)]
            plot([(18+x,19+y) for x,y in h]+[(18-x,19+y) for x,y in reversed(h)],WHITE,WHITE)
        text(41,19,'购买|Buy|Купить' if i<2 else '出售|Sell|Продать',21,WHITE,94,4 if not lang else 0)
        save('action'+str(i+1))
    for i,(code,full,role,*_) in enumerate(FLEET,1):
        start(1020,154)
        text(3,32,full,43,FG,1000,2,mono=True)
        text(4,90,{'multi':'多用途|Multirole|Многоцелевой','attack':'攻击机|Attacker|Штурмовик',
                       'fighter':'战斗机|Fighter|Истребитель'}[role],28,PALE,790,5 if not lang else 2)
        insignia(MARKS[i-1])
        save('plane'+str(i))
        descriptions(i,code)
    for code,(flags,name) in SP.items():
        start(1060,125)
        text(4,32,code,43,FG,1050,2,mono=True)
        text(4,90,name,28,PALE,1050,4 if not lang else 1)
        save('name'+code)
        start(278,194)
        for i,entry in enumerate(['空对空|Air-to-air|Воздух – воздух','空对地|Air-to-ground|Воздух – земля',
                                  '寻的制导|Homing|Самонаведение','多目标|Multi-target|Несколько целей',
                                  '集束炸弹|Area effect|По площади']):
            text(7,20+38*i,entry if flags[i]=='1' else '--------',24,FG if flags[i]=='1' else LINE,260,4 if not lang else 0)
        save('attrs'+code)
        descriptions(code,code)
    for key,txt in {
        'starter':'已购买。此飞机无法出售。|Owned. Your starting aircraft cannot be sold.|Этот самолёт уже у вас. Стартовый самолёт нельзя продать.',
        'needPlane':'请先购买对应的飞机。|Buy this aircraft before purchasing its weapons.|Сначала приобретите этот самолёт.',
        'included':'此武器随飞机附送，无法单独出售。|This weapon comes with the aircraft and cannot be sold separately.|Это оружие входит в комплект самолёта и отдельно не продаётся.',
        'funds':'余额不足，无法购买。|Insufficient funds for this purchase.|Недостаточно средств для покупки.',
        'unowned':'尚未购买，无法用于出击。|Purchase this item before using it on a sortie.|Перед вылетом приобретите выбранную технику в ангаре.',
        'unsupported':'当前任务暂不支持此装备。|This equipment is not available for this mission.|Это снаряжение недоступно в данном задании.',
        'already':'此项已购买。|Already purchased.|Уже куплено.',
        'none':'没有可单独出售的装备。|Nothing available for sale.|Нет доступного для продажи снаряжения.',
        'bought':'购买完成，已加入格纳库。|Purchase complete. Added to your hangar.|Покупка завершена. Имущество добавлено в ангар.',
        'sold':'出售完成，款项已存入账户。|Sale complete. Your account has been credited.|Продажа завершена. Средства зачислены на счёт.'
    }.items():note(key,txt)
    for key,txt in {
        'buyPlane':'购买  [飞机]|Buy aircraft|Купить самолёт',
        'sellPlane':'出售  [飞机]|Sell aircraft|Продать самолёт',
        'trade':'买卖  [特殊武器]|Buy / sell special weapons|Купить или продать спецоружие',
        'buy':'确认购买|Confirm purchase|Подтвердить покупку',
        'sell':'确认出售|Confirm sale|Подтвердить продажу',
        'cancel':'取消|Cancel|Отмена'
    }.items():line(key,txt,697,58,34,spacing=5 if not lang else 1)
    for key,txt in {
        'tradeHint':'购买／出售特殊武器。|Buy or sell weapons for this aircraft.|Купить или продать оружие для самолёта.',
        'buyHint':'购买飞机，包含第一件特殊武器。|The first special weapon is included.|Первое спецоружие входит в комплект.',
        'sellHint':'出售飞机及其选装武器。|Sell the aircraft and its optional weapons.|Продать самолёт со всем его вооружением.'
    }.items():line(key,txt,788,112,28)
    line('refund','含选装武器退款|Includes weapon refund|Включая стоимость оружия',555,50,25)
    line('confirmHint','确认后结算。|Confirm to complete this transaction.|Подтвердите для завершения сделки.',765,50,24)
    # Change just the preparation-menu hint, preserving unrelated controls.
    line('prep2h',pages['prep'][1][1][1],1460,80,30,FG,4 if not lang else 1,folder=root.parent/'ui'/languages[lang])

def deployment_labels():
    start(1920,143)
    d.rectangle((0,0,1919,142),fill=(3,14,29,90))
    d.line((0,0,1919,0),fill=(114,164,184,54),width=2)
    save('deploy_buttons')
    for name,words in [
        ('deploy_question','需要部署这次选择吗？|Deploy with this selection?|Вылететь в этом составе?'),
        ('deploy_order','Garuda 队，出击起飞|Garuda team, time to take off.|Группа Гаруда, пора взлетать.')]:
        line(name,words,1548,60,31,FG,5 if not lang else 1)
    page(False,standby='formation')
    page(False,standby='solo')
    line('pilot','»»»  玩家|»»»  Player|»»»  Игрок',630,38,21,FG,3)
    line('wing','»»»  僚机|»»»  Wingman|»»»  Ведомый',630,38,21,FG,3)

if __name__=='__main__':
    catalog()
    backdrop()
    deployment_controls()
    for i,p in enumerate(FLEET,1):aircraft(i,*p)
    for code in SP:weapon(code)
    for lang,name in enumerate(languages):
        dest=root/name
        dest.mkdir(exist_ok=True)
        localized()
    print(len(FLEET),'aircraft,',len(SP),'weapons,',sum(len(p[-1]) for p in FLEET),'airframe-specific mounts')
    print(len(list(root.rglob('*.png'))),'UI sprites,',sum(f.stat().st_size for f in root.rglob('*.png')),'bytes')
