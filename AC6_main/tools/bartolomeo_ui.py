"""Generate Bartolomeo's transparent captions and language-specific briefing panels."""
from pathlib import Path
import sys
import hangar_ui
import menu_type
import sipli_ui as ui
from sipli_ui import begin, save, label, tr, grid, muted, blue, panel, ink, rule

lines = [
    '岛上的残余 Estovakian 部队|The remaining Estovakian forces on the island|Оставшиеся на острове эстовакийские войска',
    '目前都集中在 Khesed 岛北部的 Marcello 山。|have gathered in the Marcello Mountains in northern Khesed.|сосредоточились в горах Марчелло на севере острова Кесед.',
    '敌军主要分布在这片山区，|Most of their troops hold positions in these mountains.|Основные силы врага занимают позиции в горах.',
    '并且以 Bartolomeo 要塞作为防线的中枢部分，|Bartolomeo Fortress anchors their defensive line.|Центр их обороны — крепость Бартоломео.',
    '提供一个高海拔攻防优势点。\n这座要塞部署有相当强大的防空火力。|The fortress commands the high ground\nand has formidable anti-aircraft defenses.|Крепость занимает господствующую высоту.\nЕё прикрывает мощная система ПВО.',
    '这次任务中，我们的地面部队将会分为东、西两队，\n并且还有一支空中单位负责提供电子支援，\n总计 3 支部队参战。|Our ground forces will split into eastern and western groups.\nAn airborne unit will provide electronic support.\nThat gives us three units in all.|Сухопутные силы разделятся на восточную и западную группы.\nС воздуха им окажет радиоэлектронную поддержку авиация.\nВсего в бою участвуют три подразделения.',
    'Garuda 队，我们需要你们根据现场判断为这些部队\n提供必要的空中支援。|Garuda Team, assess the situation as it develops\nand provide air support where needed.|Гаруда, оцените обстановку на месте\nи окажите необходимую поддержку с воздуха.',
    '这场战斗将在很大程度上影响整个战局的走向。|This battle could decide the course of the war.|Эта битва во многом определит ход войны.',
    '你需要密切关注各部队的战况并予以支援，\n以此来确保这次任务能够顺利完成。|Keep track of each unit and come to its aid.\nThat will be the key to success.|Следите за положением каждого отряда и помогайте ему.\nОт этого зависит успех операции.',
    '大陆上的我军部队都处于分散状态，但仍在顽强战斗，\n尽他们的一切所能在保护我们的祖国。|Our troops on the mainland are scattered but still fighting.\nThey are doing everything they can to defend our homeland.|Наши войска на материке разрознены, но продолжают сражаться.\nОни делают всё возможное, чтобы защитить нашу родину.',
    '我们需要你们的掩护，来确保他们能成功完成这次任务。|Give them the cover they need to accomplish their mission.|Прикройте их, чтобы они смогли выполнить свою задачу.',
    '这次行动的成功与否完全取决于你能够为他们提供多少支援。|The success of this operation depends entirely on your support.|Успех операции целиком зависит от вашей поддержки.',
]

