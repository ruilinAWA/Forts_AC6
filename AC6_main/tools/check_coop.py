"""Run from AC6. Independent Lua states linked by a simulated Forts event bus."""
from pathlib import Path
import os,sys
base=Path('tools/check.py').read_text().split('tex={}')[0]
if '--release' in sys.argv:
    os.chdir(Path('../.build/AC6_main').resolve())
    base=base.replace("'./media/'","path..'/media/'")
    base=base.replace("path='.'","path='mods/AC6_main'").replace(
        'if s:sub(1,5)=="mods/" then', '''
    if s:sub(1,14)=="mods/AC6_main/" then return raw(s:sub(15)) end
    if s:sub(1,16)=="mods/3858208257/" then
        return raw("../../AC6_music/"..s:sub(17))
    end
    if s:sub(1,5)=="mods/" then''')
def client(i,team,rate):
 env={}
 exec(base,env)
 L=env['lua']
 g=env['g']
 g.id=i
 g.team=team
 g.hz=rate
 L.execute("""
 data={}
 function GetGameMode() return "Multiplayer" end
 function GetLocalClientIndex() return id end
 function GetLocalTeamId() return team end
 function GetClientTeamId(i) return i==2 and 102 or i<=1 and 101 or -3 end
 outbound={}
 function SendScriptEvent(name,params,file,self)
   assert(name=="AC6FlightInput" and self and file=="mods/"..path:match("([^/]+)$").."/script.lua")
   table.insert(outbound,params)
 end
 function digest()
   local r=data.ac6Flight
   local w=r.world
   local out={w.tick,w.wave,w.remaining,r.score,#w.targets,#w.enemyMissiles}
   local function add(n) out[#out+1]=string.format("%.12g",n) end
   for i=0,31 do
     local p=r.pilots[i]
     if p then
       local s=p.weapons
       for _,v in ipairs({i,p.x,p.y,p.z,p.fx,p.fy,p.fz,p.speed,p.score,p.sortie,p.remainingTicks,s.mode,
         s.selected and s.selected.id or 0,s.tick,s.gunAmmo,s.mountMask,s.charge,#s.shots,#s.salvo,s.racks[1].ammo,s.racks[2].ammo}) do add(v) end
       for _,a in ipairs(s.shots) do add(a.x) add(a.y) add(a.z) add(a.age) end
       for _,o in ipairs(s.targets) do assert(o.health==w.targets[o.id].health) end
     end
   end
   for _,o in ipairs(w.targets) do add(o.x) add(o.y) add(o.z) add(o.health) end
   for _,o in ipairs(w.friends) do add(o.x) add(o.z) add(o.health or 0) end
   return table.concat(out,",")
 end
 screenW=team==102 and 1920 or 1280
 screenH=team==102 and 1080 or 720
 Load(true) run(2,1/hz)
 """)
 return env

# Two clients on one fort, a third on the other side. Do not let their
# different resolutions, cameras and draw frequencies influence Update.
peers=[client(0,101,60),client(1,101,29),client(2,102,90)]
G=[e["g"] for e in peers]
traffic=[]
def deliver():
    for g in G:
        while len(g.outbound):
            msg=g.table.remove(g.outbound,1)
            traffic.append(msg)
            args=list(map(int,msg.split(',')))
            for receiver in G: receiver.AC6FlightInput(*args)
def same():
    assert len({g.digest() for g in G})==1
def step(i):
    deliver()
    for g in G:
        g.Update(i)
        n=(i*g.hz)//25-((i-1)*g.hz)//25
        g.run(n,1/g.hz)
    same()
def key(i,k,down=None):
    if down is None: key(i,k,True);key(i,k,False)
    else: assert G[i].OnKey(k,down)
def all_lua(src):
    for e in peers: e['lua'].execute(src)
    same()
step(1)
assert G[0].active("hud_r_lead") and G[1].active("hud_r_wing") and G[2].active("hud_r_wing")
for i in range(2,26): step(i)
r=G[0].data.ac6Flight
assert r.world.tick==120 and r.pilots[0].x!=r.pilots[1].x and r.pilots[2].x!=r.pilots[1].x
key(0,"shift",True)
key(1,"v");key(1,"r");key(1,"2")
key(2,"a",True);key(2,"c",True);key(2,"j",True)
key(0,"space")
key(2,"mouse left",True)
for i in range(26,51):
    if i==40: key(1,"space")
    if i==44: key(2,"x")
    step(i)
assert G[1].active("cockpit") and G[2].active("hud_orbit") and G[0].active("hud_simple")
assert r.pilots[0].speed>r.pilots[1].speed
assert r.pilots[0].weapons.racks[1].ammo==98 and r.pilots[1].weapons.racks[2].ammo<=39
assert r.pilots[2].weapons.gunAmmo==796 and r.pilots[0].weapons.gunAmmo==800
assert r.pilots[1].weapons.mode==2 and r.pilots[2].weapons.mode==1
key(2,"mouse left",False);key(2,"a",False);key(0,"shift",False)
for i in range(51,251): step(i)
assert r.score>0
old=r.pilots[0].sortie
all_lua("data.ac6Flight.pilots[1].x=52000")
step(251)
assert r.pilots[1].sortie==2 and r.pilots[0].sortie==old
assert r.pilots[1].score==r.score
print("3 clients, 2 native sides, 1 shared fort, independent views/inputs, real hits and solo respawn OK",r.score)
all_lua("""
local r=data.ac6Flight local b=r.world
local a=r.pilots[0] local wing=r.pilots[1]
local id
for i,v in ipairs(b.targets) do if v.required and v.health==4 then id=i break end end
assert(id)
local score=r.score
assert(not AC6Coop.damage(r,a,id,3))
assert(b.targets[id].health==1 and wing.weapons.targets[id].health==1)
assert(AC6Coop.damage(r,wing,id,1))
assert(not AC6Coop.damage(r,a,id,3) and r.score==score+200)
assert(a.weapons.feed[1].ally and not wing.weapons.feed[1].ally)
for wave,last in ipairs({48,52,56}) do
    for i=1,last do
        if b.targets[i].required then AC6Coop.damage(r,r.pilots[i%3],i,10) end
    end
    if wave<3 then assert(b.wave==wave and b.remaining==4 and #b.targets==last+4) end
end
for i=0,2 do
    local p=r.pilots[i]
    assert(p.weapons.awaitingRetreat and p.score==r.score and p.weapons.remaining==0)
end
local q=wing.serial
AC6FlightInput(1,q,0,1,1,1,0)
AC6FlightInput(1,q+1,100000,2,1,1,0)
AC6FlightInput(-1,3,0,1,1,0,0)
assert(wing.serial==q and not r.pilots[-1])
""")
print("Shared damage, single award, both waves, invalid packets and final state OK")
for i in range(252,385):
    G[2].outbound=peers[2]['lua'].table()
    step(i)
assert not r.pilots[2] and r.pilots[0] and r.pilots[1]
for g in G:
    g.OnRestart()
    assert g.data.ac6Flight.score==0 and g.data.ac6Flight.world.tick==0
    g.OnExit()
    assert not g.locked
observer=client(3,-3,45)['g']
assert not observer.locked and not len(observer.outbound)
print("Disconnect, restart and spectator checks passed",len(traffic),"input events")
