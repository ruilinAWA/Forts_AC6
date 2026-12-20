"""Blender background renderer for the F-16C bay. Run after hangar_export.py.
Arguments following -- are the build folder, view, width, sample count and
optional save (add project-only to skip rendering), or half-cycle length for orbit.
The main airframe is in aircraft metres and the floor sits on Z=0.
"""
import bpy, sys, json, random, math, time
from math import pi, sin, cos, radians, sqrt
from pathlib import Path
from mathutils import Vector, Quaternion, Matrix

args=sys.argv[sys.argv.index('--')+1:]
root=Path(args[0])
shot=args[1]
width,samples=int(args[2]),int(args[3])
geo=json.loads((root/'geometry.json').read_text())
rng=random.Random(106)
bpy.ops.wm.read_factory_settings(use_empty=True)
S=bpy.context.scene
S.render.engine='CYCLES'
S.cycles.samples=samples
S.cycles.use_denoising=True
S.cycles.use_adaptive_sampling=True
S.cycles.adaptive_threshold=.055
S.cycles.max_bounces=5
S.cycles.glossy_bounces=3
S.cycles.diffuse_bounces=2
S.cycles.transparent_max_bounces=5
S.cycles.transmission_bounces=4
S.cycles.sample_clamp_indirect=3
S.cycles.seed=617
S.render.resolution_percentage=100
S.render.resolution_x=width
S.render.resolution_y=round(width*9/16)
S.render.image_settings.file_format='PNG'
S.render.image_settings.color_mode='RGB'
S.render.image_settings.compression=65
S.render.film_transparent=False
S.render.use_persistent_data=True
S.view_settings.view_transform='AgX'
S.view_settings.look='AgX - Medium High Contrast'
S.view_settings.exposure=-.78
S.world=bpy.data.worlds.new('Dusk')
S.world.color=(.11,.17,.25)
S.world.use_nodes=True
world=S.world.node_tree.nodes.get("Background")
world.inputs[0].default_value=(.24,.35,.55,1)
world.inputs[1].default_value=.4
def color(c):
    if isinstance(c,str):
        return tuple((int(c[i:i+2],16)/255)**2.2 for i in (0,2,4))
    return c

def mat(name,c,metal=0,rough=.5,emit=0,noise=None,coat=0):
    m=bpy.data.materials.new(name)
    m.use_nodes=True
    tree=m.node_tree
    p=tree.nodes.get("Principled BSDF")
    rgb=color(c)
    p.inputs['Base Color'].default_value=(*rgb,1)
    p.inputs['Metallic'].default_value=metal
    p.inputs['Roughness'].default_value=rough
    p.inputs['Coat Weight'].default_value=coat
    p.inputs['Coat Roughness'].default_value=.14
    m.diffuse_color=(*rgb,1)
    if emit:
        p.inputs['Emission Color'].default_value=(*rgb,1)
        p.inputs['Emission Strength'].default_value=emit
    if noise:
        size,variation,depth=noise
        nd=tree.nodes
        def link(src,out,dst,i):tree.links.new(src.outputs[out],dst.inputs[i])
        v=nd.new('ShaderNodeTexCoord')
        tex=nd.new('ShaderNodeTexNoise')
        tex.inputs['Scale'].default_value=size
        tex.inputs['Detail'].default_value=5
        tex.inputs['Roughness'].default_value=.68
        link(v,'Object',tex,'Vector')
        ramp=nd.new('ShaderNodeValToRGB')
        for e,val,fac in zip(ramp.color_ramp.elements,[.28,.73],[1-variation,1+variation]):
            e.position=val
            e.color=tuple(x*fac for x in rgb)+(1,)
        link(tex,'Fac',ramp,'Fac')
        link(ramp,'Color',p,'Base Color')
        if depth:
            bump=nd.new('ShaderNodeBump')
            bump.inputs['Distance'].default_value=depth
            bump.inputs['Strength'].default_value=.68
            link(tex,'Fac',bump,'Height')
            link(bump,'Normal',p,'Normal')
        if name=='Polished concrete':
            r=nd.new('ShaderNodeMapRange')
            for j,val in enumerate([.28,.75,.29,.58],1):r.inputs[j].default_value=val
            link(tex,'Fac',r,0)
            link(r,0,p,'Roughness')
    return m

