"""Bake all local menu controls. Run from the development mod directory."""
from pathlib import Path
from functools import lru_cache
from PIL import Image, ImageDraw, ImageFont
import gallery_art as gallery
from ui_text import pages, missions
root=Path('media/menu/ui')
root.mkdir(exist_ok=True)
fg='#e0e7ec'
blue='#93b9dc'
navy='#0c1431'
@lru_cache(None)
def font(n,f):
    return ImageFont.truetype('C:/Windows/Fonts/'+f,n)
def t(s):
    return s.split('|')[lang] if '|' in s else s
def begin(w,h,color=None):
    global im,d
    im=Image.new('RGBA',(w,h),color or (0,0,0,0))
    d=ImageDraw.Draw(im)
def save(key):
    im.save(dest/(key+'.png'))
def text(x,y,s,n=31,c=fg,width=None,gap=None,mono=False):
    s=t(s)
    if not s:return
    width=width or im.width-x-3
    gap=(4 if lang==0 else 1) if gap is None else gap
    def get(ch):
        return font(n,('consola.ttf' if mono or lang==0 else 'segoeui.ttf') if ord(ch)<128 or 1024<=ord(ch)<1280 else 'msyh.ttc')
    while True:
        boxes=[get(ch).getbbox(ch) for ch in s]
        widths=[get(ch).getlength(ch)+gap for ch in s]
        if sum(widths)<=width:break
        if gap>0:gap-=1
        else:n-=1
        assert n>=14,(s,n,width)
    middle=(min(box[1] for box in boxes)+max(box[3] for box in boxes))/2
    for ch,(l,top,r,b),w in zip(s,boxes,widths):
        if ch!=' ':
            yy=round(y-(middle if lang else (b+top)/2))
            if not lang and ch in ',.，。':yy+=round(n*.32)
            if ch in '“”':yy-=round(n*.30)
            d.text((round(x),yy),ch,font=get(ch),fill=c)
        x+=w
def cross(x,y,n,selected=True):
    d.rectangle((x,y,x+n,y+n),fill='#dfe8df' if selected else None,outline='#7082a0',width=2)
    for a,b in [(0,n),(n,0)]:d.line((x,y+a,x+n,y+b),fill='#435775',width=2)
def single(key,s,w,h,n=30,c=fg):
    begin(w,h)
    text(5,h/2,s,n,c)
    save(key)
def heading(k,words):
    begin(1650,108)
    d.rectangle((2,3,100,102),outline=fg,width=2)
    if k in ('options','controller','audio','display','language','subtitles'):
        for j,x in enumerate([20,41,62,83]):
            d.line((x,18,x,88),fill=blue,width=3)
            y=[34,72,52,29][j]
            d.rectangle((x-6,y-5,x+6,y+5),fill=fg)
    else:
        for y in [18,45,74]:
            d.line((26,52,48,52,48,y+6,74,y+6),fill=blue,width=2)
            d.rectangle((68,y,81,y+13),outline=fg,width=2)
        d.rectangle((14,41,37,63),fill=navy,outline=fg,width=3)
    for i,w in enumerate(words):text(118,20+i*31,'>'*(i+1)+'  '+t(w),21,fg,gap=4 if not lang else 2)
    save(k if k.startswith('prephead') else k+'_head')
