"""Bake M01 map sheets and flight instruments from the playable bay geometry."""
from pathlib import Path
import random
import sys
from PIL import Image, ImageDraw, ImageFont, ImageFilter
from lupa.lua51 import LuaRuntime

out=Path(__file__).resolve().parents[1]/'media'
S=3
green=(101,255,154,248)
edge=(83,248,124,208)
dim=(84,229,116,136)
dark=(4,27,24,210)
white=(255,255,255,255)
alert='--alert' in sys.argv
if alert:
    green,edge,dim,dark=(255,130,130,248),(255,121,118,222),(252,87,69,154),(43,9,14,210)
def start(w,h):
    global im,d
    im=Image.new('RGBA',(w*S,h*S))
    d=ImageDraw.Draw(im)
def save(name):
    if '--barto' in sys.argv and not name.startswith('barto_lost') and name not in ("f14","watch","gate","pillbox","armory","barracks","antenna","water","bridge","train","gunpost","radar4","tunnel","radome","flak"): return
    if '--completed' in sys.argv and not name.startswith('sipli_done'): return
    if '--sipli' in sys.argv and name not in ('tank','launcher','aaa','howitzer','sam','tent','apc','tower','sub','container','storage','vehicle') and not name.startswith('sipli'): return
    if "--airlift" in sys.argv and name not in ("c17","abn","ifv"):return
    if '--lines' in sys.argv and not (name in ('mission','overview','ring','charge','cover','attack','standby') or name.startswith(('scope','op','sheet','withdraw'))):return
    if '--overview' in sys.argv and name!='overview':return
    if alert:
        if not name.startswith(('scope','sipli')) and name not in ('destroyed','mission','op1','op2','op3','op4'):return
        name='alert_'+name
    im.save(out/('hud_r_'+name+'.png'),optimize=True)
def coords(*a):
    return tuple(round(x*S) for x in a)
def rect(x,y,u,v,fill=None,stroke=None,w=1.5):
    d.rectangle(coords(x,y,u,v),fill,stroke,round(w*S))
def text(x,y,s,size,c=green,anchor='lm',shadow=True):
    font=ImageFont.truetype('consolab.ttf',size*S)
    d.text(coords(x,y),s,font=font,anchor=anchor,fill=c,stroke_width=2 if shadow else 0,stroke_fill=dark)
def disk(x,y,r,fill,stroke,w=1.3):
    d.ellipse(coords(x-r,y-r,x+r,y+r),fill,stroke,round(w*S))

for name,radius in [('scope_near',600),('scope',1600),('scope_wide',4800)]:
    start(288,288)
    rect(0,0,288,288,(1,12,16,163),edge,.85)
    for metres in (600,1600,4800):
        if metres<=radius:
            disk(144,144,round(138*metres/radius),None,dim,.8)
    for ends in [(144,0,144,288),(0,144,288,144),(37,0,144,144),(144,144,251,0)]:
        d.line(coords(*ends),dim,2)
    save(name)
if not alert and '--overview' not in sys.argv:
    start(92,92)
    disk(46,46,45.8,None,white,.8)
    save('range')
if '--scopes' in sys.argv: sys.exit()
for i,name in enumerate(('ALL','A  WEST','B  NORTH','C  EAST','D  BAY')):
    start(288,28)
    rect(0,0,288,28,(2,28,28,180),edge,.8)
    rect(0,0,144,28,(82,235,118,204))
    text(72,13,name,24,dark,'mm',False)
    for x in range(168,288,24):
        d.line(coords(x,1,x,27),dim,2)
    save('op'+str(i) if i else 'mission')
for i in range(4):
    start(288,28)
    rect(0,0,288,28,(2,28,28,180),edge,.8)
    for j,label in enumerate(('ALL','A','B','C','','','')):
        x,u=(0,144) if not j else (120+j*24,144+j*24)
        if i==j: rect(x,0,u,28,green)
        elif j: d.line(coords(x,1,x,27),dim,2)
        if label: text((x+u)*.5,13,label,23,dark if i==j else green,'mm',False)
    save('sipli'+str(i))
if not alert:
    # Completed IDs cover just their own cell, including in the warning skin.
    for j,label in enumerate('ABC',1):
        start(24,28)
        rect(0,0,24,28,(72,169,247,255),(132,210,255,255),.8)
        text(12,13,label,23,(4,27,46,255),'mm',False)
        save('sipli_done'+str(j))
        start(24,28)
        rect(0,0,24,28,(179,57,46,255),(255,143,114,255),.8)
        text(12,13,label,23,(255,235,213,255),'mm',False)
        save('barto_lost'+str(j))
