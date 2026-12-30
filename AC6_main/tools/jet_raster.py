"""Depth raster for hinged chase layers shared by all aircraft."""
from math import ceil, floor
from PIL import Image
import numpy as np

H=1440
S=2

def project(f,distance):
    return [((f[i].sx-1280)*S,(f[i].sy-H*.733)*S,1/(distance+f[i].d)) for i in (1,2,3)]

def draw(group,body=None,distance=17.6):
    polys=[(project(f,distance),f) for f in group]
    x0,y0=[floor(min(v[k] for pts,f in polys for v in pts)/S)-2 for k in (0,1)]
    right,bottom=[ceil(max(v[k] for pts,f in polys for v in pts)/S)+2 for k in (0,1)]
    w,h=right-x0,bottom-y0
    rgba=np.zeros((h*S,w*S,4),dtype=np.uint8)
    depth=np.zeros((h*S,w*S),dtype=np.float32)
    if body:
        bx,by,z=body
        dx,dy=(x0-bx)*S,(y0-by)*S
        x,y=max(-dx,0),max(-dy,0)
        r,b=min(w*S,z.shape[1]-dx),min(h*S,z.shape[0]-dy)
        if r>x and b>y:
            depth[y:b,x:r]=z[dy+y:dy+b,dx+x:dx+r]
    for pts,f in polys:
        (ax,ay,az),(bx,by,bz),(cx,cy,cz)=pts
        det=(bx-ax)*(cy-ay)-(by-ay)*(cx-ax)
        if not f.color or abs(det)<.0001 or (det<0 and not f[8]): continue
        x,y=floor(min(ax,bx,cx)),floor(min(ay,by,cy))
        r,b=ceil(max(ax,bx,cx)),ceil(max(ay,by,cy))
        region=np.s_[y-y0*S:b-y0*S,x-x0*S:r-x0*S]
        u=np.arange(x,r,dtype=np.float32)[None,:]+(.5-ax)
        v=np.arange(y,b,dtype=np.float32)[:,None]+(.5-ay)
        j=(u*(cy-ay)-v*(cx-ax))/det
        k=(v*(bx-ax)-u*(by-ay))/det
        z=az+j*(bz-az)+k*(cz-az)
        mask=(j>=-.0001)&(k>=-.0001)&(j+k<=1.0001)&(z>=depth[region])
        depth[region][mask]=z[mask]
        rgba[region][mask]=tuple(f.color[i] for i in range(1,5))
    im=Image.fromarray(rgba).resize((w,h),Image.Resampling.LANCZOS)
    return im,(x0,y0,depth)
