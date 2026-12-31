"""Bake transparent text and instrument artwork for the campaign endings."""
from pathlib import Path
from functools import lru_cache
from PIL import Image, ImageDraw, ImageFont
import math,sys
root=Path('media/finale')
root.mkdir(exist_ok=True,parents=True)
@lru_cache(None)
def font(n,face):
    return ImageFont.truetype('C:/Windows/Fonts/'+face,n)
def canvas(w,h,color=None):
    global im,d
    im=Image.new('RGBA',(w,h),color or (0,0,0,0))
    d=ImageDraw.Draw(im)
def save(key):
    if "--barto" in sys.argv and not (key.endswith(("barto","panel4","licenses","thanks","failed_ops")) or "breport" in key or key=='row_f14' or key.startswith("track_")):return
    if "--sipli" in sys.argv and not (key.endswith("sipli") or "sreport" in key or key=="row_grounds" or key.startswith("track_")):return
    if "--airlift" in sys.argv and key not in ("row_c17","row_abn","row_ifv"):return
    if '--vitoze' in sys.argv and not (key.endswith('thanks') or 'vreport' in key):
        return
    if '--thanks' in sys.argv and key not in ('zhthanks','enthanks','ruthanks'):
        return
    if '--panels' in sys.argv and key not in ('zhpanel','enpanel','rupanel'):
        return
    if '--results' in sys.argv:
        import re
        if not re.fullmatch(r'grid|missing|percent|brackets|grade[SABCD]|d\d|row_\w+|(zh|ru|en)(campaign|free|panel|thanks|[vsb]?report\d|alive|lost|proceed|advance)',key):
            return
    if '--text-only' in sys.argv and (key in ('grid','zone') or key.endswith('_surface')):
        return
    im.save(root/(key+'.png'),optimize=True)
def txt(x,y,s,n=30,c='#d5d8ea',width=1200,mid=False,border=0,mono=False):
    if '|' in s:s=s.split('|')[lang]
    # Same regular faces as localize.py, including Latin runs in Chinese.
    import itertools
    def face(ch):
        if ord(ch)<128 or 1024<=ord(ch)<1280:
            return 'consola.ttf' if mono or lang==0 else 'segoeui.ttf'
        return 'msyh.ttc'
    runs=[(family,''.join(chars)) for family,chars in itertools.groupby(s,face)]
    while True:
        parts=[(font(n,family),text) for family,text in runs]
        length=sum(f.getlength(text) for f,text in parts)
        if length+2*border<=width or n<=14: break
        n-=1
    pos=x-length/2 if mid else x+border
    for f,text in parts:
        l,t,r,b=f.getbbox(text)
        d.text((round(pos),round(y-(b+t)*.5)),text,fill=c,font=f,stroke_width=border,stroke_fill='#09111c')
        pos+=f.getlength(text)
film=[
'Aigaion 呼叫 Strigon Team。|Aigaion to Strigon Team.|«Айгайон» вызывает группу «Стригон».',
'准备出击。|Prepare for sortie.|Приготовьтесь к вылету.',
'Strigon 队长呼叫 Aigaion。|Strigon Leader to Aigaion.|Ведущий «Стригона» вызывает «Айгайон».',
'一旦你们完成“交货”，/我们就开始行动。|Once you’ve made the delivery,/we’ll move in.|Как только доставите «груз»,/мы вступим в бой.',
'全机注意，/准备发射 Nimbus。|All units, prepare to launch Nimbus.|Внимание всем! Приготовиться к пуску «Нимбуса».',
'开始倒计时。|Begin the countdown.|Начать обратный отсчёт.',
'助推器点火完成。|Booster ignition complete.|Ускорители запущены.',
'倒计时|Countdown.|Обратный отсчёт.',
'5','4','3','2','1',
'开火！|Fire!|Огонь!',
'等 Nimbus 冲击波过去后，/开始交战。|Engage once the Nimbus shock wave has passed.|Вступайте в бой, когда пройдёт/ударная волна «Нимбуса».',
'消灭他们。|Wipe them out.|Уничтожьте их.',
'烈焰和浓烟在我面前的城市上升起。|Flames and smoke rose over the city before me.|Над городом передо мной поднимались огонь и дым.',
'国王大桥已经塌陷了。|The King’s Bridge had fallen.|Королевский мост рухнул.']
for lang,code in enumerate(['zh','en','ru']):
    for i,s in enumerate(film if '--bridge' in sys.argv else film[:16],1):
        rows=(s.split('|')[lang] if '|' in s else s).split('/')
        canvas(1560,136)
        for j,line in enumerate(rows):
            txt(780,100-(len(rows)-1-j)*58,line,42,'white',1510,True,1)
        save(code+'film'+str(i))