if '--completed' in sys.argv: sys.exit()
for name,caption in [('all_attack','ALL ATTACK'),('all_cover','ALL COVER'),
                     ('ask_attack','WING ATTACK'),('ask_cover','WING COVER'),('no_support','NO SUPPORT')]:
    start(220,28)
    color=(255,192,90,241) if name=='no_support' else green
    rect(0,0,219,27,(0,25,22,165),color)
    text(110,13,caption,24,color,'mm')
    save(name)
start(290,20)
for i in range(5):
    rect(i*58,1,i*58+55,19,(126,153,152,86),(187,222,212,127),.9)
save('charge')
for state in ['standby','attack','cover']:
    start(220,86)
    disk(43,43,41,(1,37,24,135),edge,1)
    for i,title in enumerate(['ATTACK','COVER']):
        active=state==title.lower()
        c=green if active else dim
        sy=43+(-1 if i==0 else 1)*25
        disk(43,sy,15,c if active else (47,129,71,108),c,.9)
        d.polygon(coords(30,sy,56,sy,43,43),c if active else dim)
        y=18+28*i
        rect(90,y,216,y+23,c if active else (8,60,36,140),dim,1)
        text(153,y+11,title,25,dark if active else green,'mm',not active)
    for x in [18,68]:
        disk(x,43,15,None,dim,.9)
    save(state)
for word in ('LEAD','WING'):
    start(72,24)
    text(36,12,word,23,white,'mm')
    save(word.lower())
start(183,28)
text(1,13,'[DESTROYED]',25)
save('destroyed')
if alert:sys.exit(0)
for name,label in [('b52','B-52'),('mir','MIR-2000-5'),('f14','F-14D'),('f18','F/A-18F'),('rafale','RAFALE M'),('uh9','UH-9'),
                   ('ac130','AC-130'),('ah64','AH-64'),('f4e','F-4E'),('f16','F-16C'),('c17','C-17'),('abn','ABN TANK'),('ifv','IFV'),
                   ('tank','TANK'),('launcher','LAUNCHER'),('aaa','AA GUN'),('howitzer','HOWITZER'),('sam','SAM'),('tent','TENT'),
                   ('apc','APC'),('tower','ELEC. TOWER'),('sub','SUB STA'),
                   ('container','CONTAINER'),('storage','STORAGE'),('vehicle','VEHICLE'),
                   ('watch','WATCH TOWER'),('gate','GATE'),('pillbox','PILLBOX'),('armory','ARMORY'),('barracks','BARRACKS'),('antenna','ANTENNA'),('water','WATER TANK'),('bridge','BRIDGE'),('train','AMD TRAIN'),('gunpost','GUN TOWER'),('radar4','RADAR'),('tunnel','TUNNEL'),('radome','RADOME'),('flak','FLAK GUN')]:
    start(156,28)
    text(1,13,label,25,white)
    save(name)
def monitor():
    """Optical relay underlays. The target is projected by Lua in front."""
    import numpy as np
    rng=np.random.default_rng(6897)
    h,w=218,314
    v,u=np.mgrid[-1:1:h*1j,-1:1:w*1j]
    def noise(x,y):
        a=Image.fromarray(rng.standard_normal((y,x)).astype('float32'))
        return np.asarray(a.resize((w,h),Image.Resampling.BICUBIC))
    def export(name,r,g,b,a):
        rgba=np.stack(np.broadcast_arrays(r,g,b,a),axis=2)
        Image.fromarray(np.clip(np.round(rgba),0,255).astype('uint8')).save(out/('hud_r_barto_'+name+'.png'))
    band=np.maximum(0,1.5-(u*u+v*v))**.7
    ridge=noise(6,9)*18+noise(15,28)*12+noise(56,82)*11+noise(126,178)*6
    ridge=ridge*(.7+v*.21)+band*13
    flat=np.exp(-((v-u*.12-.11)/.29)**6)
    rock=68+ridge+flat*(34-ridge*.6)-v*16
    export('field',rock*.78,rock*1.18,rock*.95,255)
    sky=113+v*40+noise(3,5)*11+noise(12,17)*4
    export('sky',sky*.64,sky*.94,sky,255)
    scan=(np.arange(h)[:,None]%3==2)*16
    fog=10+noise(w,h)*7+noise(1,h)*4
    export('monitor',fog*.15,46+fog,fog*.53+11,140+scan+noise(w,h)*14+(u*u+v*v)*12)
    export('shade',2,12,7,215*np.maximum(0,1-u*u-v*v)**1.3)

