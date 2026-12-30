"""Build the transparent controls for the logbook and mission breadcrumbs.

Run from AC6 with the same dependencies as gallery_art.py. No scores, flight
times, routes for unavailable missions or player names live on the map.
"""
from functools import lru_cache
import math
from pathlib import Path
from string import ascii_uppercase, digits

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

from gallery_art import paths
from ui_text import missions, pages

ROOT = Path('media/menu')
LOG = ROOT / 'logbook'
LANGS = ('zh', 'en', 'ru')
S = 4
SILVER = (158, 161, 178)
BLUE = (141, 165, 181)
HEAD = (163, 158, 175)


def tr(s, lang):
    return s.split('|')[lang] if '|' in s else s


def blank(w, h):
    return Image.new('RGBA', (w, h))


@lru_cache(None)
def font(name, size):
    return ImageFont.truetype('C:/Windows/Fonts/' + name, int(size * S))


def ink(im, mask, x, y, color, blur=.60, glow=True):
    if glow:
        shadow = mask.filter(ImageFilter.GaussianBlur(2.2)).point(lambda v: v * .56)
        im.alpha_composite(Image.merge('RGBA', [Image.new('L', mask.size, v)
                           for v in (2, 4, 16)] + [shadow]), (x + 2, y + 3))
    fill = Image.new('RGBA', mask.size, color)
    fill.putalpha(mask.filter(ImageFilter.GaussianBlur(blur)))
    im.alpha_composite(fill, (x, y))


def stroke(d, c, x, y, h, w, pen):
    # Use the same segmented Latin lettering and figures as the music list.
    for path in paths[c].split():
        pts = [(round((x + int(path[j], 16) * w / 6) * S),
                round((y + int(path[j+1], 16) * h / 10) * S))
               for j in range(0, len(path), 2)]
        d.line(pts, 255, width=pen, joint='curve')
        r = (pen - 1) // 2
        for a, b in pts:
            d.rectangle((a-r, b-r, a+r, b+r), fill=255)


def lettering(s, size, space, angular=False):
    h = round(size * 1.8)
    mask = Image.new('L', (round((len(s)+2)*(size*1.5+space)*S), h*S))
    d = ImageDraw.Draw(mask)
    x = size*.45
    for c in s:
        if c == ' ':
            x += .47*size + space
            continue
        if c in digits or (angular and c in paths):
            stroke(d,c,x+size*.065,h/2-size*.37,size*.74,size*.47,round(size*.094*S))
            x += size*.645 + space
            continue
        wide = ord(c) >= 0x3000
        face = font('simhei.ttf' if wide else 'consola.ttf', size if wide else size*1.11)
        l,t,r,b = face.getbbox(c)
        dy = size*.29 if c in '.,。' else -size*.26 if c in '“”' else 0
        if not wide and c.isalpha():
            # Align the baseline (including i, j and letters with descenders).
            _,top,_,bottom=face.getbbox('H')
            dy=(b+t-bottom-top)/(2*S)
        d.text((round(x*S)-l, round((h*.5+dy)*S-(b+t)*.5)),c,255,font=face,
               stroke_width=max(1, round(size*.010*S)))
        x += (size if wide else face.getlength(c)/S) + space
    a,b,c,d = mask.getbbox()
    return mask.crop((a,b,c,d))


def label(im,x,y,s,size=24,col=SILVER,width=None,gap=0,angular=False,center=False,
          blur=.60,glow=True):
    mask = lettering(s,size,gap,angular)
    w,h = round(mask.width/S), round(mask.height/S)
    if width and w > width:
        h = round(h * max(.80, width / w))
        w = width
    layer = Image.new('L',(w+8,h+8))
    layer.paste(mask.resize((w,h),Image.Resampling.LANCZOS),(4,4))
    ink(im,layer,round(x-4-(w/2 if center else 0)),round(y-h/2-4),col,blur,glow)


