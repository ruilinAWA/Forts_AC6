"""Build just the Mission 02 text layers. Playback and stills use vitoze_media.py."""
from functools import lru_cache
import hangar_ui
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

root=Path('media/menu/m02')
ink,muted,blue,panel,rule='#d6d8dd','#abb6cf','#97c5eb','#070d29','#38466a'
levels=['简单|Easy|Легко','普通|Normal|Нормально','困难|Hard|Сложно',
        '专家|Expert|Эксперт','王牌|Ace|Ас']
title='Vitoze 防空战|Vitoze Aerial Defense|Оборона Витозе'
mission='任务 02|Mission 02|Задание 02'
free='自由任务|Free mission|Свободная миссия'
campaign='战役|Campaign|Кампания'
goal='击落敌轰炸机（空对空）|Destroy the bombers (air-to-air)|Сбить бомбардировщики (воздушный бой)'
lines=[
    '一支大规模 Estovakian 轰炸机编队|A large formation of Estovakian bombers|Крупная группа бомбардировщиков Эстовакии',
    '正在朝 Khesed 岛上的 Vitoze 市区飞来。|is heading for Vitoze on Khesed Island.|направляется к городу Витозе на острове Кесед.',
    '敌人企图摧毁我们最后的军事据点 Campagna 机场，\n以此消灭我们的抵抗，结束这场战争。|They intend to destroy Campagna Airfield, our last military stronghold,\nand end the war by wiping out our remaining forces.|Противник намерен уничтожить нашу последнюю военную базу — аэродром Кампанья,\nчтобы сломить наше сопротивление и закончить войну.',
    '敌轰炸机编队正从 Vitoze 北部接近。\n先遣队预计他们将在 15 分钟后飞抵城市上空。|The bombers are approaching Vitoze from the north.\nOur scouts expect them over the city in fifteen minutes.|Бомбардировщики подходят к Витозе с севера.\nПо данным разведки, через пятнадцать минут они будут над городом.',
    '空军将与地面雷达设施配合作战。|Our aircraft will work with the ground radar stations.|Авиация будет действовать совместно с наземными радиолокационными станциями.',
    '一旦敌军攻占 Vitoze，祖国 Emmeria\n和我们的人民将面临灭顶之灾。\n立即升空拦截他们！|If Vitoze falls, Emmeria and its people will be lost.\nScramble and intercept the bombers!|Падение Витозе будет означать гибель Эммерии и её народа.\nНемедленно взлетайте на перехват!'
]

@lru_cache(None)
def face(size,zh):
    return ImageFont.truetype('C:/Windows/Fonts/'+('msyh.ttc' if zh else 'consola.ttf'),size)

def tr(s):
    return s.split('|')[lang] if '|' in s else s

def begin(w,h,fill=None):
    global img,draw
    img=Image.new('RGBA',(w,h),fill or (0,0,0,0))
    draw=ImageDraw.Draw(img)

def save(key):
    img.save(out/(key+'.png'),optimize=True)

def label(x,y,text,size=23,color=ink,w=None,center=False):
    text=tr(text)
    while True:
        font=face(size,lang==0)
        if font.getlength(text)<=(w or img.width-x-6): break
        size-=1
        assert size>=14,text
    draw.text((x,y),text,fill=color,font=font,anchor='mm' if center else 'lm')

def caption_frames(index,text):
    # Same origin, typefaces, spacing and 60 Hz reveal as mission 01.
    # Lay out all rows once, then reveal the glyphs without a coloured plate.
    steps=(7,10,16,16,10,20)[index-1]
    height=(62,62,110,110,62,158)[index-1]
    glyphs=[]
    for row,line in enumerate(text.splitlines()):
        size,gap=32,1 if lang else 7
        while True:
            fonts=[face(size,ord(ch)>4096) for ch in line]
            widths=[f.getlength(ch)+gap for ch,f in zip(line,fonts)]
            if sum(widths)<=1570: break
            if gap: gap-=1
            else: size-=1
            assert size>=16,line
        baseline=face(size,False).getbbox('Mg')
        x=0
        for ch,f,width in zip(line,fonts,widths):
            _,top,_,bottom=f.getbbox(ch) if ord(ch)>4096 else baseline
            glyphs.append(((round(x),round(31+row*48-(top+bottom)/2)),ch,f))
            x+=width
    for phase in range(1,steps+1):
        begin(1580,height)
        for i,(xy,ch,f) in enumerate(glyphs):
            if i*steps>=len(glyphs)*phase: break
            bright=phase<steps and i*steps>=len(glyphs)*(phase-1)
            draw.text(xy,ch,font=f,fill='#e6f3ff' if bright else '#c7c9d0')
        save(f'c{index}' if phase==steps else f'c{index}_{phase}')

