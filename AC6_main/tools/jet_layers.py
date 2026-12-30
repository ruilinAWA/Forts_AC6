"""Build depth-masked chase layers for the two M04 aircraft from their Lua meshes."""
from pathlib import Path
from PIL import Image,ImageDraw
from jet_raster import H,draw
from mesh import lua,g

lua.execute("""
dofile("scripts/aircraft.lua")
dofile("scripts/gear.lua")
AC6Draw.w,AC6Draw.h,AC6Draw.cx=2560,1440,1280
local p={}
function deflect(plane,kind,side,a)
    AC6Flight.reset(p)
    p.weapons={plane=plane}
    local cfg=AC6Flight.types[plane]
    if kind=="rudder" then p.yaw=-a*cfg.yawRate/.44
    elseif kind=="stab" then
        p.pitch=math.max(-1,math.min(1,a/.36))*cfg.pitchRate
        p.roll=(a-p.pitch*.36/cfg.pitchRate)*cfg.rollRate/(.205*side)
    elseif kind=="flap" then p.roll=side*a*cfg.rollRate/.35
    elseif kind=="brake" then p.throttle=-a/.98 end
    AC6Draw.projectJet(p,{mix=0,ca=1,sa=0,cb=1,sb=0})
end
function assemble(plane,code)
    AC6Airframes[plane]=AC6Airframes.build(plane,true,code)
    deflect(plane,"",0,0)
    return AC6Airframes[plane]
end
""")

def gear_frames(mesh,dest):
    """Use the same down-lock and retraction path as the orbit model."""
    gear=g.AC6Gear
    width=mesh.gearWidth
    for j in range(33):
        gear.pose(j/32,mesh)
        im=Image.new('RGBA',(width*4,220*4))
        pen=ImageDraw.Draw(im)
        def project(v):
            k=H/(mesh.range+v.z)
            return ((width/2+1.44*v.x*k)*4,(-24-(1.44*v.y+.172*v.z)*k)*4)
        for face in sorted(gear.faces.values(),key=lambda f:-sum(f[i].z for i in (1,2,3))):
            pen.polygon([project(face[i]) for i in (1,2,3)],tuple(gear.paint[face.tone][i] for i in (1,2,3)))
        im.resize((width,220),Image.Resampling.LANCZOS).save(dest/f'gear{j}.png')

def emit(plane,default,alternates):
    m=g.assemble(plane,default)
    dest=Path('media')/m.folder
    dest.mkdir(exist_ok=True)
    faces=list(m.faces.values())
    static,body=draw([f for f in faces if not f[1].joint.axis and not f.mount],distance=m.range)
    pen=ImageDraw.Draw(static)
    for v,col in [(m.beacon,'#fff7cc'),(m.lights[-1],'#ff4a33'),(m.lights[1],'#4dffe2')]:
        x,y=v.sx-1280-body[0],v.sy-H*.733-body[1]
        pen.ellipse((x-3,y-3,x+3,y+3),fill=col)
    static.save(dest/'body.png')
    gear_frames(m,dest)
    lines=['  [%d]={'%plane]
    if m.burner:
        lines+=['    burner={%.4f,%.4f,%.4f},'%(m.burner.sx-1280,m.burner.sy-H*.733,m.burner.scale)]
    lines+=['    layers={','      {"body",0,0,0,%d,%d,%d,%d},'%(*body[:2],*static.size)]
    def stores(polys,code='store',first=1):
        for slot in range(first,7):
            name=code+str(slot)
            im,(x,y,_)=draw([f for f in polys if f.mount==slot],body,m.range)
            assert im.getbbox(), name
            im.save(dest/(name+'.png'))
            k='' if first==1 else f'[{slot}]='
            lines.append(f'      {k}{{"{name}",0,0,0,{x},{y},{im.width},{im.height},mount={slot}}},')
    stores(faces)
    def hinge(key,part,kind,side,low,high,count=32):
        group=[f for f in faces if f[1].joint.name.startswith(part)]
        frames=[]
        for i in range(count+1):
            g.deflect(plane,kind,side,low+(high-low)*i/count)
            frame,(x,y,_)=draw(group,body,m.range)
            frames.append((frame,x,y))
        assert any(im.getbbox() for im,_,_ in frames),key
        x0=min(x for im,x,y in frames)
        y0=min(y for im,x,y in frames)
        w=max(x+im.width for im,x,y in frames)-x0
        h=max(y+im.height for im,x,y in frames)-y0
        for i,(im,x,y) in enumerate(frames):
            canvas=Image.new("RGBA",(w,h))
            canvas.paste(im,(x-x0,y-y0))
            canvas.save(dest/(key+str(i)+'.png'))
        lines.append('      {"%s",%s,%s,%d,%d,%d,%d,%d,"%s"},'%(key,low,high,count,x0,y0,w,h,part))
    for s,label in [(-1,"l"),(1,"r")]:
        hinge("flap"+label,"Flaperon"+str(s),"flap",s,-.45,.35)
        hinge("brake"+label,"Brake"+str(s),"brake",s,0,.98,24)
        hinge("stab"+label,"Stabilator"+str(s),"stab",s,-.57,.57,40)
        if plane==3: hinge("rudder"+label,"Rudder"+str(s),"rudder",s,-.44,.44)
    if plane==2: hinge("rudder","Rudder","rudder",0,-.44,.44)
    lines+=['    },','    alt={']
    for code in alternates:
        lines.append('     '+code+'={')
        mesh=g.assemble(plane,code)
        stores(list(mesh.faces.values()),code.lower(),3 if code=='RCL' else 5)
        lines.append('     },')
    lines+=['    },','  },']
    print(dest, static.size,len(faces),'faces')
    return lines

if __name__=='__main__':
    lines=['-- Baked by tools/jet_layers.py in a 1440px-high viewport.','AC6JetLayers={']
    lines+=emit(2,'XMA4',('GPB','SFFS','LASM'))
    lines+=emit(3,'XAGM',('RCL','FAEB'))
    Path('scripts/jet_layers.lua').write_text('\n'.join(lines+['}','']),encoding='ascii')