def tree(key,variant=False):
    # Source coordinates of the three dark rails: 232, 915, 1342.
    begin(970,500)
    line='#576390'
    def path(*points):
        d.line([(x-830,y-207) for x,y in points],fill=line,width=2)
    def node(x,y,s=None,disabled=False):
        cross(x-842,y-219,23,False)
        if s:
            limit=244 if variant and y==231 else 201
            text(x-801,y-207,s,21,'#414e78' if disabled else '#8998b9',width=limit if key=='main1' and x==915 else 327 if x==915 else 388,gap=6 if not lang else 0)
        else:
            a,b=x-802,y-226
            d.rectangle((a,b,a+37,b+37),outline='#8895bb',width=3)
            d.polygon([(a+6,b+23),(a+16,b+13),(a+11,b+8),(a+29,b+8),(a+29,b+26),(a+24,b+21),(a+14,b+31)],fill='#94a4c3')
    child={'main1':'campaign','main3':'options','campaign2':'difficulty','campaign3':'difficulty',
           'options1':'controller','options2':'subtitles','options3':'language',
           'options4':'display','options5':'audio','prep6':'options'}.get(key)
    rows=pages[child][1] if child else [(None,None)]
    if key=='main1' and not variant:rows=rows[1:]
    path((841,231),(841,231+45*(len(rows)-1)))
    for j,(entry,_) in enumerate(rows):
        y=231+45*j
        path((841,y),(896,y))
        inactive=(key=='main1' and j==len(rows)-2) or (key=='campaign2' and j==5)
        node(915,y,entry,inactive)
    if key=='main1':
        # Free flight is only available through Free Mission.
        top=231+45*int(variant)
        for y in (top,top+45):path((1154,y),(1245,y))
        path((1245,top+45),(1245,231),(1307,231),(1307,456))
        for j,(entry,_) in enumerate(pages['difficulty'][1]):
            y=231+45*j
            path((1307,y),(1324,y))
            node(1342,y,entry)
        y=top+135
        path((1154,y),(1202,y),(1202,636),(1324,636))
        node(1342,636)
        if variant:
            path((1195,231),(1266,231),(1266,499),(1324,499))
            node(1342,499)
    save('savedTree' if variant else key+'s')

def fixed_art():
    import numpy as np
    global im,d
    levels=np.array([[0,19,8,30],[140,20,11,39],[240,20,19,61],[450,22,36,105],
                     [610,17,27,85],[810,12,14,50],[960,9,7,28],[1080,8,6,23]])
    y,x=np.mgrid[:1080,:1920]
    rgb=np.stack([np.interp(y,levels[:,0],v) for v in levels.T[1:]],axis=-1)
    grain=2.2*(np.cos(x*np.pi/4)+np.cos(y*np.pi/4))+1.8*np.cos((x+y)*np.pi/2)
    rgb+=grain[:,:,None]
    im=Image.fromarray(rgb.clip(0,255).astype('uint8'))
    d=ImageDraw.Draw(im,'RGBA')
    for a,b in [(190,273),(896,933),(1324,1361)]:
        d.rectangle((a,-2,b,1082),fill=(0,0,6,65),outline=(164,177,205,30),width=2)
    d.line((0,838,1919,838),fill=(183,201,233,28),width=2)
    im.save(root.parent/'base.png')
    pattern=grain[:784,:1420]
    rgb=np.array([4,6,14])+pattern[:,:,None]*1.6
    im=Image.fromarray(np.dstack((rgb.clip(0,255),np.full(pattern.shape,225))).astype('uint8'))
    d=ImageDraw.Draw(im)
    d.rectangle((0,0,1419,783),outline=(135,157,179,220),width=3)
    d.rectangle((997,26,1395,424),outline='#1a6937',width=2)
    im.save(root.parent/'pausepanel.png')

def mouse_buttons():
    def button(x,right,label,y=30,keys=None):
        c='#fc645d' if right else '#b0dc49'
        d.rounded_rectangle((x,y-23,x+32,y+22),radius=12,outline='#cad6de',width=2)
        left=x+(17 if right else 3)
        d.rounded_rectangle((left,y-20,left+12,y-3),radius=4,fill=c)
        d.line((x,y-1,x+32,y-1),fill='#cad6de',width=2)
        text(x+46,y-13 if keys else y,label,25 if keys else 27,fg,width=235 if keys else 195)
        if keys:text(x+46,y+16,keys,20,blue,width=235,gap=1)
    def keycap(x,y,key):
        d.rounded_rectangle((x,y-19,x+38,y+19),radius=5,outline=blue,width=2,fill='#12253f')
        d.text((x+19,y-1),key,font=font(28,'consolab.ttf'),anchor='mm',fill=fg)
    # The Chinese background includes its original console legend. Cover
    # it with one localized strip, shared by all three language layouts.
    begin(1920,256)
    if lang==0:
        d.rectangle((135,5,750,72),fill=navy)
        text(153,37,'使用 WASD 或方向键选择曲目。',30)
    d.rectangle((0,128,1919,255),fill='#080c20')
    d.line((0,128,1919,128),fill='#2e3c60',width=2)
    button(1104,False,'左键播放|LMB  Play|ЛКМ  Слушать',182)
    button(1344,True,'右键取消|RMB  Cancel|ПКМ  Отмена',182)
    keycap(1584,182,'X')
    text(1638,182,'停止|Stop|Стоп',27,fg,width=160)
    save('musicbuttons')
    begin(888,64)
    keycap(7,32,'A')
    keycap(63,32,'D')
    text(116,32,'选择|Select|Выбор',25,fg,width=114)
    button(256,False,'左键确认|LMB  Select|ЛКМ  Выбор',32,'回车 / 空格|Enter / Space|Enter / Пробел')
    button(582,True,'右键取消|RMB  Cancel|ПКМ  Отмена',32,'退格|Backspace|Backspace')
    save('mapbuttons')
    begin(530,60)
    button(34,False,'左键确认|LMB  Select|ЛКМ  Выбор')
    button(288,True,'右键取消|RMB  Back|ПКМ  Назад')
    save('buttons')
    begin(530,60)
    button(335,False,'左键确认|LMB  Select|ЛКМ  Выбор')
    save('accept')
    begin(530,60)
    text(0,30,'A / D  调整|A / D  Adjust|A / D  Изменить',26,width=247)
    button(288,True,'右键返回|RMB  Back|ПКМ  Назад')
    save('adjust')