if '--captions' in sys.argv:
    sys.exit(0)
lang=1
mint='#69ffab'
for name,title,c,w in [('update','MISSION UPDATE',mint,300),('clear','MISSION ACCOMPLISHED','#72dfff',456),('fail','MISSION FAILED','#ff7777',320)]:
    canvas(w,44,c)
    txt(w/2,22,title,32,'#0b2533',w-12,True,mono=True)
    save(name)
canvas(256,256)
for j in range(125,0,-1):d.ellipse((128-j,128-j,128+j,128+j),fill=(255,124,5,86+int(72*(j/125)**5)))
d.ellipse((3,3,253,253),outline='#ffab39',width=4)
save('zone')
for name,s,w,h in [('strigon','STRIGON',111,22),('../hud_w_su33','SU-33',76,24),('../hud_r_su33','SU-33',156,28)]:
    canvas(w,h)
    txt(1 if w==156 else w/2,h/2,s,26,'white' if w==156 else mint,w-2,w!=156,mono=True)
    save(name)
for name in (['bridge','nimbus'] if '--bridge' in sys.argv else ['nimbus']):
    canvas(1920,1080,'black')
    save(name+'_surface')
# Static perspective grid. No player route, hits or camera are baked into it.
canvas(1920,1080,'#090920')
for y in range(1080):
    q=math.exp(-((y-475)/355)**2)
    d.line((0,y,1919,y),fill=(9+int(q*3),8+int(q*12),32+int(q*34)))
# Draw an oblique ground plane with a distant vanishing point.
mask=Image.new('L',(1920*3,1080*3))
lines=ImageDraw.Draw(mask)
def gridline(x,y,u,v):
    lines.line((round(x*3),round(y*3),round(u*3),round(v*3)),fill=218,width=3)
for j in range(-24,25):
    x=390+j*140
    gridline(x,0,x+(x-315)*1.39,1080)
for j in range(-10,18):
    y=780*1.107**j-572
    gridline(0,y,1920,y-(y+772)*.34)
im.paste((49,52,88,255),mask=mask.resize(im.size,Image.Resampling.LANCZOS))
save('grid')
for ch in '0123456789':
    canvas(20,32)
    txt(10,16,ch,30,'white',20,True,mono=True)
    save('d'+ch)
canvas(20,32)
txt(10,16,'%',29,width=20,mid=True,mono=True)
save('percent')
canvas(34,32)
txt(17,16,'--',30,width=34,mid=True,mono=True)
save('missing')
canvas(88,32)
txt(44,16,'[   ]',30,width=88,mid=True,mono=True)
save('brackets')
for g in 'SABCD':
    canvas(32,36)
    txt(16,18,g,30,width=32,mid=True,mono=True)
    save('grade'+g)
for k,v in dict(b52='B-52',f4e='F-4E',f14='F-14D',f18='F/A-18F',mir='MIR-2000-5',ac130='AC-130',f16='F-16C',ah64='AH-64',rafale='RAFALE M',su33='STRIGON',c17='C-17',abn='ABN TANK',ifv='IFV',grounds='GROUNDS').items():
    canvas(240,36)
    txt(1,18,v,30,mono=True)
    save('row_'+k)
for k,v in dict(garuda1='GARUDA 1',garuda2='GARUDA 2',windhover='WINDHOVER',avalanche='AVALANCHE',mir='MIR-2000-5',ah64='AH-64',f4e='F-4E',
                f14='F-14D',f18='F/A-18F',watch='WATCH TOWER',gate='GATE',pillbox='PILLBOX',armory='ARMORY',barracks='BARRACKS',
                antenna='ANTENNA',water='WATER TANK',gunpost='GUN TOWER',bridge='BRIDGE',radar4='RADAR',aaa='AA GUN',tunnel='TUNNEL',radome='RADOME',flak='FLAK GUN',
                howitzer='HOWITZER',sam='SAM',apc='APC',tank='TANK',tent='TENT',container='CONTAINER',
                launcher='LAUNCHER',vehicle='VEHICLE',snake='SNAKE PIT',warlock='WARLOCK',quox='QUOX',train='AMD TRAIN',su33='STRIGON',f16='F-16C').items():
    canvas(160,22)
    txt(80,11,v,19,'white',158,mid=True,mono=True)
    save('track_'+k)