rubber=mat('Tyre rubber','171a20',.08,.63,noise=(18,.16,.0007))
black=mat('Carbon','121a21',.25,.32)
shadow=mat('Shadow gaps','05090d',0,.9)
iron=mat('Forged gunmetal','39454c',.67,.42)
alloy=mat('Brushed alloys','99a4a7',.82,.3)
chrome=mat('Chrome','cad4d8',.92,.135)
ivory=mat('Insignia white','dee3df',.15,.37)
red=mat('Safety red','c83f28',.25,.36)
yellow=mat('Yellow ochre','dfa32c',.24,.41,noise=(6,.27,.0005))
paint=mat('FS 36270','778696',.26,.38,noise=(3.2,.12,.00038),coat=.11)
top=mat('FS 36118','586777',.26,.42,noise=(3,.18,.00044))
light=mat('FS 36375','99aab6',.23,.38,noise=(4,.10,.00032))
radome=mat('Radome grey','535e67',.1,.54,noise=(3,.12,.00033))
seam=mat('Joint','424d56',.32,.44)
stencil=mat('Low visibility stencil','303d49',.12,.55)
tint=mat('Tinted screen','161e22',.32,.13,coat=.85)
bronze=mat('Gold film','957344',.4,.15,coat=.66)
lamp=mat('Sodium lamp','ff9b42',.1,.31,5)
glass=mat('Bubble canopy','c4ab75',.1,.085,coat=.62)
glassShader=glass.node_tree.nodes.get('Principled BSDF')
glassShader.inputs['Transmission Weight'].default_value=.91
glassShader.inputs['IOR'].default_value=1.48
olive=mat('Ordnance olive','4e5642',.27,.45,noise=(6,.22,.0005))
grey=mat('Weapon grey','a8b1ac',.22,.31)
steel=mat('Painted steel','324550',.45,.45,noise=(.78,.18,.002))
girder=mat('Gantry structure','5a696d',.47,.4)
wall=mat('Cladding','66757a',.18,.6,noise=(.63,.3,.002))
slab=mat('Weathered sill','465257',.09,.65,noise=(1.45,.41,.003))
floor=mat('Polished concrete','52636a',.17,.33,noise=(1.09,.21,.0038))
stripe=mat('Faded paint','bd8d3f',.16,.47,noise=(6,.42,.001))
frame=mat('Window frames','203039',.44,.45)
whitewash=mat('White wall lettering','b0baba',.04,.6)
neon=mat('Tubular light','def6ff',.08,.2,5.8)
sky=[mat('Window '+str(i),'c5e5ff',0,.33,q) for i,q in enumerate([.65,.88,1.25,1.56])]
# Geometry is batched by subject and material to keep Blender's object count low.
group="F16"
batches={}
def batch(m):
    return batches.setdefault((group,m),([],[],[]))
def add(m,points,faces,smooth=False):
    vs,fs,sm=batch(m)
    k=len(vs)
    vs.extend(points)
    for f in faces:
        fs.append(tuple(k+i for i in f))
        sm.append(smooth)
def poly(m,*points):add(m,points,[range(len(points))])
corners=[(x,y,z) for x in (-.5,.5) for y in (-.5,.5) for z in (-.5,.5)]
boxfaces=[(0,1,3,2),(4,6,7,5),(0,4,5,1),(2,3,7,6),(0,2,6,4),(1,5,7,3)]
def box(m,c,size,rot=None):
    x,y,z=c
    a,b,d=size
    pts=[(u*a,v*b,w*d) for u,v,w in corners]
    if rot:pts=[rot@Vector(p) for p in pts]
    add(m,[(x+u,y+v,z+w) for u,v,w in pts],boxfaces)
def beam(m,a,b,w,h=None):
    d=Vector(b)-Vector(a)
    box(m,(Vector(b)+Vector(a))*.5,(w,h or w,d.length),d.to_track_quat('Z','Y'))
def cyl(m,a,b,r,r2=None,n=14,cap=True):
    a,b=Vector(a),Vector(b)
    u=(b-a).normalized()
    i=u.orthogonal().normalized()
    j=u.cross(i)
    if r2 is None:r2=r
    shell=[cos(t*2*pi/n)*i+sin(t*2*pi/n)*j for t in range(n)]
    ps=[a+k*r for k in shell]+[b+k*r2 for k in shell]
    add(m,ps,[(v,(v+1)%n,n+(v+1)%n,n+v) for v in range(n)],True)
    if cap:
        poly(m,*reversed(ps[:n]))
        poly(m,*ps[n:])
def tube(m,pts,r,n=8):
    for a,b in zip(pts,pts[1:]):cyl(m,a,b,r,n=n)
def ring(m,c,r,width,axis=(1,0,0),aspect=1,n=48,h=12):
    k=Vector(axis).normalized()
    i=k.orthogonal().normalized()
    j=k.cross(i)
    pts=[]
    for t in range(n):
        u=i*cos(t*2*pi/n)+j*sin(t*2*pi/n)
        for s in range(h):
            a=s*2*pi/h
            pts.append(Vector(c)+u*(r+width*cos(a))+k*(width*aspect*sin(a)))
    add(m,pts,[(t*h+s,((t+1)%n)*h+s,((t+1)%n)*h+(s+1)%h,t*h+(s+1)%h)
        for t in range(n) for s in range(h)],True)
def turn(axis,angle):return Quaternion(axis,radians(angle))
fontpath=Path('C:/Windows/Fonts/arialbd.ttf')
font=bpy.data.fonts.load(str(fontpath)) if fontpath.exists() else None
def text3(m,txt,c,h,rot):
    data=bpy.data.curves.new('Marking','FONT')
    if font:data.font=font
    data.body=txt
    data.size=h
    data.align_x='CENTER'
    data.align_y='CENTER'
    data.materials.append(m)
    obj=bpy.data.objects.new(txt,data)
    S.collection.objects.link(obj)
    obj.location=c
    obj.rotation_euler=rot.to_euler()
    return obj
X=turn((1,0,0),90)
starboard=turn((0,0,1),90)@X
port=turn((0,0,1),-90)@X
Z0=2.02
def smooth_rows(rows,steps=4):
    # Shape-preserving cubic tangents at all fuselage stations.
    out=[]
    for k,(a,b) in enumerate(zip(rows,rows[1:])):
        prev,nxt=rows[max(k-1,0)],rows[min(k+2,len(rows)-1)]
        for t in range(steps):
            u=t/steps
            values=[a[0]+(b[0]-a[0])*u]
            for j in range(1,len(a)):
                v=b[j]-a[j]
                va=(a[j]-prev[j]) if k else v
                vb=(nxt[j]-b[j]) if k<len(rows)-2 else v
                ma=2*va*v/(va+v) if va*v>0 else 0
                mb=2*vb*v/(vb+v) if vb*v>0 else 0
                values.append(a[j]+v*u*u*(3-2*u)+ma*u*(1-u)**2-mb*u*u*(1-u))
            out.append(values)
    return out+[rows[-1]]