def pause_art():
    single('pause_header','[ 暂 停 菜 单 ]|[ PAUSE MENU ]|[ МЕНЮ ПАУЗЫ ]',850,42,21)
    rows=['返回游戏|Return to game|Вернуться в игру','返回至上个存盘点重试|Retry from checkpoint|С последней контрольной точки',
          '重试|Retry|Повторить','退出任务|Exit mission|Выйти из задания','选项|Options|Настройки']
    for j,label in enumerate(rows,1):
        begin(915,56)
        cross(1,10,36,False)
        text(57,29,label,34,gap=11 if not lang else 1)
        save('pause'+str(j))
        cross(1,10,36)
        save('pause'+str(j)+'on')
    for key,a,b in [
        ('objective','摧毁所有敌军目标 (TGT)|Destroy all enemy targets (TGT)|Уничтожьте все цели (TGT)','在它们到达城市前。|before they reach the city.|до их приближения к городу.'),
        ('retreat','所有 TGT 已摧毁。|All TGT units destroyed.|Все цели TGT уничтожены.','等待撤退指令。|Await withdrawal orders.|Ожидайте приказа об отходе.'),
        ('practice','自由飞行。|Free flight.|Свободный полёт.','练习飞行和武器操作。|Practise flight and weapons control.|Отработайте пилотирование и стрельбу.')]:
        begin(920,154)
        text(3,17,'[ 任 务 目 标 ]|[ MISSION OBJECTIVE ]|[ ЗАДАЧА ]',20)
        text(3,61,a,32,gap=8 if not lang else 1)
        text(3,108,b,32,gap=8 if not lang else 1)
        save(key)
    single('nosave','暂无存盘点。击毁两拨增援及全部 TGT 后存盘。|No checkpoint yet. Destroy all TGT units including both waves.|Точка появится после уничтожения всех TGT, включая обе волны.',1300,60,26,blue)
    single('live','联机任务仍在进行，重试只影响本机。|Online play continues. Retry affects only your aircraft.|Игра продолжается. Повтор касается только вашего самолёта.',1300,60,26,blue)
    single('rejoin','重新加入联机编队。|Rejoin the flight.|Вернуться в строй.',1460,80)
    for j,(s,_) in enumerate(pages['difficulty'][1],1):
        heading('prephead'+str(j),[pages['campaign'][0],s,t('任务 01|Mission 01|Задание 01')+' / '+t(missions[0])])

