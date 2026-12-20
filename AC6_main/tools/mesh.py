"""Export the same F-16 mesh as GLB.
Run from the mod directory with Python and lupa.lua51.
"""
from collections import defaultdict
from pathlib import Path
import json, struct, sys, math
from lupa.lua51 import LuaRuntime

lua=LuaRuntime(unpack_returned_tuples=True)
lua.execute("""
AC6Draw={w=1920,h=1080,cx=960,airspace=function() return false end,
    retain=function() end, sprite=function() end, tri=function() end}
function Colour(...) return {...} end
dofile("scripts/f16.lua")
dofile("scripts/airframe.lua")
dofile("scripts/flight.lua")
""")
g=lua.globals()
mesh=g.AC6Mesh
faces=[mesh.faces[i] for i in range(1,len(mesh.faces)+1)]

def export(dest):
    binary=bytearray()
    views,accessors,nodes,models,materials=[],[],[],[],[]
    def floats(values,n):
        start=len(binary)
        for v in values:
            binary.extend(struct.pack('<'+'f'*n,*v))
        views.append(dict(buffer=0,byteOffset=start,byteLength=len(binary)-start))
        accessors.append(dict(bufferView=len(views)-1,componentType=5126,count=len(values),
            type={1:'SCALAR',3:'VEC3',4:'VEC4'}[n],min=list(map(min,zip(*values))),max=list(map(max,zip(*values)))))
        return len(accessors)-1
    for i in range(1,len(mesh.paint)+1):
        rgb=[(mesh.paint[i][j]/255)**2.2 for j in (1,2,3)]
        materials.append(dict(doubleSided=True,pbrMetallicRoughness=dict(baseColorFactor=rgb+[1],
            metallicFactor=.69 if i in (5,8) else .21,roughnessFactor=.18 if i==7 else .57)))
    by_part=defaultdict(lambda:defaultdict(list))
    for f in faces:
        by_part[f[1].joint.name][f[4]].append(f)
    channels,samplers=[],[]
    times=floats([(x,) for x in (0,.8,1.6,2.4,3.2,4,4.8,5.6,6.4)],1)
    for name,groups in by_part.items():
        joint=mesh.parts[name]
        primitives=[]
        for material,group in groups.items():
            coords,normals=[],[]
            for f in group:
                for i in (1,2,3):
                    v=f[i]
                    coords.append((v.x-joint.x,v.y-joint.y,v.z-joint.z))
                    normals.append((f[5],f[6],f[7]))
            primitives.append(dict(attributes=dict(POSITION=floats(coords,3),NORMAL=floats(normals,3)),material=material-1))
        nodes.append(dict(name=name,mesh=len(models),translation=[joint.x,joint.y,joint.z]))
        models.append(dict(name=name,primitives=primitives))
        if not joint.axis: continue
        rot=[0.0]*9
        axis=(1,0,0)
        if name=='Rudder':
            q=math.atan(.71/2.07)
            axis=(0,math.cos(q),-math.sin(q))
            rot[5],rot[6]=.44,-.44
        elif name.startswith('Brake'):
            rot[7]=.98*int(name.split('_')[1])
        else:
            sign=-1 if '-' in name else 1
            angle=.35 if name.startswith('Flaperon') else .205
            rot[3],rot[4]=angle*sign,-angle*sign
            if name.startswith('Stabilator'): rot[1],rot[2]=.36,-.36
            else: rot[7]=-.1
        output=floats([tuple(v*math.sin(a/2) for v in axis)+(math.cos(a/2),) for a in rot],4)
        channels.append(dict(sampler=len(samplers),target=dict(node=len(nodes)-1,path='rotation')))
        samplers.append(dict(input=times,output=output,interpolation='LINEAR'))
    doc=dict(asset=dict(version="2.0",generator="Island Flight / F16C"),scene=0,
        scenes=[dict(nodes=list(range(len(nodes))))],nodes=nodes,meshes=models,materials=materials,
        animations=[dict(name="Surface check",channels=channels,samplers=samplers)],
        buffers=[dict(byteLength=len(binary))],bufferViews=views,accessors=accessors)
    meta=json.dumps(doc,separators=(',',':')).encode()
    meta+=b' '*(-len(meta)%4)
    data=struct.pack('<4sII',b'glTF',2,28+len(meta)+len(binary))
    data+=struct.pack('<I4s',len(meta),b'JSON')+meta+struct.pack('<I4s',len(binary),b'BIN\x00')+binary
    Path(dest).write_bytes(data)
    print(dest,len(data),'bytes',len(nodes),'parts',len(channels),'animated')
if __name__=='__main__':
    export(sys.argv[1] if len(sys.argv)>1 else "F16C.glb")
