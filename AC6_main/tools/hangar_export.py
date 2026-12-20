"""Export the mod's own airframe stations and hardpoints for the hangar renderer.
Run from the AC6 development tree with the same Python environment as mesh.py.
"""
import json
from pathlib import Path
import sys
from mesh import mesh, faces

def export(destination):
    parts = []
    for f in faces:
        if f.mount or f.section in ('','canopy','intake','nozzle'):
            continue
        vertices=[[f[j].x,-f[j].z,f[j].y] for j in (1,2,3)]
        parts.append([f.section, f[4], vertices])
    def stations(section,segments,n):
        base=min(f[j].id for f in faces if f.section==section for j in (1,2,3))
        rings=[]
        for i in range(n):
            first=base+i*segments
            v=mesh.points[first]
            import math
            high=max(mesh.points[first+j].y for j in range(segments))
            low=min(mesh.points[first+j].y for j in range(segments))
            scale=math.sin(2*math.pi*round(segments/4)/segments)
            rings.append([v.z,v.y,v.x,(high-v.y)/scale,(v.y-low)/scale])
        return rings
    data=dict(surfaces=parts,hull=stations('',12,10),canopy=stations('canopy',10,8),
              intake=stations('intake',10,6),mounts=[dict(mesh.mounts[i].items()) for i in range(1,7)])
    assert len(parts)>300 and data['hull'][0][0]==-6.38 and len(data['mounts'])==6
    destination.mkdir(exist_ok=True,parents=True)
    (destination/'geometry.json').write_text(json.dumps(data),encoding='utf8')
    print('Exported',len(parts),'airframe triangles, 24 profile stations and 6 hardpoints')

if __name__=='__main__':
    export(Path(sys.argv[1]))