def profile(rows,s):
    for a,b in zip(rows,rows[1:]):
        if s<=b[0]+1e-7:
            t=(s-a[0])/(b[0]-a[0])
            return [s]+[x+(y-x)*t for x,y in zip(a[1:],b[1:])]
    return rows[-1]
def hullpoint(row,a,d=0):
    s,y,w,up,lo=row
    return ((w+d)*cos(a),-s,Z0+y+(d+(up if sin(a)>0 else lo))*sin(a))
def loft(rows,fn,n=64):
    last=None
    for row in rows:
        layer=[hullpoint(row,t*2*pi/n) for t in range(n)]
        if last:
            for j in range(n):
                q=(j+1)%n
                m=fn(row[0],(j+.5)*2*pi/n)
                if m:add(m,[last[j],last[q],layer[q],layer[j]],[(0,1,2,3)],True)
        last=layer
def curve(m,pts,r):
    data=bpy.data.curves.new('Piping','CURVE')
    data.dimensions='3D'
    data.bevel_depth=r
    data.bevel_resolution=1
    data.resolution_u=1
    line=data.splines.new('POLY')
    line.points.add(len(pts)-1)
    for q,p in zip(line.points,pts):q.co=(*p,1)
    data.materials.append(m)
    ob=bpy.data.objects.new(group+' trim',data)
    S.collection.objects.link(ob)
def band(rows,s,a,b,m=seam,r=.0045,d=.002):
    row=profile(rows,s)
    curve(m,[hullpoint(row,a+(b-a)*j/64,d) for j in range(65)],r)

