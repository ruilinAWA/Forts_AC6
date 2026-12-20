"""Build multilingual UI sprites for the first mission, independently of the film."""
from pathlib import Path
from functools import lru_cache
from PIL import Image, ImageDraw, ImageFont

root = Path('media/menu/m01')
root.mkdir(parents=True, exist_ok=True)
fg, muted, blue, green, red = '#d6d8dd','#abb6cf','#97c5eb','#22d499','#ec593f'
panel, border = '#070d29','#38466a'
lines = [
    ('所有飞行员注意！','Attention, all pilots!','Внимание всем пилотам!'),
    ('我们的首都Gracemeria正在遭受不明战机袭击！',
     'Our capital city, Gracemeria, is under attack by unknown aircraft.',
     'Неизвестные самолёты атакуют нашу столицу, Грейсмерию!'),
    ('空袭造成的破坏遍及全城。','Damage from the attacks is widespread throughout the city.',
     'В результате налёта пострадал весь город.'),
    ('全机，立即紧急升空迎击！','All planes, scramble and intercept all threats immediately!',
     'Всем самолётам немедленно подняться в воздух и перехватить противника!')]
levels = ['简单|Easy|Легко','普通|Normal|Нормально','困难|Hard|Сложно','专家|Expert|Эксперт',
          '王牌|Ace|Ас','自由飞行|Free flight|Свободный полёт']

@lru_cache(None)
def face(n,cjk):
    return ImageFont.truetype('C:/Windows/Fonts/'+('msyh.ttc' if cjk else 'consola.ttf'),n)

def begin(w,h,color=None):
    global im,d
    im=Image.new('RGBA',(w,h),color or (0,0,0,0))
    d=ImageDraw.Draw(im)

def save(name):
    im.save(out/(name+'.png'),optimize=True)

def label(x,y,s,n=23,color=fg,limit=0,gap=None,phase=6,steps=6):
    s=s.split('|')[lang] if '|' in s else s
    gap=(4 if lang==0 else 1) if gap is None else gap
    while True:
        fonts=[face(n,ord(ch)>4096) for ch in s]
        widths=[f.getlength(ch)+gap for f,ch in zip(fonts,s)]
        if not limit or sum(widths)<=limit:break
        if gap>0:gap-=1
        else:n-=1
        assert n>=13,s
    baseline=face(n,False).getbbox('Mg')
    for i,(ch,f,w) in enumerate(zip(s,fonts,widths)):
        if i>=len(s)*phase/steps:break
        bright=phase<steps and i>=len(s)*(phase-1)/steps
        if bright:
            d.rectangle((int(x),y-n*.62,int(x+w),y+n*.62),fill='#abb7c7')
        l,t,r,b=f.getbbox(ch) if ord(ch)>4096 else baseline
        d.text((round(x),round(y-(t+b)*.5)),ch,font=f,fill=panel if bright else color)
        x+=w

def table(w,h,rows,cols):
    begin(w,h,panel)
    d.rectangle((0,0,w-1,h-1),outline=border,width=2)
    for i in range(1,rows):
        y=round(i*h/rows)
        d.line((1,y,w-1,y),fill=border)
    for x in cols:d.line((x,0,x,h-1),fill=border)

