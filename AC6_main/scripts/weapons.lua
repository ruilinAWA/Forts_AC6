-- Local arcade weapons. All positions belong to the flight scene, never
-- to Forts devices or the player's (possibly orbiting) camera.
local D=AC6Draw
local W={gunCapacity=800,ranges={2500,8000},rangeFeet={},
    gunAirRadius=22,gunGroundRadius=15,gunSplashRadius=90}
-- Simulation ticks from separation, including ejection and ignition delay.
-- Range gates acquisition only. No launch point or distance budget in flight.
W.lifeTicks={[0]=180,10*120,15*120}
W.aiLifeTicks=8*120
W.reloadTicks={4*120,8*120}
W.playerTop,W.enemyAirTop,W.allyTop=1500,1200,970
W.enemyTop=1500 -- ground strikes and Nimbus
local rangeSquared={}
local tolerance=1e-8 -- metres, for round-off at the inclusive limit
for kind=1,2 do
    local r=W.ranges[kind]
    W.rangeFeet[kind]=r*AC6Flight.feetPerMetre
    rangeSquared[kind]=(r+tolerance)^2
end
-- Round outward so that a contact beyond an integer boundary reads above it.
function W.hudDistance(metres)
    return math.ceil((metres-tolerance)*AC6Flight.feetPerMetre)
end
local min,max,sqrt,floor=math.min,math.max,math.sqrt,math.floor
local function round(x) return floor(x+.5) end
local function tex(n) return D.texture("hud_w_"..n) end
local banner={tex("wpn1"),tex("wpn2")}
local panel={tex("mssl"),tex("xma4")}
local esmPanel={tex("esm_mssl"),tex("esm_xma4")}
local esmText,esmLevels=tex("esm"),{tex("esm_lv1"),tex("esm_lv2"),tex("esm_lv3")}
D.warningSkin(esmPanel[1])
D.warningSkin(esmPanel[2])
local ready,empty,drone,lock=tex("ready"),tex("empty"),tex("drone"),tex("lock")
local missileArt={ready=ready,empty=empty}
local spark,blast,hit,kill=tex("spark"),tex("blast"),tex("hit"),tex("kill")
local special,tgt,primary=tex("special"),tex("tgt"),tex("primary")
local secondary,friend,allyAir=tex("secondary"),tex("friend"),tex("friendly_air")
local shamrock,wingBox=tex("garuda2"),tex("wingman")
local windhover,assigned=tex("windhover"),tex("assigned")
local ground,groundLock,blocked=tex("ground"),tex("ground_lock"),tex("blocked")
local seekerDiamond,seekerCross,nextLabel=tex("seeker_diamond"),tex("seeker_cross"),tex("next")
local groundSP,gpbLock=tex("ground_sp"),tex("gpb_lock")
local callsigns={windhover={windhover,144}}
for _,tag in ipairs({{"warlock",106},{"quox",64},{"steel",190},{"yellow",190},{"avalanche",134},
    {"snake",134},{"saker",78},{"blizzard",120}}) do
    callsigns[tag[1]]={tex(tag[1]),tag[2]}
end
W.callsigns=callsigns
local radarLabel=tex("radar")
local modelLabels,labelWidths={},{}
for _,entry in ipairs({{"b52",60},{"mir",134},{"uh9",60},{"f14",73},{"f18",100},{"rafale",112},
    {"ac130",86},{"ah64",74},{"f4e",60},{"f16",73},{"su33",76},{"c17",60},{"abn",114},{"ifv",48},
    {"tank",60},{"launcher",114},{"aaa",86},{"howitzer",114},{"sam",48},{"tent",60},
    {"apc",48},{"tower",156},{"sub",164},{"container",128},{"storage",100},{"vehicle",100},
    {"watch",156},{"gate",60},{"pillbox",100},{"armory",87},{"barracks",113},{"antenna",100},{"water",140},{"bridge",87},{"train",140},{"gunpost",126},{"radar4",73},{"tunnel",87},{"radome",87},{"flak",114}}) do
    modelLabels[entry[1]],labelWidths[entry[1]]=tex(entry[1]),entry[2]
end
local noticeTicks=3*120
local rays={}
for i=0,23 do rays[i]=tex("ray"..i) end
local white=Colour(255,255,255,255)
local mint=Colour(108,255,165,245)
local softMint=Colour(85,248,149,216)
local amber=Colour(255,181,68,255)
local hot=Colour(255,215,145,209)
local tracerRange=310
local sight=tex("gunsight")
for _,id in ipairs({sight,ready,empty,panel[1],panel[2],banner[1],banner[2],hit,kill}) do
    D.warningSkin(id)
end
local function gunSpeed(p) return p.speed*AC6Flight.speedScale+1080 end
local gunDamage=2
local normalRed=Colour(255,121,113,250)
local shades,dimShades={},{}
for i=0,16 do
    local g,b=80+round(158*i/16),61+round(174*i/16)
    shades[i],dimShades[i]=Colour(255,g,b,255),Colour(255,g,b,76)
end
function W.targetColor(o,dim)
    if not o.required then return normalRed end
    return (dim and dimShades or shades)[round(16*(1-o.health/o.maxHealth))]
end
local rollViews={[0]=drone}
for i=1,35 do rollViews[i]=tex("drone"..i) end
-- Each station group owns a profile. Replace it on edit so rounds already
-- in flight, other pilots, AI and checkpoint copies retain their own data.
local function rack(mode,slot,plane)
    local standard=mode==1
    local count=standard and 2 or 4
    local typeInfo=AC6HangarCatalog[plane or 1]
    local sp=not standard and typeInfo.weapons[slot or 1]
    local ammo=standard and typeInfo.missiles or sp.ammo
    local delay=W.reloadTicks[mode]
    local distance=W.rangeFeet[mode]
    local profile={
        lock=distance,lifetime=W.lifeTicks[mode],angle=W.lockAngles[standard and "MSSL" or "XMA4"],
        locktime=24,damage=standard and 3 or 4,radius=10,
        ignite=standard and 0 or 24,ramp=standard and 0 or 60,full=standard and 120 or 240,
        accel=standard and 320 or 300,thrust=240,turn=standard and .91 or .79,
        lateral=standard and 420 or 360,lead=W.lifeTicks[mode]/120,drop=standard and 0 or 7.2,
        speed=W.playerTop,boost=640,multiplier=1.35,salvo=standard and 1 or 4,interval=standard and 0 or 20,unlimited=0,
    }
    local code=standard and "MSSL" or sp.code
    profile.code=code
    if code=="UGB" or code=="GPB" or code=="SFFS" or code=="FAEB" then
        count,delay=code=="UGB" and 4 or 2,4*120
        profile.bomb=true
        profile.lock,profile.locktime=0,0
        profile.damage,profile.radius,profile.lifetime=6,297,120*120
        profile.drop,profile.salvo,profile.interval=3,1,0
        if code=="GPB" then
            delay=6*120
            profile.lock,profile.locktime=3800*AC6Flight.feetPerMetre,4
            profile.angle,profile.damage,profile.radius=115,16,110
        elseif code=="SFFS" then
            delay=12*120
            profile.damage,profile.radius=4,144
        elseif code=="FAEB" then
            delay=12*120
            profile.damage,profile.radius=5,2808 -- 80% of the previous 3,510 m blast
            profile.releaseRadius=585 -- preserve the wingman's original release window
        end
    elseif code=="RCL" then
        count,delay=1,4*120
        profile.damage,profile.radius,profile.lifetime=4,153,120*8
        profile.lock,profile.locktime=0,0
        profile.pods=plane==3 and 4 or 2
        profile.speed,profile.salvo,profile.interval=1200,profile.pods*6,24
    elseif code=="LASM" then
        count,delay=2,8*120
        profile.lock,profile.angle,profile.salvo,profile.interval=W.rangeFeet[2],95,1,0
        profile.damage,profile.radius,profile.blast=12,12,145
        profile.ignite,profile.ramp,profile.full=18,30,90
        profile.turn,profile.lateral=1.06,540
    elseif code=="XAGM" then
        profile.lock,profile.angle,profile.salvo=6000*AC6Flight.feetPerMetre,116,4
        profile.ignite,profile.ramp,profile.full=10,16,66
        profile.turn,profile.lateral=1.47,750
        profile.damage,profile.radius=5,9
    end
    profile.lock2=(profile.lock*AC6Flight.metresPerFoot+tolerance)^2
    profile.cone=math.cos(math.rad(profile.angle*.5))
    local r={code=code,ammo=ammo,capacity=ammo,delay=delay,baseDelay=delay,next=1,profile=profile,plane=plane or 1}
    for i=1,count do r[i]=0 end
    return r
end
-- Full nose-centred cone widths. QAAM is a capability only, never an F-16 rack.
W.lockAngles={MSSL=120,XMA4=100,QAAM=240}
local cone={}
for name,degrees in pairs(W.lockAngles) do cone[name]=math.cos(math.rad(degrees*.5)) end
local surface={LASM=true,GPB=true,SFFS=true,FAEB=true,UGB=true,XAGM=true}
local function accepts(code,isAir)
    if code=="MSSL" or code=="RCL" then return true end
    if surface[code] then return not isAir end
    return isAir
end
function W.inCone(name,forward,d2,isAir,threshold)
    return d2>0 and accepts(name,isAir) and forward>=sqrt(d2)*((threshold or cone[name] or cone.XMA4)-1e-9)
end
-- The four missile gauges advance left to right, but physical launches
-- alternate starboard/port, outboard pair first.
function W.station(r,i)
    if r.code=="MSSL" then return i end
    if r.code=="RCL" then return r.profile.pods==4 and AC6Flight.rippleOrder[1] or 5 end
    if r.code=="UGB" then return AC6Strike.bombMount[i] end
    return #r==2 and 4+i or AC6Flight.rippleOrder[i]
end
-- Racks are the single source for HUD icons, baked layers and orbit geometry.
local function syncMounts(s)
    local mask=0
    for i=3,6 do s.loaded[i]=false end
    for mode,r in ipairs(s.racks) do
        -- Ready and reloading stations each reserve one round. A dry
        -- station (-1) never counts down or becomes ready on its own.
        local left=r.ammo
        for j=0,#r-1 do
            local i=(r.next+j-1)%#r+1
            local slot=W.station(r,i)
            if left==0 then r[i]=-1 end
            if r[i]>=0 then left=left-1 end
            s.loaded[slot]=r[i]==0
            if s.loaded[slot] then mask=mask+2^(slot-1) end
        end
    end
    if s.racks[2].code=="RCL" then
        -- An empty launcher is still on the wing. One gauge serves the entire bank.
        local four=s.racks[2].profile.pods==4
        for i=3,6 do s.loaded[i]=four or i>=5 end
        mask=mask%4+(four and 60 or 48)
    end
    s.mountMask=mask
end
W.syncMounts=syncMounts
-- Fresh sortie only. Checkpoints restore the already scaled racks and timers.
local difficulty={
    {hit=24,unlimited=true,assist=true},
    {hit=24,unlimited=true},
    {hit=46},
    {hit=82,stock=90},
    {hit=100,stock=75,reload=1.25},
    {hit=24}, -- free flight
}
function W.antiAirDamage(s)
    -- Use the same difficulty ladder as missiles, rounded to HUD points.
    local normal=difficulty[2].hit
    return round(2*(s.missileDamage or normal)/normal)
end
local function scaleRack(r,rule)
    r.ammo=floor(r.capacity*(rule.stock or 100)/100)
    r.delay=r.baseDelay*(rule.reload or 1)
    return r
end
function W.configureDifficulty(p,level)
    local s,rule=p.weapons,difficulty[level]
    s.level,s.missileDamage,s.unlimited=level,rule.hit,rule.unlimited
    p.easyFlight=rule.assist
    local stock=rule.stock or 100
    s.gunAmmo=floor(W.gunCapacity*stock/100)
    for _,r in ipairs(s.racks) do scaleRack(r,rule) end
    syncMounts(s)
end
function W.stockRack(mode,level,slot,plane)
    return scaleRack(rack(mode,slot,plane),difficulty[level or 2])
end
-- A base visit services hardpoints, not the mission. Keep the target list,
-- score, HUD preferences, support meter and running objective state intact.
function W.service(p,slot)
    local s=p.weapons
    s.slot,s.reserve=slot,nil
    s.racks={W.stockRack(1,s.level,nil,s.plane),W.stockRack(2,s.level,slot,s.plane)}
    s.gunAmmo=floor(W.gunCapacity*(difficulty[s.level or 2].stock or 100)/100)
    s.gun,s.switchTicks,s.scan,s.cycles,s.notice=0,0,0,0,0
    s.burst,s.solution,s.selected,s.designate,s.manual=nil,nil,nil,nil,false
    s.camera,s.rerank=nil,false
    s.queue,s.salvo,s.candidates,s.shots,s.effects={},{},{},{},{}
    for _,o in ipairs(s.targets) do o.since,o.locked,o.secondary=nil,false,false end
    p.damage,p.incoming=0,nil
    syncMounts(s)