def aircraft():
    body=smooth_rows(geo['hull'],6)
    loft(body,lambda s,a:radome if s>5.35 else light if sin(a)<-.37 else top if s<1.95 and sin(a)>.07 else paint)
    cyl(alloy,(0,-7.36,Z0-.14),(0,-7.96,Z0-.17),.034,.006,16)
    for s in [-5.83,-5.09,-4.94,-4.74,-4.23,-3.3,-2.18,-1.35,-.59,.15,1.22,2.2,2.38,3.2,4.36,4.94,5.29,5.35]:
        band(body,s,-1.9,4.4,seam,.006 if s!=5.35 else .013)
    for angle in [-.5,-.19,.23,.47,.82,1.47,1.62,pi-.24,pi+.22]:
        curve(seam,[hullpoint(row,angle,.003) for row in body if row[0]<5.36],.004)
    for i in range(6):
        s=1.84+i*.044
        band(body,s,.20,.52,black,.011)
    for s in (2.61,2.7,2.79,2.88,2.97):
        band(body,s,-.38,-.05,iron,.014)
    # Rudder, flaperons, wings, rails, speed brakes and stabilators retain the game's silhouette.
    scheme=[None,paint,light,radome,top,alloy,black,glass,iron,shadow,red,iron,ivory,yellow]
    for section,idx,points in geo['surfaces']:
        m=scheme[idx]
        poly(m,*[(x,y,z+Z0) for x,y,z in points])
    for side in (-1,1):
        for q in [1.36,2.3,2.95,3.65,4.3]:
            front=-1.68+.82*(q-1.01)
            beam(seam,(side*q,front+.19,Z0+.089),(side*q,2.3,Z0+.094),.011)
        for j in range(4):
            x=side*(2.7+j*.45)
            cyl(iron,(x,3.07,Z0+.04),(x,3.29,Z0+.055),.009,n=6)
        # Stencilled wing markings, navigation lenses and panel lines.
        beam(seam,(side*1.23,2.35,Z0+.087),(side*4.74,2.46,Z0+.073),.014)
        beam(seam,(side*1.49,-.96,Z0+.193),(side*4.42,1.45,Z0+.11),.022)
        beam(black,(side*1.24,4.68,Z0-.07),(side*2.69,6.02,Z0-.193),.013)
        box(red if side==-1 else tint,(side*4.76,1.55,Z0+.076),(.092,.17,.047))
        # Gunport and radar warning receiver.
        p=hullpoint(profile(body,2.6),.21)
        beam(iron,(p[0]*side,-2.72,p[2]),(p[0]*side,-2.37,p[2]),.09,.057)
        p=hullpoint(profile(body,4.83),-.026)
        box(iron,(side*p[0],p[1],p[2]),(.048,.14,.064))
    # Nozzle rings and overlapping titanium petals.
    cyl(iron,(0,6.27,Z0-.08),(0,7.24,Z0-.08),.703,.485,64)
    for y,r in [(6.32,.71),(6.51,.675),(6.58,.657),(7.20,.507)]:
        ring(alloy,(0,y,Z0-.08),r,.018,(0,1,0))
    for i in range(20):
        a=i*pi/10
        def pt(b,y,r):return (cos(a+b)*r,y,Z0-.08+sin(a+b)*r)
        poly(alloy if i%2 else iron,pt(0,6.59,.667),pt(.297,6.59,.667),pt(.269,7.24,.509),pt(.023,7.24,.509))
    cyl(shadow,(0,7.235,Z0-.08),(0,7.25,Z0-.08),.47,n=64)
    # Tinted canopy, inner seal and seat under a separate glazed shell.
    hood=smooth_rows(geo['canopy'],5)
    loft(hood,lambda s,a: (tint if s<2.15 else glass) if sin(a)>.03 else None,72)
    for angle in [0,pi]:
        curve(black,[hullpoint(row,angle,.004) for row in hood],.035)
        curve(alloy,[hullpoint(row,angle+.045 if not angle else angle-.045,.006) for row in hood],.009)
    for s in [2.27,2.32,4.78]:
        band(hood,s,0,pi,black,.022,.005)
    box(black,(0,-3.12,Z0+.65),(.575,1.53,.085))
    box(iron,(0,-2.77,Z0+.83),(.485,.34,.45),turn((1,0,0),-16))
    box(black,(0,-2.63,Z0+.997),(.333,.25,.228))
    box(olive,(0,-2.864,Z0+.89),(.39,.18,.265),turn((1,0,0),-18))
    for i in (-1,1):
        beam(yellow,(i*.132,-2.77,Z0+1.05),(i*.13,-2.92,Z0+.86),.035,.02)
        box(iron,(i*.17,-3.83,Z0+.766),(.025,.26,.19),turn((1,0,0),-15))
    box(tint,(0,-3.94,Z0+.82),(.31,.016,.24),turn((1,0,0),-28))
    # A ventral intake with a rolled lip and dark interior.
    duct=geo['intake']
    loft(smooth_rows(duct[:4],6),lambda s,a:light)
    loft(duct[3:5],lambda s,a:alloy)
    loft(duct[4:],lambda s,a:iron)
    poly(shadow,*[hullpoint(duct[-1],j*pi/32) for j in range(64)])
    beam(seam,(0,-2.66,Z0-1.16),(0,-2.66,Z0-.45),.035,.065)
    for s in [.34,1.36,2.3,2.63]:band(duct[:4],s,pi,2*pi,seam,.007)
    # Stencilled tail codes on the angled vertical stabilizer.
    for side in [-1,1]:
        rot=turn((0,1,0),-side*1.65)@(starboard if side==1 else port)
        for s,y,z,size,x in [('GM',5.095,2.41,.575,.094),('028',5.16,1.97,.405,.105)]:
            text3(stencil,s,(side*x,y,Z0+z),size,rot)
        for j in range(3):
            y=4.45+j*.44
            beam(seam,(side*.132,y,Z0+1.27),(side*.083,y+.66,Z0+2.15),.012)
        beam(black,(.065*side,5.1,Z0+3.19),(.065*side,5.86,Z0+3.19),.021)
        cyl(iron,(side*.53,-4.94,Z0+.024),(side*.55,-5.25,Z0+.023),.02,.007)
        # Paint an aircraft recognition mark on the curved fuselage.
        def mark(y,h):
            row=profile(body,-y)
            angle=math.asin((h-row[1])/row[3])
            x,yy,z=hullpoint(row,angle,.008)
            return (x*side,yy,z)
        for sign in (-1,1):
            p=-.35
            poly(ivory,mark(p,.43),mark(p+.13*sign,.365),mark(p+.44*sign,.328),mark(p+.23*sign,.48))
            poly(ivory,mark(p+.16*sign,.339),mark(p+.43*sign,.30),mark(p+.25*sign,.284))
        poly(ivory,mark(-.35,.26),mark(-.52,.53),mark(-.35,.464),mark(-.18,.53))
        for y in range(14):
            t=3.32+.058*y
            x=hullpoint(profile(body,t),.37,.004)
            box(iron,(side*x[0],x[1],x[2]),(.011,.015,.014))
        poly(yellow,mark(-3.39,.26),mark(-3.29,.38),mark(-3.18,.26))
        for j in range(4):
            a=mark(-3.65,.108+j*.022)
            b=mark(-3.4,.108+j*.022)
            beam(stencil,a,b,.012)
        box(black,(.89*side,-.95,Z0+.25),(.025,.34,.065))
    for x,y,z,h in [(0,-.66,2.9,.228),(0,1.54,2.94,.104),(.22,-3.78,1.54,-.18)]:
        poly(paint,(x,y,z),(x,y+.18,z),(x,y+.16,z+h),(x,y+.099,z+h))
    # Gear bays and doors.
    for s in (-1,1):
        box(light,(s*.84,.25,.96),(.048,1.45,.57),turn((0,1,0),s*-29))
        box(iron,(s*.8,.25,.96),(.035,1.19,.40),turn((0,1,0),s*-29))
        for y in [-.3,.35,.78]:beam(alloy,(s*.91,y,.77),(s*.72,y,1.18),.047)
        cyl(light,(s*.34,.31,1.24),(s*1.1,1.055,.47),.085,.059)
        cyl(chrome,(s*1.055,1.02,.516),(s*1.147,1.13,.35),.066)
        cyl(iron,(s*.17,1.62,1.29),(s*1.04,1.04,.51),.044)
        cyl(whitewash,(s*.184,.03,.91),(s*1.06,1.07,.48),.035)
        cyl(iron,(s*1.145,1.115,.36),(s*1.33,1.115,.36),.08)
        curve(black,[(s*.49,.15,1.11),(s*.95,.95,.45),(s*1.25,1.28,.36)],.02)
        wheel((s*1.29,1.115,.353),.36,.22)
        for y in (.698,1.49):
            box(yellow,(1.29*s,y,.069),(.36,.15,.13))
            for q in [-.1,.02]:box(black,(1.29*s+q,y,.135),(.053,.151,.005))
    cyl(light,(0,-3.86,1.64),(0,-3.955,.76),.076,.06)
    cyl(chrome,(0,-3.95,.79),(0,-3.89,.35),.043)
    for z in [.88,1.22,1.39]:
        cyl(iron,(0,-3.93,z),(0,-3.93,z+.034),.085)
    for s in (-1,1):
        beam(light,(s*.047,-3.932,.58),(s*.098,-3.85,.248),.05)
        beam(light,(s*.064,-3.91,.948),(s*.05,-3.24,1.55),.055)
    curve(black,[(.07,-3.86,1.43),(.106,-3.88,.58),(.084,-3.734,.47),(.08,-3.83,.33)],.012)
    box(paint,(-.246,-3.948,1.256),(.041,1.08,.52),turn((0,1,0),16))
    box(black,(0,-4.015,.97),(.21,.112,.16))
    cyl(ivory,(0,-4.01,.97),(0,-4.089,.97),.067,n=24)
    wheel((0,-3.85,.237),.245,.146)
    # Wingtip launch rails. Remaining six stations are shown unarmed inside the bay.
    for side in (-1,1):
        box(iron,(side*4.84,2.16,Z0+.028),(.111,2.175,.126))
        box(paint,(side*4.84,2.11,Z0+.096),(.151,2.037,.038))
        box(red,(side*4.84,1.098,Z0+.048),(.105,.068,.114))
