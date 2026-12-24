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
    front={},
    sweep={{1,"sipliOrders"},{7.55,"sipliPursue"},{15.4,"sipliSupport"},{60,"sipliGunners"}},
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

local state
function R.reset()
    state=nil
    A.radio(nil)
end
local function play(q,name,t)
    q.name,q.start=name,t
    local finish=t+clips[name].length
    q.busy=finish+.12
    -- Keep dialogue cues in sync. Spontaneous radio calls wait for three
    -- seconds of silence, measured from the end of the entire recording.
    q.quietUntil=finish+3
    if clips[name].textOnly then A.radio(nil) else A.radio(name) end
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
        if t>=q.nextLaunch then
            local missile=s.shots[#s.shots]
            if missile and missile.target and missile.target.kind=="air" and not q.enemyCall then
                q.launchLine="breakaway"
            else
                q.launchLine=s.lastRack==2 and "foxthree" or "foxtwo"
            end
            q.launchEnd=t+1.6
        end
    end
    if t<q.quietUntil or room<1 then return end
    local name
    if t>=q.warning then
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
    if q.lowPending and room>=clips.lowxma.length then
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
        if clips[name].length<=room then
            if scored then q.otherKill=not q.otherKill else q.otherLock=not q.otherLock end
            q.call=t+14
            return play(q,name,t)
        end
    end
    if q.launchLine and t<=q.launchEnd and room>=clips[q.launchLine].length then
        name=q.launchLine
        q.enemyCall=name=="breakaway"
        q.launchLine,q.nextLaunch=nil,t+11
        return play(q,name,t)
    end
    local o=s.selected
    if t>=q.nextGuns and o and o.visible and o.kind=="air" and p.weapons.gunAmmo>0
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
    vwatch=49,vtower=54,vpass=55,vwing=56,vav=56,vwind=57}
local takes={sipliSupport="promise",sipliHome="promise",orders="command",regroup="command",evacuate="command",
    clear="bank",strigon="bank",tail="bank",special="special",promise="promise",
    vridge="vwatch",vsupply="vtower",vradar="vpass",vfront="vwing",
    vorders="vwatch",vlast="vpass",vhere="vwing",vtracked="vwing",
    vwave="vtower",vmany="vpass",vlies="vwing",vhold="vwind",vsix="vwind",
    vassist="vpass",vformation="vtower",vfind="vav",vdata="vav",vmine="vav"}
local homeTakes={"av","av","vwatch","vwatch","vav","vpass","vpass","vwing","vwind"}
local function transmission(name,clip,index,age,k)
    local who=clip[index][3]
    local key=name=="vhome" and homeTakes[index] or takes[name] or who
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
        local y=cam.chase and (cam.mix or 0)>0 and 126 or 24
        D.sprite(texture(lang.."_"..clip[index][2]),D.cx-576*k,y*k,1152*k,140*k,-70,white)
    end
    transmission(q.name,clip,index,age,k)
end
function R.hud(p,cam)
    local s=p.weapons
    if s.objectives==0 then
        if state then R.reset() end
        return
    end
    local phase,t=phaseTime(s)
    local list=phase=="shome" and s.finale.returnCalls
        or phase=="regroup" and AC6SipliRadio.regroup(s.sipli) or timeline[phase]
    if not list then
        if state then R.reset() end
        return
    end
    if not state or state.phase~=phase or state.pilot~=p or state.sortie~=p.sortie
        or t<state.time or t-state.time>1 then
        R.reset()
        state={phase=phase,pilot=p,sortie=p.sortie,index=1,busy=0,quietUntil=0,start=0,
            call=t+1,warning=t+.5,progress=1,follow=0,kill=s.feed[1],
            nextLaunch=t,nextGuns=t,dropCheck=t}
    end
    local q=state
    q.time=t
    if q.name and t>=q.busy then
        -- Also release the music fader if a stream completion was missed.
        q.name=nil
        A.radio(nil)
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
        if not stale and t-cue[1]<.6 and allowed(name,p) then play(q,name,t) end
        q.index=q.index+1
        cue=list[q.index]
    end
    local nextTime=cue and cue[1] or math.huge
    if phase=="sweep" and s.sipli.halfAt and s.remaining>0 then
        local age=(s.tick-s.sipli.halfAt)/120
        -- Tie progress calls to real TGT losses. Keep the reply next to
        -- AWACS but leave a gap before optional chatter.
        if not q.half and age<16 and t>=q.busy and t>=10.8 then
            q.half=t
            play(q,"sipliHalf",t)
        elseif q.half and not q.reply and t>=q.busy and t>=q.half+2.75 then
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
        elseif not q.reported then
            q.reported=true
            if s.finale.time-at<72 then play(q,"strigon",t) end
        end
    end
    if phase=="opening" or phase=="escape" or phase=="nimbus" then
        tactical(q,p,cam,t,nextTime-t-.2)
    end
    draw(q,t,cam)
end
AC6Radio=R