def build():
    ui.steps_by_line = (9,13,8,13,18,25,17,12,17,21,13,15)
    for ui.lang,code in enumerate(('zh','en','ru')):
        ui.out = Path('media/menu/m04')/code
        ui.out.mkdir(exist_ok=True,parents=True)
        intro()
        if "--intro" in sys.argv: continue
        deployment()
        if "--play" in sys.argv: continue
        menu_type.briefing(ui.out,4,ui.lang)
        for j,caption in enumerate(lines,1):
            ui.caption_frames(j,tr(caption))
        if not ui.lang: continue
        begin(454,606,panel)
        label(8,26,'-|Bartolomeo Fortress|Крепость Бартоломео',30)
        for i,(key,value) in enumerate([
            ('-|Area|Район','-|Marcello Mountains|Горы Марчелло'),('-|Data ID|Номер','04'),
            ('-|Time limit|Лимит времени','40:00'),('-|Latitude|Широта','47° 25′ 10″ N'),
            ('-|Longitude|Долгота','37° 00′ 05″ E')]):
            y=58+i*48
            ui.draw.rectangle((0,y,453,y+48),outline=rule)
            ui.draw.line((183,y,183,y+48),fill=rule)
            label(10,y+24,key,21,muted,165)
            label(194,y+24,value,24)
        label(10,335,'-|Objective|Цель',22,blue)
        label(10,388,'-|Support the assault on the fortress.|Поддержите штурм крепости.',24)
        label(10,434,'-|Complete two of three operations.|Выполните две операции из трёх.',24)
        label(10,516,'-|Mission type|Тип задания',21,muted)
        label(200,516,'-|Air support|Поддержка с воздуха',22)
        label(10,562,'-|Commander|Командир',21,muted)
        label(200,562,'----')
        save('info')
        grid(472,273,6,(148,259))
        for i,(row,a,b) in enumerate([('','-|Allies|Союзники','-|Enemy [TGT]|Враг [TGT]'),
                      ('-|Units|Группы','16','123 [28]'),('-|Air|Воздух','20','42  [12]'),
                      ('-|Ground|Земля','34','162 [61]'),('-|Naval|Флот','0','0   [0]'),('-|Total|Всего','54','204 [73]')]):
            y=22+45.5*i
            label(10,y,row,21,ink,130)
            label(203,y,a,22,'#22d499',100,True)
            label(365,y,b,22,'#ec593f',202,True)
        save('forces')
        begin(348,45,panel)
        label(8,22,'27 DEC 2015    13:31',23)
        save('date')
        grid(472,275,6,(228,))
        for i,(row,v) in enumerate([('-|Weather|Погода','-|Clear|Ясно'),('-|Temperature|Температура','27 °F'),
            ('-|Humidity|Влажность','61%'),('-|Pressure|Давление','53 inHg'),('-|Wind|Ветер','S  5'),('-|Visibility|Видимость','11 mi')]):
            label(10,22+i*46,row,21,muted)
            label(243,22+i*46,v)
        save('weather')



mission='任务 04|Mission 04|Задание 04'
title='Bartolomeo 要塞攻略战|Bartolomeo Fortress|Крепость Бартоломео'
goals=[
    '袭击后勤补给线（空对地）|Raid the supply line (air-to-ground)|Удар по линии снабжения (воздух–земля)',
    '支援夺取火力点（空对地）|Support the capture of the gun emplacements (air-to-ground)|Захват огневых позиций (воздух–земля)',
    '防御电子支援机（空对空）|Protect the electronic support aircraft (air-to-air)|Защита самолёта РЭБ (воздух–воздух)']
objectives=[
    ('完成任意两项行动，打开通往要塞的道路。|Complete two operations to open the way to the fortress.|Завершите любые две операции, чтобы открыть путь к крепости.',
     'A 西路 Warlock     B 东路 Quox     C 空中护航 Snake Pit|A  Warlock, west    B  Quox, east    C  Escort Snake Pit|A  Warlock, запад    B  Quox, восток    C  Охрана Snake Pit'),
    ('协助 Warlock 营沿西侧铁路向要塞推进。|Clear the western railway for Warlock Battalion.|Расчистите путь батальону Warlock вдоль западной железной дороги.',
     '摧毁沿线标有 TGT 的设施，注意装甲列车的炮火。|Destroy the marked targets and watch for fire from the armoured train.|Уничтожьте цели TGT вдоль пути. Берегитесь огня бронепоезда.'),
    ('掩护 Quox 装甲营突破东侧的两道关卡。|Cover Quox as they break through the two eastern checkpoints.|Помогите Quox преодолеть два восточных рубежа.',
     '摧毁防御工事，拦截增援的攻击直升机。|Destroy the gun positions and intercept the attack helicopters.|Подавите огневые точки и перехватите ударные вертолёты.'),
    ('保护电子支援机 Snake Pit。|Protect the electronic support aircraft Snake Pit.|Защитите самолёт РЭБ Snake Pit.',
     '击落两波标有 TGT 的拦截机，确保 Snake Pit 生还。|Down both waves of TGT fighters. Keep Snake Pit alive.|Сбейте обе волны перехватчиков TGT. Сохраните Snake Pit.'),
    ('掩护地面部队攻占 Bartolomeo 要塞。|Support the ground assault on Bartolomeo Fortress.|Прикройте штурм крепости Бартоломео.',
     '摧毁要塞内所有标有 TGT 的目标。|Destroy every target marked TGT inside the fortress.|Уничтожьте все цели TGT внутри крепости.'),
    ('外围防线已突破，等待 AWACS 的后续命令。|Perimeter breached. Stand by for AWACS orders.|Внешний рубеж прорван. Ждите приказа ДРЛО.',
     '友军正向北面的要塞集结。|Allied forces are regrouping at the northern fortress.|Союзные силы собираются у крепости на севере.')]
