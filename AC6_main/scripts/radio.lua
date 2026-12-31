-- Local presentation only. Read the current pilot view, never write radio
-- state to a checkpoint, a replicated contact, or the shared mission clock.
local R={}
local A,D,S,F,clips=AC6Music,AC6Draw,AC6Settings,AC6Finale,AC6RadioClips
local white=Colour(255,255,255,255)
local images={}
local function texture(key)
    if not images[key] then images[key]=D.texture("radio/"..key) end
    return images[key]
end

-- Each timeline uses seconds since the corresponding phase began. The
-- cutscene has its own soundtrack. Its duration does not shift these cues.
local timeline={
    opening={
        {3,"alert"},{8,"ghost"},{13,"orders"},{21.5,"roger"},
        {29,"windhover"},{36.5,"special"},{44,"fleet"},{52,"bombers"},
        {59,"bulletin"},{71,"safe"},{74,"identify"},{80,"reaction"},
        {93,"tanks"},{101,"fleetcheck"},{112,"sectorcall"},{121,"knock"},
        {134,"runway"},{141,"goodwork"},{162,"east"},{170,"armor"},
        {177,"tail"},{187,"evacdone"},{206,"police"},{222,"needammo"},
        {260,"shelter"},{285,"holdline"},{305,"citysaved"},{325,"fleetfire"},
    },
    hold={{0,"turning"}},
    nimbus={
        {2,"missiles"},{10,"lost"},{14,"blast"},{20,"where"},
        {24,"inbound"},{27,"dodge"},{34,"city"},{49,"friendly"},
        {67,"attack"},{80,"news"},{87,"direction"},
        {91,"evacuate"},
    },
    escape={
        {.35,"protest"},{9.5,"regroup"},{23.5,"comply"},{29,"leave"},
        {46,"enemy"},{56,"pursuit"},{87,"hit"},{91,"confused"},{96,"captain"},
    },
    egress={{.1,"clear"},{4.7,"promise"}},
    front={},bfront={},assault={},
    sweep={{1,"sipliOrders"},{7.55,"sipliPursue"},{15.4,"sipliSupport"},{28,"sipliGunners"}},
    vitoze={},vhome={{.1,"vhome"}},
}
local function phaseTime(s)
    local f=s.finale
    if s.sipli then
        local ops=s.sipli
        if f then
            if f.phase=="egress" then return "shome",(f.exitTicks-f.exitLeft)/120 end
            return nil,0
        end
        if ops.barto then
            if ops.sweepTick then return "assault",(s.tick-ops.sweepTick)/120 end
            return "bfront",s.tick/120
        end
        if ops.sweepTick then return "sweep",(s.tick-ops.sweepTick)/120 end
        if ops.complete then return "regroup",(s.tick-ops.complete)/120 end
        return "front",s.tick/120
    end
    if not f then return s.raid and "vitoze" or "opening",s.tick/120 end
    if f.vitoze and f.phase=="egress" then return "vhome",(f.exitTicks-f.exitLeft)/120 end
    if f.phase=="escape" then return "escape",(F.escapeTicks-f.left)/120 end
    if f.phase=="egress" then return "egress",(F.exitTicks-f.exitLeft)/120 end
    return f.phase,f.time/120
