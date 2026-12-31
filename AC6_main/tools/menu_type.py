"""Localized type layers for menus with prerecorded labels.

Compile from AC6_main. The recorded screens and movies remain immutable. Measure
the ink coverage of the fixed labels once here, never per frame in Lua.
"""
from functools import lru_cache
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter
import numpy as np

from gallery_ui import ROOT, LANGS, HEAD, SILVER, BLUE, badge, blank, label, trail, tr
from ui_text import missions, pages

MODE=('战役|Campaign|Кампания','自由任务|Free mission|Свободная миссия')
CARDS=('m01/departure_card','m02/departure','m03/start1','m04/start1')
BRIEF=('m01/still_world','m02/world','m03/forces','m04/forces')
LEVELS=[s for s,_ in pages['difficulty'][1]]


@lru_cache(None)
def layout(key):
    base = Path('../AC6_map') / ROOT if key == 'chart' or key.startswith(('m01/', 'm02/', 'm03/', 'm04/')) else ROOT
    with Image.open(base/(key+'.png')) as src:
        assert src.size==(1920,960 if key=='chart' else 1080), key
        return np.asarray(src.convert('RGB'))


def stencil(im,origin,source,area,color,*,video=False,button=False):
    """Draw an underprint shaped like the old lettering, never a solid bar.

    Only glyph positions come from the layout reference. The dot pattern
    is procedural so changing languages cannot stamp a frame of a film
    over the moving background. Keep a small allowance for OGV scaling.
    """
    x,y,r,b=area
    v=layout(source)[y:b,x:r]
    gate=v[:,:,1]>color[1]+(13 if video else 9)
    if button:
        gate |= (v[:,:,0]>color[0]+13) | (v[:,:,2]>color[2]+13)
    ink=Image.fromarray(np.uint8(gate)*255)
    # Old labels have a dark shadow offset below and to the right. Limit
    # repairs to outliers next to strokes so the dots between glyphs survive.
    nearby=np.asarray(ink.filter(ImageFilter.MaxFilter(17)))>0
    dark=(v[:,:,2]<color[2]-5) | (v[:,:,0]<color[0]-5)
    shadow=nearby & dark
    coverage=np.asarray(ink.filter(ImageFilter.MaxFilter(5 if video else 3)))>0
    shape=Image.fromarray(np.uint8(coverage | shadow)*255).filter(ImageFilter.GaussianBlur(.57))
    yy,xx=np.ogrid[y:b,x:r]
    grain=3.4*np.exp(-((np.hypot(xx%8-3.5,yy%8-3.5)-3.1)/.72)**2)-1.1
    stamp=Image.fromarray(np.rint(np.array(color)+grain[...,None]).astype('uint8'))
    stamp.putalpha(shape)
    im.alpha_composite(stamp,(x-origin[0],y-origin[1]))


def chart(out,lang):
    # The chart already contains all three rows of chevrons. Never redraw
    # the rails or cover the map rectangle to change a single word.
    colour=(161,181,189)
    for i,s in enumerate(LEVELS,1):
        im=blank(285,31)
        stencil(im,(317,120),'chart',(371,120,493,151),(21,21,50))
        label(im,61,15,tr(s,lang),20,colour,219,9 if not lang else 2,blur=.86)
        im.save(out/f'maplevel{i}.png')
    if lang:
        im=blank(1920,960)
        for y,x,end,c,s in [(75,345,402,(17,16,41),MODE[0]),
                            (105,362,476,(18,18,46),pages['campaign'][1][2][0])]:
            stencil(im,(0,0),'chart',(x-7,y-15,end,y+15),c)
            label(im,x,y,tr(s,lang),20,colour,510,2,blur=.86)
        for y,right,c,s in [(294,307,(20,31,80),'选择|[ SELECT ]|[ ВЫБОР ]'),
                            (575,370,(12,31,80),'通关数据|[ RECORD ]|[ РЕЗУЛЬТАТЫ ]')]:
            stencil(im,(0,0),'chart',(198,y-16,right,y+16),c)
            label(im,205,y,tr(s,lang),20,BLUE,415,2,blur=.73)
        im.save(out/'chartlabels.png')


def mission_name(n,lang):
    short=tr('任务|Mission|Задание',lang)+f'  {n:02}'
    title=tr(missions[n-1],lang).replace(' (首都) ','(首都)')
    return short,short+' / '+title


def printed(im,x,y,s,lang,w):
    label(im,x,y,tr(s,lang),20,HEAD,w,10 if not lang else 2,blur=.8)


def briefing(out,n,lang):
    # First row in all three films starts at x=345. The chevrons and
    # Chinese mission number below already belong to the recording.
    for free,mode in enumerate(MODE):
        if not lang and bool(free)==(n!=4): continue
        compact=n==1 and not lang
        left=319 if n==1 else 316
        im=blank(166,42) if compact else blank(810,108)
        words=(mode,mission_name(n,lang)[0],'简报|Briefing|Инструктаж')
        for i,s in enumerate(words):
            if i and not lang: break
            y=75+i*30
            x=345+17*i
            stencil(im,(left,52),BRIEF[n-1],(x-6,y-15,(456,477,433)[i],y+15),
                    (17,7+i,30+3*i),video=True)
            printed(im,x-left,y-52,s,lang,730)
        if n==1: key='campaign' if compact else 'head'+str(free)
        else: key='brief' if free else 'campaignBrief'
        im.save(out/(key+'.png'))