def badge(im, x, y, col):
    # The small flight crest is a vector UI mark. It stays independent
    # of language and of the mode text at its right.
    m=Image.new('L',(112*S,112*S))
    d=ImageDraw.Draw(m)
    def path(*pts):
        return [((a+6)*S,(b+6)*S) for a,b in pts]
    d.rectangle(path((1,1),(99,99)),outline=255,width=2*S)
    for i in range(4):
        left=(47,54,56,55)[i]
        top=6+11*i
        d.polygon(path((left,top),(73,top),(75,top+2),(98,top+2),(98,top+7),
                       (81,top+7),(79,top+5),(left+3,top+5)),fill=241)
    d.polygon(path((54,49),(98,49),(98,64),(84,64),(71,73),(66,75),
                   (73,75),(62,81),(55,83),(47,94),(44,89),(40,90),
                   (43,85),(34,84),(38,81),(33,77),(20,72),(14,75),
                   (11,72),(20,61),(27,58),(34,56),(38,58),(47,55)),fill=251)
    for a,b,r in [(16,35,6),(35,40,9),(36,17,6)]:
        d.polygon(path(*[(a+math.cos(i*math.pi/8)*(r if i%2==0 else r*.36),
                          b+math.sin(i*math.pi/8)*(r if i%2==0 else r*.36))
                         for i in range(16)]),fill=255)
    ink(im,m.resize((112,112),Image.Resampling.LANCZOS),x-6,y-6,col,.72)


def chevrons(im,x,y,n,col):
    mask=Image.new('L',((n*17+8)*S,30*S))
    d=ImageDraw.Draw(mask)
    for i in range(n):
        for k in (0,3):
            u=(i*17+k+4)*S
            d.line([(u,5*S),(u+4*S,15*S),(u,25*S)],255,width=6)
    ink(im,mask.resize((n*17+8,30),Image.Resampling.LANCZOS),x-4,y-15,col,.49)


def trail(im,x,y,words,lang,col=HEAD,depth=0):
    for j,word in enumerate(words):
        yy=y+30*j
        chevrons(im,x,yy,depth+j+1,col)
        title=tr(word,lang)
        gap=2 if lang else 9
        if not lang and len(title)>8:
            title=title.replace('  ',' ').replace(' / ','/')
            gap=6
        label(im,x+20+17*(depth+j),yy,title,20,col,1040,gap,blur=.7)


def header(im,lang,battle):
    x,col=(204,BLUE) if battle else (156,SILVER)
    badge(im,x,54,(181,190,195) if battle else (187,181,189))
    trail(im,x+119,74,['战役|Campaign|Кампания' if battle else '剧情|Story|Сюжет',
                      pages['gallery'][0],pages['gallery'][1][3 if battle else 2][0]],lang,col)
    # Both B and right click close the display.
    a=blank(48,48)
    d=ImageDraw.Draw(a)
    d.ellipse((4,4,41,41),fill=(103,10,26),outline=(50,10,26))
    for i in range(15):
        d.ellipse((6+i/2,5+i/2,38-i,38-i),fill=(134+i*3,20+i,32+i))
    label(a,22,23,'B',25,(27,3,20),center=True,glow=False)
    im.alpha_composite(a.filter(ImageFilter.GaussianBlur(.72)),(1541,984))
    label(im,1603,1006,tr('取消|Cancel|Отмена',lang),30,(177,188,191),177,11 if not lang else 1)


def sky():
    # Match the recorded player's violet ramp without a baked-in track
    # table. A single small period gives the screen its fine dot lattice.
    levels=np.array([[0,19,9,32],[60,19,9,32],[100,19,10,35],[150,19,12,43],
        [220,20,18,57],[300,20,24,78],[370,22,31,93],[440,22,35,104],
        [505,20,33,99],[575,19,29,90],[650,17,24,78],[730,15,19,63],
        [780,13,16,55],[845,12,12,45],[890,11,10,38],[950,10,8,31],
        [1005,9,7,26],[1080,9,7,26]])
    y,x=np.ogrid[:1080,:1920]
    rgb=np.stack([np.interp(y,levels[:,0],c) for c in levels.T[1:]],axis=-1)
    r=np.hypot(x%8-3.5,y%8-3.5)
    pat=3.8*np.exp(-((r-3.1)/.72)**2)-1.25+.84*np.cos((x-y)*np.pi*.5)
    rgb=(rgb+pat[...,None]).clip(0,255).astype('uint8')
    Image.fromarray(rgb).save(LOG/'sky.png')


