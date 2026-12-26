"""Sipli briefing and departure UI. The original movie provides the map under the captions."""
from functools import lru_cache
import hangar_ui
import sys
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

root=Path('media/menu/m03')
ink,muted,blue,panel,rule='#d6d8dd','#abb6cf','#97c5eb','#070d29','#38466a'
levels=['简单|Easy|Легко','普通|Normal|Нормально','困难|Hard|Сложно',
        '专家|Expert|Эксперт','王牌|Ace|Ас','自由飞行|Free Flight|Свободный полёт']
title='Sipli 平原战|Sipli Field|Битва на равнине Сипли'
mission='任务 03|Mission 03|Задание 03'
free='自由任务|Free mission|Свободная миссия'
campaign='战役|Campaign|Кампания'
goals=[
    '-|Support the central assault force (air-to-ground)|Поддержите центральную группу (воздух–земля)',
    '-|Support the isolated eastern unit (air-to-ground)|Поддержите отрезанный восточный отряд (воздух–земля)',
    '-|Strike the long-range artillery (air-to-ground)|Уничтожьте дальнобойную артиллерию (воздух–земля)']
lines=[
    '你可以立即开始行动。|You may begin the operation at once.|Можете приступать к операции.',
    '拦截行动十分成功，\n敌空军在 Khesed 岛周围的军力已被削弱了。|The interception was a success.\nEnemy air power around Khesed Island has been weakened.|Перехват прошёл успешно.\nВражеская авиация у острова Кесед ослаблена.',
    'Emmeria 共和国军方已经完全占据了战争的主动权。|The Republic of Emmeria now holds the initiative.|Инициатива перешла к войскам Республики Эммерия.',
    '我们将会动用全部兵力发动一场战略反攻行动。|We will launch a counteroffensive with all available forces.|Все наши силы переходят в контрнаступление.',
    '敌军已经在 Sipli 平原附近设立了大规模防线，\n其中包括大批装甲部队。|The enemy has fortified the Sipli plain\nwith a large concentration of armored units.|Враг создал мощную линию обороны на равнине Сипли\nи сосредоточил там бронетехнику.',
    '我们的地面部队将会渡河并突破敌方防线，\n最终夺回 Khesed 岛的控制权。|Our troops will cross the river and break through the defenses\nto retake Khesed Island.|Наши войска форсируют реку и прорвут оборону,\nчтобы вернуть контроль над островом Кесед.',
    'Garuda 队，我们需要你们支援友军地面部队，\n并消灭所有敌军。|Garuda Team, support our ground troops\nand eliminate all enemy forces.|Группа Гаруда, поддержите наземные войска\nи уничтожьте силы противника.',
    '多支友军地面部队将会同步展开不同的作战行动。|Several ground units will conduct operations simultaneously.|Несколько наземных подразделений начнут операции одновременно.',
    '注意每个作战区域上空的情况，\n并为友军尽可能地提供空中支援。|Watch the skies over each area\nand provide air support wherever you can.|Следите за небом над каждым участком\nи по возможности поддерживайте союзников.',
    '这应该是你们第一次参与这种大规模的作战行动。|This will be your first operation on such a large scale.|Вы впервые участвуете в операции такого масштаба.',
    '作战模拟系统是你们在平时获得实战经验的最好方式。|The combat simulator is the best way to gain experience between missions.|Между вылетами лучше всего набираться опыта на тренажёре.',
    '一路顺风。|Good luck.|Удачи.']