def departure(out,n,lang):
    src=CARDS[n-1]
    def row(im,left,top,index,s):
        x=297+17*index
        y=75+index*30
        end=((353,408,408,353)[n-1],370,(846,675,650,872)[n-1])[index]
        stencil(im,(left,top),src,(x-5,y-15,end,y+15),(19,8+index,32+3*index))
        printed(im,x-left,y-top,s,lang,im.width-(x-left)-5)
    if n==1:
        for i,s in enumerate(LEVELS,1):
            if not lang and i==2: continue
            im=blank(360,30)
            row(im,309,90,1,s)
            im.save(out/f'sortie_level{i}.png')
        for i,mode in enumerate(MODE):
            if not lang and not i: continue
            im=blank(275,30)
            row(im,292,60,0,mode)
            im.save(out/f'sortie_mode{i}.png')
        if lang:
            im=blank(720,32)
            row(im,324,119,2,mission_name(n,lang)[1])
            im.save(out/'sortie_head.png')
    else:
        for free,mode in enumerate(MODE):
            if free==(n!=4) and not lang: continue
            im=blank(1050 if n==2 else 900,103)
            row(im,267,51,0,mode)
            if lang: row(im,267,51,2,mission_name(n,lang)[1])
            im.save(out/('head.png' if free else 'campaignHead.png'))


def preparation(out,n,lang):
    for i,level in enumerate(LEVELS,1):
        for free,mode in enumerate(MODE):
            if not free and i==6 and n>1: continue
            im=blank(1650,108)
            badge(im,2,3,(174,176,183))
            trail(im,121,23,[mode,level,mission_name(n,lang)[1]],lang,BLUE)
            if n==1: key='freehead' if free else 'prephead'
            else: key='prep' if free else 'campaign'
            im.save(out/f'{key}{i}.png')


def masks():
    # The live footer above this stencil consists of type and key icons
    # only. The original screen continues to show between every word.
    im=blank(1920,256)
    stencil(im,(0,824),'player',(143,837,534,882),(11,12,43))
    stencil(im,(0,824),'player',(1198,976,1684,1032),(9,7,27),button=True)
    im.save(ROOT/'ui'/'playerInk.png')
    im=blank(128,64)
    stencil(im,(1613,972),CARDS[0],(1625,974,1736,1035),(9,7,27),button=True)
    im.save(ROOT/'ui'/'cardInk.png')


def music(out,lang):
    if lang:
        im=blank(1920,1080)
        for i,s in enumerate(['剧情|Story|Сюжет','画廊|Gallery|Галерея',
                              '音乐播放器|Music player|Музыкальный проигрыватель']):
            x=297+i*17
            y=75+i*30
            stencil(im,(0,0),'player',(x-5,y-15,(353,370,477)[i],y+15),(19,9+i,32+3*i))
            printed(im,x,y,s,lang,850)
        for y,s in [(205,'曲名|[ TRACK TITLE ]|[ НАЗВАНИЕ ]'),(331,'曲目|[ TRACK LIST ]|[ СПИСОК КОМПОЗИЦИЙ ]')]:
            stencil(im,(0,0),'player',(159,y-14,382,y+13),(19,17,54) if y==205 else (20,26,83))
            label(im,166,y,tr(s,lang),22,SILVER,600,2)
        im.save(out/'galleryframe.png')
    im=blank(1920,256)
    label(im,152,35,tr('使用 WASD 或方向键选择曲目。|Select a track using WASD or the arrow keys.|Выберите композицию клавишами WASD или стрелками.',lang),
          29,SILVER,1540,5 if not lang else 1)
    d=ImageDraw.Draw(im)
    for i,s in enumerate(['左键播放|LMB  Play|ЛКМ  Слушать','右键取消|RMB  Cancel|ПКМ  Отмена','停止|Stop|Стоп']):
        x=1104+240*i
        if i<2:
            d.rounded_rectangle((x,161,x+32,202),radius=12,outline=SILVER,width=2)
            l=x+(17 if i else 3)
            d.rounded_rectangle((l,164,l+12,178),radius=4,fill=(178,60,63) if i else (138,166,62))
            d.line((x,181,x+32,181),fill=SILVER,width=2)
        else:
            d.rounded_rectangle((x,163,x+38,201),radius=5,outline=BLUE,width=2)
            label(im,x+19,182,'X',24,BLUE,center=True,angular=True)
        label(im,x+48,182,tr(s,lang),26,SILVER,187,4 if not lang else 1)
    im.save(out/'musicbuttons.png')


def build():
    masks()
    for lang,code in enumerate(LANGS):
        ui=ROOT/'ui'/code
        music(ui,lang)
        for n in range(1,4):
            out=ROOT/f'm0{n}'/code
            briefing(out,n,lang)
            departure(out,n,lang)
            preparation(ui if n==1 else out,n,lang)


if __name__=='__main__':
    build()
