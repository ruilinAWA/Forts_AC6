"""Build the game's variable titles, static table and centred focus buttons.
media/menu/player.png is the unmodified supplied screen behind these controls.
"""
from pathlib import Path
from functools import lru_cache
import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter

M=Path('media/menu')
missions='01A 01B 02 03 04A 04B 05 06 07 08 09A 09B 10 11 12A 12B 13A 13B 14A 14B 15A 15B'.split()
labels=['任务 '+v for v in missions]+['剧情菜单 1','剧情菜单 2','在线菜单']
labels+=['简报 '+str(i) for i in range(1,5)]+['出击 '+str(i) for i in range(1,6)]
labels+=['战果','机库','在线','练习','游戏结束 1','游戏结束 2']
titles=[
    'GRACEMERIA(首都)侵攻作战','穿刺王国之心','VITOZE 防空战','SIPLI 平原战',
    'BARTOLOMEO 要塞攻略战','战场回音','ANEA 登陆战','SILVAT 解围战',
    'SELUMNA 峰空战','SAN LOMA 突袭战','重型管制巡航机','弑神之海',
    'RAGNO 要塞攻略战','MOLOCH 沙漠攻略战','大规模杀伤性武器','爆发点',
    'GRACEMERIA 解放作战','MALEBOLGE','GRACEMERIA 防空战','恸哭的焰火',
    '“大吊灯”攻略作战','为了所有人',*labels[22:]]
titles[37]='去重生'
assert len(labels)==len(titles)==40

# Display strokes on a 6 by 10 grid, encoded as x,y pairs. A stands for 10.
paths={
'0':'00606A0A00','1':'00303A 0A6A','2':'006065050A6A','3':'00606A0A 0565',
'4':'000565 606A','5':'600005656A0A','6':'60000A6A6505','7':'00606A',
'8':'00606A0A00 0565','9':'0A6A60000565',
'A':'0A0330636A 0565','B':'0A005061643566695A0A 0535','C':'601003071A6A',
'D':'000A3A67633000','E':'60000A6A 0555','F':'60000A 0555','G':'601003071A6A6535',
'H':'000A 606A 0565','I':'0060 303A 0A6A','J':'0060684A1A08','K':'000A 60056A',
'L':'000A6A','M':'0A0034606A','N':'0A006A60','O':'1003071A5A67635010',
'P':'0A005061645505','Q':'1003071A5A67635010 376A','R':'0A005061645505 256A',
'S':'60100104155566695A0A','T':'0060 303A','U':'00081A5A6860','V':'0006396660',
'W':'000A366A60','X':'006A 600A','Y':'0002356260 353A','Z':'00600A6A',
'(':'6003076A',')':'0063670A'
}
S=4
@lru_cache(None)
def font(n):
    return ImageFont.truetype('C:/Windows/Fonts/simhei.ttf',n*S)
def glyphs(text,large=False):
    n=28 if large else 23
    h=22 if large else 18
    width=13 if large else 11
    advance=21 if large else 17
    pen=2.6 if large else 2.35
    size=(816,60) if large else (378,45)
    mask=Image.new('L',(size[0]*S,size[1]*S))
    d=ImageDraw.Draw(mask)
    x=0
    for char in text:
        if char==' ':
            x+=22 if large else 17
        elif char==':':
            for dy in (-.27,.27):
                d.rectangle((S*x,S*(30+h*dy-1.5),S*(x+2.8),S*(30+h*dy+1.5)),fill=255)
            x+=12
        elif char in '“”':
            f=font(n)
            l,t,r,b=f.getbbox(char)
            d.text((x*S-l-(9*S if char=='“' else 0),30*S-(b+t)/2),char,font=f,fill=255,stroke_width=1)
            x+=21
        elif char in paths:
            for path in paths[char].split():
                pts=[(round((x+2+int(path[i],16)*width/6)*S),
                      round((30-h/2+int(path[i+1],16)*h/10)*S)) for i in range(0,len(path),2)]
                d.line(pts,fill=255,width=round(S*pen),joint='curve')
                for px,py in pts:
                    r=round(S*pen/2)-1
                    d.rectangle((px-r,py-r,px+r,py+r),fill=255)
            x+=advance
        else:
            f=font(n)
            l,t,r,b=f.getbbox(char)
            d.text((x*S-l,30*S-(b+t)/2),char,font=f,fill=255,stroke_width=1)
            x+=40 if large else 32
    left,top,right,bottom=mask.getbbox()
    assert right<mask.width and bottom<mask.height
    # Centre each line by painted bounds, independent of font ascenders.
    layer=Image.new('L',mask.size)
    layer.paste(mask,(S*(22 if large else 9)-left,(mask.height-bottom-top)//2))
    return layer.resize(size,Image.Resampling.LANCZOS).filter(ImageFilter.GaussianBlur(.56))
def panel(x0,y0,w,h):
    y,x=np.mgrid[y0:y0+h,x0:x0+w]
    levels=np.array([[200,20,15,52],[250,20,19,63],[325,20,26,82],[375,21,30,93],
                     [450,22,36,105],[500,20,33,100],[600,18,28,87],[675,16,23,75],
                     [750,14,18,62],[805,12,14,51],[850,11,11,43]])
    rgb=np.stack([np.interp(y,levels[:,0],c) for c in levels.T[1:]],axis=-1)
    inside=(x>=156)&(x<=1668)&(y>=354)&(y<=804)
    rgb[inside]*=.8
    pattern=2.4*(np.cos(x*np.pi/4)+np.cos(y*np.pi/4))+1.8*np.cos((x+y)*np.pi/2)
    rgb+=pattern[:,:,None]
    edge=np.minimum.reduce((x-x0,x0+w-x-1,y-y0,y0+h-y-1))
    alpha=np.clip(edge/8,0,1)*255
    return Image.fromarray(np.dstack([rgb,alpha]).clip(0,255).astype('uint8'))

def build(M=M,labels=labels,titles=titles,glyphs=glyphs,headwidth=816):
    board=panel(132,340,1560,480)
    grid=Image.new('RGBA',board.size)
    d=ImageDraw.Draw(grid)
    for j in range(11):
        y=14+45*j
        d.line((24,y,1536,y),fill=(190,201,209,104),width=2)
    for j in range(5):
        x=24+378*j
        d.line((x,14,x,464),fill=(190,201,209,104),width=2)
    board.alpha_composite(grid.filter(ImageFilter.GaussianBlur(.64)))
    head=panel(144,221,headwidth,60)
    for i,(label,title) in enumerate(zip(labels,titles)):
        pos=(24+i//10*378,14+i%10*45)
        txt=glyphs(f'{i+1:02}: '+label)
        board.paste((161,170,180,255),(*pos,pos[0]+378,pos[1]+45),txt)
        focus=Image.new('RGBA',(410,77))
        ImageDraw.Draw(focus).rectangle((16,16,393,60),fill=(216,245,241,150))
        focus=focus.filter(ImageFilter.GaussianBlur(7))
        for y in range(45):
            v=round(6*np.cos((y-22)*np.pi/24))
            ImageDraw.Draw(focus).line((16,y+16,393,y+16),fill=(199+v,224+v,217+v,255))
        focus.paste((11,16,48,255),(16,16,394,61),txt)
        focus.save(M/f'song{i+1}.png')
        heading=head.copy()
        heading.paste((186,190,188,255),(0,0,headwidth,60),glyphs(f'{i+1:02}: '+title,True))
        heading.save(M/f'bgm{i+1}.png')
    board.save(M/'songlist.png')
if __name__=='__main__':build()