def menus():
    for k,(title,rows) in pages.items():
        parent='options' if k in ('controller','audio','display','language','subtitles') else 'campaign' if k in ('gallery','prep','difficulty') else None
        head=[pages['main'][0]]
        if parent:head.append(pages[parent][0])
        if k!='main':head.append(title)
        if k=='loadout':head=['F-16C',title]
        if k=='prep':head=[title,'01  '+t(missions[0])]
        heading(k,head)
        for j,(name,hint) in enumerate(rows,1):
            key=k+str(j)
            begin(670,65)
            branch=k not in ('controller','audio','display','language','subtitles')
            cross(2,6,52,not branch)
            text(73,32,name,35,gap=11 if lang==0 else 1,width=544)
            save(key)
            if branch:
                cross(2,6,52)
                right=im.getbbox()[2]
                d.line((right+20,32,638,32),fill=(171,191,224,65),width=2)
                save(key+'line')
                tree(key)
                if key=='main1':tree(key,True)
            single(key+'h',hint,1460,80,30)
    for key,s in [('controllervalue1','普通|Normal|Обычное'),('controllervalue2','反向|Reversed|Обратное'),
                  ('buildingvalue1','标准|Standard|Стандартная'),('buildingvalue2','更高|Higher|Повышенная'),
                  ('instrumentsvalue1','静态|Static|Статические'),('instrumentsvalue2','动态|Dynamic|Динамические'),
                  ('fortsMusicvalue1','屏蔽|Muted|Отключена'),('fortsMusicvalue2','启用|Enabled|Включена'),
                  ('audiovalue1','独立|Independent|Независимо'),('audiovalue2','与游戏设置绑定|Use game settings|Как в игре')]:
        single(key,'<  '+t(s)+'  >',725,65,33)
    single('linked','使用游戏音量。先切换为独立模式再调整此项。|Switch to independent mode to adjust this slider.|Для регулировки выберите независимый режим.',1460,80)
    mouse_buttons()
    pause_art()
    for i,s in {11:'未出击|Ready|Готово',12:'已暂停|Paused|Пауза',15:'音效不可用|No effect available|Звук недоступен',16:'请启用 AC6_music|Enable AC6_music|Включите AC6_music',26:'仅限 F-16C 出击|F-16C only|Доступен F-16C'}.items():
        single('val'+str(i),s,500,54)
    for i,(s,_) in enumerate(pages['difficulty'][1],1):
        single('val'+str(20+i if i<6 else 20),s,500,54)
        begin(285,31,navy)
        text(6,15,'>>> '+t(s),21)
        save('maplevel'+str(i))
def card(key,title,lines):
    begin(1490,680,(3,9,29,226))
    d.rectangle((0,0,1489,679),outline='#667895',width=2)
    text(55,63,title,38)
    d.line((55,116,1426,116),fill='#576e99',width=2)
    for j,s in enumerate(lines):text(55,176+j*83,s,29,width=1380)
    save(key)
