"""Count actual sprite submissions for a double salvo under the same camera."""
from pathlib import Path
import os, sys

base=Path('tools/check.py').read_text().split("snap('launch')")[0]
if '--release' in sys.argv:
    os.chdir('../.build/AC6_main')
exec(base)
g.snapshot=snap
peak,avg=lua.execute("""
local p={}
AC6Bay.reset(p)
AC6Weapons.reset(p)
local s=p.weapons
local D,F=AC6Draw,AC6Finale
s.friends,s.targets,s.remaining,s.wave,s.awaitingRetreat={},{},0,2,true
s.finale={phase='film'}
F.afterFilm(s)
local f=s.finale
f.time=1799
F.step(s,p)
assert(#f.zones==2)
local a,b=f.zones[1],f.zones[2]
local c={x=(a.x+b.x)/2,y=(a.y+b.y)/2,z=(a.z+b.z)/2-3400,fx=0,fy=0,fz=1,
    rx=1,ry=0,rz=0,ux=0,uy=1,uz=0}
local peak,total,n=0,0,0
local submit=D.sprite
local calls=0
D.sprite=function(...) calls=calls+1 return submit(...) end
for t=-180,780,6 do
    f.time=a.at+t
    D.begin()
    submit(1,0,0,D.w,D.h,0,Colour(103,144,180,255))
    calls=0
    AC6Weapons.world(p,c)
    D.finish()
    if t==168 or t==384 or t==-18 then snapshot('barrage'..t) end
    total,n,peak=total+calls,n+1,math.max(peak,calls)
end
D.sprite=submit
return peak,total/n
""")
print(f'Double salvo, 161 frames, peak {peak} sprites, mean {avg:.1f}')
assert peak<155 and avg<85
