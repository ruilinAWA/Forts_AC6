"""Compare the cost of projecting several F-16 meshes through the mod's Lua draw path.
Run in AC6 with python tools/profile_hangar.py --blend PATH_TO_F16-hangar.blend.
No game process, stream, native UI rasterization, detailed lighting, or shadow passes.
"""
from pathlib import Path
import argparse
import json
from statistics import median
import subprocess
import sys
import tempfile
from time import perf_counter

def export():
    import bpy
    graph=bpy.context.evaluated_depsgraph_get()
    groups=[]
    for ob in bpy.context.scene.objects:
        if ob.type not in ('MESH','CURVE'):continue
        src=ob.evaluated_get(graph)
        mesh=src.to_mesh()
        try:
            mesh.calc_loop_triangles()
            material=mesh.materials[0] if mesh.materials else None
            color=[int(255*max(0,min(x,1))**(1/2.2)) for x in material.diffuse_color[:3]] if material else [160]*3
            points=[list(src.matrix_world @ v.co) for v in mesh.vertices]
            groups.append([ob.name,color,points,[list(f.vertices) for f in mesh.loop_triangles]])
        finally:
            src.to_mesh_clear()
    Path(sys.argv[-1]).write_text(json.dumps(groups,separators=(',',':')),encoding='utf8')

def load_model(args):
    if args.mesh:return json.loads(args.mesh.read_text(encoding='utf8'))
    with tempfile.TemporaryDirectory() as folder:
        data=Path(folder)/'scene.json'
        subprocess.run([str(args.blender),'-b','--disable-autoexec','-t','2',str(args.blend),
                        '--python-exit-code','18','--python',__file__,'--','--extract',str(data)],check=True)
        return json.loads(data.read_text(encoding='utf8'))

# Each pass uses the same camera, area cutoff, material fills, depth sort,
# clipping and real AC6Draw.tri. Near-plane intersections are omitted to
# keep this a conservative estimate. This is an offline load test only.
PROJECT=r"""
local D,M=AC6Draw,AC6Mesh
local floor,cos,sin,min,max=math.floor,math.cos,math.sin,math.min,math.max
local function reset()
    -- Drop the previous mock's whole control tree in O(1). Recursively
    -- looking up each leaf in a flat mock table would cost O(n^2).
    controls={}
    D.destroy()
    screenW,screenH=1920,1080
    D.create()
end
local function make(x,y,z,ia,ib,ic,mat,two,colors)
    local u,v,d,order={},{},{},{}
    local nverts,nfaces=#x,#ia
    -- Cache one sort key per visible triangle, as in airframe.lua.
    local keys={}
    local function compare(a,b)
        local x,y=keys[a],keys[b]
        return x>y or (x==y and a<b)
    end
    local function draw(az,el,dist)
        local sa,ca,sb,cb=sin(az),cos(az),sin(el),cos(el)
        calls=0
        D.begin()
        for i=1,nverts do
            local x0,y0,h=x[i],y[i],z[i]-1.73
            local depth=ca*y0-sa*x0
            local r=dist+cb*depth-sb*h
            d[i]=r
            if r>.15 then
                local k=1640/r
                u[i]=983+(ca*x0+sa*y0)*k
                v[i]=488-(cb*h+sb*depth)*k
            end
        end
        local count=0
        for i=1,nfaces do
            local a,b,c=ia[i],ib[i],ic[i]
            if d[a]>.15 and d[b]>.15 and d[c]>.15 then
                local au,av,bu,bv,cu,cv=u[a],v[a],u[b],v[b],u[c],v[c]
                local area=(bu-au)*(cv-av)-(bv-av)*(cu-au)
                if (area<-.6 or (two[i] and area>.6))
                    and max(au,bu,cu)>=0 and min(au,bu,cu)<1920
                    and max(av,bv,cv)>=0 and min(av,bv,cv)<1080 then
                    keys[i]=d[a]+d[b]+d[c]
                    count=count+1
                    order[count]=i
                end
            end
        end
        for i=#order,count+1,-1 do order[i]=nil end
        table.sort(order,compare)
        for i=1,count do
            local k=order[i]
            local a,b,c=ia[k],ib[k],ic[k]
            D.tri(floor(u[a]+.5),floor(v[a]+.5),floor(u[b]+.5),floor(v[b]+.5),
                  floor(u[c]+.5),floor(v[c]+.5),-61,colors[mat[k]])
        end
        return D.finish(),calls,count
    end
    reset()
    return draw,nverts,nfaces
end
function flight(detail)
    local vertices=detail and M.points or M.orbitPoints
    local faces=detail and M.faces or M.orbitFaces
    local x,y,z,a,b,c,m,t={},{},{},{},{},{},{},{}
    for i,p in ipairs(vertices) do x[i],y[i],z[i]=p.x,-p.z,p.y+2.02 end
    for i,f in ipairs(faces) do
        a[i],b[i],c[i],m[i],t[i]=f[1].id,f[2].id,f[3].id,f[4],f[8]
    end
    return make(x,y,z,a,b,c,m,t,M.paint)
end
function hangar(x,y,z,a,b,c,m,colors)
    return make(x,y,z,a,b,c,m,{},colors)
end
"""

