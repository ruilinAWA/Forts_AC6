"""Check Mission 02 placement and ESM against the 09-28-18 tactical map."""
import os
from pathlib import Path
import sys

base = Path("tools/check.py").read_text().split("tex={}")[0]
if "--release" in sys.argv:
    os.chdir("../.build/AC6_main")
exec(base)
lua.execute("""
local V,G,W,D,C=AC6Vitoze,AC6Brillante,AC6Weapons,AC6Draw,AC6Camera
local p={score=0,remainingTicks=144000}
V.reset(p)
W.reset(p)
W.configureDifficulty(p,2)
local s=p.weapons
assert(s.solo and s.wingman==62 and #s.friends==62 and #s.stations==12 and #s.targets==8)
local ref={{356,487},{309,427},{193,373},{190,292},{261,265},{171,177},{299,191},
           {0,35},{148,48},{313,75},{436,49},{216,-9}}
local abs=math.abs
local fall=1000
for i=1,s.wingman-1 do
    local o=s.friends[i]
    assert(o.kind=='base' and o.id==i and o.brillante)
    assert(V.isLand(o.x,o.z) and V.clearance(o.x,o.z)>0,i)
    assert(abs(V.height(o.x,o.z)-o.floor)<.0001,i)
    local h=1500*(1-V.shot(o.x,1500,o.z,0,-1500,0))-.12
    assert(abs(h-o.floor)<.01,i)
    for j=1,i-1 do
        local u=s.friends[j]
        assert((o.x-u.x)^2+(o.z-u.z)^2>100^2,i)
    end
    if i<=#ref then
        assert(o==s.stations[i] and o.model=="esm")
        -- Project back onto the recorded 516 px frame at 01:38.
        assert(abs(353+o.x/G.scale-ref[i][1])<.01)
        assert(abs(638-o.z/G.scale-ref[i][2])<.01)
        for j=0,71 do
            local a=j*math.pi/36
            local x,z=math.sin(a),math.cos(a)
            assert(abs(V.height(o.x+26*x,o.z+26*z)-o.floor)<.001,i)
            fall=math.min(fall,o.floor-V.height(o.x+180*x,o.z+180*z))
        end
        assert(G.hit(o,o.x,o.floor+38,o.z,0,-38,0,0,1)<.4)
    else
        assert(o.model=='tank' or o.model=='gun' or o.model=='sam')
        assert(o.k^2+o.m^2<=.12^2)
        for a=-1,1 do
            for b=-1,1 do
                if o.pad then
                    local ground=V.height(o.x+a*3.25,o.z+b*5.5)
                    assert(o.foot<ground and ground<o.pad,i)
                else
                    local ground=V.height(o.x+a*2.15,o.z+b*4.3)
                    assert(abs(ground-o.floor-o.k*a*2.15-o.m*b*4.3)<.125,i)
                end
            end
        end
        assert(G.hit(o,o.x,o.y,o.z,0,0,1,0,1)==0)
    end
end
assert(fall>15,fall)
local tower=s.stations[1]
local baseline=math.sqrt(tower.x^2+(tower.z-AC6Airfield.finish)^2)
assert(abs(baseline-12192)<.01 and W.hudDistance(baseline)==40000)
assert(W.hudDistance(math.sqrt(tower.x^2+tower.z^2))==47610)
assert(abs(258+tower.x/G.scale-261)<.01 and abs(258-tower.z/G.scale-107)<.01)
assert(abs(258-V.overview.x*516/V.overview.span-280)<.01)
assert(abs(258+V.overview.z*516/V.overview.span-406)<.01)
for _,dy in ipairs({40,20}) do
    V.reset(p)
    p.runway,p.speed,p.x,p.y,p.z=nil,340,tower.x,tower.floor+dy,tower.z
    assert(V.step(p,{},1/120)==(dy==20))
end
assert(G.level(s,tower.x+G.radius-.01,tower.z)==1 and G.level(s,tower.x+G.radius+.01,tower.z)==0)
tower.health=0
assert(G.level(s,G.point(360,500))==0)
tower.health=30

-- Run the actual indicator and radar paths at the runway, 01:04, 01:27,
-- 01:38 and 01:52. Verify both map ranges and the overview without fields.
V.reset(p)
p.runway,p.speed,p.y=nil,450,880
D.resize()
C.scene=V
C.reset()
for _,a in ipairs({{353,638,0},{284,430,1},{216,309,3},{258,258,2},{298,178,1}}) do
    p.x,p.z=G.point(a[1],a[2])
    for mode=1,3 do
        s.radar=mode
        W.step(p,{},V)
        assert(s.esm==a[3],a[1])
        D.begin()
        local cam=C.view(p,3)
        V.draw(cam,false,p)
        W.world(p,cam)
        D.airspace()
        C.hud(p,cam,3)
        W.hud(p,cam)
        AC6Radar.hud(p,cam.alert,cam.scopeLevel,1/60)
        D.finish()
        for level=1,3 do
            assert((active("hud_w_esm_lv"..level)~=nil)==(level==a[3]),level)
        end
        if mode==2 then assert(active("hud_r_esm_bracket")) end
        if mode==3 then
            assert(active("bay/vitoze/overview") and not active("hud_r_esm_bracket") and not active("hud_r_esm"))
        end
    end
end
-- Centre one real station on the inset and sample its two wavefronts.
-- Previous (solid + sweep) coverage failed both growth and fading.
do
    local tower=s.stations[2]
    local all,hp=s.stations,tower.health
    s.stations={tower}
    p.x,p.z,s.radar=tower.x,tower.z,2
    local function rings(tick)
        s.tick=tick
        D.begin()
        AC6Radar.hud(p,false,3,1/60)
        D.finish()
        local layers={}
        for _,o in pairs(controls) do
            if o.show and o.file=="./media/hud_r_esm.png" then
                layers[#layers+1]={o.size.x,o.color[4]}
            end
        end
        table.sort(layers,function(a,b) return a[1]<b[1] end)
        return layers
    end
    local one,two,repeatFrame=rings(60),rings(180),rings(366)
    assert(#one==2 and #two==2 and #repeatFrame==2)
    for i=1,2 do
        assert(one[i][1]<two[i][1] and one[i][2]>two[i][2])
        assert(one[i][1]==repeatFrame[i][1] and one[i][2]==repeatFrame[i][2])
        if i>1 then assert(one[i-1][2]>one[i][2]) end
    end
    local before,after=rings(288),rings(324)
    assert(after[1][1]<before[1][1] and after[2][1]>before[1][1])
    tower.health=0
    assert(#rings(128)==0)
    tower.health=hp
    s.stations=all
end
print('ESM waves grow, fade, overlap and vanish with their transmitter')
-- Sample the actual separation and heading integrator at 120 Hz.
-- Leave the coverage area immediately after release to catch resampling.
for _,sample in ipairs({{353,638,0},{284,430,1},{258,258,2},{216,309,3}}) do
    for mode=1,2 do
        V.reset(p)
        W.reset(p)
        W.configureDifficulty(p,2)
        local s,lv=p.weapons,sample[3]
        p.x,p.z=G.point(sample[1],sample[2])
        p.runway,p.y,p.speed=nil,4500,340
        s.raid,s.targets,s.mode=nil,{},mode
        local g=s.racks[mode].profile
        local baseStraight,baseFull,baseTurn,baseLateral=g.ramp,g.full,g.turn,g.lateral
        W.step(p,{launch=mode,tap=true},V)
        local a,bullet=s.shots[1],s.shots[2]
        assert(s.esm==lv and a.esm==lv and a.kind==mode and a.age==0)
        assert(bullet.kind==0 and not bullet.profile and bullet.esm==0)
        local straight=mode==1 and 0 or 60-12*lv
        assert(a.straight==straight and a.fullTurn==straight+(mode==1 and 120 or 180))
        assert(a.lifetime==W.lifeTicks[mode] and a.top==W.playerTop)
        a.target={x=p.x+14000,y=p.y,z=p.z,kind='air',health=3}
        p.x,p.z=G.point(353,638)
        for i=1,a.fullTurn+1 do
            local x,y,z=a.fx,a.fy,a.fz
            W.step(p,{},V)
            assert(s.esm==0 and a.esm==lv and a.age==i)
            assert(a.lit==(i>=g.ignite))
            if i<=straight then
                assert(a.authority==0 and a.fx==x and a.fy==y and a.fz==z)
            elseif i==straight+1 or i==a.fullTurn then
                local fraction=math.min(1,(i-straight)/(baseFull-baseStraight))
                local limit=math.min(baseTurn,baseLateral/a.speed)*(1+lv*.15)*fraction/120
                local delta=math.acos(math.min(1,x*a.fx+y*a.fy+z*a.fz))
                assert(math.abs(delta-limit)<1e-8,delta)
            end
        end
        assert(g.ramp==baseStraight and g.full==baseFull and g.turn==baseTurn and g.lateral==baseLateral)
    end
end
print('ESM 0-3 release, straight segment, measured MSSL/XMA4 turn and unassisted guns passed')
-- Cross the outside edge of station 1 between two actual XMA4 releases.
V.reset(p)
W.reset(p)
W.configureDifficulty(p,2)
do
    local s=p.weapons
    local tower=s.stations[1]
    p.x,p.z=tower.x+G.radius-.1,tower.z
    p.runway,p.y,p.speed=nil,4500,340
    s.raid,s.targets,s.mode=nil,{},2
    for i=1,2 do
        s.targets[i]={x=p.x+i*20,z=p.z+3000,y=p.y,kind='air',health=4}
    end
    for i=1,60 do W.step(p,{},V) end
    W.step(p,{launch=2},V)
    assert(#s.queue==1 and #s.shots==1 and s.shots[1].esm==1)
    p.x=p.x+.2
    for i=1,s.racks[2].profile.interval do W.step(p,{},V) end
    assert(#s.shots==2 and s.shots[1].straight==48 and s.shots[2].straight==60)
end
-- Verify a real strike rather than a timer. One survivor is enough.
-- With both attackers intercepted the transmitter must remain online.
for loss=0,3 do
    V.reset(p)
    W.reset(p)
    s=p.weapons
    local site=s.stations[1]
    p.x,p.z=G.point(360,500)
    p.y,p.speed,p.runway=2400,390,nil
    if loss%2==1 then W.damage(p,s.targets[7],10,"player",false,1) end
    if loss>=2 then W.damage(p,s.targets[8],10,"player",false,1) end
    local points=p.score
    local launched,impact=false,nil
    for tick=1,24*120 do
        W.step(p,{},V)
        if #s.airMissiles>0 then
            launched=true
            assert(not p.incoming)
        end
        if not impact and site.health==0 then
            assert(launched and not site.visible and #s.effects>0)
            impact=tick
        end
        assert(s.esm==(impact and 0 or 1))
    end
    if loss==3 then assert(not launched and not impact)
    else assert(impact and impact>21*120 and impact<=22*120) end
    assert(s.remaining==10 and p.score==points and p.damage==0)
end
p.practice=true
W.reset(p)
assert(#p.weapons.friends==0 and not p.weapons.stations)
print("Brillante: 61 sites, 12 level summits, 864 bearings, minimum 180 m drop",fall)
print("40,000 ft (12,192 m) baseline, hills, ESM 0-3, radar and four strike/interception cases passed")
""")