end
-- A cockpit weapon mode (MSSL/SP) is independent of the hangar slot.
-- Keep spent stores when revisiting a suspended sortie with another loadout.
function W.equip(s,slot,plane)
    plane=plane or s.plane or 1
    if s.network or not AC6Flight.types[plane] or not AC6HangarCatalog[plane].weapons[slot] then return end
    if slot==s.slot and plane==s.plane then return end
    s.reserve=s.reserve or {}
    s.reserve[s.slot]=s.racks[2]
    if plane~=s.plane then
        -- A suspended sortie may be resumed through the hangar. Never
        -- put a different type's remaining rounds on the new airframe.
        s.parked=s.parked or {}
        s.parked[s.plane or 1]={mssl=s.racks[1],sp=s.reserve}
        local old=s.parked[plane]
        s.parked[plane]=nil
        s.plane,s.aircraftCode=plane,AC6HangarCatalog[plane].code
        s.racks[1]=old and old.mssl or W.stockRack(1,s.level,nil,plane)
        s.reserve=old and old.sp or {}
    end
    s.racks[2]=s.reserve[slot] or W.stockRack(2,s.level,slot,plane)
    s.reserve[slot]=nil
    s.slot,s.scan,s.salvo,s.queue=slot,0,{},{}
    s.burst,s.solution=nil,nil
    for _,o in ipairs(s.targets) do o.since,o.locked,o.secondary=nil,false,false end
    syncMounts(s)
end
local function setup(p,previous,room,shared)
    p.damage,p.incoming=0,nil
    local slot=previous and previous.slot or 1
    local plane=previous and previous.plane or 1
    local s={mission=p.mission,mode=previous and previous.mode or 1,plane=plane,aircraftCode=AC6HangarCatalog[plane].code,
        slot=slot,racks={rack(1,nil,plane),rack(2,slot,plane)},
        loaded={},switchTicks=0,targets={},salvo={},candidates={},shots={},enemyMissiles={},spares={},effects={},gun=0,gunAmmo=W.gunCapacity,notice=0,
        radar=previous and previous.radar or 1,charge=previous and previous.charge or 0,
        feed=previous and previous.feed or {},friends={},airMissiles={},wing="standby",operation=0,
        scan=0,tick=0,remaining=0,objectives=0,queue={},cycles=0}
    if room then
        s.network=true
        s.launches={}
        s.tick=room.world.tick
    elseif p.mission==3 or p.mission==4 then
        s.solo=true
        if not p.practice then
            if p.mission==4 then AC6Fortress.deploy(s,p) else AC6SipliOps.deploy(s) end
            AC6CombatAI.addWingman(p,s)
        end
    elseif p.mission==2 then
        -- No M01 allies, sectors or support orders on the valley map.
        s.solo=true
        if not p.practice then
            AC6Brillante.deploy(s,AC6Vitoze)
            AC6VitozeRaid.deploy(s)
            AC6CombatAI.addWingman(p,s)
        end
    else
        AC6Mission.deploy(p,s,previous,shared)
    end
    s.awaitingRetreat=not s.solo and s.remaining==0
    p.weapons=s
    if not shared and not p.practice and not s.sipli then
        s.replay={frames={},shots={}}
        AC6Finale.positionSample(p)
    end
    local level=room and 2 or previous and previous.level
    if level then W.configureDifficulty(p,level) else syncMounts(s) end
end
function W.reset(p,room) setup(p,nil,room) end
function W.createWorld(p) setup(p,nil,nil,true) end
function W.respawn(p) setup(p,p.weapons) end

-- Buffer quick taps even if both key events arrive before a physics step.
function W.press(p,keys,name)
    local s=p.weapons
    if not s then return end
    if name=="tab" or name=="1" or name=="2" then
        local mode=name=="tab" and 3-s.mode or tonumber(name)
        if mode~=s.mode then
            s.mode,s.scan,s.switchTicks=mode,0,120
            s.rerank=mode==2 and not s.manual
            if not s.network and AC6Music then AC6Music.switchWeapon(mode) end
        end
    elseif name=="r" then
        s.radar=s.radar%3+1
    elseif name=="x" then
        s.cycles=s.cycles+1
        s.scan=0
    elseif name=="mouseleft" then keys.tap=true
    elseif name=="mouseright" or name=="space" then keys.launch=s.mode end
end

local function project(c,x,y,z)
    x,y,z=x-c.x,y-c.y,z-c.z
    local d=x*c.fx+y*c.fy+z*c.fz
    if d<1 then return end
    local k=D.focal/d
    return D.cx+(x*c.rx+y*c.ry+z*c.rz)*k,D.cy-(x*c.ux+y*c.uy+z*c.uz)*k,k
end
-- Only the M01 reinforcements carry a bit. Screen geometry is sampled
-- by the owning client, while terrain and expiry use simulation ticks.
function W.sightMask(s,c)
    if not c or not s.finale or not s.finale.strigonAt then return 0 end
    local mask=0
    for _,o in ipairs(s.targets) do
        if o.stealthBit and o.health>0 then
            local x,y=project(c,o.x,o.y,o.z)
            if x and x>=0 and x<=D.w and y>=0 and y<=D.h then mask=mask+o.stealthBit end
        end
    end
    return mask
end
W.trackTicks=600
local function trackContacts(s,p)
    if not s.finale or not s.finale.strigonAt then return end
    local mask=s.network and (s.sightMask or 0) or W.sightMask(s,s.camera or p)
    for _,o in ipairs(s.targets) do
        if o.stealthBit and o.health>0 then
            local inView=floor(mask/o.stealthBit)%2==1
            if inView and o.physical then o.lastSeen=s.tick end
            if inView~=o.inView or (o.lastSeen and s.tick-o.lastSeen==W.trackTicks) then s.scan=0 end
            o.inView=inView
        end
    end
end

-- The HUD optical centre is slightly above screen centre. X uses the
-- actual viewport centre and the last rendered camera, including free look.
local function closest(s,current,skipSeen)
    local best
    for _,o in ipairs(s.targets) do
        if o~=current and o.screenDist and (not skipSeen or not o.seen)
            and (not best or o.screenDist<best.screenDist) then best=o end
    end
    return best
end
local function nextTarget(s,selected,preview)
    local pick=closest(s,selected,true)
    if not pick then
        pick=closest(s,selected,false)
        if preview then return pick end
        if not pick then return selected end
        for _,o in ipairs(s.targets) do o.seen=false end
    end
    if preview then return pick end
    if selected then selected.seen=true end
    pick.seen=true
    return pick
end
local function compatible(o,mode,s)
    if mode~=2 then return true end
    local code=s and s.racks and s.racks[2].code
    return accepts(code,o.kind=="air")
end
function W.eligible(o,mode,s)
    return compatible(o,mode,s) and (not s or AC6Orders.inScope(s,o))
end
function W.filterOperation(s)
    -- The pause map updates before the next simulation tick. Release
    -- excluded locks now, including rounds waiting on a multi-shot rack.
    -- Missiles already in flight keep their original guidance.
    s.scan,s.cycles,s.designate,s.nextId=0,0,nil,nil
    if s.selected and (s.selected.health<=0 or not AC6Orders.inScope(s,s.selected)) then
        s.selected,s.manual=nil,false
    end
    for _,o in ipairs(s.targets) do
        o.seen,o.screenDist=nil,nil
        if o.health<=0 or not AC6Orders.inScope(s,o) then
            o.locked,o.secondary,o.ahead,o.inRange=false,false,false,false
            o.since,o.candidateTick,o.hx,o.hy=nil,nil,nil,nil
        end
    end
    for _,list in ipairs({s.candidates,s.salvo,s.queue}) do
        for i=#list,1,-1 do
            local t=list[i]
            if list==s.queue then t=t.target end
            if not t or t.health<=0 or not AC6Orders.inScope(s,t) then table.remove(list,i) end
        end
    end
end
-- The white seeker travels from the nose to the contact. Use the off-axis
-- angle, never a client camera or screen coordinate, for the flight timer.
-- A manual console locktime is fixed. GPB snaps its ring onto the designation.
local function seeking(s,p,o,g)
    if not o.since then
        o.since,o.seekTicks=s.tick,g.locktime
        if g.code~="GPB" and not g.fixedLock and g.locktime>0 then
            local x,y,z=o.x-p.x,o.y-p.y,o.z-p.z
            local forward=x*p.fx+y*p.fy+z*p.fz
            local offAxis=sqrt(max(0,x*x+y*y+z*z-forward*forward))/max(.001,forward)
            o.seekTicks=round(g.locktime*max(1/3,min(1.5,5*offAxis)))
        end
    end
    local left=(o.seekTicks or g.locktime)-(s.tick-o.since)
    if left<=0 then return true end
    s.scan=min(s.scan,left)
    return false
end
local function inWindow(g,o,forward,y,d2)
    if g.code=="RCL" or (g.bomb and (g.code~="GPB" or y>=0)) then return false end
    return W.inCone(g.code,forward,d2,o.kind=="air",g.cone)
end
-- Follow a crossing of the distance or cone limit on this physics tick,
-- without running a full terrain scan every tick.
local function crossed(s,p,r,o)
    local x,y,z=o.x-p.x,o.y-p.y,o.z-p.z
    local d2=x*x+y*y+z*z
    local g=r.profile
    local inside=o.physical and d2<=(g.lock2 or rangeSquared[s.mode]) and AC6Orders.inScope(s,o)
    return inside~=o.inRange or (inside and r.ammo>0 and
        o.ahead~=inWindow(g,o,x*p.fx+y*p.fy+z*p.fz,y,d2))
