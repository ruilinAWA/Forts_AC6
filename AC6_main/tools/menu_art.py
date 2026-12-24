"""Bake the menu's own Chinese text controls and backgrounds. Run from AC6."""
from PIL import Image, ImageDraw, ImageFont
import numpy as np
from pathlib import Path
from functools import lru_cache
M=Path('media/menu')
C=Path('media/crash')
@lru_cache(None)
def font(n,latin):
    return ImageFont.truetype('C:/Windows/Fonts/'+('consola.ttf' if latin else 'msyh.ttc'),n)
def begin(w,h,bg=(0,0,0,0)):
    global im,d
    im=Image.new('RGBA',(w,h),bg)
    d=ImageDraw.Draw(im)
def save(name,folder=M):
    im.save(folder/(name+'.png'),compress_level=6)
def label(x,y,s,n=32,c='#dee4dd',gap=4,center=False):
    widths=[round(n*(.58 if ch.isascii() else 1))+gap for ch in s]
    if center:x-=sum(widths)//2
    for ch,w in zip(s,widths):
        d.text((x+w//2,y),ch,font=font(n,ch.isascii()),fill=c,anchor='mm')
        x+=w
def cross(x,y,n,active=False):
    fill='#e6ece2' if active else None
    color='#344362' if active else '#697697'
    d.rectangle((x,y,x+n,y+n),fill,outline=color,width=2)
    for a,b in [(0,n),(n,0)]: d.line((x,y+a,x+n,y+b),fill=color,width=2)
begin(600,96,'#ff5347')
label(300,48,'MISSION FAILED',54,'#471b1b',7,True)
save('failed',C)
for i,k in enumerate(['retry','leave']):
    begin(1228,396,(1,3,12,240))
    d.rectangle((0,0,1227,395),outline='#667080',width=2)
    label(25,35,'[任务失败]',21,gap=8)
    for j,s in enumerate(['重试','退出任务']):
        cross(27,62+62*j,37,i==j)
        label(84,80+62*j,s,34,'#efefe0' if i==j else '#616673',12)
    label(26,257,['从头开始任务。','退出当前飞行，返回任务菜单。'][i],31,gap=6)
    save(k,C)
begin(576,49,(1,4,11,195))
label(288,24,'正在重新加入编队',28,center=True)
save('return',C)
# 16:9 blue screen with the three menu rails and the fine matrix pattern.
y,x=np.mgrid[:1080,:1920]
blue=np.exp(-((y-401)/250)**2)
shade=1-.36*((x-960)/960)**2
pat=(((x//3+y//3)%2)*2-1)*1.75
bg=np.stack([(17+10*blue)*shade+pat,(6+37*blue)*shade+pat,(29+90*blue)*shade+pat],axis=2)
im=Image.fromarray(bg.astype('uint8'))
d=ImageDraw.Draw(im,'RGBA')
for x,w in [(190,84),(897,37),(1324,37)]:
    d.rectangle((x,0,x+w,1080),(0,0,7,80),outline=(165,186,245,39),width=2)
for j in (719,720): d.line((0,j,1920,j),fill=(182,220,255,20))
save('base')
pages={
'main':('主菜单',[
('战役','开始剧情任务，选择自由关卡或进入画廊。','新游戏  继续存档开始新游戏  自由关卡  教学模式  画廊'),
('在线','在 Forts 多人房间启用主包即可联机。|房主为长机，其余玩家为僚机。','协同出击'),
('选项','更改飞行操作、显示和声音设置。','控制器设置  显示设置  屏幕设置  声音设置'),
('继续任务','继续本次对局中暂停的飞行。','返回座舱')]),
'campaign':('主菜单/战役',[
('新游戏','开始一个新的剧情游戏。|确认出击时重置本次任务进度。','简单  普通  困难'),
('继续存档开始新游戏','继续本局中暂停的任务。|尚未出击时进入任务准备。','任务 01'),
('自由关卡','在自由任务中选择关卡与难度。','简单  普通  困难  专家  王牌  自由飞行模式'),
('教学模式','查看飞行和武器操作，开始无敌军的训练飞行。','飞行训练'),
('画廊','查看多种数据和记录。','勋章  击杀记录  战果  战斗统计  播放音乐')]),
'difficulty':('主菜单/战役/任务难度',[(s,a,'任务 01') for s,a in zip(['简单','普通','困难','专家','王牌','自由飞行模式'],['降低敌机耐久，适合熟悉操作。','使用标准敌机耐久和弹药配额。','敌机耐久提高一级。','敌机耐久提高，出击弹药减少。','敌机耐久最高，弹药配额减半。','在没有敌军的 Gracemeria 自由飞行。'])]),
'prep':('自由任务/任务准备/任务 01   Gracemeria (首都) 侵攻作战',[
('开始任务','开始任务。','F-16C  XMA4'),('格纳库','查看战机资料，选择出击时的武器。','F-16C  特殊武器'),('简报','再次查看作战区域和敌军部署。','任务 01'),('设定','更改操作方式、视角和声音。','选项'),('退出任务','返回战役菜单。','战役')]),
'gallery':('主菜单/战役/画廊',[
('勋章','查看本局达成的击坠目标。',''),('击杀记录','查看本局累计击坠记录。',''),('战果','查看本次任务的得分。',''),('战斗统计','查看本局的出击和坠毁次数。',''),('查看回放','本版本没有启用飞行回放。',''),('查看剧情动画','尚未安装剧情影片。',''),('播放音乐','从音乐播放器选择曲目。','音乐播放器')]),
'options':('主菜单/选项',[
('控制器设置','切换俯仰控制方向。','标准  反转'),('语言设置','简体中文界面。','简体中文'),('显示设置','选择默认飞行视角。','追尾  座舱  HUD'),('屏幕设置','切换场景绘制精度。','自动  性能'),('声音设置','分别控制背景音乐和音效。','背景音乐  音效')]),
'audio':('主菜单/选项/声音设置',[('背景音乐','按确认键切换背景音乐。','开启  关闭'),('音效','按确认键切换武器和坠毁音效。','开启  关闭')]),
'loadout':('任务 01/格纳库/F-16C Fighting Falcon',[('MSSL','以普通导弹出击。飞行时可用 Tab 切换。','标准导弹'),('XMA4','以四目标空对空导弹出击。','特殊武器')]),
}
for page,(head,rows) in pages.items():
    begin(1650,108)
    d.rectangle((2,3,100,102),outline='#ceccc6',width=2)
    if page in ('options','audio'):
        for x in [16,32,52,73]:
            d.rectangle((x,17,x+6,87),outline='#cbced3',width=2)
            d.rectangle((x-4,25+x%47,x+9,35+x%47),fill='#cbced3')
    else:
        for y in [18,45,74]:
            d.line((26,52,48,52,48,y+6,74,y+6),fill='#cbced3',width=2)
            d.rectangle((68,y,81,y+13),fill='#0d0b18',outline='#c7c3bf',width=2)
        d.rectangle((14,41,37,63),outline='#c7c3bf',width=3)
    for i,t in enumerate(head.split('/')): label(119,20+29*i,'>'*(i+1)+' '+t,20,gap=5)
    save(page+'_head')
    for i,(name,desc,side) in enumerate(rows,1):
        begin(670,65)
        cross(2,5,52,True)
        label(76,31,name,35,gap=10)
        save(page+str(i))
        begin(1460,145)
        for j,line in enumerate(desc.split('|')):label(0,21+47*j,line,31,gap=6)
        save(page+str(i)+'h')
        begin(780,336)
        for j,t in enumerate(side.split('  ')):
            cross(3,5+j*45,22)
            label(43,15+j*45,t,21,'#a2aac1',5)
        save(page+str(i)+'s')
begin(580,60)
for x,k,s,c in [(22,'A','确认','#a6c235'),(265,'B','取消','#eb4739')]:
    d.ellipse((x-18,10,x+18,46),fill=c)
    label(x,28,k,29,'#19171d',0,True)
    label(x+28,28,s,30)
save('buttons')
begin(40,48)
d.polygon([(2,2),(2,40),(12,30),(20,46),(28,42),(20,26),(36,26)],fill='white',outline='#313b50',width=2)
save('cursor')
begin(38,38)
d.rectangle((0,0,37,37),outline='#bac2db',width=2)
d.line((9,29,29,9,16,9,29,9,29,22),fill='#ced2e3',width=4)
save('arrow')
begin(255,60)
for j in range(10):
    begin(36,60)
    label(18,28,str(j),48,center=True)
    save('num'+str(j))
for i,t in enumerate(['标准','反转','简体中文','追尾','座舱','HUD','自动','性能','开启','关闭','未出击','已暂停','仅供预览','背景音乐已关闭','音效已关闭','请启用 AC6_music','已停止','播放中','任务 01','自由飞行','简单','普通','困难','专家','王牌','仅限 F-16C 出击','训练飞行','继续任务']):
    begin(500,54)
    label(6,25,t,29,gap=4)
    save('val'+str(i+1))
for key,title,lines in [
('online','在线  /  CO-OP',['在 Forts 中创建或加入多人游戏。','所有玩家启用相同版本的 AC6_main。','房主担任长机，其他飞行员自动加入编队。','多人模式直接出击。坠毁后自动重新加入。']),
('help','教学模式  /  飞行训练',['W / S    压低机头、抬起机头      A / D    滚转','Q / E    偏航     同按自动改平      Shift / Ctrl    加速、减速','Shift + Ctrl    高过载转弯      C    自由视角      V    切换视角','X    选择目标      R    雷达范围      Tab / 1 / 2    切换武器','左键    机炮      右键或空格    发射导弹','Backspace    暂停并打开菜单      Enter    开始训练']),
('stats','画廊  /  飞行记录',['累计出击','坠毁次数','累计击坠','最近得分','最高得分','本局勋章      击坠 1 架          击坠 5 架          击坠 10 架']),
('confirm','出击确认',['任务 01    Gracemeria (首都) 侵攻作战','机体            F-16C Fighting Falcon','初始武器','难度','按确认键出击，取消键返回格纳库。'])]:
    begin(1490,680,(3,9,29,208))
    d.rectangle((0,0,1489,679),outline='#667895',width=2)
    label(55,63,title,38)
    d.line((55,116,1426,116),fill='#576e99',width=2)
    for j,t in enumerate(lines):label(55,176+j*83,t,29,gap=3)
    save(key)
begin(530,56,(5,11,33,223))
label(16,26,'F-16C  /  MSSL',29)
save('mssl')
begin(530,56,(5,11,33,223))
label(16,26,'F-16C  /  XMA4',29)
save('xma4')
# Keep the supplied gallery backdrop intact. Only the dynamic controls are baked.
from gallery_art import build as build_gallery
build_gallery()
for i,t in enumerate(['简单','普通','困难','专家','王牌','自由飞行'],1):
    begin(285,36,(12,16,43,255))
    label(12,18,'>>> '+t,21,gap=6)
    save('maplevel'+str(i))

# Keep the active trilingual controls in sync when rebuilding the common UI.
import runpy
runpy.run_path(str(Path(__file__).with_name('localize.py')),run_name='__main__')