def wheel(c,r,w):
    x,y,z=c
    ring(rubber,c,r*.768,r*.232,aspect=w/(r*.464),n=60,h=18)
    for dx in [-.18,0,.18]:
        ring(black,(x+dx*w,y,z),r*.987,r*.012,n=50,h=6)
    cyl(black,(x-w*.47,y,z),(x+w*.47,y,z),r*.64,n=36)
    for s in [-1,1]:
        q=x+s*w*.47
        ring(alloy,(q,y,z),r*.52,.014,n=36,h=6)
        cyl(light,(q,y,z),(q+.02*s,y,z),r*.475,n=36)
        cyl(iron,(q+.02*s,y,z),(q+.042*s,y,z),r*.21,n=24)
        for j in range(8):
            a=j*pi/4
            u,v=y+r*.348*sin(a),z+r*.348*cos(a)
            cyl(iron,(q+.019*s,u,v),(q+.025*s,u,v),r*.077,n=9)

def light_at(name,loc,aim,size,power,c,sy=None):
    src=bpy.data.lights.new(name,'AREA')
    src.energy=power
    src.color=color(c)
    src.shape='RECTANGLE'
    src.size=size
    src.size_y=sy or size
    obj=bpy.data.objects.new(name,src)
    S.collection.objects.link(obj)
    obj.location=loc
    obj.rotation_euler=(Vector(aim)-Vector(loc)).to_track_quat('-Z','Y').to_euler()
    return obj
def building():
    service_bay()
    # Clear-span maintenance hall. No columns or equipment inside either bay.
    box(floor,(-6,0,-.15),(64,56,.30))
    for j in range(-9,8):
        box(iron,(4*j+.85,0,.001),(.021,56,.002))
        box(iron,(-6,4*j-.37,.0012),(64,.021,.002))
    for x,y in [(0,0),(-22,3)]:
        for side in (-1,1):
            for off in (7.9,8.12):
                box(stripe,(x+side*off,y,.003),(.08,20,.004))
            for j in range(16):
                box(whitewash,(x+side*8.43,y-9.4+j*1.25,.004),(.29,.075,.004))
            for end in (-1,1):
                box(stripe,(x+side*5.9,y+end*10,.003),(4.52,.08,.004))
            box(whitewash,(x+side*1.18,y-6.43,.004),(1.66,.12,.004))
        for j in range(14):
            box(stripe,(x,y-16+j*1.5,.004),(.1,.92,.004))
    for x in (-12.7,-9.3):
        box(whitewash,(x,0,.004),(.105,52,.004))
    for j in range(-12,13):
        box(stripe,(-11,j*2,.004),(.105,1.25,.004))
    navy=mat('Hangar enamel','1a384a',.29,.39)
    for mid,q in [((-38,0,0),starboard),((-6,28,0),X),((26,0,0),port)]:
        def pt(x,h,d=0):return Vector(mid)+q@Vector((x,h,d))
        def block(m,x,h,d,a,b,z):box(m,pt(x,h,d),(a,b,z),q)
        block(wall,0,9,-.13,64,18,.26)
        block(slab,0,2.25,.05,64,4.5,.10)
        block(navy,0,5.4,.12,64,2,.08)
        block(stripe,0,4.42,.17,64,.12,.04)
        spans=8 if q==X else 7
        for j in range(spans):
            x=8*j+4-4*spans
            j-=spans//2
            for k in range(1,32):
                block(girder,x-4+k*.25,12,.02,.042,11,.06)
            for s in (-1,1):
                beam(steel,pt(x-3.8*s,12,.2),pt(x+3.8*s,17.7,.2),.19)
            block(frame,x,9,.16,7.58,4.44,.25)
            for u in range(8):
                for v in range(4):
                    block(rng.choice(sky),x+(u-3.5)*.93,9+(v-1.5)*1.07,.31,.87,1,.02)
            if q==X and j in (-3,-2,0,1):
                block(steel,x,3.24,.28,8,6.48,.22)
                for k in range(17):
                    block(girder,x,.18+k*.37,.41,7.96,.055,.06)
                for k in range(5):
                    block(frame,x+(k-2)*1.44,2.63,.48,1.36,.77,.11)
                    block(sky[0],x+(k-2)*1.44,2.63,.55,1.23,.65,.04)
                text3(whitewash,{-3:'02',-2:'B',0:'01',1:'A'}[j],pt(x,4.89,.5),2.54,q)
            else:
                block(frame,x-1.67,1.65,.21,2.51,3.3,.2)
                for side in (-.58,.58):
                    block(steel,x-1.67+side,1.55,.34,1.13,3.1,.085)
                    block(sky[0],x-1.67+side,2.07,.39,.79,.62,.03)
                block(lamp,x-1.67,3.49,.25,.6,.14,.16)
                for k in range(10):
                    block(steel,x+1.76,2.2+k*.15,.29,2.52,.09,.24)
                block(red,x+.06,1.6,.27,.54,.78,.32)
            block(iron,x,6.34,1.1,3.72,.21,.45)
            block(neon,x,6.23,1.24,3.61,.095,.2)
            for z in (6.98,7.52):
                block(stripe,x,z,1.59,8,.042,.05)
            for k in range(5):
                block(girder,x-4+1.6*k,7,1.59,.06,1.14,.06)
        block(steel,0,6.6,.85,64,.23,1.72)
        block(girder,0,11.66,.5,64,.45,1.02)
        for j in range(spans+1):
            x=j*8-4*spans
            block(steel,x,9,.34,.4,18,.63)
            block(girder,x,9,.69,.7,18,.09)
            block(navy,x,1.4,.55,.83,2.8,1.08)
            for h in (.62,1.15,1.68):
                block(yellow,x,h,1.1,.83,.22,.03)
    box(steel,(-6,0,18),(64,56,.24))
    for y in range(-24,28,8):
        for z in (14,17.7):
            box(steel,(-6,y,z),(64,.38,.29))
        for k in range(16):
            beam(girder,(-38+4*k,y,14 if k%2 else 17.7),(-34+4*k,y,17.7 if k%2 else 14),.19)
        for x in range(-34,26,8):
            box(iron,(x,y,13.65),(4.35,.87,.29))
            box(neon,(x,y,13.49),(4.16,.76,.05))
    for x in (0,-22):
        for y in (-5,7):
            light_at("Truss strip",(x,y,13),(x,y,0),13,2050,'cee8ff',1.5)
        light_at("Rim",(x-7,9,9),(x,0,1),10,2900,'b6e1ff',2.1)
        light_at("Apron",(x+5,-15,6),(x,0,1),9,4100,'ffe9c9',5.5)
    light_at("Side windows",(-34,0,9),(-8,0,2),25,9700,'bbdcff',5)
    light_at("Sky",(0,22,10),(0,0,1),24,9600,'aad7ff',4)
    light_at("Fill",(11,3,6),(0,0,1),12,1300,'bbe4ff',1.4)

