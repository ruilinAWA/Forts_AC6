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
   local out={w.tick,w.wave,w.remaining,r.score,#w.targets,#w.enemyMissiles,#w.airMissiles,w.charge,
       w.support and w.support.mode or "-",w.signal and w.signal.mode or "-"}
   assert(not w.wingman and #w.friends==((w.finale and w.finale.exitLeft) and 12 or 140))
   local function add(n) out[#out+1]=string.format("%.12g",n) end
   for i=0,31 do
     local p=r.pilots[i]
     if p then
       local s=p.weapons
       for _,v in ipairs({i,p.x,p.y,p.z,p.fx,p.fy,p.fz,p.speed,p.score,p.sortie,p.damage,p.remainingTicks,s.mode,
         s.selected and s.selected.id or 0,s.tick,s.gunAmmo,s.mountMask,s.charge,s.operation,#s.shots,#s.salvo,s.racks[1].ammo,s.racks[2].ammo}) do add(v) end
       for _,a in ipairs(s.shots) do add(a.x) add(a.y) add(a.z) add(a.age) end
       for _,o in ipairs(s.targets) do
         assert(o.health==w.targets[o.id].health)
         if o.stealthBit then add(o.lastSeen or -1) end
       end
     end
   end
   for _,o in ipairs(w.targets) do add(o.x) add(o.y) add(o.z) add(o.health) end
   for _,o in ipairs(w.friends) do
     assert(o.role~="wing")
     add(o.x) add(o.y) add(o.z) add(o.health or 0)
   end
   for _,a in ipairs(w.airMissiles) do add(a.x) add(a.y) add(a.z) add(a.target or -1) add(a.age or 0) add(a.speed or 0) end
   if w.finale then
     local f=w.finale
     add(f.time) add(f.round or 0) add(f.burstTick or 0)
     add(f.westLimit or 0) add(f.northLimit or 0) add(f.returnX or 0) add(f.exitLeft or 0) add(f.endTick or 0)
     for _,zone in ipairs(f.zones) do
       for _,a in ipairs(zone.shots) do
         add(a.seed) add(a.at) add(a.x) add(a.y) add(a.z)
       end
     end
   end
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
all_lua("""
local b=data.ac6Flight
local p=b.pilots[2]
b.world.airMissiles[1]={x=p.x+600,y=p.y,z=p.z,dx=-1,dy=0,dz=0,player=true,target=2,sortie=p.sortie}
run(3,1/hz)
""")
assert G[2].active('hud_alert_warning') and not any(g.active('hud_alert_warning') for g in G[:2])
all_lua('data.ac6Flight.world.airMissiles[1]=nil run(3,1/hz)')
assert not any(g.active('hud_alert_warning') for g in G)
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
assert G[1].active("cockpit") and G[2].AC6Camera.external and G[0].active("hud_simple")
assert not G[2].active("hud_orbit") and G[2].active("hud_w_mssl")
assert r.pilots[0].speed>r.pilots[1].speed
assert r.pilots[0].weapons.racks[1].ammo==98 and r.pilots[1].weapons.racks[2].ammo<=39
assert all(r.pilots[i].weapons.unlimited and r.pilots[i].weapons.gunAmmo==800 for i in range(3))
assert r.pilots[1].weapons.mode==2 and r.pilots[2].weapons.mode==1
key(2,"mouse left",False);key(2,"a",False);key(0,"shift",False)
for i in range(51,251): step(i)
assert r.score>0
old=r.pilots[0].sortie
all_lua("data.ac6Flight.pilots[1].x=52000")
step(251)
assert r.pilots[1].sortie==2 and r.pilots[0].sortie==old
assert r.pilots[1].score==r.score
assert G[1].AC6Crash.active and G[1].active('crash/failed')
assert G[1].AC6Crash.eventData.x==52000 and G[1].AC6Crash.eventData.x!=r.pilots[1].x
assert not G[0].AC6Crash.active and not G[2].AC6Crash.active
print("3 clients, 2 native sides, 1 shared fort, independent views/inputs, real hits and solo respawn OK",r.score)
all_lua("""
local r=data.ac6Flight local b=r.world
local a=r.pilots[0] local wing=r.pilots[1]
local id
for i,v in ipairs(b.targets) do if v.required and v.health==4 then id=i break end end
assert(id)
local score=r.score
local prior=AC6Finale.results(b,0).own
local previous=AC6Finale.results(b,1).types[2]
assert(not AC6Coop.damage(r,a,id,3,nil,1))
assert(b.targets[id].health==1 and wing.weapons.targets[id].health==1)
assert(AC6Coop.damage(r,wing,id,1,nil,2))
assert(not AC6Coop.damage(r,a,id,3) and r.score==score+200)
assert(AC6Finale.results(b,0).own==prior and AC6Finale.results(b,1).types[2]==previous+1)
local spectator=AC6Finale.results(b,31)
assert(spectator.own==0 and not next(spectator.tally) and spectator.team==b.summary.total)
assert(a.weapons.feed[1].ally and not wing.weapons.feed[1].ally)
local initial=#b.targets
for wave,last in ipairs({initial,initial+4,initial+8}) do
    for i=1,last do
        if b.targets[i].required then AC6Coop.damage(r,r.pilots[i%3],i,10,nil,i%3) end
    end
    if wave<3 then assert(not r.checkpoint and b.wave==wave and b.remaining==4 and #b.targets==last+4) end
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
assert not G[1].AC6Crash.active and G[1].active("hud_r_wing")
assert not r.pilots[2] and r.pilots[0] and r.pilots[1]
assert r.checkpoint[0] and r.checkpoint[1]
key(0,'enter')
step(385)
assert G[0].AC6Menu.page=='pause' and r.pilots[0].inMenu
x,wing=r.pilots[0].x,r.pilots[1].remainingTicks
step(386)
assert r.pilots[0].x==x and r.pilots[1].remainingTicks<wing
key(0,'down')
key(0,'enter')
step(387)
assert not r.pilots[0].inMenu and r.pilots[0].sortie==old+1
assert abs(r.pilots[0].x-r.checkpoint[0].x)<50
assert r.world.wave==2 and r.world.remaining==0 and r.world.awaitingRetreat
print("Personal pause and restore kept the other pilots and shared world running")
before=r.score
all_lua("""
local r=data.ac6Flight
local s=r.world
local t=s.targets[10]
for id=0,1 do r.pilots[id].weapons.targets[t.id].health=1 end
t.health=1
local p=r.pilots[1]
p.damage=96
s.airMissiles={
    {ally=true,source=1,target=t.id,x=t.x+22,y=t.y,z=t.z,ox=t.x+322,oy=t.y,oz=t.z,
        dx=-1,dy=0,dz=0,speed=600,travel=300},
    {player=true,source=18,target=1,sortie=p.sortie,x=p.x+9,y=p.y,z=p.z,ox=p.x+509,oy=p.y,oz=p.z,
        dx=-1,dy=0,dz=0,speed=900,travel=500}
}
""")
wing_sortie=r.pilots[1].sortie
step(388)
assert r.score==before+200 and r.pilots[0].weapons.feed[1].ally
assert r.pilots[1].sortie==wing_sortie+1 and r.pilots[1].damage==0
assert r.pilots[0].sortie==old+1 and r.world.targets[10].health==0
print("Friendly AI kill credited once and lethal hostile shot rejoined only the intended human")
key(0,"right arrow")
key(0,"up")
step(389)
assert r.pilots[0].weapons.operation==1 and r.pilots[1].weapons.operation==0
assert r.world.signal.mode=='attack' and r.world.signal.owner==0
before=r.world.charge
assert before>0
key(0,"down",True)
for i in range(390,421): step(i)
assert r.world.support.mode=='cover' and r.world.support.owner==0
assert r.world.charge==before-1
key(0,"down",False)
step(421)
for i in range(2): assert r.pilots[i].weapons.charge==r.world.charge
assert r.pilots[0].command==0
key(0,"enter")
step(422)
key(0,"down")
key(0,"enter")
step(423)
assert r.pilots[0].weapons.charge==before-1
print("Shared support charge, pilot-local operation ID and human wing commands passed")
all_lua('data.ac6Flight.world.finale.time=959')
step(424)
assert all(g.AC6Debrief.phase=="film" for g in G)
frozen=r.world.tick
key(1,"enter")
step(425)
assert r.world.tick==frozen and r.world.finale.phase=="film"
key(0,"enter")
step(426)
assert r.world.finale.phase=="nimbus" and len(r.world.finale.zones)==1
assert len(r.world.finale.zones[1].shots)==6
all_lua("data.ac6Flight.world.finale.time=1799")
step(427)
assert len(r.world.finale.zones)==2
for n in [1,2]:
    all_lua(f"local f=data.ac6Flight.world.finale f.time=f.zones[{n}].at-1")
    step(427+n)
    assert r.world.finale.burstTick==r.world.finale.zones[n].at
all_lua("data.ac6Flight.world.finale.time=7199")
step(430)
assert r.world.interceptor=="strigon"
deliver()
all_lua("""
local r=data.ac6Flight
local n=#r.world.targets-7
assert(r.world.targets[n].stealthBit==1)
local a,b=r.pilots[0],r.pilots[1]
local o=r.world.targets[n]
o.x,o.y,o.z=a.x+900,a.y,a.z
AC6FlightInput(0,a.serial+1,0,1,0,0,0,0,1)
AC6FlightInput(1,b.serial+1,0,1,0,0,0,0,0)
""")
all_lua("data.ac6Flight.world.finale.time=12239")
step(431)
all_lua("""
local r=data.ac6Flight
local n=#r.world.targets-7
assert(r.pilots[0].weapons.targets[n].lastSeen)
assert(not r.pilots[1].weapons.targets[n].lastSeen)
""")
assert r.world.finale.phase=="escape" and r.pilots[1].remainingTicks==r.pilots[0].remainingTicks
assert r.world.finale.westLimit==G[0].AC6Region.bounds.west-4800
assert r.world.finale.returnX==G[0].AC6Region.bounds.west-500
assert r.world.finale.northLimit==G[0].AC6Region.bounds.north+4800
step(432)
all_lua("data.ac6Flight.pilots[0].x=AC6Finale.west-5 data.ac6Flight.pilots[1].damage=23")
step(433)
assert all(not g.AC6Debrief.phase and g.data.ac6Flight.world.finale.phase=="egress" for g in G)
all_lua("""
local r=data.ac6Flight
assert(#r.world.targets==0 and #r.world.airMissiles==0 and #r.world.friends==12)
for i,p in pairs(r.pilots) do
    assert(#p.weapons.targets==0 and #p.weapons.salvo==0 and not p.weapons.selected)
    assert(#p.weapons.friends==12)
    for j,o in ipairs(p.weapons.friends) do
        assert(o.id==j and o.kind=='air' and o.model==r.world.friends[j].model)
    end
end
""")
# Pilot 1 is still on the respawn screen. Both airborne pilots can fire
# during the fly-out and all three peers agree on the result.
before=r.pilots[0].weapons.racks[1].ammo
key(0,"1")
key(0,"mouse right")
key(1,"mouse left")
key(2,"mouse left")
step(434)
assert r.pilots[0].weapons.racks[1].ammo==before-1
assert r.pilots[1].rejoin>r.world.tick and r.pilots[1].weapons.gun==0
assert r.pilots[2].weapons.gun>0
all_lua("data.ac6Flight.world.finale.exitLeft=5")
for i in range(435,438): step(i)
for i in range(3):
    assert G[i].AC6Debrief.phase=="report"
    if i==1: assert G[i].AC6Debrief.damage==23
    assert G[i].AC6Debrief.f.wing is None
    own=r.world.summary.pilots[i]
    assert G[i].AC6Debrief.stats.own==(own.own if own else 0)
    stats=G[i].AC6Debrief.stats
    assert sum(row.n for row in stats.tally.values())==stats.own
    assert stats.points==stats.own*200 and stats.own+stats.team==r.world.summary.total
    if i==0:
        key(i,"mouse left")
        assert G[i].AC6Debrief.line==1 and G[1].AC6Debrief.line==0
        key(i,"space")
        assert G[i].AC6Debrief.done
    key(i,"enter")
deliver()
assert not r.world.finale and not r.checkpoint and r.score==0
print("M01: lead skip, shared strikes, controlled exit and independent results passed")
for g in G:
    g.OnRestart()
    assert g.data.ac6Flight.score==0 and g.data.ac6Flight.world.tick==0
    g.OnExit()
    assert not g.locked
observer=client(3,-3,45)['g']
assert not observer.locked and not len(observer.outbound)
print("Disconnect, restart and spectator checks passed",len(traffic),"input events")