def panels():
    card('online','在线协作|Online co-op|Сетевая игра',[
        '在 Forts 中创建或加入多人房间。|Create or join a multiplayer lobby in Forts.|Создайте сетевую игру в Forts или войдите в неё.',
        '所有玩家启用相同版本的 AC6_main。|Use the same AC6_main version on every computer.|У всех игроков должна быть одна версия AC6_main.',
        '房主担任长机，其他玩家为僚机。|The host leads the flight. Other pilots join as wingmen.|Создатель игры — ведущий, остальные пилоты — ведомые.',
        '联机时直接出击。坠毁后自动归队。|Flights start automatically. You rejoin after a crash.|Вылет и возвращение в строй после крушения автоматические.'])
    for pitch in (1,2):
        for axis in (1,2):
            p='W / S' if pitch==1 else 'S / W'
            roll,yaw=('A / D','Q / E') if axis==1 else ('Q / E','A / D')
            card('help'+str(pitch)+str(axis),'教学模式   /   飞行训练|Tutorial   /   Flight training|Обучение   /   Тренировочный полёт',[
                p+'    '+t('低头、抬头|Nose down, nose up|Нос вниз, нос вверх')+'      '+roll+'   '+t('滚转|Roll|Крен'),
                yaw+'    '+t('偏航，同按自动改平|Yaw, hold both to level|Рыскание, обе клавиши — горизонтальный полёт'),
                'Shift / Ctrl    '+t('加速、减速，同按高过载|Accelerate, brake, hold both for high G|Разгон, тормоз, вместе — перегрузка'),
                'X   '+t('选敌|Target|Цель')+'     R   '+t('雷达|Radar|Радар')+'     C   '+t('自由视角|Free look|Обзор')+'     V   '+t('视角|Camera|Камера'),
                'Tab / 1 / 2    '+t('切换武器。左键机炮，右键或空格发射导弹。|Switch weapon. Left click fires gun, right click or Space fires missiles.|Смена оружия. ЛКМ — пушка, ПКМ или пробел — ракета.'),
                'Backspace    '+t('暂停|Pause|Пауза')+'     Enter    '+t('开始训练|Start training|Начать тренировку')])
    card('stats','画廊   /   飞行记录|Gallery   /   Flight record|Галерея   /   Журнал полётов',[
        '累计出击|Sorties|Вылеты','坠毁次数|Crashes|Крушения','累计击坠|Kills|Сбито','最近得分|Last score|Результат','最高得分|Best score|Рекорд',
        '击坠勋章|Kill medals|Медали'])
    for j,s in enumerate(['01','05','10']):text(318+320*j,588,s,28,blue)
    save('stats')
    card('confirm','出击确认|Confirm sortie|Подтверждение вылета',[
        '01    '+t(missions[0]),t('机体|Aircraft|Самолёт')+'      F-16C Fighting Falcon',
        '特殊武器|Special weapon|Спецоружие','难度|Difficulty|Сложность',
        '确认出击，取消返回武器选择。|Confirm to launch or go back to weapon selection.|Подтвердите вылет или вернитесь к выбору оружия.'])
    for i in (1,2):
        begin(1228,396,(1,3,12,240))
        d.rectangle((0,0,1227,395),outline='#667080',width=2)
        text(25,35,'任务失败|MISSION FAILED|ЗАДАНИЕ ПРОВАЛЕНО',21)
        for j,s in enumerate(['重试|Retry|Повторить','退出任务|Exit mission|Выйти из задания']):
            cross(27,62+j*62,37,i==j+1)
            text(84,80+62*j,s,34,fg if i==j+1 else '#717f9f')
        text(26,257,'从头开始任务。|Restart the mission.|Начать задание сначала.' if i==1 else '退出当前飞行，返回任务菜单。|Leave the flight and return to the mission menu.|Завершить вылет и вернуться в меню задания.')
        save('retry' if i==1 else 'leave')
    begin(576,49,(1,4,11,195))
    text(32,24,'正在重新加入编队|Rejoining formation|Возвращение в строй',28)
    save('return')