if "--airlift" in sys.argv:sys.exit(0)
report=[
'由于你的英勇奋战，我军/摆脱了在战场上被歼灭的危险。|Our military has escaped destruction because of your valiant efforts on the battlefield.|Благодаря вашей отваге наши войска избежали разгрома на поле боя.',
'但我们的首都 Gracemeria 暂时被/Estovakian 军队所占领，|But our capital, Gracemeria, has been temporarily occupied by Estovakian forces.|Однако наша столица Грейсмерия временно оккупирована войсками Эстовакии.',
'我们的中央政府也已被他们篡夺。|And our central government has been usurped by them as well.|Они также захватили власть в стране.',
'Estovakia 在他们向 Gracemeria 发动奇袭的/同时正式向我国宣战。|The nation of Estovakia had declared war with our country/as it simultaneously launched a surprise attack on Gracemeria.|Эстовакия объявила нам войну одновременно/с внезапным нападением на Грейсмерию.',
'作为回应，Emmeria 共和国议会|In response, the Republic of Emmeria’s political council|В ответ на это парламент Республики Эммерия',
'一致通过了向 Estovakia 联邦共和国/开战的决议。|unanimously adopted a resolution of open war against the Federal Republic of Estovakia.|единогласно принял решение об объявлении войны Федеративной Республике Эстовакия.',
'我军残余部队将继续在/Emmerian 国土上为保卫祖国奋战到最后一刻。|Our forces remaining on the Emmerian mainland are still fighting/in desperation to protect our country.|Наши войска на материковой части Эммерии/продолжают отчаянно сражаться за родину.',
'一旦我们获得准确的情报，Emmeria 共和国武装力量必须立刻重新集结/并向 Estovakia 联邦共和国发动反攻。|Once our intelligence has been sorted and confirmed, the Republic of Emmeria’s armed forces/must immediately regroup and counterattack against the Federal Republic of Estovakia.|После проверки разведданных вооружённые силы Республики Эммерия должны немедленно/перегруппироваться и перейти в контрнаступление против Федеративной Республики Эстовакия.',
'美丽的 Emmeria 国土属于我们，/并且是只属于我们 -- Emmeria 的人民。|The beautiful country of Emmeria belongs to us,/and only us, the Emmerian people.|Наша прекрасная страна принадлежит нам,/и только нам — народу Эммерии.']