WEAPONS=['＊机炮|* Gun|* Пушка','＊导弹|* MSSL|* Ракеты','＊特殊武器|* SP weapon|* Спецоружие','＊连击|* Combo|* Комбо']


def results(out,lang):
    im=blank(1920,1080)
    d=ImageDraw.Draw(im)
    d.rectangle((156,216,1668,779),fill=(1,2,12,95),outline=(122,131,173,37),width=2)
    header(im,lang,False)
    def row(x,y,s,w,n=24,sep=7):
        label(im,x,y,tr(s,lang),n,SILVER,w,sep if not lang else 1)
    def colon(x,y):
        label(im,x,y,':',26,SILVER)
    row(165,237,'[全部飞行数据]|[FLIGHT LOG]|[ЛЁТНЫЕ ДАННЫЕ]',605,21,5)
    row(166,277,'总飞行时间|Total flight time|Общее время полётов',302)
    row(166,314,'出击|Sorties|Вылеты',302)
    for y in [277,314]: colon(486,y)
    row(165,484,'[击杀百分比]|[KILL RATIO]|[ДОЛЯ ПОБЕД]',615,21,5)
    row(166,525,'玩家|Player|Игрок',155)
    row(495,525,'友军|Allies|Союзники',136)
    colon(640,525)
    for j,s in enumerate(WEAPONS): row(166,562+37*j,s,161,24,5)
    for j in range(5): colon(333,525+37*j)
    for y,name in [(237,'PLAYER'),(484,'SHAMROCK')]:
        label(im,885,y,'['+tr('摧毁敌人|DESTROYED|УНИЧТОЖЕНО',lang)+' : '+name+']',
              22,SILVER,710,4 if not lang else 1,True)
        for j,s in enumerate(['总数|Total|Всего','空中|Air|Воздух','地面|Ground|Земля']):
            yy=y+40+j*37
            row(884,yy,s,127)
            row(1021,yy,'/ 平均|/ Avg.|/ Сред.',119,24,6)
            colon(1155,yy)
    im.save(out/'results.png')


def battle(out,lang):
    im=blank(1920,1080)
    header(im,lang,True)
    def row(x,y,s,w,n=24,sep=6):
        label(im,x,y,tr(s,lang),n,BLUE,w,sep if not lang else 1)
    row(205,297,'[选择]|[SELECT]|[ВЫБОР]',375,23)
    ImageDraw.Draw(im).rectangle((196,550,1721,827),fill=(1,4,17,95))
    for x,w,head in [
        (206,297,['[难度]|[DIFFICULTY]|[СЛОЖНОСТЬ]','[得分]|[SCORE]|[СЧЁТ]','[通关时间]|[CLEAR TIME]|[ВРЕМЯ]']),
        (517,410,['[通关排名]|[CLEAR RANK]|[РАНГ]']),
        (974,315,['[飞机]|[AIRCRAFT]|[САМОЛЁТ]','[总损伤]|[DAMAGE]|[ПОВРЕЖДЕНИЯ]','[僚机]|[WINGMAN]|[ВЕДОМЫЙ]']),
        (1321,355,['[击杀率]|[KILL RATIO]|[ДОЛЯ ПОБЕД]'])]:
        for j,s in enumerate(head): row(x,576+82*j,s,w,23,6)
    row(517,618,'总评|Total|Итого',107)
    row(624,617,':',24)
    for j,s in enumerate(['友军|Allies|Союзники','玩家|Player|Игрок',*WEAPONS]):
        y=615+j*37+(7 if j>1 else 0)
        if j==5: s='＊COMBO|* Combo|* Комбо'
        row(1322,y,s,170,24,5)
        row(1500,y,':',24)
    im.save(out/'battle.png')
    im=blank(428,184)
    for j,op in enumerate(['A','B','C',None]):
        s=tr('作战|Operation|Операция',lang)+' '+op if op else tr('第二阶段|Phase 2|Второй этап',lang)
        row(3,21+j*41,s,212,23)
        row(222,21+j*41,':',24)
    im.save(out/'ops.png')
    for n,(v,_) in enumerate(pages['difficulty'][1],1):
        im=blank(298,40)
        row(4,20,v,285,24,9)
        im.save(out/f'level{n}.png')
    for key,s,width in [('alive','幸存|Survived|Уцелел',322),('lost','被击落|Shot down|Сбит',322),
                        ('points','点数.|pts.|очк.',120)]:
        im=blank(width,40)
        row(4,20,s,width-12,24,6)
        im.save(out/f'{key}.png')
    for i,src in enumerate(missions,1):
        name=tr(src,lang).replace(' (首都) ','(首都)')
        im=blank(1460,100)
        row(6,22,tr('任务|Mission|Задание',lang)+f'  {i:02}',690,21,5)
        row(6,71,name,1438,36,6 if not lang else 2)
        im.save(out/f'title{i}.png')
        im=blank(1520,56)
        row(5,27,f'Mission {i:02} / '+name,1490,33,3)
        im.save(out/f'caption{i}.png')