end
local function acquire(s,p,scene,mode)
    local list=s.salvo
    for i=#list,1,-1 do list[i]=nil end
    local r=s.racks[mode]
    local ammo,g=r.ammo,r.profile
    local range2=g.lock2 or rangeSquared[mode]
    local visible2=max(s.raid and AC6Brillante.wide^2 or 32000^2,range2)
    local selected=s.selected
    if selected and not W.eligible(selected,mode,s) then selected=nil end
    local choose=s.cycles>0 or not selected or selected.health<=0 or s.rerank or selected.stealthBit
    local order=s.candidates
    for i=#order,1,-1 do order[i]=nil end
    local best
    for _,o in ipairs(s.targets) do
        local x,y,z=o.x-p.x,o.y-p.y,o.z-p.z
        local forward=x*p.fx+y*p.fy+z*p.fz
        local d2=x*x+y*y+z*z
        -- Every deployed contact in display range has its own HUD marker.
        -- A ridge still hides the mesh and prevents seeker acquisition.
        o.visible=o.health>0 and not o.unmarked and d2<=visible2
        o.physical=o.visible and scene.shot(p.x,p.y,p.z,x,y,z)>=1
        if o.stealthBit then
            if o.inView and o.visible then o.lastSeen=s.tick end
            if not o.lastSeen or s.tick-o.lastSeen>=W.trackTicks then
                o.visible=false
                o.lastSeen,o.since,o.seen=nil,nil,nil
            end
        end
        o.locked,o.secondary=false,false
        o.inRange=o.visible and o.physical and d2<=range2 and AC6Orders.inScope(s,o)
        o.ahead=ammo>0 and o.inRange and inWindow(g,o,forward,y,d2)
        -- Cosine ranks the nose angle without mixing range or camera pose
        -- into the result. Keep at most four candidates, ties in mission order.
        if mode==2 and o.ahead then
            o.cosine=forward/sqrt(d2)
            local i=#order+1
            while i>1 and o.cosine>order[i-1].cosine+1e-10 do
                if i<=4 then order[i]=order[i-1] end
                i=i-1
            end
            if i<=4 then order[i]=o end
        end
        -- NEXT and X use exactly the same on-screen contacts. Only a
        -- selection change needs to recompute the automatic ranking.
        o.screenDist=nil
        if o.visible and W.eligible(o,mode,s) then
            if s.network and forward>0 then
                -- Automatic selection cannot depend on a client's resolution or camera.
                local u=(x*p.rx+y*p.ry+z*p.rz)/forward
                local v=(x*p.ux+y*p.uy+z*p.uz)/forward
                if math.abs(u)<=.93 and v>=-.557 and v<=.484 then
                    o.screenDist=u*u+(v+.03646)^2
                end
            elseif not s.network then
                local u,v=project(s.camera or p,o.x,o.y,o.z)
                if u and u>=0 and u<=D.w and v>=0 and v<=D.h then
                    o.screenDist=(u-D.w*.5)^2+(v-D.h*.5)^2
                end
            end
            if choose then
                o.rank=(o.ahead and 0 or o.inRange and 3 or 6)+1-forward/sqrt(max(1,d2))+(mode==1 and d2*1e-9 or 0)
                if not best or o.rank<best.rank then best=o end
            end
        end
    end
    -- Automatic acquisition favours a usable shot. Manual selection covers
    -- the entire visible HUD even before the chosen weapon is in range.
    if not selected or selected.health<=0 or (selected.stealthBit and not selected.lastSeen) then
        local nearest=closest(s,nil,false)
        selected=order[1] or (nearest and nearest.ahead and nearest or best)
        s.manual=false
    elseif s.rerank and order[1] then selected=order[1] end
    s.rerank=false
    for i=1,s.cycles do
        local pick=nextTarget(s,selected)
        if pick~=selected then s.manual=true end
        selected=pick
    end
    if s.designate then
        local target=s.targets[s.designate]
        if target and target.visible and W.eligible(target,mode,s) then selected=target s.manual=true end
        s.designate=nil
    end
    if selected~=s.selected or s.seekerMode~=mode then
        for _,o in ipairs(s.targets) do o.since=nil end
    end
    local preview=selected and nextTarget(s,selected,true)
    s.nextId=preview and preview.id
    s.selected,s.cycles,s.seekerMode,s.scan=selected,0,mode,8
    -- Multi-lock cursors start together. A secondary can never guide a
    -- weapon until the selected contact is locked.
    if selected and selected.ahead then
        if seeking(s,p,selected,g) then
            selected.locked=true
            list[1]=selected
        end
    elseif selected then selected.since=nil end
    local others=mode==2 and selected and selected.ahead and min(g.salvo-1,ammo-1) or 0
    for _,o in ipairs(order) do
        if o~=selected and others>0 then
            others=others-1
            o.candidateTick=s.tick
            if seeking(s,p,o,g) and list[1] then
                o.secondary=true
                list[#list+1]=o
            end
        end
    end
    for _,o in ipairs(s.targets) do
        if o~=selected and o.candidateTick~=s.tick then o.since=nil end
    end
end

-- Build thrust over the first two seconds of powered flight. A slower
-- departure gives the existing turn ramp time to take effect.
function W.motor(speed,top,accel,ticks,rampTicks)
    local throttle=rampTicks==0 and 1 or .22+.78*min(1,ticks/rampTicks)
    return min(top,speed+accel*throttle/120)
end
local function muzzle(p)
    local m=AC6Flight.aircraft(p).gunMount
    local x=m.twin and m.x*(p.weapons.gunSide or -1) or m.x
    return p.x+p.fx*m.z+p.rx*x+p.ux*m.y,
        p.y+p.fy*m.z+p.ry*x+p.uy*m.y,
        p.z+p.fz*m.z+p.rz*x+p.uz*m.y
end

-- Put the circle on the target to align the gun. Subtract the target's
-- motion from the projected shot, keeping the actual gun fixed to the nose.
local function gunsight(p,c,o,k)
    if not o.visible or (not p.weapons.unlimited and p.weapons.gunAmmo==0) then return end
    local x,y,z=o.x-p.x,o.y-p.y,o.z-p.z
    if x*x+y*y+z*z>=1000^2 or x*p.fx+y*p.fy+z*p.fz<=0 then return end
    local mx,my,mz=muzzle(p)
    local speed=gunSpeed(p)
    local t=0
    for i=1,5 do
        x,y,z=o.x-mx+o.vx*t,o.y-my+(o.vy or 0)*t,o.z-mz+o.vz*t
        t=sqrt(x*x+y*y+z*z)/speed
    end
    local d=t*speed
    local u,v=project(c,mx+p.fx*d-o.vx*t,my+p.fy*d-(o.vy or 0)*t,mz+p.fz*d-o.vz*t)
    if u and u>=0 and u<=D.w and v>=0 and v<=D.h then
        local size=round(80*k)
        D.sprite(c.alert and D.red[sight] or sight,round(u-size*.5),round(v-size*.5),size,size,-61,white)
    end
end

local function fire(s,p,kind,slot,target,wingProfile)
    local a=wingProfile and {} or table.remove(s.spares) or {}
    local g=wingProfile or kind~=0 and s.racks[kind].profile or nil
    a.profile,a.store,a.fragment,a.fuse=g,nil,nil,nil
    a.topPath=nil
    -- Sample at each rail release, including staggered XMA4 salvos.
    -- Recycled rounds, the shared rack profile and AI never share bonuses.
    a.esm=not wingProfile and g and s.esm or 0
    if kind==0 then
        a.x,a.y,a.z=muzzle(p)
    else
        local m=AC6Flight.mount(p,slot)
        a.x=p.x+p.fx*m.z+p.rx*m.x+p.ux*m.y
        a.y=p.y+p.fy*m.z+p.ry*m.x+p.uy*m.y
        a.z=p.z+p.fz*m.z+p.rz*m.x+p.uz*m.y
        a.rx,a.ry,a.rz=p.rx,p.ry,p.rz
        a.ux,a.uy,a.uz=p.ux,p.uy,p.uz
        a.lit,a.authority=g.ignite==0,0
        a.straight=round(g.ramp*(5-a.esm)/5)
        a.fullTurn=a.straight+(g.full-g.ramp)
        a.turnFactor=1+.15*a.esm
        a.trail=a.trail or {}
        a.samples=0
    end
    a.fx,a.fy,a.fz=p.fx,p.fy,p.fz
    local carrier=wingProfile and sqrt(p.vx*p.vx+p.vy*p.vy+p.vz*p.vz) or p.speed*AC6Flight.speedScale
    a.top=g and min(W.playerTop,g.speed>0 and g.speed or (carrier+g.boost)*g.multiplier) or gunSpeed(p)
    a.speed=g and min(a.top,carrier) or a.top
    a.lifetime=g and g.lifetime or W.lifeTicks[0]
    a.travel=0
    a.kind,a.target,a.age,a.born=kind,target,0,s.tick
    a.impact,a.prediction=nil,nil
    if g and (g.code=="XAGM" or g.code=="LASM") then
        a.topPath=AC6Strike.topPath(p)
    end
    if wingProfile then
        -- AI rounds use numeric handles, a blue radar trail and separate
        -- inventory. They never enter the player's replay or hit counter.
        a.ally,a.source,a.weapon,a.wingGuided=true,p.id,g.code,true
        s.airMissiles[#s.airMissiles+1]=a
        return
    end
    AC6Finale.shotStart(s,a)
    s.shots[#s.shots+1]=a
end
function W.wingMissile(s,o,id)
    local r=o.guidedRack
    if r and o.specialAmmo>0 then
        fire(s,o,2,W.station(r,r.next),id,r.profile)
        r.next=r.next%#r+1
        o.specialAmmo=o.specialAmmo-1
        r.ammo=o.specialAmmo
    end
end
local function release(p,s,mode,slot,target,scene)
    local r=s.racks[mode]
    if r.profile.bomb or r.code=="RCL" then
        AC6Strike.release(p,s,scene,r,slot,target)
    else
        fire(s,p,mode,W.station(r,slot),target)
    end
    s.lastLaunch,s.lastRack=s.tick,mode
    if s.network then s.launches[(mode-1)*2+slot]=s.tick
    elseif r.code~="RCL" then AC6Music.launch(mode,slot,r.code) end
    r.ammo,r.next=r.ammo-(r.profile.unlimited==1 and 0 or 1),slot%#r+1
    -- If the other stations have already claimed all stock, leave this one empty.
    r[slot]=(r.ammo>=#r or r.profile.unlimited==1) and r.delay or -1
    syncMounts(s)
    s.scan=0
end
local function launch(p,s,scene,mode)
    local r=s.racks[mode]
    if r.ammo==0 or (mode==2 and (#s.queue>0 or s.burst)) then return end
    acquire(s,p,scene,mode)
    local limit=mode==1 and 1 or min(r.ammo,max(1,#s.salvo))
    local start,n=r.next,0
    for j=0,#r-1 do
        local slot=(start+j-1)%#r+1
        if r[slot]==0 then
            n=n+1
            if n==1 or r.profile.interval==0 then
                release(p,s,mode,slot,s.salvo[n],scene)
            else
                -- Reserve all selected rails on the trigger frame. A cancelled
                -- release (e.g. a landed IFV) stays on its rail without a refund pass.
                s.queue[n-1]={due=s.tick+r.profile.interval*(n-1),slot=slot,target=s.salvo[n]}
            end
            if n==limit then break end
        end
    end
end
-- Estimate a moving contact's position at the end of the remaining flight.
-- The speed readout at separation is still the carrier's speed. Predict
-- distance using the game's rising throttle, then cruise at the rack cap.
local function flightDistance(a,g,t)
    if a.speed>=a.top then return a.top*t end
    local ramp=max(0,g.thrust-max(0,a.age-g.ignite))/120
    local accel=g.accel
    local distance=0
    local speed=a.speed
    if ramp>0 then
        local dt=min(t,ramp)
        local slope=.78*accel*120/g.thrust
        local start=accel-ramp*slope
        if speed+dt*(start+dt*slope*.5)>=a.top then
            dt=2*(a.top-speed)/(start+sqrt(start*start+2*slope*(a.top-speed)))
            return dt*(speed+dt*(start*.5+dt*slope/6))+a.top*(t-dt)
        end
        distance=dt*(speed+dt*(start*.5+dt*slope/6))
        speed=speed+dt*(start+dt*slope*.5)
        t=t-dt
    end
    local boost=accel>0 and min(t,(a.top-speed)/accel) or t
    return distance+boost*(speed+boost*accel*.5)+(t-boost)*a.top
end

local function predict(a,g,x,y,z,vx,vy,vz)
    local left,right=0,min(g.lead,(a.lifetime-a.age)/120)
    -- Reuse the previous estimate as a narrow bracket on later ticks.
    -- Fall back to the full interval on a sharp turn or a track change.
    local last=a.prediction
    if last then
        local l,r=max(0,last-.08),min(right,last+.06)
        if l<r and flightDistance(a,g,l)^2<(x+l*vx)^2+(y+l*vy)^2+(z+l*vz)^2
            and flightDistance(a,g,r)^2>=(x+r*vx)^2+(y+r*vy)^2+(z+r*vz)^2 then
            left,right=l,r
        end
    end
    for i=1,12 do
        if right-left<.004 then break end
        local t=(left+right)*.5
        local u,v,w=x+vx*t,y+vy*t,z+vz*t
        local d=flightDistance(a,g,t)
        if d*d>=u*u+v*v+w*w then right=t else left=t end
    end
    a.prediction=(left+right)*.5
    return a.prediction
end
local function guide(a,s)
    local g=a.profile
    a.lit=a.age>=g.ignite
    if a.age>g.ignite then a.speed=W.motor(a.speed,a.top,g.accel,a.age-g.ignite,g.thrust) end
    a.authority=a.age>=a.fullTurn and 1 or max(0,(a.age-a.straight)/(a.fullTurn-a.straight))
    local goal=a.target
    if a.wingGuided then goal=s.targets[goal] end
    -- Use the fired store's seeker, even after the pilot changes modes.
    if goal and not accepts(g.code,goal.kind=="air") then a.target=nil return end
    if a.authority==0 or not goal or goal.health<=0 then return end
    if a.topPath then
        local turn=a.authority*a.turnFactor*g.turn/120
        local dx,dy,dz=AC6Strike.topStep(a.topPath,a.x,a.y,a.z,
            goal.x,goal.y,goal.z,a.speed/120,turn)
        local step=sqrt(dx*dx+dy*dy+dz*dz)
        if step>.000001 then
            a.fx,a.fy,a.fz=dx/step,dy/step,dz/step
            return step
        end
        return
    end
    local x,y,z=goal.x-a.x,goal.y-a.y,goal.z-a.z
    local vx,vy,vz=goal.vx or 0,goal.vy or 0,goal.vz or 0
    if g.lead>0 and (vx~=0 or vy~=0 or vz~=0) then
        local lead=predict(a,g,x,y,z,vx,vy,vz)
        x,y,z=x+vx*lead,y+vy*lead,z+vz*lead
    end
    local d=sqrt(x*x+y*y+z*z)
    if d<1 then return end
    x,y,z=x/d,y/d,z/d
    local u,v,w=a.fx,a.fy,a.fz
    local dot=x*u+y*v+z*w
    local limit=a.authority*a.turnFactor*min(g.turn,g.lateral/a.speed)/120
    local c=math.cos(limit)
    if dot>=c then
        a.fx,a.fy,a.fz=x,y,z
        return
    end
    -- Rotate along the tangent, including the antiparallel case.
    x,y,z=x-dot*u,y-dot*v,z-dot*w
    local len=x*x+y*y+z*z
    if len<1e-12 then
        if math.abs(v)<.9 then x,y,z=-w,0,u else x,y,z=0,w,-v end
        len=x*x+y*y+z*z
    end
    local t=math.sin(limit)/sqrt(len)
    a.fx,a.fy,a.fz=u*c+x*t,v*c+y*t,w*c+z*t
end
-- Shared by player impacts and friendly hit events. An already eliminated
-- target (including one from an earlier sortie) can never pay out again.
function W.damage(p,victim,amount,source,shared,kind,blast)
    local s=p.weapons
    if not victim or s.targets[victim.id]~=victim or victim.health<=0 or amount<=0 then return false end
    if victim.barto and victim.reserve and source~="skip" then return false end
    if not blast and (s.raid or s.sipli) and source=="player" and (kind==1 or kind==2) then s.lastMissileHit=s.tick end
    local ally=source=="ally" or source=="wing"
    -- In Sipli, credit one COMBO when two player weapon classes hit the
    -- same victim. Friendly fire and debug removals never add a class.
    if s.sipli and source=="player" and kind~=nil then
        if victim.hitBy and victim.hitBy~=kind then victim.mixedHit=true end
        victim.hitBy=kind
    end
    victim.health=max(0,victim.health-amount)
    if victim.barto and source~="skip" and not s.finale then AC6Fortress.damageEvent(s,victim) end
    if victim.barto and AC6Radar.optics and source=="player" then
        -- A bomb can hit a whole battery in one tick. Keep the primary
        -- contact in the monitor instead of cycling through splash victims.
        local a=s.sipli
        local prior=s.targets[a.impactId]
        if victim==s.selected or not prior or not prior.impactAt or (prior.impactAt~=s.tick and
            (prior~=s.selected or s.tick-prior.impactAt>=72)) then
            a.impactId=victim.id
            victim.impactAt=s.tick
        end
    end
    if victim.health>0 then
        if s.raid and source=="player" and kind==0 then
            s.lastCannonHit,s.cannonVictim=s.tick,victim
        end
        if not ally and (s.notice==0 or s.message~=kill) then s.notice,s.message=noticeTicks,hit end
        return false
    end
    if victim.site then victim.site.fell=s.tick end
    if victim.barto and victim.kind=="ground" and source~="skip" then AC6Fortress.wreck(s,victim) end
    victim.locked,victim.secondary=false,false
    if victim==s.selected then
        for _,o in ipairs(s.targets) do o.secondary,o.since=false,nil end
        for i=#s.salvo,1,-1 do s.salvo[i]=nil end
    else
        for i=#s.salvo,1,-1 do
            if s.salvo[i]==victim then table.remove(s.salvo,i) break end
        end
    end
    s.scan=0
    -- A surviving escort can still be hit during the return calls. The
    -- score, objectives, sortie statistics and support stop at victory.
    if s.finale and s.finale.phase=="egress" then return true end
    if (victim.required or victim.nextWave) and not shared then
        s.remaining=s.remaining-1
        if s.sipli then AC6Operations(s).destroyed(s,victim,blast)
        elseif not s.raid and s.remaining==0 and not AC6Mission.nextWave(p,s) then s.awaitingRetreat=true end
    end
    -- A sandbox jump only releases the lock and advances the objective.
    if source=="skip" then return true end
    if not ally and not shared and AC6Menu then AC6Menu.stats[3]=AC6Menu.stats[3]+1 end
    local points=victim.points or s.raid and (victim.required and 800 or victim.model=="f4e" and 240 or 400) or 200
    if not shared then
        AC6Finale.kill(s,victim,ally,kind,points)
        AC6Gallery.kill(victim,source,kind,s.sipli and victim.mixedHit)
    end
    p.score=(p.score or 0)+points
    if not shared and (not s.solo or s.sipli) then AC6Orders.credit(s,victim,ally) end
    if #s.feed==4 then table.remove(s.feed) end
    table.insert(s.feed,1,{model=victim.model,ally=ally,weapon=kind,points=points,ttl=120*7})
    if not ally then s.notice,s.message=noticeTicks,kill end
    return true
end

-- Resolve a single impact, never an expiry. A direct contact keeps full
-- damage even though the projectile first touches the outside of its body.
-- Keep fractional health so several weak hits add up without rounding.
function W.splash(p,a,direct,scene,room)
    local s=p.weapons
    local gun=a.kind==0
    -- Air assistance widens the swept contact only. Hitting a formation
    -- still consumes one round on the first plane, without an air burst.
    if gun and direct and direct.kind=="air" then
        if room then return true,AC6Coop.damage(room,p,direct.id,gunDamage,nil,0) end
        return true,W.damage(p,direct,gunDamage,"player",false,0)
    end
    local radius=gun and W.gunSplashRadius or a.profile.blast or a.profile.radius
    local power=gun and gunDamage or a.profile.damage
    if power<=0 then return false,false end
    local radius2=radius*radius
    local hit,killed=false,false
    local cleared=s.sipli and s.sipli.cleared
    local source=a.ally and (a.source and a.source==s.wingman and "wing" or "ally") or "player"
    for i=1,#s.targets do
        local o=s.targets[i]
        if o.health>0 and not o.unmarked and (not gun or o.kind~="air") then
            local dx,dy,dz=o.x-a.x,o.y-a.y,o.z-a.z
            local d2=dx*dx+dy*dy+dz*dz
            if o==direct or d2<radius2 then
                local amount=power
                if o~=direct then
                    amount=power*(1-sqrt(d2)/radius)
                    if gun then
                        -- Trace from just outside the struck surface. A wall
                        -- must still shield targets behind the cannon hit.
                        local x,y,z=a.x-a.fx*.25,a.y-a.fy*.25+1,a.z-a.fz*.25
                        if scene.shot(x,y,z,o.x-x,o.y+1-y,o.z-z)<1 then amount=0 end
                    end
                end
                if amount>0 then
                    local dead
                    if room then dead=AC6Coop.damage(room,p,o.id,amount,nil,a.kind)
                    else dead=W.damage(p,o,amount,source,false,a.kind,true) end
                    hit,killed=true,killed or dead
                end
            end
        end
    end
    if s.sipli and s.sipli.cleared~=cleared then AC6SipliOps.withdraw(s) end
    return hit,killed
end

local function updateShot(a,s,p,scene,room)
    a.age=a.age+1
    if a.store then return AC6Strike.advance(a,s,p,scene,room) end
    local step=a.kind~=0 and guide(a,s) or a.speed/120
    local fx,fy,fz=a.fx,a.fy,a.fz
    if a.profile and not a.topPath and a.age<=a.profile.ignite and a.profile.drop>0 then
        -- Eject below the wing in the launch frame, including during rolls.
        local drop=a.profile.drop/120
        local span=sqrt(step*step+drop*drop)
        fx,fy,fz=(fx*step-a.ux*drop)/span,(fy*step-a.uy*drop)/span,(fz*step-a.uz*drop)/span
        step=span
    end
    local dx,dy,dz=fx*step,fy*step,fz*step
    local t
    if a.kind==0 then
        -- The map is static. Cast a straight shot once and reuse the
        -- impact tick, leaving only the moving targets to test per step.
        if not a.impact then
            local span=step*a.lifetime
            local fraction=scene.shot(a.x,a.y,a.z,fx*span,fy*span,fz*span)
            a.impact=fraction<1 and fraction*span or span+W.gunAirRadius
        end
        t=min(1,max(0,(a.impact-a.travel)/step))
    else
        t=scene.shot(a.x,a.y,a.z,dx,dy,dz)
    end
    local victim
    local gun=a.kind==0
    for _,o in ipairs(s.targets) do
        if o.health>0 and not o.unmarked then
            local radius=gun and (o.kind=="air" and W.gunAirRadius or W.gunGroundRadius) or a.profile.radius
            local x,y,z=o.x-a.x,o.y-a.y,o.z-a.z
            local along=x*fx+y*fy+z*fz
            if (gun or not surface[a.profile.code] or o.kind~="air") and along>=-radius and along<step*t+radius then
                local d2=x*x+y*y+z*z
                local gap=d2-along*along
                if gap<radius*radius and (along>=0 or d2<radius*radius) then
                    local q=max(0,(along-sqrt(radius*radius-gap))/step)
                    if q<t
                        and (not gun or (a.travel+along<a.impact and scene.shot(a.x,a.y,a.z,x,y,z)>=1)) then
                        victim,t=o,q
                    end
                end
            end
        end
    end
    a.travel=a.travel+t*step
    a.x,a.y,a.z=a.x+t*dx,a.y+t*dy,a.z+t*dz
    if t<1 then
        local size=gun and (victim and 30 or 7) or 39
        local contact,destroyed=victim~=nil,false
        if gun or a.profile.blast then
            contact,destroyed=W.splash(p,a,victim,scene,room)
        elseif victim then
            if room then destroyed=AC6Coop.damage(room,p,victim.id,a.profile.damage,nil,a.kind)
            else destroyed=W.damage(p,victim,a.profile.damage,a.wingGuided and "wing" or "player",false,a.kind) end
        end
        if a.path then AC6Finale.shotSample(s,a,contact) end
        if destroyed then size=68 end
        if #s.effects<10 then
            s.effects[#s.effects+1]={x=a.x,y=a.y,z=a.z,size=size,age=0}
        end
        return true
    end
    if a.path and (a.age>=a.lifetime or (not gun and a.age%60==0)) then
        AC6Finale.shotSample(s,a,false)
    end
    if not gun and a.lit and a.age%6==0 then AC6Missile.sample(a) end
    if a.age>=a.lifetime and s.sipli and s.sipli.barto and not a.wingGuided
        and a.target and a.target.kind=="air" and a.target.health>0 then s.evadedAt=s.tick end
    return a.age>=a.lifetime
end
W.advanceWingMissile=updateShot

local function ageEffects(s)
    for i=#s.effects,1,-1 do
        local e=s.effects[i]
        e.age=e.age+1
        if e.age>=(e.fuel and 96 or 36) then table.remove(s.effects,i) end
    end
end

-- Combat runs once per world, never once per observing pilot.
function W.advanceMission(s,scene,p,room)
    if s.solo then
        if s.sipli then AC6CombatAI.sipli(s,scene,p)
        elseif s.raid then AC6CombatAI.valley(s,scene,p)
        elseif s.wingman then AC6CombatAI.practice(s,scene,p) end
        if s.stations then s.esm=AC6Brillante.level(s,p.x,p.z) end
        return
    end
    if room then ageEffects(s) end
    if s.tick==s.revealTick then
        for _,o in ipairs(s.targets) do o.unmarked=false end
        s.scan=0
    end
    AC6CombatAI.step(s,scene,p,room)
    AC6Mission.updateMissiles(s)
    AC6Mission.relieve(s)
end

function W.step(p,keys,scene,room)
    local s=p.weapons
    local changed=false
    for mode,r in ipairs(s.racks) do
        for i=1,#r do
            -- One RCL bank reloads only after its last rocket has cleared.
            if r[i]>0 and not (mode==2 and s.burst) then
                r[i]=r[i]-1
                if r[i]==0 then changed=true end
            end
        end
    end
    if changed then syncMounts(s) end
    if s.switchTicks>0 then s.switchTicks=s.switchTicks-1 end
    if s.gun>0 then s.gun=s.gun-1 end
    s.tick=s.tick+1
    if not s.solo or s.sipli then AC6Orders.step(p,keys,room) end
    for i=#s.feed,1,-1 do
        local item=s.feed[i]
        item.ttl=item.ttl-1
        if item.ttl<=0 then table.remove(s.feed,i) end
    end
    if s.notice>0 then s.notice=s.notice-1 end
    if not room then W.advanceMission(s,scene,p) end
    for i,o in ipairs(s.friends) do
        if o.y and (o.visible==nil or (s.tick+i)%16==0) then
            local x,y,z=o.x-p.x,o.y-p.y,o.z-p.z
            local d2=x*x+y*y+z*z
            o.close=d2<2400^2
            local reach=o.brillante and (o.model=="esm" and AC6Brillante.wide or 6800) or 14000
            o.visible=o.health>0 and not o.unmarked and d2<=reach^2
            o.physical=o.visible and scene.shot(p.x,p.y,p.z,x,y,z)>=1
        end
    end
    trackContacts(s,p)
    if s.replay and s.replay.next and not s.replay.closed and s.tick>=s.replay.next then AC6Finale.positionSample(p) end
    if s.burst then AC6Strike.ripple(p,s) end
    local q=s.queue[1]
    if q and q.due<=s.tick then
        table.remove(s.queue,1)
        if not q.target or W.eligible(q.target,2,s) then release(p,s,2,q.slot,q.target) end
    end
    s.scan=s.scan-1
    if keys.launch then launch(p,s,scene,keys.launch) end
    if s.scan>0 and s.selected and s.selected.visible then
        local r=s.racks[s.mode]
        if crossed(s,p,r,s.selected) then s.scan=0
        else
            for _,o in ipairs(s.candidates) do
                if o~=s.selected and o.since and crossed(s,p,r,o) then s.scan=0 break end
            end
        end
    end
    if s.scan<=0 then acquire(s,p,scene,s.mode) end
    if (keys.tap or keys.mouseleft) and s.gun==0 and (s.unlimited or s.gunAmmo>0) then
        if keys.tap and s.replay then s.replay.gun=nil end
        local aircraft=AC6Flight.aircraft(p)
        if aircraft.gunMount.twin then s.gunSide=-(s.gunSide or 1) end
        fire(s,p,0,nil,nil)
        s.gun=aircraft.gunInterval
        if not s.unlimited then s.gunAmmo=s.gunAmmo-1 end
    end
    AC6Strike.sight(p,s,scene)
    keys.tap,keys.launch=nil,nil
    ageEffects(s)
    for i=#s.shots,1,-1 do
        local a=s.shots[i]
        if (a.kind==0 or a.born<s.tick) and updateShot(a,s,p,scene,room) then
            s.shots[i]=s.shots[#s.shots]
            s.shots[#s.shots]=nil
            s.spares[#s.spares+1]=a
        end
    end
end

local function mark(id,x,y,w,h,tint)
    D.sprite(id,round(x-w/2),round(y-h/2),max(1,round(w)),max(1,round(h)),-61,tint or white)
end
local deck=Colour(112,130,141,255)
local hull=Colour(54,68,79,255)
local function deckPoint(c,x,y,z)
    if c.capture then return c.capture(x,y,z) end
    local u,v=project(c,x,y,z)
    if u then return round(u),round(v) end
end
local function vessel(c,o)
    -- Project both ends of the deck and the bridge in world space.
    local l,m=deckPoint(c,o.x-55,6,o.z+10)
    local r,n=deckPoint(c,o.x-55,6,o.z-10)
    local x,y=deckPoint(c,o.x+72,6,o.z)
    local a,b=deckPoint(c,o.x-55,0,o.z)
    local u,v=deckPoint(c,o.x-14,23,o.z)
    if not (l and r and x and a and u) then return end
    D.tri(l,m,x,y,a,b,-61,hull)
    D.tri(r,n,x,y,a,b,-61,hull)
    D.tri(l,m,x,y,r,n,-61,deck)
    D.tri(round((l+r)*.5),round((m+n)*.5),u,v,round((l+r+2*x)*.25),round((m+n+2*y)*.25),-61,hull)
end
-- Use a small set of world-space triangles for the incoming flights.
local glass=Colour(38,57,69,255)
local skin=Colour(102,119,126,255)
local rotor=Colour(44,51,59,195)
local sunlit=Colour(175,190,197,255)
local intake=Colour(25,32,39,255)
local stripe=Colour(227,110,42,255)
-- Below about 54 screen pixels, project the major members separately.
-- A thin wing still has one sample when its two triangles round to a line.
-- Using the world coordinates preserves bank, aspect and perspective.
local spars={
    {-28,-.4,-10,0,1.8,3,4.1,deck},
    {28,-.4,-10,0,1.8,3,4.1,skin},
    {-8,2,-22,8,2,-22,2.9,skin},
    {0,1,-15,0,10,-21,3.0,deck},
    {0,0,24,0,0,-24,3.3,hull},
}
local function bomber(c,o,k)
    local inv=1/max(.00001,sqrt(o.vx*o.vx+o.vz*o.vz))
    local dx,dz=o.vx*inv,o.vz*inv
    for _,v in ipairs(spars) do
        local x,y=project(c,o.x+dx*v[3]+dz*v[1],o.y+v[2],o.z+dz*v[3]-dx*v[1])
        local u,w=project(c,o.x+dx*v[6]+dz*v[4],o.y+v[5],o.z+dz*v[6]-dx*v[4])
        if x and u then
            local id,l,t,a,b=D.lineBounds(x,y,u,w,max(1,k*v[7]))
            D.sprite(id,l,t,a,b,-61,v[8])
        end
    end
    if k>.36 then
        local size=max(1,round(3*k))
        for i=-1,1,2 do
            for j=1,2 do
                local r,f=i*(j*7+3),10-j*5
                local x,y=project(c,o.x+dx*f+dz*r,o.y-1.4,o.z+dz*f-dx*r)
                if x then mark(1,x,y,size,max(1,size*.75),intake) end
            end
        end
    end
end
local function aircraft(c,o,tick)
    local heli=o.model=="ah64" or o.model=="uh9"
    local friendlyJet=o.client or o.role=="wing" or o.role=="windhover" or (o.sipli and o.fx)
    local dx,dz=o.vx,o.vz
    if heli then dx,dz=o.ax-o.x,o.az-o.z end
    local inv=1/max(.00001,sqrt(dx*dx+dz*dz))
    dx,dz=dx*inv,dz*inv
    local function v(r,u,f)
        if friendlyJet then
            return deckPoint(c,o.x+o.rx*r+o.ux*u+o.fx*f,o.y+o.ry*r+o.uy*u+o.fy*f,o.z+o.rz*r+o.uz*u+o.fz*f)
        end
        return deckPoint(c,o.x+dx*f+dz*r,o.y+u,o.z+dz*f-dx*r)
    end
    local function tri(color,a,b,d,e,f,g,h,i,j)
        local l,m=v(a,b,d)
        local x,y=v(e,f,g)
        local r,n=v(h,i,j)
        if l and x and r then (c.face or D.tri)(l,m,x,y,r,n,-61,color) end
    end
    if o.barto and (o.model=="su33" or o.model=="f4e") and
        (c.capture or (c.x-o.x)^2+(c.y-o.y)^2+(c.z-o.z)^2<510^2) then
        return AC6Bartolomeo.interceptor(c,o,tri)
    end
    if o.model=="snake" then
        -- Twin-engine support jet with a circular radar fairing. Keep
        -- the near wing and radome above the fuselage from a high pass.
        local near=(c.x-o.x)*o.rx+(c.y-o.y)*o.ry+(c.z-o.z)*o.rz>0 and 1 or -1
        local top=(c.x-o.x)*o.ux+(c.y-o.y)*o.uy+(c.z-o.z)*o.uz>0
        local function dish()
            tri(hull,-1,2,-9,-1,2,-4,-1,5.7,-7)
            tri(hull,1,2,-9,1,2,-4,1,5.7,-7)
            for j=0,9 do
                local a,b=j*math.pi/5,(j+1)*math.pi/5
                tri((j==2 or j==7) and deck or intake,0,top and 6 or 5,-7,
                    5.4*math.sin(a),5.35,-7+5.4*math.cos(a),5.4*math.sin(b),5.35,-7+5.4*math.cos(b))
            end
        end
        if not top then dish() end
        for j=-near,near,2*near do
            local r=j*2.4
            tri(deck,0,0,23,r,-1,14,0,2,14)
            tri(skin,0,-1.7,13,r,-1,14,0,0,23)
            tri(j==near and sunlit or deck,0,2,14,r,-1,14,r,-1,-12)
            tri(skin,0,2,14,r,-1,-12,0,2,-13)
            tri(hull,0,-1.7,13,r,-1,14,r,-1,-12)
            tri(deck,r,-1,-12,0,2,-13,0,.6,-23)
            tri(sunlit,0,1,-15,j*9,1,-21,0,.5,-22)
            tri(deck,r,-.4,6,j*24,.8,-6,r,-.4,-4)
            tri(skin,j*24,.8,-6,j*24,.8,-8,r,-.4,-4)
            tri(hull,9*j-1.4,-1,5,9*j+1.4,-1,5,9*j,-2.5,-2)
            tri(intake,9*j-1.4,-1,5,9*j+1.4,-1,5,9*j,-3.1,5)
            tri(glass,0,1.6,18,r*.79,.83,14,0,2.1,14)
        end
        tri(deck,0,2,-11,0,9,-20,0,.4,-23)
        tri(hull,0,9,-20,0,9,-23,0,.4,-23)
        if top then dish() end
        return
    elseif o.model=="b52" then
        -- Swept wings and four paired engine pods in the bomber's axes.
        for side=-1,1,2 do
            local r=side*28
            tri(deck,0,1.8,9,r,-.4,-9,0,1.8,-3)
            tri(skin,r,-.4,-9,r,-.4,-11,0,1.8,-3)
            for j=1,2 do
                local x,q=side*(j*7+3),10-j*5
                tri(hull,x-1.6,-1,q,x+1.6,-1,q,x,-1.6,q-6)
                for a=-1,1,2 do
                    local m=x+a*.86
                    tri(intake,m-.76,-1.7,q,m+.76,-1.7,q,m,-.1,q)
                end
            end
            tri(sunlit,0,2,-16,side*8,2,-23,0,2,-22)
            tri(side==1 and deck or skin,0,0,24,side*1.9,-1.6,-11,0,2,-15)
            tri(hull,side*1.9,-1.6,-11,0,2,-15,0,1,-24)
        end
        tri(hull,0,1,-13,0,10,-21,0,1,-23)
        tri(intake,0,1.6,18,-1.2,1.6,13,1.2,1.6,13)
    elseif o.model=="c17" then
        -- Wide swept high wing, four nacelles and a T tail in body axes.
        for side=-1,1,2 do
            tri(deck,0,3,9,side*26,2,-6,0,3,-6)
            tri(skin,side*26,2,-6,side*26,2,-10,0,3,-6)
            for j=1,2 do
                local r=side*(j*7+2)
                local q=9-j*4
                tri(hull,r-1.8,0,q,r+1.8,0,q,r,-1,q-7)
                tri(intake,r-1.8,0,q,r+1.8,0,q,r,2.2,q)
            end
            tri(side==1 and deck or skin,0,0,26,side*3,-3,-14,0,4,-12)
            tri(skin,side*3,-3,-14,0,4,-12,0,2,-25)
            tri(sunlit,0,12,-17,side*10,12,-24,0,12,-24)
        end
        tri(hull,0,2,-13,0,13,-22,0,2,-25)
    elseif friendlyJet and (o.model=="mir" or o.model=="a10") then
        -- Compact body-space meshes for Garuda 2. Even during the runway
        -- close-up this path costs only a few dozen faces per wingman.
        local delta=o.model=="mir"
        local m=AC6Airframes[delta and 2 or 3]
        local x,y,z=c.x-o.x,c.y-o.y,c.z-o.z
        local side=x*o.rx+y*o.ry+z*o.rz>0 and 1 or -1
        local above=x*o.ux+y*o.uy+z*o.uz>0
        local rear=x*o.fx+y*o.fy+z*o.fz<0
        local function panel(j)
            local t=above and sunlit or deck
            if delta then
                tri(t,j*.53,0,2.82,j*4.57,-.11,-3.3,j*.58,-.16,-5.35)
                tri(skin,j*4.57,-.11,-3.3,j*4.48,-.12,-4.86,j*.58,-.16,-5.35)
                tri(hull,j*.32,-.24,-4.48,j*4.48,-.12,-4.86,j*.65,-.1,-5.41)
                tri(skin,j*.54,.45,2.51,j*1.28,.08,2.4,j*.74,.06,-2.6)
                tri(intake,j*.54,.45,2.51,j*1.28,.08,2.4,j*.61,-.55,2.41)
            else
                tri(t,j*.48,-.15,1.44,j*8.74,.2,.62,j*.56,-.16,-1.92)
                tri(t,j*8.74,.2,.62,j*8.63,.2,-1.6,j*.56,-.16,-1.92)
                tri(skin,j*.6,-.31,-1.98,j*8.63,.2,-1.6,j*1.4,-.04,-1.17)
                tri(deck,j*2.2,-.18,1.8,j*2.61,-.66,.55,j*2.71,-.19,-2.23)
                tri(skin,0,.49,-5.84,j*3.23,.49,-6.16,0,.49,-7.9)
                tri(deck,j*3.23,.49,-6.16,j*3.23,.49,-7.79,0,.49,-7.9)
                local r=j*3.23
                tri(skin,r,-.29,-6.4,r,3.04,-6.56,r,-.25,-7.7)
                tri(deck,r,3.04,-6.56,r,2.95,-7.87,r,-.25,-7.7)
                tri(stripe,r,3.05,-6.56,r,2.88,-6.56,r,2.95,-7.87)
                -- Engine pods have dark, unlit intakes and no reheat.
                r=j*1.69
                tri(deck,r,2.06,-2.12,r+j*.87,1.05,-2.12,r,.76,-5.78)
                tri(skin,r,2.06,-2.12,r,.76,-5.78,r,1.72,-5.59)
                tri(t,r,2.06,-2.12,r-j*.87,1.05,-2.12,r,1.72,-5.59)
                tri(hull,r-j*.83,1.24,-2.12,r+j*.83,1.24,-2.12,r,.63,-5.78)
                local f,h=rear and -5.8 or -2.06,rear and .5 or .78
                tri(intake,r-h,1.19,f,r+h,1.19,f,r,1.19+h,f)
                tri(intake,r-h,1.19,f,r+h,1.19,f,r,1.19-h,f)
            end
        end
        if o.gear and o.gear>0 then
            local h=-.49-.77*o.gear
            for j=-1,1 do
                local f=j==0 and m.noseZ or m.gearZ
                local r=j*m.gearSpan
                tri(sunlit,r-.12,-.16,f,r+.12,-.16,f,r,h,f)
                tri(intake,r-.18,h-.22,f,r+.18,h-.22,f,r,h+.22,f)
                tri(intake,r,h-.22,f-.22,r,h-.22,f+.22,r,h+.22,f)
            end
        end
        panel(-side)
        local nose,tail,r=delta and 7.27 or 8.14,delta and -7.1 or -8.02,delta and .62 or .19
        for j=-1,1,2 do
            tri(deck,0,-.09,nose,j*.86,.14,.36,0,1.04,2.43)
            tri(hull,0,-.09,nose,j*.86,.14,.36,0,-.94,.16)
            tri(skin,j*.86,.14,.36,0,1.04,2.43,j*r,0,tail)
            tri(deck,j*r,0,tail,0,1.04,2.43,0,.63,tail)
            tri(hull,j*.86,.14,.36,j*r,0,tail,0,-.94,.16)
            tri(glass,0,.45,nose*.71,j*.44,.56,1.4,0,1.49,3.1)
        end
        panel(side)
        if delta then
            tri(skin,0,.55,-.3,0,3.78,-4.92,0,.55,-6)
            tri(deck,0,3.78,-4.92,0,3.66,-5.91,0,.55,-6)
            tri(stripe,0,3.78,-4.9,0,3.62,-4.81,0,3.66,-5.92)
            if rear and not c.capture then
                local ex,ey,k=project(c,o.x-7.1*o.fx,o.y-7.1*o.fy,o.z-7.1*o.fz)
                if ex then
                    mark(1,ex,ey,k,k,intake)
                    if o.afterburner then mark(spark,ex,ey,k*2,k*2,hot) end
                end
            end
        end
        return
    elseif friendlyJet and (o.client or o.model=="f16") then
        -- Body-axis F-16 silhouette for formation flight. Draw the far wing
        -- first, then the fuselage, canopy, swept stabilisers and exhaust.
        local x,y,z=c.x-o.x,c.y-o.y,c.z-o.z
        local side=x*o.rx+y*o.ry+z*o.rz>0 and 1 or -1
        local above=x*o.ux+y*o.uy+z*o.uz>0
        local rear=x*o.fx+y*o.fy+z*o.fz<0
        local function wingPlane(j)
            local t=above and sunlit or deck
            tri(t,j*.55,.05,2.4,j*4.88,.04,-1.45,j*.7,0,-3.1)
            tri(t,j*4.88,.04,-1.45,j*4.85,0,-3.1,j*.7,0,-3.1)
            tri(skin,j*.7,0,-3.1,j*4.85,0,-3.1,j*1.6,-.10,-2.4)
            tri(stripe,j*4.25,.08,-1.05,j*4.49,.08,-1.23,j*4.47,.08,-3.04)
            tri(t,j*.6,0,-3.4,j*2.96,-.42,-5.8,j*.7,-.15,-6.5)
            tri(skin,j*.7,-.15,-6.5,j*2.96,-.42,-5.8,j*2.9,-.45,-6.4)
            if not o.weapons or o.weapons.loaded[j<0 and 1 or 2] then
                tri(sunlit,j*4.88,.2,-3.3,j*4.88,-.17,-3.3,j*4.88,.01,.5)
            end
        end
        if o.gear and o.role=="wing" then
            -- The struts retract into the belly in the aircraft's frame.
            local y=-.55-.73*o.gear
            for j=-1,1 do
                local f=j==0 and 3.4 or -.9
                local r=j*(.55+.62*o.gear)
                tri(sunlit,j*.63-.10,-.26,f,j*.63+.10,-.26,f,r,y,f)
                tri(intake,r-.18,y-.24,f,r+.18,y-.24,f,r,y+.24,f)
            end
        end
        wingPlane(-side)
        for j=-1,1,2 do
            tri(deck,0,-.18,7.73,j*.99,0,-2.4,0,.86,-2.6)
            tri(hull,0,-.18,7.73,j*.99,0,-2.4,0,-.94,-2.4)
            tri(skin,0,.86,-2.6,j*.99,0,-2.4,j*.66,0,-6.6)
            tri(deck,j*.66,0,-6.6,0,.86,-2.6,0,.64,-6.65)
            tri(hull,j*.99,0,-2.4,0,-.94,-2.4,j*.66,0,-6.6)
            tri(glass,0,.31,4.8,j*.46,.46,1.6,0,1.26,3)
        end
        wingPlane(side)
        tri(skin,0,.54,-1.5,0,3.35,-5.1,0,.55,-6.26)
        tri(deck,0,3.35,-5.1,0,3.35,-6.26,0,.55,-6.26)
        tri(stripe,0,3.35,-6.26,0,3.16,-6.26,0,3.35,-5.1)
        if rear and not c.capture then
            local ex,ey,k=project(c,o.x-7*o.fx,o.y-7*o.fy,o.z-7*o.fz)
            if ex then
                mark(1,ex,ey,1.1*k,1.1*k,intake)
                if o.afterburner then mark(spark,ex,ey,k*2,k*2,hot) end
            end
        end
        return
    end
    if heli then
        tri(hull,0,-.6,-2,0,1,-2,0,1,-10)
        tri(hull,0,.8,-10,0,3,-10,0,.8,-8)
        for side=-1,1,2 do
            local r=side*1.55
            tri(hull,0,-1.5,0,r,0,-4,r,0,3.5)
            tri(skin,r,0,-4,r,0,3.5,0,1.7,0)
            tri(glass,0,1.7,0,r,0,3.5,0,-.6,4)
            tri(glass,0,-.6,4,0,-1.5,0,r,0,3.5)
            tri(hull,r,0,-4,0,-1.5,0,-r,0,-4)
            tri(hull,0,1.7,0,0,2.5,0,side*.26,1.7,0)
        end
        if o.barto and (c.capture or (c.x-o.x)^2+(c.y-o.y)^2+(c.z-o.z)^2<580^2) then
            for j=-1,1,2 do
                tri(skin,j*.6,0,1.7,j*3.4,-.12,.6,j*.58,-.03,-1.33)
                tri(hull,j*3,0,1.2,j*3,-.8,1.04,j*3,-.35,-1.11)
                tri(deck,j*.4,.9,-.4,j*1.87,1,-1.4,j*1.21,.7,-3.8)
                tri(skin,0,1,-8.64,j*1.88,1,-10,0,1,-10)
                local a=tick*.31
                tri(rotor,.28,2,-9.6,.28,2+j*math.cos(a),-9.6+j*math.sin(a),
                    .28,2+j*math.cos(a+.25),-9.6+j*math.sin(a+.25))
            end
            tri(glass,0,.39,4,0,-.74,5.25,.96,-1,3.66)
            tri(hull,0,.39,4,0,-.74,5.25,-.96,-1,3.66)
        end
        for blade=0,3 do
            local a=tick*.16+blade*math.pi*.5
            local u,w=math.sin(a),math.cos(a)
            tri(rotor,0,2.5,0,8*u,2.5,8*w,8*u+.55*w,2.5,8*w-.55*u)
        end
    else
        for side=-1,1,2 do
            local r=side*1.1
            tri(skin,0,1,2,r,0,-7,0,0,8)
            tri(hull,0,-1,1,r,0,-7,0,0,8)
            tri(deck,0,1,2,r,0,-7,-r,0,-7)
            if o.model=="f14" then
                -- Widely spaced nacelles, paired fins and swept outer panels.
                local j=side*1.82
                tri(skin,0,.3,4.4,j,0,-7.9,0,0,-7)
                tri(deck,0,.3,4.4,j,0,-7.9,side*3.25,.1,1.2)
                tri(skin,j,.15,1.45,side*7.7,0,-4.5,j,.1,-3.5)
                tri(skin,j,.1,-3.5,side*7.7,0,-4.5,side*7.3,0,-5.5)
                tri(hull,j,0,1.9,r,-.96,1.8,j,-.48,-8.1)
                tri(deck,r,-.96,1.8,r,-.8,-7.86,j,-.48,-8.1)
                tri(intake,j,0,1.9,r,-.96,1.8,r,.12,2)
                tri(deck,j,0,-4.4,side*4.7,.06,-8.3,r,-.12,-8.1)
                tri(hull,j,0,-7.9,side*2.26,3.3,-8.2,j,0,-3.8)
                tri(skin,j,0,-3.8,side*2.26,3.3,-8.2,side*2.24,3.4,-6.73)
            elseif o.model=="f18" then
                tri(skin,r,0,2,side*6,0,-2,r,0,-4)
                tri(hull,r,0,-7,side*2.1,3,-7,r,0,-3)
                tri(deck,0,0,-4,side*3.5,0,-7,0,0,-7)
            else
                tri(skin,0,0,4,side*5.6,0,-5,r,0,-6)
                tri(deck,0,0,4,side*2.5,0,2,0,0,2)
            end
        end
        if o.model=="rafale" then tri(hull,0,0,-3,0,3.7,-7,0,0,-7) end
    end
end
-- The load and canopy are separate world-space geometry. The harness
-- stays vertical through camera roll and disappears only at touchdown.
local olive=Colour(70,78,57,255)
local canopy=Colour(100,111,82,255)
local web=Colour(41,47,41,196)
local function vehicle(c,o,x,y,k)
    -- Hold a legible silhouette at the 16-21 kft ranges on the chart.
    local load=o.model=="abn"
    local scale=load and max(1,min(5,D.h/(1850*k))) or 1
    local function point(a,b,h)
        if o.headingX then
            a,b=a*o.headingX+b*o.headingZ,a*o.headingZ-b*o.headingX
        end
        return deckPoint(c,o.x+a*scale,o.y+h*scale,o.z+b*scale)
    end
    local function tri(color,x1,y1,x2,y2,x3,y3)
        if x1 and x2 and x3 then (c.face or D.tri)(x1,y1,x2,y2,x3,y3,-61,color) end
    end
    if load then
        -- Three round canopies. Project their vertical axes separately,
        -- with the rim perpendicular to the horizontal viewing direction.
        local u,v=c.fz,-c.fx
        local mag=max(.001,sqrt(u*u+v*v))
        u,v=u/mag,v/mag
        local function dome(dx,dz,h)
            local tx,ty=point(dx,dz,h+4)
            local l,m=point(dx-4.9*u,dz-4.9*v,h)
            local r,n=point(dx+4.9*u,dz+4.9*v,h)
            if not (tx and l and r) then return end
            if k<.55 then
                tri(olive,l,m,r,n,tx,ty)
                return
            end
            local a,b=point(dx-3.3*u,dz-3.3*v,h+3)
            local e,f=point(dx+3.3*u,dz+3.3*v,h+3)
            tri(olive,l,m,a,b,tx,ty)
            tri(canopy,l,m,tx,ty,r,n)
            tri(olive,r,n,tx,ty,e,f)
            local ax,ay=point(dx*.24,dz*.24,1)
            if ax then
                local wx=math.abs(u*c.rx+v*c.rz)>.7 and 1 or 0
                local wy=1-wx
                tri(web,l,m,ax,ay,ax+wx,ay+wy)
                tri(web,r,n,ax,ay,ax+wx,ay+wy)
            end
        end
        dome(-5,-3,16)
        dome(5,-3,16)
        dome(0,5,18)
    end
    local size=o.pit and 31 or o.barto and AC6Bartolomeo.sizes[o.model]
    if size and k*size<5 then
        mark(1,x,y,max(2,k*size),max(1,k*size*.32),olive)
        return
    end
    if not size and k<.8 and (k<.25 or o.model~="tower" and o.model~="sub" and o.model~="storage" and o.model~="container") then
        mark(1,x,y,max(2,k*7*scale),max(1,k*3*scale),olive)
        return
    end
    -- Drop pallet, sloped hull and turret. Draw the dark tracks below
    -- the deck so the vehicle is still recognisable after chute release.
    local function panel(color,a,b,h1,d,e,h2,f,g,h3,j,l,h4)
        local x1,y1=point(a,b,h1)
        local x2,y2=point(d,e,h2)
        local x3,y3=point(f,g,h3)
        local x4,y4=point(j,l,h4)
        tri(color,x1,y1,x2,y2,x3,y3)
        tri(color,x1,y1,x3,y3,x4,y4)
    end
    local side=c.z>o.z and 1 or -1
    local face=c.x>o.x and 1 or -1
    if o.headingX then
        local dx,dz=c.x-o.x,c.z-o.z
        face=dx*o.headingX+dz*o.headingZ>0 and 1 or -1
        side=dx*o.headingZ-dz*o.headingX>0 and 1 or -1
        if size then return AC6Bartolomeo.building(o,k,panel,face,side) end
        if o.model=="storage" or o.model=="container" or o.model=="vehicle" then
            -- A warehouse, a ribbed cargo crate, or a covered supply truck.
            local store,truck=o.model=="storage",o.model=="vehicle"
            local a,b,h=store and 14 or truck and 3.8 or 6,store and 7 or 1.5,store and 5 or 1.4
            local f,g=a*face,b*side
            local base=truck and -.85 or -1.5
            panel(intake,-a,g,base,a,g,base,a,g,h,-a,g,h)
            panel(hull,f,-b,base,f,b,base,f,b,h,f,-b,h)
            panel(olive,-a,-b,h,a,-b,h,a,b,h,-a,b,h)
            if store then
                panel(web,-a,g,h,a,g,h,a,0,h+2,-a,0,h+2)
                panel(deck,-a,-g,h,a,-g,h,a,0,h+2,-a,0,h+2)
                panel(intake,f,-3,-1.5,f,3,-1.5,f,3,3,f,-3,3)
            elseif truck then
                panel(canopy,1.8,g,.1,a,g,.1,a,g,1,1.8,g,1)
                for j=-2,2,4 do panel(hull,j-.65,g,-1.5,j+.65,g,-1.5,j+.65,g,-.55,j-.65,g,-.55) end
            elseif k>1.2 then
                for j=-5,5,2 do panel(hull,j,g,base,j+.25,g,base,j+.25,g,h,j,g,h) end
            end
            return
        elseif o.model=="tower" then
            -- Tapered steel frame with two crossarms, visible from either side.
            for j=-1,1,2 do
                panel(web,0,3.6*j,-1.5,0,2.9*j,-1.5,0,.2*j,24,0,.7*j,24)
                panel(web,3.6*j,0,-1.5,2.9*j,0,-1.5,.2*j,0,24,.7*j,0,24)
                panel(intake,0,3.1*j,0,0,2.5*j,0,0,-1.3*j,13,0,-1.7*j,13)
            end
            for h=15,21,6 do
                panel(hull,0,-6,h,0,6,h,0,6,h+.7,0,-6,h+.7)
                panel(web,-1,-6,h,1,-6,h,1,6,h,-1,6,h)
            end
            return
        elseif o.model=="sub" then
            panel(web,-10,-7,-1.2,10,-7,-1.2,10,7,-1.2,-10,7,-1.2)
            for i=-1,1 do
                local b=i*4.4
                panel(hull,-6,b-1.5,3,6,b-1.5,3,6,b+1.5,3,-6,b+1.5,3)
                local d=b+side*1.5
                panel(intake,-6,d,-1.2,6,d,-1.2,6,d,3,-6,d,3)
                panel(olive,6*face,b-1.5,-1.2,6*face,b+1.5,-1.2,6*face,b+1.5,3,6*face,b-1.5,3)
                for j=-3,3,3 do
                    panel(web,j-.3,b,3,j+.3,b,3,j+.3,b,6,j-.3,b,6)
                end
            end
            return
        elseif o.model=="tent" then
            panel(olive,-5,side*3,-1.5,5,side*3,-1.5,5,side*3,.2,-5,side*3,.2)
            panel(canopy,-5,side*3,.2,5,side*3,.2,5,0,2.2,-5,0,2.2)
            panel(hull,face*5,-3,-1.5,face*5,3,-1.5,face*5,3,.2,face*5,-3,.2)
            local l,m=point(face*5,0,2.2)
            local a,b=point(face*5,-3,.2)
            tri(hull,l,m,a,b,point(face*5,3,.2))
            return
        end
    end
    panel(intake,-3,side*1.5,-1.4,3,side*1.5,-1.4,3.5,side*1.5,-.4,-3.5,side*1.5,-.4)
    panel(olive,-3.5,side*1.6,-.4,3.5,side*1.6,-.4,2.6,side*1.5,.8,-3.2,side*1.5,.8)
    panel(hull,face*3.5,-1.6,-.8,face*3.5,1.6,-.8,face*3,1.5,.8,face*3,-1.5,.8)
    panel(canopy,-3.2,-1.5,.8,2.6,-1.5,.8,2.6,1.5,.8,-3.2,1.5,.8)
    if o.model=="esm" then
        panel(web,-1,0,.8,-.5,0,.8,-.5,0,4,-1,0,4)
        panel(olive,-.6,-3,3.3,-.6,3,3.3,-1,3,5.8,-1,-3,5.8)
        panel(hull,-.6,-3,3.3,-.6,3,3.3,-1.6,3,3.3,-1.6,-3,3.3)
        return
    elseif o.model=="apc" then
        panel(olive,-3,side*1.5,.8,1,side*1.5,.8,.7,side*1.3,1.55,-3,side*1.3,1.55)
        panel(canopy,-3,-1.3,1.55,.7,-1.3,1.55,.7,1.3,1.55,-3,1.3,1.55)
        return
    elseif o.model=="sam" or o.model=="launcher" then
        local h=o.model=="sam" and 4.8 or 2.8
        panel(olive,1.2,side*1.3,.8,-3,side*1.3,h, -3,side*1.3,h+1,1.2,side*1.3,1.8)
        panel(hull,1.2,1.3,1.8,-3,1.3,h+1,-3,-1.3,h+1,1.2,-1.3,1.8)
        panel(intake,-3,-1.3,h,-3,1.3,h,-3,1.3,h+1,-3,-1.3,h+1)
        return
    elseif o.model=="aaa" then
        for j=-1,1,2 do
            panel(hull,-.7,j*.7,.8,1.6,j*.7,4.4,1.9,j*.7,4.4,-.4,j*.7,.8)
        end
        return
    elseif o.model=="howitzer" then
        panel(hull,0,0,1.4,6.7,0,4.1,6.7,0,4.5,0,0,1.8)
    end
    panel(olive,-1.3,side,.8,1.2,side,.8,.8,side,1.8,-1,side,1.8)
    if o.model~="howitzer" then panel(hull,.6,0,1.2,4.6,0,1.6,4.6,0,1.85,.6,0,1.6) end
end
-- The optical display draws the same meshes as the battle camera.
function W.identify(camera,o,tick)
    if o.kind=="air" then aircraft(camera,o,tick)
    else vehicle(camera,o,0,0,1.05) end
end
local function renderGroup(c,group,tick)
    for _,o in ipairs(group) do
        if not o.brillante and (o.physical or (o.physical==nil and o.visible)) and o.health>0 and not o.unmarked and (o.kind~="base" or o.close) then
            local x,y,k=project(c,o.x,o.y,o.z)
            if x and x>-.2*D.w and x<D.w*1.2 and y>-.2*D.h and y<D.h*1.2 then
                if o.carrier or o.kind=="base" or o.kind=="ground" then
                    vehicle(c,o,x,y,k)
                elseif (o.model=="c17" or o.model=="snake" or o.model=="b52" and o.raidPlane) and k>.14 then
                    if o.model=="b52" and k<.96 then bomber(c,o,k) else aircraft(c,o,tick) end
                elseif o.kind=="ship" then
                    if k*127>=6 then vessel(c,o) end
                elseif (o.wave or o.role or o.model=="ah64" or o.model=="uh9") and k>.8 then
                    aircraft(c,o,tick)
                else
                    local span=min(D.h*.32,k*((o.model=="b52" or o.model=="c17") and 50 or o.model=="ac130" and 40 or 14))
                    local step=round(math.atan2(c.ry-(x-D.cx)*c.fy/D.focal,
                        c.uy+(y-D.cy)*c.fy/D.focal)*18/math.pi)%36
                    mark(rollViews[step],x,y,span,step==0 and span*.51 or span)
                end
            end
        end
    end
end
local function drawEffects(c,effects)
    for _,e in ipairs(effects) do
        local x,y,k=project(c,e.x,e.y,e.z)
        if x then
            if e.fuel then
                local t=e.age/96
                local size=min(1.35*D.h,max(18,e.size*k))*(.24+.76*min(1,t*3))
                mark(blast,x,y-size*t*.16,size,size,Colour(255,225,180,round(255*(1-t*t))))
                if t<.45 then
                    local glow=size*(1.1+t)
                    mark(spark,x,y,glow,glow,Colour(255,200,106,round(215*(1-t/.45))))
                end
            else
                local size=min(.46*D.h,max(8,e.size*k))*(1-math.abs(e.age-12)/25)
                mark(blast,x,y,size,size)
            end
        end
    end
end
local function tracer(x,y,k,u,v)
    if u then
        local dx,dy=x-u,y-v
        local projected=sqrt(dx*dx+dy*dy)
        local span=min(D.h*.05,projected)
        if span>3 then
            local half=span*.5/projected
            mark(rays[round(math.atan2(dy,dx)*24/math.pi)%24],x-dx*half,y-dy*half,span,span,hot)
        end
    end
    local size=min(8,max(2,k*.65))
    mark(spark,x,y,size,size,hot)
end
function W.world(p,c)
    local s=p.weapons
    if s.finale then AC6Debrief.bursts(p,c,project,mark) end
    if s.raid or s.sipli then D.beginTraffic() end
    renderGroup(c,s.friends,s.tick)
    renderGroup(c,s.targets,s.tick)
    if s.sipli and s.sipli.barto then AC6Fortress.fires(s,c,project,mark) end
    if s.raid or s.sipli then D.endTraffic() end
    if s.sipli then
        for _,a in ipairs(s.sipli.shells) do
            local x,y=project(c,a.px,a.py,a.pz)
            if x then mark(spark,x,y,4,4,hot) end
        end
    end
    for _,a in ipairs(s.enemyMissiles) do
        if (s.targets[a.source.id] or a.source).physical then
            local x,y,k=project(c,a.x,a.y,a.z)
            if x then
                local size=min(17,max(4,k*5))
                mark(spark,x,y,size,size,hot)
            end
        end
    end
    local scene=p.mission==4 and AC6Bartolomeo or p.mission==3 and AC6Sipli or s.solo and AC6Vitoze or AC6Bay
    for _,a in ipairs(s.airMissiles) do
        local x,y,k=project(c,a.x,a.y,a.z)
        if x and x>0 and x<D.w and y>0 and y<D.h and (k>.045 or s.raid and not a.player)
            and scene.shot(c.x,c.y,c.z,a.x-c.x,a.y-c.y,a.z-c.z)>=1 then
            local size=min(17,max(3,k*5))
            mark(spark,x,y,size,size,hot)
        end
    end
    AC6Missile.draw(p,c,s.shots,rays,spark)
    if p.squad then
        local remoteBudget=28
        for _,pilot in ipairs(p.squad) do
            if pilot.visible then
                local x,y,k=project(c,pilot.x,pilot.y,pilot.z)
                if x and x>=-80 and x<D.w+80 and y>=-80 and y<D.h+80 then
                    if k>2 then aircraft(c,pilot,s.tick)
                    else mark(drone,x,y,max(3,k*14),max(2,k*7)) end
                end
            end
            remoteBudget=AC6Missile.draw(p,c,pilot.weapons.shots,rays,spark,remoteBudget)
        end
    end
    for _,a in ipairs(s.shots) do
        if a.kind==0 and a.travel<tracerRange then
            local x,y,k=project(c,a.x,a.y,a.z)
            if x then
                local length=min(28,a.travel)
                tracer(x,y,k,project(c,a.x-a.fx*length,a.y-a.fy*length,a.z-a.fz*length))
            end
        end
    end
    if s.aaFire then
        for _,a in ipairs(s.aaFire) do
            local x,y,k=project(c,a.x,a.y,a.z)
            if x and x>=0 and x<=D.w and y>=0 and y<=D.h and k>.26
                and scene.shot(c.x,c.y,c.z,a.x-c.x,a.y-c.y,a.z-c.z)>=1 then
                tracer(x,y,k,project(c,a.x-3*a.dx,a.y-3*a.dy,a.z-3*a.dz))
            end
        end
    end
    local gunInterval=AC6Flight.aircraft(p).gunInterval
    if s.gun>gunInterval-5 then
        local x,y,k=project(c,muzzle(p))
        if x then
            local size=min(D.h*.055,k*1.1)*((s.gun-gunInterval+5)*.18+.14)
            mark(spark,x,y,size,size,hot)
        end
    end
    drawEffects(c,s.effects)
    if s.sharedEffects then drawEffects(c,s.sharedEffects) end
end

-- Offsets are in screen space. Banking the aircraft never rotates text
-- or swaps its side. The bounding box alone follows the world projection.
-- The panel halves all markers. Range attenuation applies to the frame only.
-- These tints never apply to the gunsight, flight HUD or radar contacts.
-- Terrain visibility is sampled by acquire, never per symbol / render.
-- The same obstruction dims all parts of an enemy contact together.
local cover=.4
local fadedWhite=Colour(255,255,255,128)
local tints={}
for i=0,7 do
    local amount=(i%2==1 and .5 or 1)*(i%4>=2 and .30 or 1)*(i>=4 and cover or 1)
    tints[i]={Colour(255,255,255,round(255*amount)),Colour(255,121,113,round(250*amount))}
end
local function contactTint(s,o,panel,enemy)
    local pair=tints[(panel and 1 or 0)+(AC6Orders.inScope(s,o) and 0 or 2)
        +(enemy and o.physical==false and 4 or 0)]
    return pair[1],pair[2]
end
-- Locked range and type stay on the right shoulder of the designator.
-- A neighbouring lock (or a screen edge) must never move another label.
local function label(p,o,k,main,c)
    local tint=contactTint(p.weapons,o,D.behindPanel(c,o.hx,o.hy),true)
    local width=labelWidths[o.model]
    local dx,dy,dz=o.x-p.x,o.y-p.y,o.z-p.z
    local distance=W.hudDistance(sqrt(dx*dx+dy*dy+dz*dz))
    local left,top=o.hx+18*k,o.hy-29*k
    -- A retained designation can be more than 99,999 feet away.
    for i=distance>=100000 and 5 or 4,0,-1 do
        mark(220+distance%10,left+(7+i*14)*k,top,14*k,22*k,tint)
        distance=floor(distance/10)
    end
    if main then mark(modelLabels[o.model],left+width*k*.5,top+21*k,width*k,24*k,tint) end
end
-- Quantize only the final opacity, reusing Forts colour values across frames.
local frameGreen,frameRed,frameWhite={},{},{}
local function frameTint(p,o,faded,locked,whiteMask,opacity)
    local dx,dy,dz=o.x-p.x,o.y-p.y,o.z-p.z
    local range=sqrt(dx*dx+dy*dy+dz*dz)
    local visibility=.2+.8/(1+max(0,range-1200)/4500)
    -- Captured SP symbols stay legible at the outer lock limit. Apply
    -- operation and cockpit dimming after the distance curve.
    if locked and p.weapons.mode==2 then visibility=.86+.14*visibility end
    if not AC6Orders.inScope(p.weapons,o) then visibility=visibility*.30 end
    if o.physical==false then visibility=visibility*cover end
    local alpha=round((opacity or (locked and 250 or 255))*visibility*(faded and .5 or 1))
    local cache=locked and frameRed or whiteMask and frameWhite or frameGreen
    if not cache[alpha] then
        if locked then cache[alpha]=Colour(255,121,113,alpha)
        elseif whiteMask then cache[alpha]=Colour(255,255,255,alpha)
        else cache[alpha]=Colour(0,255,0,alpha) end
    end
    return cache[alpha]
end

-- The 150px art has a 5-texel border. A 25px contact used to undersample
-- that stroke. Make the four edges share one integer rectangle. Side edges
-- stop at the horizontal bars so translucent corners never blend twice.
local function box(x,y,side,k,color)
    local span=max(5,round(side*.92*k))
    local thick=max(1,round((side==50 and 1.55 or 1)*k))
    local l,t=round(x-span*.5),round(y-span*.5)
    D.sprite(1,l,t,span,thick,-61,color)
    D.sprite(1,l,t+span-thick,span,thick,-61,color)
    D.sprite(1,l,t+thick,thick,span-2*thick,-61,color)
    D.sprite(1,l+span-thick,t+thick,thick,span-2*thick,-61,color)
end
local function track(p,o,x,y,k,primaryBox,c,mode)
    local faded=D.behindPanel(c,x,y)
    local s=p.weapons
    local tint,red=contactTint(s,o,faded,true)
    local code=s.racks[mode].code
    local guidedBomb=primaryBox and code=="GPB"
    local upcoming=not primaryBox and s.nextId and s.nextId==o.id
    local side=(primaryBox or upcoming or o.secondary or o.required or o.since) and 50 or 25
    -- TGT belongs to the objective, independent of the selected weapon.
    if o.required then
        local tx,ty=x-(guidedBomb and 37 or side*.5+20)*k,y-side*.5*k
        if tx<19*k then tx,ty=19*k,ty-26*k end
        mark(tgt,tx,max(10*k,ty),38*k,19*k,red)
    end
    if not compatible(o,mode,s) then
        mark(blocked,x,y,32*k,32*k,frameTint(p,o,faded,false,true,132))
        return
    end
    if upcoming and AC6Orders.inScope(s,o) then
        mark(nextLabel,x+(x<81*k and 52 or -52)*k,min(D.h-12*k,y+11*k),58*k,23*k,tint)
    end
    if o.model=="su33" then mark(AC6Debrief.strigon,x,y+40*k,111*k,22*k,tint) end
    if primaryBox or o.secondary then o.hx,o.hy=x,y end
    local id=o.locked and primaryBox or o.secondary and secondary
    local color=frameTint(p,o,faded,id,o.kind~="air")
    if id then
        if guidedBomb then
            mark(gpbLock,x,y,74*k,74*k,color)
        elseif o.kind~="air" then
            mark(mode==1 and groundLock or groundSP,x,y,side*k,side*k,color)
        else
            -- Keep the four pixel-aligned edges stable after capture too.
            box(x,y,side,k,color)
            mark(id,x,y,side*k,side*k,color)
        end
    elseif o.kind~="air" then
        mark(ground,x,y,side*k,side*k,color)
    else
        box(x,y,side,k,color)
    end
    if not id and o.since and o.ahead and o.seekTicks and o.seekTicks>0 and
        (not c.free or c.hudX) then
        local f=min(1,(s.tick-o.since)/o.seekTicks)
        local u,v=c.hudX or D.cx,c.hudY or D.cy
        u,v=u+(x-u)*f,v+(y-v)*f
        if guidedBomb then
            mark(gpbLock,u,v,74*k,74*k,red)
        else
            mark(mode==1 and seekerDiamond or seekerCross,u,v,40*k,40*k,tint)
        end
    end
    if primaryBox and not id then mark(primary,x,y+31*k,14*k,8*k,tint) end
end

-- Keep the bearing in camera space even for negative depth. Perspective
-- division here would flip left/right as a track crosses the wing line.
local coveredBearing=Colour(108,255,165,round(245*cover))
local coveredAlert=Colour(255,132,133,round(248*cover))
local function pointer(c,o,k,wing)
    local softMint,mint=c.alert and D.warningInk or softMint,c.alert and D.warningInk or mint
    local x,y,z=o.x-c.x,o.y-c.y,o.z-c.z
    local a,b=x*c.rx+y*c.ry+z*c.rz,-(x*c.ux+y*c.uy+z*c.uz)
    local d=sqrt(a*a+b*b)
    if d<.001 then a,b=0,1 else a,b=a/d,b/d end
    local reach=min((wing and (math.abs(b)<.2 and 576 or 492) or 548)*k,
        (D.cy-44*k)/max(.01,math.abs(b)))
    if wing then
        local depth=x*c.fx+y*c.fy+z*c.fz
        if depth>1 then reach=min(reach,D.focal*d/depth-30*k) end
        if reach<120*k then return end
    end
    local u,v=D.cx+a*reach,D.cy+b*reach
    -- When looking straight up, a contact behind the nose can fall
    -- directly under the lower reference triangle. Leave its tip on the
    -- correct bearing and shorten only the part that would cover the cue.
    local length=(wing and 85 or 139)*k
    if c.head and c.headBottom and b>0 and math.abs(a)*(reach-length)<c.headHalf+12*k then
        length=min(length,max(45*k,reach-(c.headBottom-D.cy+12*k)/b))
    end
    if wing then
        -- The hollow bearing is always the single-player wingman. Keep
        -- the wider solid arrow reserved for the selected enemy.
        local x,y=u-length*a,v-length*b
        local x1,y1=round(x-b*6*k),round(y+a*6*k)
        local x2,y2=round(x+b*6*k),round(y-a*6*k)
        local xi,yi=round(u-18*k*a),round(v-18*k*b)
        for sign=-1,1,2 do
            local ex,ey=round(x-sign*b*6*k),round(y+sign*a*6*k)
            local ix,iy=round(x-sign*b*4*k),round(y+sign*a*4*k)
            D.tri(round(u),round(v),ex,ey,ix,iy,-61,softMint)
            D.tri(round(u),round(v),ix,iy,xi,yi,-61,softMint)
        end
        D.tri(x1,y1,x2,y2,round(x+4*k*a),round(y+4*k*b),-61,softMint)
        return
    end
    if o.physical==false then mint=c.alert and coveredAlert or coveredBearing end
    local bx,by=u-a*length,v-b*length
    local w=min(11*k,length*.125)
    D.tri(round(u),round(v),round(bx-b*w),round(by+a*w),round(bx+b*w),round(by-a*w),-61,mint)
end

local function orderArrow(c,s,id,k)
    local o=s.targets[id]
    if not o or not o.visible or o.unmarked or o.health<=0 or (o.kind~="air" and not o.sipli) then return end
    local x,y=project(c,o.x,o.y,o.z)
    if x and x>=0 and x<=D.w and y>=0 and y<D.h then
        local offset=(o==s.selected or o.secondary or o.required) and 49 or 32
        mark(assigned,x,y+offset*k,14*k,25*k,contactTint(s,o,D.behindPanel(c,x,y),true))
    end
end

local secondaryMarks={}
function W.hud(p,c)
    D.hudBand("contacts")
    local s=p.weapons
    if not s.network then s.camera=c end
    local k=min(D.h/1080,D.w/1580)
    if p.squad then
        for _,o in ipairs(p.squad) do
            if o.visible then
                local x,y=project(c,o.x,o.y,o.z)
                if x and x>0 and x<D.w and y>0 and y<D.h then
                    local faded=D.behindPanel(c,x,y)
                    mark(allyAir,x,y,32*k,32*k,faded and fadedWhite or white)
                    AC6Coop.label(o.client,x,y-29*k,k,faded)
                end
            end
        end
    end
    local wingman=s.wingman and s.friends[s.wingman]
    if wingman and wingman.health>0 then
        pointer(c,wingman,k,true)
    end
    do
        local named=false
        for _,o in ipairs(s.friends) do
            if o.visible and o.health>0 then
                local x,y=project(c,o.x,o.y,o.z)
                if x and x>=0 and x<=D.w and y>=0 and y<=D.h then
                    local tint=contactTint(s,o,D.behindPanel(c,x,y))
                    local tag=s.sipli and callsigns[o.callsign]
                    if tag and (o.kind=="air" or o.close) then
                        local w=tag[2]*k
                        mark(tag[1],x+(x>D.w-w-20*k and -1 or 1)*(16*k+w*.5),y,w,26*k,tint)
                    end
                    if o.role=="wing" then
                        mark(wingBox,x,y,36*k,36*k,tint)
                        mark(shamrock,x+(x>D.w-147*k and -82 or 82)*k,y+8*k,128*k,26*k,tint)
                    elseif o.kind=="air" then
                        mark(allyAir,x,y,26*k,26*k,tint)
                        if o.role=="windhover" and not named then
                            mark(windhover,x+(x>D.w-160*k and -91 or 91)*k,y,144*k,26*k,tint)
                            named=true
                        end
                    else
                        mark(friend,x,y,26*k,24*k,tint)
                        if o.model=="esm" then
                            if o.sipli then mark(radarLabel,x+(x<90*k and 58 or -58)*k,y,74*k,26*k,tint)
                            else mark(esmText,x+(x<80*k and 44 or -44)*k,y,58*k,26*k,tint) end
                        end
                    end
                end
            end
        end
    end
    -- A weapon swap can precede the next seeker scan. Keep its previous
    -- primary in the normal contact pass until a valid one takes over.
    local current=s.selected
    if current and (current.health<=0 or current.unmarked or not W.eligible(current,s.mode,s)) then current=nil end
    for _,o in ipairs(s.targets) do
        o.hx=nil
        if o.health>0 and o.visible and not o.unmarked and o~=current then
            local x,y=project(c,o.x,o.y,o.z)
            if x and x>=0 and x<=D.w and y>=0 and y<=D.h then
                if o.secondary then
                    o.hx,o.hy=x,y
                    secondaryMarks[#secondaryMarks+1]=o
                else
                    track(p,o,x,y,k,false,c,s.mode)
                end
            end
        end
    end
    D.hudBand("primary")
    -- Locked secondaries also sit above the ordinary green contact pass.
    for i=1,#secondaryMarks do
        local o=secondaryMarks[i]
        secondaryMarks[i]=nil
        track(p,o,o.hx,o.hy,k,false,c,s.mode)
    end
    -- Draw the primary last so an overlapping contact cannot obscure its range.
    if current then
        local x,y=project(c,current.x,current.y,current.z)
        if x and x>=0 and x<=D.w and y>=0 and y<=D.h then
            gunsight(p,c,current,k)
            track(p,current,x,y,k,s.mode==1 and lock or special,c,s.mode)
        else pointer(c,current,k) end
    end
    do
        local call=s.support
        if call and call.targets then
            for i=1,min(#call.targets,call.markCount or 0) do orderArrow(c,s,call.targets[i],k) end
        elseif (not call or call.wingOverride) and wingman and wingman.health>0 and wingman.tactic=="attack" then
            orderArrow(c,s,wingman.focus,k)
        end
    end
    if current and current.hx then label(p,current,k,true,c) end
    for _,o in ipairs(s.salvo) do
        if o.secondary and o.hx then label(p,o,k,false,c) end
    end
    if s.network then
        -- Projected label positions are transient, never session state.
        if current then current.hx,current.hy=nil,nil end
        for _,o in ipairs(s.salvo) do o.hx,o.hy=nil,nil end
    end
    local art=AC6Strike.plate(s)
    if art then AC6Strike.reticle(p,c,k,project,mark) end
    local red=c.alert and D.red
    if s.notice>0 and not (s.finale and s.finale.phase=="escape" and s.finale.left>35640) then
        mark(red and red[s.message] or s.message,D.cx,D.cy-73*k,(s.message==hit and 86 or 188)*k,40*k)
    end
    if s.switchTicks>0 then
        local title=art and s.mode==2 and art.banner or banner[s.mode]
        mark(red and red[title] or title,D.cx,D.h*.771,300*k,40*k)
    end
    D.hudBand("ammo")
    local x,y=D.w-590*k,D.h-255*k
    local lv=esmLevels[s.esm]
    local plate=(art and (lv and art.esm or art.panel) or (lv and esmPanel or panel))[s.mode]
    mark(red and red[plate] or plate,x+235*k,y+92*k,470*k,184*k)
    if lv then mark(lv,x+409*k,y+15*k,102*k,34*k) end
    local dmg=p.damage or 0
    for j=2,0,-1 do
        mark(red and red[220+dmg%10] or 220+dmg%10,x+(383+j*20)*k,y+163*k,19*k,30*k)
        dmg=floor(dmg/10)
    end
    for i=0,2 do
        local ammo=i==0 and s.gunAmmo or s.racks[i].ammo
        -- Reserve a complete multi-lock salvo on the trigger frame. The
        -- physical rails empty in sequence, and cancellation frees a reservation.
        if i==2 then ammo=max(0,ammo-#s.queue) end
        for j=3,0,-1 do
            if i==0 and s.unlimited or i>0 and s.racks[i].profile.unlimited==1 then
                mark(1,x+(383+j*20)*k,y+(52+i*37)*k,13*k,3*k,red and D.warningInk or mint)
            else
                mark(red and red[220+ammo%10] or 220+ammo%10,x+(383+j*20)*k,y+(52+i*37)*k,19*k,30*k)
            end
            ammo=floor(ammo/10)
        end
    end
    if s.gun>AC6Flight.aircraft(p).gunInterval-9 then mark(1,x+414*k,y+68*k,70*k,2*k,red and D.warningInk or amber) end
    local r=s.racks[s.mode]
    local icons=s.mode==2 and art and art.ready and art or missileArt
    AC6Strike.indicator(r,icons,x,y,k,red,mark,s.mode==2 and s.queue)
end
AC6Weapons=W