def flush():
    for (subject,m),(vs,fs,sm) in batches.items():
        name=subject+' / '+m.name
        me=bpy.data.meshes.new(name)
        if subject=='F16':
            # Share vertices within a surface so the smoothed loft has continuous normals.
            ids={}
            idx=[ids.setdefault(tuple(p),len(ids)) for p in vs]
            vs=list(ids)
            fs=[tuple(idx[i] for i in f) for f in fs]
        me.from_pydata(vs,[],fs)
        me.materials.append(m)
        me.polygons.foreach_set('use_smooth',sm)
        me.update()
        ob=bpy.data.objects.new(name,me)
        S.collection.objects.link(ob)
def view(xyz,at,lens,shift=0):
    ob=S.camera
    ob.location=xyz
    ob.rotation_euler=(Vector(at)-Vector(xyz)).to_track_quat('-Z','Y').to_euler()
    ob.data.lens=lens
    ob.data.shift_x=shift
    ob.data.clip_end=150

def camera(kind,fraction=0):
    if kind in ('formation','solo'):
        if kind=='formation':
            view((19,-14,7.7),(-4,-1.5,2),33,-.012)
            S.camera.data.shift_y=.071
        else:
            view((15,-13,6),(-1.5,-1.4,2),32)
            S.camera.data.shift_y=.034
        S.view_settings.exposure=-1.28
    elif kind in ('aircraft','orbit','end'):
        t=.5-.5*cos(pi*fraction) if kind!='end' else 1
        a=math.atan2(15.6,13.4)+radians(18)*t
        r=math.hypot(15.6,13.4)-.54*t
        view((r*sin(a),-r*cos(a),5.82+1.76*t),(0,-.2*t,1.73),30.75+.2*t,-.012+.019*t)
        S.camera.data.shift_y=-.027
    else:
        view((.85,-21.4,10.35),(0,-6.20,.84),31.5,.007)
        S.camera.data.shift_y=0