def detailed(lua,groups,aircraft_only):
    from itertools import chain
    points,faces,materials,colors=[],[],[],[]
    for name,color,vertices,triangles in groups:
        if aircraft_only and not name.startswith(('F16','GM','028')):continue
        start=len(points)+1
        colors.append(lua.table_from(color+[255]))
        materials.extend([len(colors)]*len(triangles))
        points.extend(vertices)
        faces.extend((a+start,b+start,c+start) for a,b,c in triangles)
    data=[lua.table_from(col) for col in chain(zip(*points),zip(*faces))]
    return lua.globals().hangar(*data,lua.table_from(materials),lua.table_from(colors))

def profile(name,model,steps):
    from math import radians, sin
    draw,nvertices,ntriangles=model
    measurements=[]
    # Eight bearings. Warm each view before applying 30 deg/s of mouse movement
    # at 60 Hz, varying elevation and range across the sampled views.
    for sector in range(8):
        a=radians(sector*45+4)
        b=radians(13+7*sin(a))
        d=20.9+1.5*sin(2*a)
        draw(a,b,d)
        for i in range(steps):
            a+=radians(.5)
            start=perf_counter()
            slots,writes,submitted=draw(a,b,d)
            elapsed=(perf_counter()-start)*1000
            measurements.append((elapsed,slots,writes,submitted))
    ms,slots,writes,submitted=zip(*measurements)
    print(f'{name:23} {ntriangles:7} input | {median(submitted):6.0f} submitted | '
          f'{median(slots):6.0f} slots | {median(writes):7.0f} writes | '
          f'{median(ms):7.2f} ms median | {sorted(ms)[int(len(ms)*.95)]:7.2f} ms p95',flush=True)
    if not (nvertices>0 and min(slots)>0):raise ValueError(f'Empty view {name}')

def main():
    cli=argparse.ArgumentParser()
    source=cli.add_mutually_exclusive_group()
    source.add_argument('--mesh',type=Path,help='reuse the offline geometry JSON')
    source.add_argument('--blend',type=Path,help='evaluate the full scene in Blender')
    cli.add_argument('--blender',type=Path,default=Path('../../../../Blender/blender.exe'))
    cli.add_argument('--steps',type=int,default=6)
    args=cli.parse_args()
    if args.steps<1:cli.error('positive number of steps required')
    env={}
    exec(Path('tools/check.py').read_text(encoding='utf8').split('tex={}')[0],env)
    lua=env['lua']
    lua.execute(PROJECT)
    print('1920x1080, Lua 5.1, mocked controls. No GPU, engine calls, lighting or video decode.')
    for detail in (False,True):
        profile('Flight source' if detail else 'Free-look low mesh',
                lua.globals().flight(detail),args.steps)
    if args.mesh or args.blend:
        groups=load_model(args)
        for aircraft in (True,False):
            profile('Detailed aircraft' if aircraft else 'Aircraft + hangar',
                    detailed(lua,groups,aircraft),args.steps)

if __name__=='__main__':
    if '--extract' in sys.argv:export()
    else:main()