steps_by_line=(6,16,13,11,16,17,15,11,16,11,12,4)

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
    steps=steps_by_line[index-1]
    height=110 if "\n" in text else 62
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
        # Replace just the baked mode on the briefing and departure card.
        for w,h,x,y,key in ((810,108,28,23,'campaignBrief'),(900,103,29,24,'campaignHead')):
            begin(w,h)
            draw.rectangle((x-4,y-14,x+110,y+14),fill='#100b22')
            label(x,y,'战 役',21,'#c0bdca')
            save(key)
    else:
        begin(810,108,panel)
        for i,v in enumerate((campaign,mission,'简报|Briefing|Инструктаж')):
            label(5,22+i*30,'>'*(i+1)+'  '+tr(v),22)
        save('campaignBrief')
        begin(900,103,panel)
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
        for i,text in enumerate((tr(level),name),1):
            label(118,20+i*31,'>'*(i+1)+'  '+text,22)
        if '--campaign' not in sys.argv:
            label(118,20,'>  '+tr(free),22)
            save('prep'+str(j))
        if j<6:
            draw.rectangle((118,0,1649,34),fill=(0,0,0,0))
            label(118,20,'>  '+tr(campaign),22)
            save('campaign'+str(j))
    if '--campaign' in sys.argv: continue
    hangar_ui.lang,hangar_ui.dest=lang,out
    hangar_ui.page(False,mission=3)
    hangar_ui.page(True,mission=3)
    hangar_ui.page(False,unknown=True,mission=3)
    hangar_ui.page(False,standby='solo',mission=3)
    hangar_ui.page(False,standby='formation',mission=3)
    begin(1100,42)
    label(4,20,'支援三路友军，在 A、B、C 中完成任意两处行动。|Support the three columns. Complete any two operations.|Поддержите три колонны. Выполните любые две операции.',24,blue)
    save('hint')
    begin(1100,42)
    label(4,20,'自由飞行    选择起始位置，探索 Sipli 平原。|Free flight    Choose a starting position and explore Sipli.|Свободный полёт    Выберите точку старта и исследуйте Сипли.',24,blue)
    save('flight')
    for op,lineset in enumerate([
        ('消灭标有 TGT 的目标，完成任意两处行动。|Destroy marked targets in any two sectors.|Уничтожьте цели TGT на любых двух участках.',
         'A 中路 Warlock     B 东路 Quox     C 西路 Steel Gunners|A  Warlock, centre    B  Quox, east    C  Steel Gunners, west|A  Warlock, центр    B  Quox, восток    C  Steel Gunners, запад'),
        ('协助中央地面部队 Warlock 独立营。|Support the Warlock Battalion in the centre.|Поддержите батальон Warlock в центре.',
         '拦截过桥的装甲部队，击落 4 架 MIR-2000-5。|Stop the armour at the bridge and down four MIR-2000-5s.|Остановите бронетехнику у моста и сбейте 4 MIR-2000-5.'),
        ('协助 Quox 装甲营从东面夹击敌人。|Cover the eastern flank of the Quox Armored Battalion.|Помогите бронетанковому батальону Quox обойти врага с востока.',
         '拦截装甲部队，击落两支编队共 8 架 AH-64。|Stop the armour and both flights of four AH-64s.|Остановите бронетехнику и сбейте две группы по 4 AH-64.'),
        ('协助 Steel Gunners 地面部队从西面夹击敌人。|Support the Steel Gunners on the western flank.|Поддержите Steel Gunners на западном фланге.',
         '摧毁火箭发射车和坦克，击落 4 架 MIR-2000-5。|Destroy the rocket launchers, tanks and four MIR-2000-5s.|Уничтожьте ракетные установки, танки и 4 MIR-2000-5.')]):
        begin(920,154)
        label(8,23,lineset[0],28)
        label(8,66,lineset[1],25)
        options=['全部|ALL|Все']+['行动 '+i+'|OP '+i+'|Опер. '+i for i in 'ABC']
        label(8,129,'<',23,blue)
        for i,text in enumerate(options):
            x=130+i*201
            if i==op: draw.rectangle((x-92,110,x+92,148),fill='#b2bed7')
            label(x,129,text,24,panel if i==op else ink,180,True)
        label(848,129,'>',23,blue)
        save('objective'+str(op))
    begin(920,154)
    label(8,23,'扫荡北岸的敌军残部。|Sweep the north bank.|Зачистите северный берег.',28)
    label(8,66,'摧毁两处补给点和指挥所，击落 4 架 MIR-2000-5。|Destroy both supply dumps, the command post and four MIR-2000-5s.|Уничтожьте оба склада, штаб и четыре MIR-2000-5.',25)
    label(8,124,'仅需消灭标有 TGT 的目标。|Only targets marked TGT are required.|Уничтожайте только цели с меткой TGT.',23,blue)
    save('objective4')
    begin(920,154)
    label(8,23,'行动完成，等待 AWACS 的后续命令。|Operations complete. Stand by for AWACS orders.|Операции завершены. Ждите приказа ДРЛО.',28)
    save('objective5')
    for j,caption in enumerate(lines,1):
        caption_frames(j,tr(caption))
    if not lang: continue
    begin(1000,260)
    for y,text,size in [(34,mission,30),(129,title,60),(218,'-|All or Nothing|Всё или ничего',32)]:
        label(500,y,text,size,w=995,center=True)
    save('intro')
    begin(900,103,panel)
    for r,t in enumerate((tr(free),'',name)): label(4,19+31*r,'>'*(r+1)+'  '+t,22)
    save('head')
    begin(830,103,panel)
    label(7,20,'[ '+tr(mission)+' ]',23,muted)
    label(7,68,title,37)
    save('title')
    begin(680,40,panel)
    label(7,20,'-|[ Starting position ]|[ Точка старта ]',22,muted)
    save('start')
    begin(960,48,panel)
    label(7,22,'-|Choose your starting position.|Выберите точку старта.',28)
    save('select')
    for j,goal in enumerate(goals,1):
        begin(940,158,panel)
        label(7,20,'-|[ Objective ]|[ Цель ]',22,muted)
        label(7,67,goal,30)
        save('goal'+str(j))
    begin(810,108,panel)
    for i,v in enumerate((free,mission,'简报|Briefing|Инструктаж')):
        label(5,22+i*30,'>'*(i+1)+'  '+tr(v),22)
    save('brief')
    begin(454,606,panel)
    label(8,26,title,30)
    for i,(key,value) in enumerate([
        ('-|Area|Район','-|Sipli Field|Равнина Сипли'),('-|Data ID|Номер','03'),
        ('-|Time limit|Лимит времени','30:00'),('-|Latitude|Широта','44° 58′ 00″ N'),
        ('-|Longitude|Долгота','32° 01′ 36″ E')]):
        y=58+i*48
        draw.rectangle((0,y,453,y+48),outline=rule)
        draw.line((183,y,183,y+48),fill=rule)
        label(10,y+24,key,21,muted,165)
        label(194,y+24,value,24)
    label(10,335,'-|Objective|Цель',22,blue)
    label(10,388,'-|Cross the Curzalani River.|Форсируйте реку Курзалани.',24)
    label(10,434,'-|Support the ground offensive.|Поддержите наступление.',24)
    label(10,516,'-|Mission type|Тип задания',21,muted)
    label(200,516,'-|Air-to-ground|Воздух–земля',22)
    label(10,562,'-|Commander|Командир',21,muted)
    label(200,562,'----')
    save('info')
    grid(448,273,6,(148,259))
    for i,(row,a,b) in enumerate([('','-|Allies|Союзники','-|Enemy [TGT]|Враг [TGT]'),
                  ('-|Units|Группы','15','47  [13]'),('-|Air|Воздух','12','20  [16]'),
                  ('-|Ground|Земля','26','76  [41]'),('-|Naval|Флот','0','0   [0]'),('-|Total|Всего','38','96  [57]')]):
        y=22+45.5*i
        label(10,y,row,21,ink,130)
        label(203,y,a,22,'#22d499',100,True)
        label(353,y,b,22,'#ec593f',178,True)
    save('forces')
    begin(348,45,panel)
    label(8,22,'27 NOV 2015    06:00',23)
    save('date')
    grid(448,275,6,(228,))
    for i,(row,v) in enumerate([('-|Weather|Погода','-|Clear|Ясно'),('-|Temperature|Температура','17 °F'),
        ('-|Humidity|Влажность','72%'),('-|Pressure|Давление','28.7 inHg'),('-|Wind|Ветер','N  14'),('-|Visibility|Видимость','14 mi')]):
        label(10,22+i*46,row,21,muted)
        label(243,22+i*46,v)
    save('weather')