def service_bay():
    # Ground support carts, chocks, ladders and cable reels. Keep the apron clear.
    tool=mat('Service orange','b85422',.25,.47,noise=(4,.22,.004))
    cargo=mat('Transit cases','535941',.28,.54,noise=(3,.32,.004))
    blue=mat('Maintenance equipment','32526b',.39,.37)
    def cart(x,y):
        for a in (-.75,.75):
            for b in (-.446,.446):
                cyl(rubber,(x+a,y+b-.065,.207),(x+a,y+b+.065,.207),.207,n=24)
                cyl(alloy,(x+a,y+b-.075,.207),(x+a,y+b+.075,.207),.118,n=16)
        box(steel,(x,y,.42),(2.06,1.04,.18))
        box(blue,(x,y,.91),(1.85,1.003,.84))
        box(girder,(x,y,1.363),(1.9,1.06,.077))
        for j in range(9):
            box(black,(x+.28,y-.511,.72+j*.058),(.76,.018,.026))
            box(black,(x+.936,y+.04,.72+j*.058),(.015,.715,.03))
        box(tool,(x-.534,y-.514,.933),(.48,.03,.503))
        box(stencil,(x-.534,y-.546,1.006),(.433,.033,.183))
        for a in [-.68,-.534,-.392]:cyl(ivory,(x+a,y-.567,.994),(x+a,y-.585,.994),.039)
        beam(yellow,(x-.82,y,.384),(x-2.14,y,.159),.086)
        ring(iron,(x-2.14,y,.159),.114,.031,(0,0,1),n=24)
        for b in range(4):ring(black,(x+1.004+b*.039,y,.883),.282,.022,n=24,h=6)
    cart(-6.75,13.4)
    cart(-33,-5.15)
    for x,y in [(-34,6.06),(-31.6,7.41),(-33,-12.12),(3.25,16.74),(6.43,16.73)]:
        for k in range(1 if x==-31.6 else 2):
            h=.612+k*1.18
            box(cargo,(x,y,h),(2.274,1.125,1.163))
            for a in [-.86,.86]:
                box(girder,(x+a,y,h),(.087,1.177,1.174))
            for z in [-.46,.46]:
                box(steel,(x,y,h+z),(2.36,1.215,.107))
            box(ivory,(x,y-.57,h),(.294,.022,.172))
            box(iron,(x+1.14,y,h),(.026,.327,.122))
    for x,y in [(-32,10.1),(-34,-7.95),(8.88,16.5)]:
        for m in (0,1):
            a=x+.7*m
            cyl(tool if m else iron,(a,y,.013),(a,y,.894),.311,n=28)
            for z in (.095,.277,.614,.881):
                ring(steel,(a,y,z),.313,.014,(0,0,1),n=28,h=6)
            box(whitewash,(a,y-.309,.48),(.22,.017,.182))
    # Aircraft servicing platform with screened upper step and tubular rails.
    for x,y in [(-28,18.2),(-34.5,11.75)]:
        for step in range(10):
            z=.247+step*.217
            box(iron,(x,y+step*.275,z),(.98,.309,.073))
            box(stripe,(x,y+step*.275-.151,z),(.98,.025,.065))
        box(steel,(x,y+2.924,2.2),(1.096,1.128,.076))
        for s in (-.53,.53):
            beam(steel,(x+s,y-.25,.13),(x+s,y+2.47,2.152),.089)
            beam(steel,(x+s,y+3.32,.17),(x+s,y+3.32,2.2),.089)
            beam(steel,(x+s,y-.26,.17),(x+s,y+3.37,.17),.098)
            beam(girder,(x+s,y+.52,.67),(x+s,y+3.32,.25),.061)
            tube(yellow,[(x+s,y,.31),(x+s,y,1.18),(x+s,y+2.51,3.17),(x+s,y+3.34,3.17),(x+s,y+3.34,2.14)],.038)
            for a in [1,2]:
                cyl(yellow,(x+s,y+a,.21+a*.77),(x+s,y+a,1.18+a*.79),.026)
            for a in (0,3.275):
                cyl(rubber,(x+s-.049,y+a,.122),(x+s+.049,y+a,.122),.122,n=20)
        beam(yellow,(x-.53,y+3.34,3.17),(x+.53,y+3.34,3.17),.071)
    # Ground wiring, distant wall conduits and workshop doors.
    curve(black,[(-5.65,13.41,.68),(-5.47,13.17,.055),(-5.29,12.85,.028),(-5.,12.66,.028),(-4.28,12.62,.028),(-3.4,12.74,.028),(-2.3,13.12,.028),(-1.65,13.33,.028),(-.6,13.4,.028),(.67,13.54,.028),(2.29,14.46,.028),(2.61,17.1,.028)],.032)
    for y in (-8,-5.3,2.72,5.31,12.3):
        for n in range(3):
            tube(alloy,[(-37.15,y+n*.15,.057),(-37.15,y+n*.15,3.11+n*.15),(-37.15,y+.57+n*.15,3.68+n*.15),(-37.15,y+2.99,3.68+n*.15)],.043)
        box(blue,(-37.011,y,1.51),(.45,.96,1.4))
        box(whitewash,(-36.768,y,1.66),(.035,.354,.216))
    for x in (-36,-10,-4,18,23):
        for i in range(3):
            cyl(girder,(x+.5+i*.145,27.12,0),(x+.5+i*.145,27.12,7.68),.047)
        box(steel,(x+.85,27.03,1.15),(1.04,.46,2.26))
        for i in (0,1,2):
            box(iron,(x+.85,26.788,1.84-i*.092),(.71,.026,.045))
        box(yellow,(x+.85,26.78,1.12),(.335,.025,.2))

def ordnance(kind):
    global group
    group='Rack '+kind
    # Ground display carts occupy the same area in all three weapons pages.
    offsets={'XMA4':(-2.78,-1.10,1.10,2.78),'UGB':(-2.64,-1.02,1.02,2.64),
             'RCL':(-2.86,-1.89,-.92,.92,1.89,2.86)}
    for x in offsets[kind]:
        y=-7.00+.34*abs(x)
        z=.448 if kind=='UGB' else .418
        def pole(m,a,b,r,r2=None):
            cyl(m,(x,y+a,z),(x,y+b,z),r,r2,n=36)
        for a in [-.78,.677]:
            box(iron,(x,y+a,.153),(.502,.148,.116))
            box(yellow,(x,y+a-.047,.194),(.51,.039,.042))
            for sign in (-1,1):
                beam(black,(x+sign*.14,y+a,.164),(x+sign*.212,y+a,.341),.078)
                cyl(rubber,(x+sign*.14,y+a,.067),(x+sign*.21,y+a,.067),.067,n=14)
            beam(steel,(x,y-.78,.115),(x,y+.677,.115),.079)
        if kind=='UGB':
            pole(olive,-.735,.47,.239,.251)
            pole(olive,-1.08,-.735,.142,.239)
            pole(yellow,-1.145,-1.08,.126,.142)
            pole(iron,-1.285,-1.145,.066,.126)
            pole(alloy,-1.35,-1.275,.04,.07)
            pole(olive,.47,1.18,.251,.112)
            pole(seam,1.15,1.22,.111)
            for a in [.415,.468,-.704]:pole(stencil,a,a+.017,.254 if a>0 else .243)
            for j in range(4):
                q=turn((0,1,0),45+90*j)
                poly(olive,*[Vector((x,y,z))+q@Vector((u,v,0)) for u,v in [(.145,.718),(.359,1.185),(.359,1.26),(.104,1.26)]])
        elif kind=='RCL':
            pole(paint,-1.16,1.18,.214)
            for a in (-1.16,-.64,.64,1.12):pole(iron,a,a+.043,.22)
            for a in (-1.18,1.15):
                pole(iron,a,a+.033,.206)
                for i in range(7):
                    b=0 if not i else .127
                    u=x+b*cos(i*pi/3)
                    v=z+b*sin(i*pi/3)
                    cyl(shadow,(u,y+a-.009,v),(u,y+a+.041,v),.051,n=16)
                    ring(alloy,(u,y+a-.011,v),.05,.004,(0,1,0),n=18,h=6)
        else:
            pole(grey,-1.24,1.69,.103)
            pole(ivory,-1.59,-1.24,.079,.104)
            pole(ivory,-1.84,-1.59,.019,.079)
            for a in (-1.226,-.64,.89,1.582):
                pole(yellow if a< -1 or a>.85 else iron,a,a+.054,.106)
            for j in range(4):
                q=turn((0,1,0),45+90*j)
                for a in (.27,1.58):
                    poly(iron,*[Vector((x,y,z))+q@Vector((u,a+v,0)) for u,v in [(.082,-.446),(.323,.016),(.323,.104),(.082,.097)]])
            pole(shadow,1.693,1.7,.084)