def maps():
    begin(1920,960)
    for rect in [(308,44,820,153),(189,266,435,318),(196,556,577,597)]:d.rectangle(rect,fill=navy)
    text(317,71,'战役|Campaign|Кампания',21)
    text(317,102,'自由任务|Free mission|Выбор задания',21)
    text(203,292,'选择|SELECT|ВЫБОР',22)
    text(205,575,'通关数据|RECORD|РЕЗУЛЬТАТЫ',21,blue)
    save('chartlabels')
    for i,s in enumerate(missions,1):
        no=f'{i:02}'
        key=t('任务|Mission|Задание')+'  '+no
        begin(1040,100)
        text(3,22,key,23,blue)
        text(3,73,s,37)
        save('title'+no)
        single('caption'+no,key+'   /   '+t(s),1100,52,30)
    for n in (0,3,4,6):
        begin(1024,204)
        text(4,22,'总评   —      0 分      --:--|Rank   —      0 pts      --:--|Ранг   —      0 очков      --:--',24,blue)
        for i in range(n):text(4+(i%2)*502,66+i//2*40,'OBJ '+chr(65+i)+'     —     0     --:--',23,blue)
        save('records'+str(n))
    single('hint','仅供预览|Preview only|Только просмотр',670,42,24)
    single('locked','当前开放任务 01 和 02|Missions 01 and 02 are available|Доступны задания 01 и 02',670,42,24)
    single('takeoff','机场试飞   按住 Shift 加速起飞，Ctrl 刹车|Free flight   Hold Shift to take off, Ctrl to brake|Полёт   Shift — разгон и взлёт, Ctrl — тормоз',970,42,24,blue)
def music():
    # Use the previous menu's Consolas / Microsoft YaHei pair. Centre each
    # run by its painted bounds instead of aligning the font baselines.
    def letters(line,large=False):
        w,h=(1200,60) if large else (378,45)
        begin(w,h)
        text(22 if large else 9,h/2,line,31 if large else 25,'white',gap=4 if not lang else 1,mono=True)
        a=im.getchannel('A')
        l,u,r,b=a.getbbox()
        mask=Image.new('L',(w,h))
        mask.paste(a,(0,round((h-u-b)/2)))
        return mask
    names=[t('任务|Mission|Задание')+' '+v for v in gallery.missions]
    names+=[t('剧情菜单|Campaign menu|Меню кампании')+' '+i for i in '12']
    names+=[t('在线菜单|Online menu|Сетевое меню')]
    names+=[t('简报|Briefing|Инструктаж')+' '+i for i in '1234']
    names+=[t('出击|Sortie|Вылет')+' '+i for i in '12345']
    names+=[t(v) for v in ['战果|Results|Итоги','机库|Hangar|Ангар','在线|Online|Сетевая игра','练习|Training|Тренировка']]
    names+=[t('游戏结束|Game over|Конец игры')+' '+i for i in '12']
    titles=[t(missions[j]) for j in [0,0,1,2,3,3,4,5,6,7,8,8,9,10,11,11,12,12,13,13,14,14]]+names[22:]
    for i,line in [(2,'Through the Heart of a Nation|Сквозь сердце страны'),(6,'Echoes of Battle|Эхо битвы'),(12,'The Dead Sea|Мёртвое море'),(16,'Boiling Point|Точка кипения'),(18,'Malebolge|Злые Щели'),(20,'City Lights|Огни города'),(22,'For All|Ради всех'),(38,'Toward Revival|К возрождению')]:
        if lang:titles[i-1]=line.split('|')[lang-1]
    gallery.build(dest,names,titles if lang else gallery.titles,letters,1200)
    if not lang:return
    begin(1920,1080)
    for rect in [(263,46,1150,158),(138,182,890,223),(131,304,909,341),(110,824,1770,912),(1070,952,1870,1055)]:
        d.rectangle(rect,fill=navy)
    for i,s in enumerate(['战役|Campaign|Кампания','画廊|Gallery|Галерея','音乐播放器|Music player|Музыкальный проигрыватель']):
        text(275,73+i*30,'>'*(i+1)+'   '+t(s),21)
    text(164,205,'曲名|[ TRACK TITLE ]|[ НАЗВАНИЕ ]',22)
    text(164,325,'曲目|[ TRACK LIST ]|[ СПИСОК КОМПОЗИЦИЙ ]',22)
    text(153,861,'选择曲目|Select a track using WASD or the arrow keys.|Выберите композицию клавишами WASD или стрелками.',30)
    save('galleryframe')

def scenes():
    if not lang:return
    # All non-Chinese text is rendered in local panels over the shared scene.
    begin(1920,1080)
    for rect in [(0,0,1456,273),(0,274,378,529),(1090,273,1456,323),
                 (0,529,610,592),(0,592,326,820),(498,592,610,820),
                 (326,762,498,820),(888,584,1456,820),(0,820,1456,1080)]:
        d.rectangle(rect,fill='#091626')
    for y in (158,820):d.line((0,y,1456,y),fill='#35546b',width=2)
    d.rectangle((378,272,1454,356),fill='#091626')
    d.line((378,353,1454,353),fill='#466681',width=2)
    text(415,312,'|HANGAR VIEW|ОБЗОР САМОЛЁТА',20,blue)
    text(106,305,'|EMMERIA|ЭММЕРИЯ',24,blue)
    text(106,405,'|AIRCRAFT DATA|ДАННЫЕ САМОЛЁТА',21,blue,width=260)
    text(106,500,'|PERFORMANCE|ХАРАКТЕРИСТИКИ',21,blue,width=260)
    for x,y,w,a in [(352,556,159,'|Agility|Манёвр'),(160,616,150,'|Defence|Защита'),(160,736,150,'|Stability|Устойчивость'),(503,616,102,'|Speed|Скорость'),(503,736,102,'|Air|Воздух'),(347,795,136,'|Ground|Земля')]:
        text(x,y,a,19,blue,width=w)
    d.rectangle((1455,0,1919,1079),fill='#0d1d39')
    d.line((1455,0,1455,1080),fill='#618093',width=2)
    text(150,91,'格纳库|HANGAR   /   MISSION 01|АНГАР   /   ЗАДАНИЕ 01',28,blue)
    text(1472,119,'飞机|AIRCRAFT|САМОЛЁТЫ',26,blue)
    fleet=['F-16C Fighting Falcon','Mirage 2000-5','A-10A Thunderbolt II','Tornado GR.4','F/A-18F Super Hornet','F-2A','F-14D Super Tomcat','Su-33 Flanker','F-15E Strike Eagle','Rafale M','F-117A Nighthawk','Typhoon','Su-47 Berkut','F-22A Raptor','CFA-44 Nosferatu']
    types=['F-16C','Mirage 2000-5','A-10A','Tornado GR.4','F/A-18F','F-2A','F-14D','Su-33','F-15E','Rafale M','F-117A','Typhoon','Su-47','F-22A','CFA-44']
    for i,s in enumerate(types):text(1492,225+i*37.5,s,25,fg,mono=True)
    text(934,630,'出击|SORTIE   /   F-16C|ВЫЛЕТ   /   F-16C',27,blue)
    text(934,692,'MSSL  99     XMA4  40',26)
    text(934,752,'GUN   800',26)
    text(152,1002,'选择|↑ ↓    Aircraft             Enter    Select              B    Back|↑ ↓    Самолёт             Enter    Выбор             B    Назад',26,blue)
    save('hangar')
    for i,s in enumerate(fleet,1):single('aircraft'+str(i),s,1330,100,54)
    single('fly','出击|Select the starting weapon for your F-16C.|Выберите начальное оружие F-16C.',1260,110)
    single('preview','预览|Preview only. Select the F-16C to launch.|Только просмотр. Для вылета выберите F-16C.',1260,110)
    begin(1920,1080)
    for y,s,n in [(372,'任务|MISSION   01|ЗАДАНИЕ   01',28),(498,missions[0],61),(601,'副标题|Through the Heart of a Nation|Сквозь сердце страны',33)]:
        a=t(s)
        f=font(n,'segoeui.ttf')
        d.text((960,y),a,anchor='mm',font=f,fill=fg if n>35 else blue)
    save('intro')
    begin(1920,1080)
    d.rectangle((307,44,730,167),fill=navy)
    text(321,77,'任务|MISSION 01|ЗАДАНИЕ 01',23)
    text(321,127,'简报|Briefing|Инструктаж',27)
    for x,y,w,s in [(311,353,382,'|NORDENNAVIC|НОРДЕННАВИК'),(736,496,394,'|EMMERIA|ЭММЕРИЯ'),(1202,448,393,'|ESTOVAKIA|ЭСТОВАКИЯ'),
                     (1450,237,276,'|ARCTIC OCEAN|СЕВЕРНЫЙ ОКЕАН'),(244,648,265,'|KHESED ISLAND|ОСТРОВ ХЕСЕД'),(1013,742,304,'|FUSCUM SEA|МОРЕ ФУСКУМ')]:
        d.rectangle((x,y-41,x+w,y+39),fill=navy)
        text(x+25,y,s,22,blue,width=w-44)
    save('world')
    begin(1920,1080)
    text(175,100,'任务|MISSION 01    /    BRIEFING|ЗАДАНИЕ 01    /    ИНСТРУКТАЖ',26,blue)
    text(175,177,missions[0],43)
    d.rectangle((168,262,1735,867),fill='#09132d',outline='#647b96',width=2)
    for i,s in enumerate(['|AREA    Gracemeria|РАЙОН    Грейсмерия','|TIME LIMIT    30:00|ЛИМИТ ВРЕМЕНИ    30:00','|AIRCRAFT    F-16C|САМОЛЁТ    F-16C','|WEAPONS    MSSL   /   XMA4|ОРУЖИЕ    MSSL   /   XMA4','|WEATHER    Clear|ПОГОДА    Ясно','|OBJECTIVE    Destroy all TGT units.|ЦЕЛЬ    Уничтожьте все цели TGT.']):
        text(216,338+i*82,s,29,fg,width=758)
    text(173,932,'|Our capital is under air attack. Intercept the enemy over the bay.|Наша столица под ударом. Перехватите противника над заливом.',29)
    text(1310,1010,'|Enter   Continue        B   Back|Enter   Далее        B   Назад',24,blue)
    save('brief')

lang=0
fixed_art()
dest=root
single('percent','%',30,40,27)
for lang,code in enumerate(('zh','en','ru')):
    dest=root/code
    dest.mkdir(exist_ok=True)
    menus()
    panels()
    maps()
    music()
    scenes()
    print(code,len(list(dest.glob('*.png'))))