def intro():
    # The supplied Chinese title card is the full-resolution master.
    # Never overwrite it with the briefing's date and location caption.
    if not ui.lang:
        return
    import numpy as np
    from PIL import Image, ImageDraw, ImageFont
    w,h=1920,1080
    y,x=np.ogrid[:h,:w]
    rng=np.random.default_rng(4)
    clouds=np.zeros((h,w),np.float32)
    for step in (320,160,80,40,20):
        field=rng.uniform(-1,1,(h//step+2,w//step+2)).astype(np.float32)
        clouds+=np.asarray(Image.fromarray(field).resize((w,h),Image.Resampling.BICUBIC))*(step/320)**.6
    glow=np.exp(-((y-445)/320)**2)
    sky=np.array([16,7,24])+glow[:,:,None]*[1,17,58]-np.clip((y-640)/410,0,1)[:,:,None]*[8,1,6]
    grid=np.cos(x*np.pi/4)+np.cos(y*np.pi/4)
    haze=np.clip(clouds-.3,0,1.5)*(.4+.6*glow)
    rgb=sky+haze[:,:,None]*[11,10,13]+grid[:,:,None]*[1,1,2]
    img=Image.fromarray(rgb.clip(0,255).astype(np.uint8))
    draw=ImageDraw.Draw(img)
    for cy,caption,size,gap in [(332,tr(mission),36,4),(436,tr(title),78,3),
                               (537,tr('-|- Echoes of Battle -|- Эхо битвы -'),40,3)]:
        font=ImageFont.truetype('timesi.ttf' if cy==537 else 'times.ttf',size)
        widths=[font.getlength(c)+gap for c in caption]
        left=(w-sum(widths)+gap)/2
        for ch,advance in zip(caption,widths):
            draw.text((left+3,cy+4),ch,anchor='lm',font=font,fill=(6,9,28))
            draw.text((left,cy),ch,anchor='lm',font=font,fill=(164,170,180))
            left+=advance
    img.quantize(192,dither=Image.Dither.NONE).save(ui.out/'intro.png',optimize=True)


def deployment():
    menu_type.departure(ui.out,4,ui.lang)
    menu_type.preparation(ui.out,4,ui.lang)
    hangar_ui.lang,hangar_ui.dest=ui.lang,ui.out
    for cfg in ({},{'sortie':True},{'is_weapon':True},{'unknown':True},{'standby':'solo'},{'standby':'formation'}):
        hangar_ui.page(mission=4,**{'is_weapon':False,**cfg})
    for name,text in [
        ('hint','完成三项行动中的两项，协助地面部队攻占要塞。|Complete two operations and help capture Bartolomeo Fortress.|Выполните две операции и помогите захватить крепость.'),
        ('flight','自由飞行    选择起始位置，探索山谷和要塞。|Free flight    Explore the valleys and the fortress.|Свободный полёт    Исследуйте долины и крепость.')]:
        begin(1100,42)
        label(4,20,text,24,blue)
        save(name)
    for op,(goal,detail) in enumerate(objectives):
        begin(920,154)
        label(8,23,goal,28)
        label(8,66,detail,25)
        if op<=3:
            label(8,129,'<',23,blue)
            for i,text in enumerate(['全部|ALL|Все']+['行动 '+i+'|OP '+i+'|Опер. '+i for i in 'ABC']):
                x=130+i*201
                if i==op: ui.draw.rectangle((x-92,110,x+92,148),fill='#b2bed7')
                label(x,129,text,24,panel if i==op else ink,180,True)
            label(848,129,'>',23,blue)
        elif op==4:
            label(8,124,'注意从北面接近的 Strigon 队。|Watch for Strigon approaching from the north.|Остерегайтесь звена Strigon с севера.',23,blue)
        save('objective'+str(op))
    if not ui.lang: return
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
if __name__=='__main__':
    build()