def formation():
    # Both aircraft have the same six stations as the F-16 in flight.
    for mount in geo['mounts']:
        x,y,z=mount['x'],-mount['z'],Z0+mount['y']
        if abs(x)>4.5:
            x+=math.copysign(.19,x)
        else:
            box(paint,(x,y,z+.26),(.14,1.59,.33))
        cyl(grey,(x,y-1.22,z),(x,y+1.63,z),.104,n=24)
        cyl(ivory,(x,y-1.82,z),(x,y-1.22,z),.014,.104,n=24)
        for t in (-1.16,.75):
            cyl(yellow,(x,y+t,z),(x,y+t+.05,z),.107,n=24)
        for j in range(4):
            q=turn((0,1,0),45+90*j)
            for a in (.25,1.54):
                poly(iron,*[Vector((x,y,z))+q@Vector((u,a+v,0)) for u,v in [(.09,-.42),(.3,0),(.3,.08),(.09,.08)]])
    flush()
    batches.clear()
    if shot=='solo':return
    for lead in list(S.objects):
        wing=lead.copy()
        S.collection.objects.link(wing)
        if wing.type=='FONT' and wing.data.body=='028':
            wing.data=wing.data.copy()
            wing.data.body='029'
        wing.location+=Vector((-22,3,0))

aircraft()
if shot in ('formation','solo'):formation()
group='Bay'
building()
if shot in ('XMA4','UGB','RCL'):ordnance(shot)
flush()
S.camera=bpy.data.objects.new("Inspection",bpy.data.cameras.new('Lens'))
S.collection.objects.link(S.camera)
camera(shot)
if 'save' in args:
    # Keep a portable geometry source without redistributing font files.
    for o in list(S.objects):
        if o.type=='FONT':
            o.select_set(True)
            bpy.context.view_layer.objects.active=o
    if bpy.context.selected_objects:bpy.ops.object.convert(target='MESH')
    bpy.ops.object.select_all(action='DESELECT')
    # Drop the source text datablocks as well, so even the library reference
    # list is independent of the local font installation.
    bpy.data.orphans_purge(do_recursive=True)
    bpy.context.preferences.filepaths.file_preview_type='NONE'
    assert not list(bpy.utils.blend_paths()),"Unexpected external asset"
    for screen in bpy.data.screens:
        for area in screen.areas:
            if area.type=='VIEW_3D':
                space=area.spaces.active
                space.region_3d.view_perspective='CAMERA'
                space.shading.color_type='MATERIAL'
                space.overlay.show_overlays=False
    if shot=='aircraft':
        S.frame_start,S.frame_end,S.render.fps=1,360,60
        S.render.filepath='//frames/inspection-'
        for i in range(360):
            camera('orbit',min(i,360-i)/180)
            for attr in ('location','rotation_euler'):
                S.camera.keyframe_insert(data_path=attr,frame=i+1)
            for attr in ('lens','shift_x'):
                S.camera.data.keyframe_insert(data_path=attr,frame=i+1)
        S.frame_set(1)
    project='F16-hangar' if shot=='aircraft' else shot
    bpy.ops.wm.save_as_mainfile(filepath=str(root/(project+'.blend')),compress=True)
if shot=='orbit':
    n=int(args[4])
    S.render.image_settings.compression=6
    (root/'roll').mkdir(exist_ok=True)
    for i in range(n+1):
        f=root/'roll'/('%04d.png'%i)
        if f.is_file() and f.stat().st_size>30000:
            # A stage may still contain an earlier 720p orbit. Only resume at
            # matching resolution and never reuse interrupted PNG writes.
            with f.open('rb') as stream:
                header=stream.read(24)
                stream.seek(-8,2)
                end=stream.read()
            if (int.from_bytes(header[16:20],'big')==width and
                    int.from_bytes(header[20:24],'big')==S.render.resolution_y and
                    end.startswith(b'IEND')):continue
        camera('orbit',i/n)
        S.render.filepath=str(f)
        start=time.perf_counter()
        bpy.ops.render.render(write_still=True)
        print('FRAME',i,round(time.perf_counter()-start,2),flush=True)
elif 'project-only' not in args:
    S.render.filepath=str(root/(shot+'_'+str(width)+'.png'))
    bpy.ops.render.render(write_still=True)