def grid(w,h,n,cols):
    begin(w,h,panel)
    draw.rectangle((0,0,w-1,h-1),outline=rule)
    for i in range(1,n): draw.line((0,h*i//n,w,h*i//n),fill=rule)
    for x in cols: draw.line((x,0,x,h),fill=rule)

for lang,code in enumerate(('zh','en','ru')):
    out=root/code
    out.mkdir(exist_ok=True,parents=True)
    name=tr(mission)+' / '+tr(title)
    if lang==0:
        # The other two rows are already part of the Chinese briefing and card.
        # Restrict replacement to the four characters naming free mission mode.
        for w,h,x,y,key in ((810,108,28,23,'campaignBrief'),(1050,103,29,24,'campaignHead')):
            begin(w,h)
            draw.rectangle((x-4,y-14,x+110,y+14),fill='#100b22')
            label(x,y,'战 役',21,'#c0bdca')
            save(key)
    else:
        begin(810,108,panel)
        for i,v in enumerate((campaign,mission,'简报|Briefing|Инструктаж')):
            label(5,22+i*30,'>'*(i+1)+'  '+tr(v),22)
        save('campaignBrief')
        begin(1050,103,panel)
        for r,t in enumerate((tr(campaign),'',name)):
            label(4,19+31*r,'>'*(r+1)+'  '+t,22)
        save('campaignHead')
    for j,level in enumerate(levels,1):
        begin(1650,108)
        draw.rectangle((2,3,100,102),outline=ink,width=2)
        for y in (18,45,74):
            draw.line((26,52,48,52,48,y+6,74,y+6),fill=blue,width=2)
            draw.rectangle((68,y,81,y+13),outline=ink,width=2)
        draw.rectangle((14,41,37,63),fill=panel,outline=ink,width=3)
        for i,text in enumerate((tr(level),name),1): label(118,20+i*31,'>'*(i+1)+'  '+text,22)
        for mode,key in ((free,'prep'),(campaign,'campaign')):
            draw.rectangle((118,0,1649,34),fill=(0,0,0,0))
            label(118,20,'>  '+tr(mode),22)
            save(key+str(j))
    hangar_ui.lang,hangar_ui.dest=lang,out
    hangar_ui.page(False,mission=2)
    hangar_ui.page(True,mission=2)
    hangar_ui.page(False,unknown=True,mission=2)
    hangar_ui.page(False,standby='solo',mission=2)
    hangar_ui.page(False,standby='formation',mission=2)
    begin(1100,42)
    label(4,20,'拦截 10 架轰炸机    Shift 加速起飞    Ctrl 刹车|Intercept 10 bombers    Shift  Accelerate    Ctrl  Brake|Перехватите 10 бомбардировщиков    Shift  Разгон    Ctrl  Тормоз',24,blue)
    save('hint')
    begin(920,154)
    label(5,30,name,28,blue)
    label(5,85,'击落全部 10 架标有 TGT 的轰炸机。|Destroy all 10 bombers marked TGT.|Сбейте все 10 бомбардировщиков с меткой TGT.',28)
    label(5,127,'增援从北方分批抵达，护航机为可选目标。|More groups approach from the north. Escorts are optional.|Новые группы появятся с севера. Истребители — дополнительные цели.',22,muted)
    save('objective')
    begin(1040,32,'#090922')
    label(4,16,name,23)
    img.save(Path('media/finale')/(code+'vitoze.png'),optimize=True)
    for j,caption in enumerate(lines,1):
        caption_frames(j,tr(caption))
    if not lang: continue
    begin(1000,260)
    for y,text,size in [(34,mission,30),(129,title,60),(218,'-|On the brink|На грани',32)]:
        label(500,y,text,size,w=995,center=True)
    save('intro')
    begin(1050,103,panel)
    for r,t in enumerate((tr(free),'',name)): label(4,19+31*r,'>'*(r+1)+'  '+t,22)
    save('head')
    begin(910,103,panel)
    label(7,20,'[ '+tr(mission)+' ]',23,muted)
    label(7,68,title,37)
    save('title')
    begin(910,95,panel)
    label(7,18,'-|[ Objective ]|[ Цель ]',22,muted)
    label(7,61,goal,32)
    save('goal')
    begin(810,108,panel)
    for i,v in enumerate((free,mission,'简报|Briefing|Инструктаж')):
        label(5,22+i*30,'>'*(i+1)+'  '+tr(v),22)
    save('brief')
    begin(454,606,panel)
    label(8,26,title,30)
    for i,(key,value) in enumerate([
        ('-|Area|Район','-|Brillante Heights|Высоты Брилланте'),('-|Data ID|Номер','02'),
        ('-|Time limit|Лимит времени','20:00'),('-|Latitude|Широта','36° 13′ 27″ N'),
        ('-|Longitude|Долгота','26° 30′ 35″ E')]):
        y=58+i*48
        draw.rectangle((0,y,453,y+48),outline=rule)
        draw.line((183,y,183,y+48),fill=rule)
        label(10,y+24,key,21,muted,165)
        label(194,y+24,value,24)
    label(10,335,'-|Objective|Цель',22,blue)
    label(10,388,'-|Intercept all ten bombers.|Сбейте все 10 бомбардировщиков.',24)
    label(10,434,'-|Defend Campagna Airfield.|Защитите аэродром Кампанья.',24)
    label(10,516,'-|Mission type|Тип задания',21,muted)
    label(200,516,'-|Air-to-air|Воздушный бой',22)
    label(10,562,'-|Commander|Командир',21,muted)
    label(200,562,'----')
    save('info')
    grid(448,273,6,(148,259))
    for i,(row,a,b) in enumerate([('','-|Allies|Союзники','-|Enemy [TGT]|Враг [TGT]'),
                  ('-|Units|Группы','53','10   [4]'),('-|Air|Воздух','12','32  [10]'),
                  ('-|Ground|Земля','61','0   [0]'),('-|Naval|Флот','0','0   [0]'),('-|Total|Всего','73','32  [10]')]):
        y=22+45.5*i
        label(10,y,row,21,ink,130)
        label(203,y,a,22,'#22d499',100,True)
        label(353,y,b,22,'#ec593f',178,True)
    save('forces')
    begin(348,45,panel)
    label(8,22,'24 NOV 2015    09:11',23)
    save('date')
    grid(448,275,6,(228,))
    for i,(row,v) in enumerate([('-|Weather|Погода','-|Cloudy|Облачно'),('-|Temperature|Температура','43 °F'),
        ('-|Humidity|Влажность','70%'),('-|Pressure|Давление','30.2 inHg'),('-|Wind|Ветер','N  4'),('-|Visibility|Видимость','5 mi')]):
        label(10,22+i*46,row,21,muted)
        label(243,22+i*46,v)
    save('weather')