def routes():
    for key,size,pts in [(2,(852,262),[(15,172),(211,260),(655,331),(833,22)]),
                         (3,(116,132),[(27,116),(19,47),(49,8),(95,12)]),
                         (4,(94,78),[(9,63),(47,61),(49,23),(77,16)])]:
        m=Image.new('L',(size[0]*S,size[1]*S))
        t=np.linspace(0,1,161)
        xy=np.stack([(1-t)**3,3*t*(1-t)**2,3*t*t*(1-t),t**3],axis=1)@np.array(pts)
        ImageDraw.Draw(m).line([tuple(p) for p in np.rint(xy*S).astype(int)],83,width=5)
        im=blank(*size)
        ink(im,m.resize(size,Image.Resampling.LANCZOS),0,0,(146,160,206),.8,False)
        im.save(LOG/f'route{key}.png')
    for active in (True,False):
        im=blank(24,24)
        d=ImageDraw.Draw(im)
        c=(26,41,70) if active else (151,171,202,113)
        if active: d.rectangle((2,2,21,21),fill=(12,18,37,207))
        d.rectangle((4,4,19,19),outline=c,fill=(222,234,235) if active else None)
        d.line((5,5,18,18),fill=c,width=2)
        d.line((18,5,5,18),fill=c,width=2)
        im.filter(ImageFilter.GaussianBlur(.57)).save(LOG/('here.png' if active else 'stop.png'))
        for n in range(1,16):
            im=blank(68,52)
            d=ImageDraw.Draw(im)
            if active:
                d.rectangle((14,6,54,46),fill=(4,10,29,225))
                for y in range(8,45):
                    v=round(6+9*math.cos((y-26)/15))
                    d.line((16,y,52,y),fill=(147+v,172+v,210+v))
                for k in (-1,1):
                    d.polygon([(34+k*22,17),(34+k*30,26),(34+k*22,35)],fill=(168,192,236))
            else:
                d.rectangle((15,7,53,45),outline=(149,166,182,168),fill=(11,17,42,88),width=2)
            label(im,34,26,str(n),21,(18,29,56) if active else (129,152,166),31,1,center=True,glow=False)
            im.filter(ImageFilter.GaussianBlur(.35)).save(LOG/(('pick' if active else 'slot')+str(n)+'.png'))


def figures():
    for ch in ascii_uppercase+digits+':%/-.' :
        im=blank(20,32)
        label(im,10,16,ch,24,(255,255,255),18,0,True,True,.67,False)
        im.save(LOG/f'g{ord(ch)}.png')


def build():
    LOG.mkdir(exist_ok=True)
    sky()
    routes()
    figures()
    for lang,code in enumerate(LANGS):
        out=LOG/code
        out.mkdir(exist_ok=True)
        results(out,lang)
        battle(out,lang)


if __name__=='__main__':
    build()