end
local function wingAlive(p)
    local s=p.weapons
    local wing=s.wingman and s.friends[s.wingman]
    return (wing and wing.health>0) or (s.network and p.squad and #p.squad>0)
end
local function allowed(name,p)
    if clips[name][1][3]=="wing" or name=="knock" then return wingAlive(p) end
    if name=="bombers" then
        for _,o in ipairs(p.weapons.targets) do
            if o.model=="b52" and o.health>0 then return true end
        end
        return false
    end
    return true
end

-- Combat reports for the player's aircraft share one start-to-start
-- interval. Mission dialogue, controllers talking to other units and
-- the allies' own Fox calls do not consume it. The mission tick remains
-- monotonic when a phase restarts its dialogue clock at zero.
local interval=8*120
local personal={
    foxtwo=true,foxthree=true,lowxma=true,gunsrange=true,lock=true,talislock=true,
    down=true,garudakill=true,chopper=true,warning=true,checktail=true,tracked=true,radar=true,
    vlaunch=true,vfox=true,vhit=true,vlock=true,vsupport=true,vtracked=true,vtail=true,
    spFox=true,spHit=true,spEmpty=true,spRadar=true,spLocked=true,spESM=true,
    spLock=true,spGround=true,spFacility=true,spArmour=true,spDown=true,spGuns=true,
    spEvadeOne=true,spSix=true,
    btGroundLock=true,btTracked=true,btLock=true,btEvade=true,btTail=true,btESM=true,
    btFox=true,btSAM=true,btVehicle=true,btFacility=true,btGround=true,btAA=true,
    btRockets=true,btFAEB=true,btAir=true,btRocketsShort=true,btRadarLock=true,
    btFoxThree=true,btIncoming=true,btTargetHit=true,btEvasion=true,
}
local state,channel,field
local function silence()
    state=nil
    A.radio(nil)
end
function R.reset()
    channel,field=nil,nil
    silence()
end
local function play(q,name,t)
    -- All mission timelines and event-driven speech share one channel.
    -- A due story cue keeps its position until the current speaker finishes.
    if q.name then return false end
    local finish=t+clips[name].length
    if q.deadline and finish>q.deadline then return false end
    if personal[name] then
        if not q.ready then return false end
        q.channel.next=q.channel.tick+interval
        q.ready=false
        if name=="vsupport" or name=="spESM" or name=="btESM" then q.channel.entry=nil end
    end
    q.name,q.start=name,t
    q.busy=finish+.12
    -- Keep dialogue cues in sync. Spontaneous radio calls wait for three
    -- seconds of silence, measured from the end of the entire recording.
    q.quietUntil=finish+3
    if not clips[name].textOnly then A.radio(name) end
    return true
end
local function finish(q,t)
    if not q.name or t<q.busy then return end
    -- Allow a delayed native completion callback. The duration remains
    -- authoritative when silent or when Forts omits the callback entirely.
    if A.radioActive() and t<q.busy+.2 then return end
    q.name=nil
    A.releaseRadio()
end
local progress={"progress","push","tired"}
local function dropsCleared(s)
    local deployed=false
    for _,o in ipairs(s.targets) do
        if o.carrier then
            if o.health>0 then return false end
            deployed=true
        elseif o.model=="c17" and o.health>0 and o.cargo and o.cargo>0 then
            return false
        end
    end
    return deployed
end
local function tactical(q,p,cam,t,room)
    local s=p.weapons
    local killed=s.feed[1]
    local locked=s.selected and s.selected.locked
    local incoming=p.incoming and p.incoming>=s.tick
    -- Keep a pending warning only while the same danger is still present.
    if not cam.missileAlert then q.alert=nil end
    if not incoming then q.incoming=nil end
    local danger=cam.missileAlert and not q.alert
    local tracked=incoming and not q.incoming
    local acquired=locked and not q.locked
    local scored=killed and not killed.ally and killed~=q.kill and killed.ttl>780
    q.kill,q.locked=killed,locked
    -- Preserve brief events across the end of a current transmission.
    -- Drop old calls rather than reporting a launch many seconds later.
    if s.lastLaunch and s.lastLaunch~=q.launch and s.tick-s.lastLaunch<24 then
        q.launch=s.lastLaunch
        local rack=s.racks[s.lastRack]
        if s.lastRack==2 and rack.ammo<=4 and not q.low then q.lowPending=true end
        if t>=q.nextLaunch and (s.lastRack==1 or rack.code=="XMA4") then
            local missile=s.shots[#s.shots]
            if missile and missile.target and missile.target.kind=="air" and not q.enemyCall then
                q.launchLine="breakaway"
            elseif s.lastLaunch>=q.channel.next then
                q.launchLine=s.lastRack==2 and "foxthree" or "foxtwo"
            else
                q.launchLine=nil
            end
            q.launchEnd=t+1.6
        end
    end
    if t<q.quietUntil or room<1 then return end
    local name
    if q.ready and t>=q.warning then
        if danger then name=q.tailCall and "checktail" or "warning"
        elseif tracked and wingAlive(p) then name=q.short and "radar" or "tracked" end
        if name and clips[name].length<=room then
            q.alert,q.incoming=cam.missileAlert,incoming
            q.warning=t+18
            if danger then q.tailCall=not q.tailCall end
            q.short=not q.short
            return play(q,name,t)
        end
    end
    if q.ready and q.lowPending and room>=clips.lowxma.length then
        q.low,q.lowPending=true,nil
        return play(q,"lowxma",t)
    end
    if s.support and s.support.mode=="attack" and s.support.started~=q.called
        and s.tick-s.support.started<360 and room>=clips.takeone.length then
        q.called=s.support.started
        return play(q,"takeone",t)
    end
    if q.phase=="opening" and t>=102 and not q.cleared and t>=q.dropCheck
        and room>=clips.dropclear.length and wingAlive(p) then
        q.dropCheck=t+1
        if dropsCleared(s) then
            q.cleared=true
            return play(q,"dropclear",t)
        end
    end
    if q.phase=="opening" and t>=85 and q.progress<=#progress
        and (s.wave>0 or s.remaining<=6) then
        local nextLine=progress[q.progress]
        if t>=q.follow and clips[nextLine].length<=room then
            q.progress=q.progress+1
            q.follow=t+5.25
            if allowed(nextLine,p) then return play(q,nextLine,t) end
        end
    elseif q.phase=="escape" and not q.west and t>=33 and p.fx<-.4
        and p.x-F.west<14000 and room>=clips.west.length then
        q.west=true
        return play(q,"west",t)
    end
    if t>=q.call and (scored or acquired) then
        if scored then
            if killed.model=="ah64" then name="chopper"
            elseif killed.weapon==0 then name="strafed"
            elseif s.remaining>0 and s.remaining<=3 and wingAlive(p) then name="finishfast"
            else name=q.otherKill and "garudakill" or "down" end
        else name=q.otherLock and "talislock" or "lock" end
        if (q.ready or not personal[name]) and clips[name].length<=room then
            if scored then q.otherKill=not q.otherKill else q.otherLock=not q.otherLock end
            q.call=t+8
            return play(q,name,t)
        end
    end
    if q.launchLine and (q.ready or not personal[q.launchLine]) and t<=q.launchEnd and room>=clips[q.launchLine].length then
        name=q.launchLine
        q.enemyCall=name=="breakaway"
        q.launchLine,q.nextLaunch=nil,t+8
        return play(q,name,t)
    end
    local o=s.selected
    if q.ready and t>=q.nextGuns and o and o.visible and o.kind=="air" and p.weapons.gunAmmo>0
        and room>=clips.gunsrange.length then
        local x,y,z=o.x-p.x,o.y-p.y,o.z-p.z
        if x*x+y*y+z*z<=1000^2 and x*p.fx+y*p.fy+z*p.fz>0 then
            q.nextGuns=t+26
            return play(q,"gunsrange",t)
        end
    end
end
-- Cropped 20 fps footage advances with the current speaker, not each
-- caption. This leaves the engine's single movie player and input alone.
local lengths={awacs=68,bank=58,command=140,wing=56,promise=70,
    special=52,wind=86,av=62,fleet=82,
    bwest=44,beast=35,bsnake=65,bpush=45,
    vwatch=49,vtower=54,vpass=55,vwing=56,vav=56,vwind=57}
local takes={btWest="bwest",btEast="beast",btSnake="bsnake",btQuoxPush="bpush",
    btRotors="bpush",btEastWin="beast",btWestWin="bwest",
    btSnakeInbound="bsnake",btSnakeFire="bsnake",btSnakeHurt="bsnake",btSnakeWin="bsnake",
    sipliSupport="promise",sipliHome="promise",orders="command",regroup="command",evacuate="command",
    clear="bank",strigon="bank",tail="bank",special="special",promise="promise",
    vridge="vwatch",vsupply="vtower",vradar="vpass",vfront="vwing",
    vorders="vwatch",vlast="vpass",vhere="vwing",vtracked="vwing",
    vwave="vtower",vmany="vpass",vlies="vwing",vhold="vwind",vsix="vwind",
    vassist="vpass",vformation="vtower",vfind="vav",vdata="vav",vmine="vav"}
local homeTakes={"av","av","vwatch","vwatch","vav","vpass","vpass","vwing","vwind"}
local function transmission(name,clip,index,age,k)
    local who=clip[index][3]
    local key=name=="vhome" and homeTakes[index] or takes[name] or who
    if name=="btWestWin" and who~="warlock4" then return end
    local count=lengths[key]
    if not count then return end
    local first,last=index,index
    while first>1 and clip[first-1][3]==who do first=first-1 end
    while last<#clip and clip[last+1][3]==who do last=last+1 end
    local start=clip[first][1]
    local finish=clip[last+1] and clip[last+1][1] or clip.length
    local elapsed=age-start
    local height=math.floor(220*k*math.max(.025,math.min(1,elapsed/.14,(finish-age)/.14))+.5)
    local frame=1+math.min(count-1,math.floor(count*elapsed/(finish-start)))
    local id=texture("motion/"..key..frame)
    D.sprite(id,D.w-math.floor(436*k+.5),math.floor(158*k-height*.5+.5),
        math.floor(316*k+.5),height,-70,white)
end
local function draw(q,t,cam)
    local clip=clips[q.name]
    local age=t-q.start
    if not clip or age>=clip.length then return end
    local index=1
    for i=2,#clip do
        if clip[i][1]>age then break end
        index=i
    end
    local k=math.min(D.w/1920,D.h/1080)
    local _,lang=S.dialogue()
    if lang then
        local y=clip.base and 48 or 24
        D.sprite(texture(lang.."_"..clip[index][2]),D.cx-576*k,y*k,1152*k,140*k,-70,white)
    end
    if not clip.base then transmission(q.name,clip,index,age,k) end
end
-- A fast crossing can occur in the middle of a transmission. Carry its
-- remaining audio and caption onto the airfield clock. Keep the campaign
-- channel and its one-shot events intact until the same pilot returns.
function R.enterField(s)
    field={busy=0}
    if state and state.name and state.channel.owner==s then
        field.name=state.name
        field.start=state.start-state.time
        field.busy=state.busy-state.time
        state.name=nil
        state.busy,state.quietUntil=state.time,state.time+3
        return math.max(0,math.ceil((field.busy+.2)*120))
    end
    return 0
end
function R.leaveField()
    if field then A.radio(nil) field=nil end
end
function R.tower(b,cam,key)
    local t=b.pilot.weapons.tick/120
    if not field then field={busy=0} end
    local q=field
    finish(q,t)
    if key and not q.name then
        local token=(b.phaseAt or 0)+(b.hintAt or 0)
        if q.last~=token and play(q,"base"..key:sub(1,1):upper()..key:sub(2),t) then
            q.last=token
        end
    end
    if q.name then draw(q,t,cam) end
end
-- A co-op cut is synchronized. Carry only an already speaking voice
-- through the quiet opening of the movie/report, never a new cue.
function R.handoff(stage)
    local q=state
    if not q or not q.deadline or not q.name then return end
    if stage~=(q.phase=="hold" and "film" or "report") then return end
    state=nil
    local cam={}
    return function(elapsed)
        local t=q.time+elapsed
        finish(q,t)
        if q.name then draw(q,t,cam) return true end
    end
end
-- A late victory can push the final call past the normal fly-out. In
-- solo play keep flying through that tail, rather than cutting to the
-- movie or report mid-sentence. Only the radio's local clock gets extra
-- ticks. Network simulation and explicit skips never wait on a sound.
function R.waitForTail(s)
    local q,f=state,s.finale
    if not f or not q or not q.name or q.channel.owner~=s or s.network then return false end
    if not ((f.phase=="egress" and f.exitLeft==1) or
            (f.phase=="hold" and f.time==F.holdTicks-1)) then return false end
    local phase,t=phaseTime(s)
    if phase~=q.phase or t+q.extra/120-q.time>.5 then return false end
    q.extra=q.extra+1
    return true
end
function R.hud(p,cam)
    local s=p.weapons
    if not channel or channel.owner~=s or channel.sortie~=p.sortie or s.tick<channel.tick then
        if state then silence() end
        channel={owner=s,sortie=p.sortie,next=interval,tick=s.tick}
    end
    if s.objectives==0 then return end
    local phase,t=phaseTime(s)
    if state and phase==state.phase then t=t+state.extra/120 end
    local list=phase=="shome" and s.finale.returnCalls
        or phase=="regroup" and AC6SipliRadio.regroup(s.sipli) or timeline[phase]
    if not list then return end
    local covered=(s.esm or 0)>0
    if covered and not channel.covered then channel.entry=s.tick end
    channel.covered=covered
    if not covered or channel.entry and s.tick-channel.entry>=1200 then channel.entry=nil end
    if state and phase==state.phase and t<state.time then silence() end
    if not state or state.phase~=phase then
        local old=state
        state={phase=phase,channel=channel,index=1,busy=0,quietUntil=0,start=0,earliest=t-.6,extra=0,
            call=t+1,warning=t+.5,progress=1,follow=0,kill=s.feed[1],
            nextLaunch=t,nextGuns=t,dropCheck=t}
        if s.network then
            -- Both M01 transitions have over 2.9 seconds before narration.
            -- Leave room for the final buffer and never queue past that.
            if phase=="hold" then state.deadline=F.holdTicks/120+2
            elseif phase=="egress" then state.deadline=F.exitTicks/120+2 end
        end
        if old then
            -- A new phase resets the script clock, not the voice, caption
            -- or portrait. Translate the old timestamps by the same offset.
            local offset=t-old.time-(s.tick-channel.tick)/120
            state.name,state.start=old.name,old.start+offset
            state.busy,state.quietUntil=old.busy+offset,old.quietUntil+offset
        end
    elseif t-state.time>1 then
        -- A forward jump skips missed cues without forgetting sector calls.
        state.earliest=t-.6
    end
    channel.tick=s.tick
    local q=state
    q.time=t
    q.ready=s.tick>=channel.next
    q.missileAlert=cam.missileAlert
    finish(q,t)
    if s.sipli and not s.finale and p.returnAt and p.fz<0 and p.z-AC6Resupply.returnLine(p)<=3000 then
        if channel.approach~=p.returnAt and play(q,"baseNear",t) then
            channel.approach=p.returnAt
        end
        return draw(q,t,cam)
    end
    if phase=="bfront" or phase=="assault" then
        AC6FortressRadio.step(q,p,t,play,allowed)
        return draw(q,t,cam)
    end
    if phase=="front" then
        AC6SipliRadio.front(q,p,t,play,allowed)
        return draw(q,t,cam)
    end
    if phase=="vitoze" then
        AC6VitozeRadio.step(q,p,t,play)
        return draw(q,t,cam)
    end
    local cue=list[q.index]
    while cue and cue[1]<=t do
        -- Late join, resume and sandbox jumps skip expired transmissions.
        local name=cue[2]
        local stale=(name=="sipliGunners" or name=="sipliSupport") and (s.sipli.halfAt or t<q.quietUntil)
        if not stale and cue[1]>=q.earliest and allowed(name,p) and not play(q,name,t) then break end
        q.index=q.index+1
        cue=list[q.index]
    end
    local nextTime=cue and cue[1] or math.huge
    if phase=="sweep" and s.sipli.halfAt and s.remaining>0 then
        local age=(s.tick-s.sipli.halfAt)/120
        -- Tie progress calls to real TGT losses. Keep the reply next to
        -- AWACS but leave a gap before optional chatter.
        if not q.half and age<16 and not q.name and t>=10.8 then
            q.half=t
            play(q,"sipliHalf",t)
        elseif q.half and not q.reply and not q.name and t>=q.half+2.75 then
            q.reply=true
            if wingAlive(p) then play(q,"sipliHalfReply",t) end
        elseif not q.last and age>7 and s.remaining<=4 and t>=q.quietUntil
            and q.reply then
            q.last=true
            play(q,"sipliLast",t)
        end
    end
    if phase=="sweep" then AC6SipliRadio.sweep(q,p,t,nextTime-t,play) end
    if phase=="nimbus" then
        local at=s.finale.strigonAt
        if not at then
            nextTime=math.min(nextTime,F.strigonTick/120)
        elseif not q.reported and not q.name then
            q.reported=true
            if at/120>=q.earliest then play(q,"strigon",t) end
        end
    end
    if phase=="opening" or phase=="escape" or phase=="nimbus" then
        tactical(q,p,cam,t,nextTime-t-.2)
    end
    draw(q,t,cam)
end
AC6Radio=R