if '--barto' in sys.argv or not any(arg in sys.argv for arg in ('--completed','--airlift','--sipli')):
    monitor()

if "--airlift" in sys.argv or "--sipli" in sys.argv or "--barto" in sys.argv:sys.exit(0)
for n in range(10):
    start(16,28)
    text(8,13,str(n),25,white,'mm')
    save('digit'+str(n))
start(32,32)
disk(16,16,14,None,white,1.1)
save('ring')
start(26,26)
d.line(coords(13,2,19,22,7,22,13,2),white,4,joint='curve')
base=im.convert('RGBa')
for j in range(36):
    im=base.rotate(-j*10,Image.Resampling.BICUBIC).convert('RGBA')
    save('withdraw'+str(j))
start(32,32)
d.polygon(coords(16,2,27,29,16,23,5,29),fill=white,outline=dark,width=3)
base=im.convert('RGBa')
for j in range(36):
    im=base.rotate(-j*10,Image.Resampling.BICUBIC).convert('RGBA')
    save('jet'+str(j))

# Short rectangular contact, opposite courses use the same silhouette.
start(32,32)
rect(13,3,19,29,white)
base=im.convert('RGBa')
for j in range(18):
    im=base.rotate(-j*10,Image.Resampling.BICUBIC).convert('RGBA')
    save('missile'+str(j))

# Read the exact coastline, lagoon, tributaries, bridge and operation bounds.
lua=LuaRuntime(unpack_returned_tuples=True)
lua.execute("""
AC6Draw={texture=function() return 1 end}
AC6Flight={} AC6Clouds={}
function Colour(...) return {...} end
dofile('scripts/region.lua')
dofile('scripts/sites.lua')
dofile('scripts/bay.lua')
dofile('scripts/mission01.lua')
""")
shapes=[]
def collect(kind,flat):
    shapes.append((kind,[(flat[i],flat[i+1]) for i in range(1,len(flat)+1,2)]))
lua.globals().AC6Bay.chart(collect)
b=lua.globals().AC6Bay.bounds
palette={'land':(4,66,21,220),'city':(5,78,28,224),'water':(1,13,12,228),
         'hill':(8,84,34,226),'bridge':(52,157,84,235),'runway':(102,200,126,235),'apron':(33,115,63,236)}
def chart(name,x,z,span,overview=False):
    global im,d
    N=516 if overview else 384
    def uv(x0,z0):
        return round(N*(.5+(x0-x)/span)),round(N*(.5+(z-z0)/span))
    im=Image.new('RGBA',(N,N),palette['water'])
    d=ImageDraw.Draw(im)
    for kind,verts in shapes:
        pts=[uv(*p) for p in verts]
        if kind in ('bridge','runway'):
            d.line(pts,palette[kind],1 if overview else 2)
        else:
            d.polygon(pts,palette[kind])
    # A low contrast relief layer keeps units readable against the ground.
    im=im.filter(ImageFilter.GaussianBlur(.72))
    rng=random.Random(1982)
    grain=Image.frombytes('L',(N//6,N//6),rng.randbytes((N//6)**2))
    grain=grain.resize((N,N),Image.Resampling.BICUBIC)
    from PIL import ImageChops
    r,g,blue,a=im.split()
    g=ImageChops.multiply(g,grain.point(lambda v: 178+v*0.30))
    im=Image.merge('RGBA',(r,g,blue,a))
    d=ImageDraw.Draw(im)
    d.rectangle((0,0,N-1,N-1),outline=edge,width=1)
    # The operational perimeter moves west during withdrawal. Draw it in Lua.
    save(name)
overview=lua.globals().AC6Region.overview
chart('overview',overview.x,overview.z,overview.span,True)
if '--overview' in sys.argv:sys.exit(0)
m=lua.globals().AC6Mission
for j in range(4):
    for i in range(4):
        chart('sheet'+str(j*4+i),m.centreX+(i-1)*18000,m.centreZ+(j-2)*18000,516*m.metresPerPixel)