def interfaces():
    for isfree,s in enumerate(['战役|Campaign|Кампания','自由任务|Free mission|Свободная миссия']):
        begin(810,108)
        for i,v in enumerate([s,'任务 01|Mission 01|Задание 01','简报|Briefing|Инструктаж']):
            label(2,22+i*30,'>'*(i+1)+' '+v.split('|')[lang],22,gap=5 if not lang else 2)
        save('head'+str(isfree))
    if not lang:
        begin(166,42)
        label(2,22,'> 战役',22,gap=6)
        save('campaign')
    begin(530,54,panel)
    label(10,27,'Gracemeria(首都)侵攻作战|Invasion of Gracemeria|Вторжение в Грейсмерию',30,fg,510)
    save('title')
    table(454,53,1,[126])
    label(10,26,'地区|Area|Район',21)
    label(143,26,'Gracemeria',26)
    save('area')
    table(454,186,4,[183])
    for i,(s,v) in enumerate([
         ('数据编号|Data ID|Номер','01'),('时间限制|Time limit|Лимит времени','30:00'),
         ('作战范围|Latitude|Широта','48° 18′ 30″ N'),('经度|Longitude|Долгота','95° 53′ 43″ E')]):
        label(10,23+i*46,s,21,fg,168)
        label(193,23+i*46,v,25,fg,254,1)
    save('coords')
    table(454,277,1,[])
    label(10,21,'目的|Objective|Цель',21,muted)
    d.line((1,43,452,43),fill=border)
    label(10,74,'拦截进犯首都的敌机|Intercept the enemy aircraft|Перехватите самолёты',23,fg,434)
    label(10,110,'摧毁所有 TGT 目标|Destroy all TGT units|Уничтожьте все цели TGT',23,fg,434)
    d.line((1,158,452,158),fill=border)
    label(10,184,'任务类型|Mission type|Тип задания',21,muted,179)
    label(204,184,'对空|Air-to-air|Воздушный бой',23,fg,243)
    d.line((1,205,452,205),fill=border)
    label(10,232,'指挥官|Commander|Командир',21,muted,177)
    label(204,232,'----',22)
    save('goal')
    for i,level in enumerate(levels,1):
        table(454,52,1,[183])
        label(10,26,'难度|Difficulty|Сложность',21,fg,165)
        label(195,26,level,23,fg,245)
        save('level'+str(i))
    # Reproduce the reported numbers in the supplied briefing, not live spawn counts.
    table(448,273,6,[148,259])
    label(156,22,'友军|Allies|Свои',20,green,99)
    label(267,22,'敌军 [TGT]|Enemy [TGT]|Враг [TGT]',20,red,175)
    for i,(s,a,b,c) in enumerate([('单位|Units|Отряды',29,70,8),('空中单位|Air|Авиация',24,94,15),
                  ('地面单位|Ground|Наземные',114,16,0),('舰船|Ships|Флот',14,0,0),('总计|Total|Всего',152,110,15)],1):
        y=22+45*i
        label(10,y,s,20,fg,131)
        label(166,y,str(a),25,green)
        label(278,y,f'{b:3} [{c:2}]',24,red,165,1)
    save('forces')
    table(448,275,6,[207])
    for i,(s,v) in enumerate([('天气情况|Weather|Погода','晴|Clear|Ясно'),
            ('温度|Temperature|Температура','54 °F'),('湿度|Humidity|Влажность','62 %'),
            ('气压|Pressure|Давление','30.1 inHg'),('风向|Wind|Ветер','西南 12|SW 12|ЮЗ 12'),
            ('能见度|Visibility|Видимость','10 英里|10 mi|10 миль')]):
        label(10,22+46*i,s,20,fg,189)
        label(221,22+46*i,v,22,fg,215)
    save('weather')
    table(348,45,1,[])
    label(13,22,'2015年8月30日 11:49|30 AUG 2015   11:49|30 АВГ 2015   11:49',22,fg,327)
    save('stamp')
    for i,s in enumerate(lines,1):
        steps=(6,16,9,9)[i-1]
        for phase in range(1,steps+1):
            begin(1580,62)
            label(0,31,s[lang],32,'#c7c9d0',1570,7 if not lang else 1,phase,steps)
            save(f'c{i}_{phase}')
    begin(410,52)
    label(0,24,'[ A / 左键 ]  确认|[ A / LMB ]  Confirm|[ A / ЛКМ ]  Подтвердить',23,muted,401)
    save('ready')
    for name,s in [('bay','国王湾|King’s Bay|Залив Кингс'),('bridge','国王大桥|King’s Bridge|Мост Кингс')]:
        begin(168,30,'#061324')
        label(6,15,s,19,fg,155)
        save(name)
    if lang:
        for stage in range(3):
            begin(638,678)
            for x,y,w,s,last in [
                (301,99,75,'坦克|Tank|Танк',0),(63,144,112,'防空导弹|SAM|ЗРК',0),
                (8,227,115,'对空机枪|AA MG|ЗПУ',1),(10,370,138,'对空炮|AA gun|Зенитка',1),
                (239,439,140,'宙斯盾战舰|Aegis|Иджис',1),(73,488,154,'驱逐舰|Destroyer|Эсминец',2),
                (322,498,119,'炮艇|Gunboat|Канонерка',2),(207,551,121,'巡洋舰|Cruiser|Крейсер',2)]:
                if stage>last:continue
                d.rectangle((x,y,x+w,y+32),fill=panel,outline='#186957')
                label(x+6,y+16,s,20,green,w-10)
            save('units'+str(stage))

if __name__=='__main__':
    for lang,code in enumerate(('zh','en','ru')):
        out=root/code
        out.mkdir(exist_ok=True)
        interfaces()