vreport=[
    '敌军轰炸机部队已被成功拦截。Khesed 岛防线附近/的敌军战机数量已被显著削弱。|The enemy bombers have been intercepted./Enemy aircraft around the Khesed perimeter have been significantly weakened.|Бомбардировщики противника перехвачены./Силы вражеской авиации у рубежей острова Хесед значительно ослаблены.',
    '我军通过这次迅捷的反攻，/已经获得了优势。|Our forces have taken advantage of this opportunity/to arrange a swift counterattack.|Наши войска воспользовались этой возможностью,/чтобы организовать стремительную контратаку.',
    '我们期待你们做得更好。|We expect the best from you.|Мы ждём от вас наилучших результатов.',
]
# Full after-action narration from the 24 December recording.
sreport=[
    '正是由于你们的努力，我们才能顺利完成这次任务。|Thanks to your efforts, we have completed this mission successfully.|Благодаря вашим усилиям мы успешно выполнили задание.',
    'Emmerian 军已经推进至 Khesed 岛中部，/并在这一地区继续扩大势力。|Emmerian forces were able to extend to the center of Khesed,/expanding their power in the region.|Войска Эммерии продвинулись в центр острова Хесед/и укрепили свои позиции в регионе.',
    'Estovakian 军已被赶出前线，/撤退至位于本岛中心区域的 Bartolomeo 要塞。|Estovakian forces were driven off the front line and have retreated to/Bartolomeo Fortress, which is located in the center of the island.|Войска Эстовакии вытеснены с передовой./Они отступили к крепости Бартоломео в центре острова.',
    '这次任务应该可以让他们充分领教到我军的实力。|This mission should have given them a good taste/of what our forces are capable of.|Теперь они должны хорошо представлять, на что способны наши войска.',
    '很快我们就可以将 Estovakian 军全部赶出 Khesed 岛。|Soon we’ll be able to drive all Estovakian forces out of Khesed.|Скоро мы сможем полностью вытеснить войска Эстовакии с острова Хесед.',
]
breport=[
    '我们已经成功夺回 Bartolomeo 要塞。|We have retaken Bartolomeo Fortress.|Мы отбили крепость Бартоломео.',
    '由于这次任务的顺利完成，/Emmeria 军已经重新获得了 Khesed 岛的全面控制权。/一项反攻大陆的计划正在筹划中。|With the success of this operation, Emmerian forces/are once again in full control of Khesed Island./Plans for a counteroffensive on the mainland are under way.|Благодаря успеху операции войска Эммерии/вернули под свой контроль весь остров Хесед./Началась подготовка к контрнаступлению на материке.',
    '我们要开始准备真正的战斗了。|It’s time to prepare for the real fight.|Пора готовиться к настоящему сражению.',
]
for lang,code in enumerate(['zh','en','ru']):
    for stem,lines in (('report',report),('vreport',vreport),('sreport',sreport),('breport',breport)):
        for i,s in enumerate(lines):
            canvas(1540,152 if stem=="breport" else 104)
            for j,line in enumerate(s.split('|')[lang].split('/')):
                txt(2,26+j*48,line,32,'#dbdeec',1510)
            save(code+stem+str(i))
    for key,title,sub in [('evac','撤离战区。|Withdraw from the combat zone.|Покиньте зону боя.','在时限内穿过返航线。|Cross the return line before time runs out.|Пересеките линию возврата до истечения времени.'),
                          ('survive','保持飞行。|Stay airborne.|Оставайтесь в воздухе.','等待新的命令。|Await further orders.|Ожидайте дальнейших приказов.')]:
        canvas(920,154)
        txt(0,37,title,34,width=916)
        txt(0,94,sub,34,width=916)
        save('../menu/ui/'+code+'/'+key)
    for name,title in [('timeoutCoop','撤退超时     回车  退出|TIME EXPIRED     ENTER  Exit|ВРЕМЯ ИСТЕКЛО     ENTER  Выход'),
                       ('timeout','撤退超时     回车  存盘点重试     退格  退出|TIME EXPIRED     ENTER  Retry checkpoint     BACKSPACE  Exit|ВРЕМЯ ИСТЕКЛО     ENTER  С контрольной точки     BACKSPACE  Выход'),
                       ]:
        canvas(1320,52,(5,12,26,165))
        txt(660,26,title,28,'#e6eef6',1296,True)
        save(code+name)
    for name,title in [('free','自由任务|Free Mission|Свободная миссия'),('campaign','战役|Campaign|Кампания')]:
        canvas(700,36)
        txt(0,18,'〉',22)
        txt(26,18,title,22)
        save(code+name)
    for name,action in [('advance','下一句|Next line|Далее'),('proceed','确认|Confirm|Готово')]:
        canvas(1200,56)
        for right,key,description in [
            (144,'鼠标左键|LMB|ЛКМ',action),
            (428,'Enter','确认|Confirm|Принять'),
            (734,'空格|Space|Пробел','快进|Fast forward|Перемотка'),
            (1002,'X','开关显示栏|Toggle panel|Панель')]:
            label=key.split('|')[lang] if '|' in key else key
            w=sum(22 if ord(ch)>1280 else 14 for ch in label)+24
            d.rounded_rectangle((right-w,9,right,47),4,fill='#b5bacd',outline='#e4e7f1',width=1)
            txt(right-w/2,28,label,22,'#121633',w-12,True)
            txt(right+12,28,description,25,width=177)
        save(code+name)
    canvas(1920,1080)
    light='#c0c4d8'
    rule=(124,132,175,125)
    # Stars, striped field and a small falcon profile in the campaign badge.
    d.rectangle((206,49,305,148),fill=(10,11,32,100),outline=light,width=2)
    for x,y in [(221,82),(239,66),(239,87)]:
        d.polygon([(x+math.cos(i*math.pi/8)*(8 if i%2==0 else 3),
                    y+math.sin(i*math.pi/8)*(8 if i%2==0 else 3)) for i in range(16)],light)
    for i in range(4):
        x,y=256+int(math.sin(i*.83)*7),53+13*i
        d.polygon([(x,y),(295,y),(301,y+6),(x+3,y+6)],light)
    d.polygon([(219,125),(223,114),(233,106),(247,103),(255,96),(298,96),(304,104),
               (289,103),(295,109),(278,112),(282,115),(262,126),(266,133),(251,143),
               (254,132),(245,125),(235,121),(231,124),(228,119)],light)
    d.polygon([(232,112),(241,110),(237,114)],'#21223d')
    txt(322,100,'〉〉',22)
    badge=im
    for barto in (False,True):
        if '--barto' in sys.argv and not barto: continue
        im=badge.copy()
        d=ImageDraw.Draw(im)
        if not barto:txt(366,100,'任 务  01/Gracemeria（首 都）侵 攻 作 战|Mission 01/Invasion of Gracemeria|Миссия 01/Вторжение в Грейсмерию',23)
        txt(322,130,'〉〉〉',22)
        txt(382,130,'战 果|Results|Итоги',22)
        def panel(x,y,r,b,title):
            d.rectangle((x,y,r,b),fill=(4,6,36,133),outline=rule,width=1)
            d.rectangle((x+1,y+1,r-1,y+37),fill=(3,5,27,180))
            d.line((x,y+38,r,y+38),fill=rule,width=1)
            txt(x+8,y+20,'[ '+title.split('|')[lang]+' ]',21,light,r-x-16)
        panel(206,192,694,425,'等 级|RANK|РАНГ')
        txt(215,253,'总 评|Overall|Оценка',26,width=101)
        txt(322,253,':',26)
        panel(206,425,694,627,'得 分|SCORE|ОЧКИ')
        score='总 点 数|Points|Очки' if barto else '个人得分|Your score|Ваши очки'
        result='参与总分|Total earned|Итог' if barto else '团队得分|Team score|Очки команды'
        for y,s in [(485,'奖 励|Bonus|Бонус'),(522,score),(605,result)]:
            txt(215,y,s,26,width=175)
            txt(399,y,':',26)
        d.line((207,582,627,582),fill=rule)
        panel(206,627,694,709,'时 间|TIME|ВРЕМЯ')
        panel(206,709,446,792,'总 伤 害|DAMAGE|УРОН')
        panel(446,709,694,792,'僚 机|WINGMAN|ВЕДОМЫЙ')
        panel(724,192,1728,665,'目 标 摧 毁|DESTROYED TARGETS|УНИЧТОЖЕНО ЦЕЛЕЙ' if barto else '个 人 击 毁|YOUR KILLS|ВАШИ ПОБЕДЫ')
        panel(724,665,1728,792,'击 杀 百 分 比|KILL SHARE|ДОЛЯ ПОБЕД')
        for x,y,right,title in [(733,730,938,'友 军|Allies|Союзники'),(733,769,938,'玩 家|Player|Игрок'),
                                (1164,730,1355,'* 机炮|* Gun|* Пушка'),(1164,769,1355,'* 特殊武器|* Special|* Спецоружие'),
                                (1424,730,1645,'* 导弹|* Missiles|* Ракеты'),(1424,769,1645,'* COMBO|* Combo|* Комбо')]:
            txt(x,y,title,25,width=right-x-78)
            txt(right-74,y,':',24,mono=True)
        txt(249,689,':',29,mono=True)
        save(code+('panel4' if barto else 'panel'))
    canvas(1040,32)
    txt(4,16,'任 务  04/Bartolomeo 要 塞 攻 略 战|Mission 04/Bartolomeo Fortress|Миссия 04/Крепость Бартоломео',23)
    save(code+'barto')
    canvas(1320,52,(5,12,26,165))
    txt(660,26,'两项行动失败     回车  重试     退格  退出|TWO OPERATIONS FAILED     ENTER  Retry     BACKSPACE  Exit|ДВЕ ОПЕРАЦИИ ПРОВАЛЕНЫ     ENTER  Повтор     BACKSPACE  Выход',28,'#e6eef6',1296,True)
    save(code+'failed_ops')
    # No recorded button prompts or scores. The shop grants permission,
    # not ownership. This card is shown only on a first campaign unlock.
    canvas(1920,1080)
    d.rectangle((156,54,254,152),outline='#a5adbe',width=2)
    for x,y in [(176,93),(218,76),(218,113)]:
        d.rectangle((x,y,x+15,y+15),outline='#b2bbce',width=2)
    d.line([(191,100),(204,100),(204,83),(218,83)],fill='#b2bbce',width=2)
    d.line([(204,100),(204,120),(218,120)],fill='#b2bbce',width=2)
    for j,tag in enumerate(['战 役|Campaign|Кампания','格 纳 库|Hangar|Ангар','任务 04 / Bartolomeo 要塞攻略战|Mission 04 / Bartolomeo Fortress|Миссия 04 / Крепость Бартоломео']):
        txt(272,74+30*j,'>'*(j+1),22,'#a4acbc')
        txt(298+14*j,74+30*j,tag,22,'#b7bfd2')
    txt(154,232,'[ 飞 机 ]|[ Aircraft ]|[ Самолёт ]',22,'#afbcd2')
    txt(806,232,'[ 涂 装 ]|[ Colour ]|[ Окраска ]',22,'#afbcd2')
    for j,craft in enumerate(['Mirage2000-5','A-10A Thunderbolt II']):
        txt(155,291+75*j,craft,38,mono=True)
        txt(806,291+75*j,'EMMERIA',38,mono=True)
    d.line((0,828,1919,828),fill=(111,139,196,68))
    txt(151,858,'已有新的飞机可供购买。|New aircraft are available for purchase.|Новые самолёты доступны для покупки.',31,'#b7bfd2')
    txt(1540,1006,'左键  确认|LMB  Confirm|ЛКМ  Далее',28,'#c3ccee',280)
    save(code+'licenses')
    # Multi-operation missions list sector grades below the overall grade.
    canvas(1040,32,'#0a0d27')
    txt(4,16,'任 务  03/Sipli 平 原 战|Mission 03/Sipli Field|Миссия 03/Битва на равнине Сипли',23)
    save(code+'sipli')
    canvas(480,140)
    for j,op in enumerate('ABC'):
        txt(10+212*(j%2),17+35*(j//2),'OBJ '+op,24,mono=True)
    txt(14,122,'第二阶段|Phase 2|Этап 2',23,width=127)
    save(code+'rank_sipli')
    canvas(1320,52,(5,12,26,165))
    txt(660,26,'任务超时     回车  重新出击     退格  退出|TIME EXPIRED     ENTER  Retry mission     BACKSPACE  Exit|ВРЕМЯ ИСТЕКЛО     ENTER  Повторить задание     BACKSPACE  Выход',28,'#e6eef6',1296,True)
    save(code+'time_sipli')
    canvas(1024,204)
    for j,title in enumerate(['总评|Total|Итого','OBJ A','OBJ B','OBJ C','第二阶段|Phase 2|Этап 2']):
        x,y=(502 if j==2 else 0),[22,67,67,107,178][j]
        txt(x+3,y,title,25,'#93bddb',136,mono=True)
        txt(x+300,y,'分|PTS|оч.',22,'#93bddb',65,mono=True)
        txt(x+428,y,':',25,'#93bddb',mono=True)
    save(code+'stats_sipli')
    # Campaign completion overlay. One lit segment per playable mission.
    canvas(1120,432,'#0b1030')
    d.rectangle((0,0,1119,431),outline='#98a5c6',width=2)
    d.rectangle((2,2,1117,77),fill='#161e46')
    d.line((2,78,1117,78),fill='#66749d')
    d.rectangle((39,26,43,53),fill='#80deff')
    txt(63,40,'战役  /  任务 04「Bartolomeo 要塞攻略战」完成|Campaign  /  Mission 04 complete  /  Bartolomeo Fortress|Кампания  /  Миссия 04 пройдена  /  Крепость Бартоломео',28,'#d4e6ff',690)
    for j in range(15):
        x=784+20*j
        d.rectangle((x,34,x+14,45),fill='#85e1ff' if j<4 else '#38456b')
    lines=[
        '你已完成当前开放的全部战役任务（4/15）。|You’ve completed all available campaign missions (4/15).|Вы прошли все доступные задания кампании (4/15).',
        '本局可选「继承存档开始新游戏」，保留金钱、装备和记录。|Start again with saved data to keep your credits, gear and records this session.|В этой сессии можно начать заново, сохранив деньги, технику и статистику.',
        '感谢你一路飞到这里，Garuda 1！后续任务将陆续开放。|Thanks for flying with us, Garuda 1! More missions are coming.|Спасибо за полёт, Garuda 1! Впереди новые задания.']
    for j,line in enumerate(lines):
        txt(560,145+j*63,line,35,'#e3e7f6',1040,True)
    d.line((40,331,1079,331),fill='#4a567c')
    for x,w,key in [(255,116,'鼠标左键|LMB|ЛКМ'),(383,92,'Enter'),(487,112,'空格|Space|Пробел')]:
        d.rounded_rectangle((x,361,x+w,401),4,fill='#b5bacd',outline='#e4e7f1')
        txt(x+w/2,381,key,22,'#121633',w-10,True)
    txt(623,381,'返回主菜单|Main menu|В главное меню',26,width=290)
    save(code+'thanks')
    for name,title in [('alive','幸 存|Survived|Уцелел'),('lost','损 失|Lost|Потерян')]:
        canvas(225,38)
        txt(3,19,title,26)
        save(code+name)
