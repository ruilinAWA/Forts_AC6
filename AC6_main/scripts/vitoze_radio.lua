-- Mission 02 dialogue. Keep pending calls on the local radio so a save,
-- restart or seek never replays old kills, launches or radar contacts.
local R={}
local story={
    {2.6,"vclear"},{7,"vridge"},{11.3,"vhere"},{13,"vsupply"},
    {32,"vorders"},{39.4,"vfight"},{42.55,"vlast"},{49,"vradar"},
    {54,"vwhere"},{56,"vassist"},{60,"vsmoke"},{62.2,"vfront"},
    {68,"vfind"},{73.5,"vdata"},{78,"vcivils"},{81,"vprotect"},
    {85.8,"vground"},{92,"vpilots"},{97,"vsurrender"},
    {119,"vdefeat"},{126.5,"vbroadcast"},{130.5,"vcapital"},
    {144.5,"vgames"},{151.5,"vlies"},{155,"vhold"},{161,"vmine"},{186,"vescort"},
}
local waves={"vwave","vmany","vmore"} -- fourth arrival is escorts only
local reports={"vdown","vtwo","vnice","vfour","vfive","vsix","vseven","veight","vnine"}
local function applies(name,p,s)
    if name=="vclear" then return p.runway end
    if name=="vsmoke" or name=="vfront" then return s.stations[1].health<=0 end
    if name=="vdata" then
        for _,station in ipairs(s.stations) do if station.health>0 then return true end end
        return false
    end
    if name=="vwhere" or name=="vescort" or name=="vfind" or name=="vmine" or name=="vpilots" then
        for _,o in ipairs(s.targets) do
            if o.required and o.health>0 then return true end
        end
        return false
    end
    return true
end

-- Check longer-range situation reports at 2 Hz, outside the drawing loop.
local function contacts(q,p,s,t)
    local close,threat,tail,breaking
    for _,o in ipairs(s.targets) do
        if o.health>0 then
            if o.required then
                if (o.x-o.ax)^2+(o.z-o.az)^2<4700^2 then close=true end
                if (o.x-p.x)^2+(o.z-p.z)^2<8000^2 then threat=true end
            elseif o.breakUntil and o.breakUntil>s.tick then
                breaking=true
            elseif o.attack and not p.runway then
                local x,y,z=o.x-p.x,o.y-p.y,o.z-p.z
                local along=x*p.fx+y*p.fy+z*p.fz
                local d=x*x+y*y+z*z
                if d<3500^2 and along<0 and along*along>d*.72 then tail=o end
            end
        end
    end
    if q.chaser and q.chaser~=tail then
        if q.chaser.health>0 then q.escaped=t end
        q.chaser=nil
    end
    q.close,q.threat,q.tail,q.breaking=close,threat,tail,breaking
    q.check=t+.5
end

function R.step(q,p,t,play)
    local s=p.weapons
    local locked=s.selected and s.selected.locked and s.selected
    local incoming=p.incoming and p.incoming>=s.tick
    local gear=not not p.gear
    if not q.check then
        q.wave,q.remaining,q.gear=s.wave,s.remaining,gear
        q.check,q.combat,q.advice=t,t,t+12
        q.launch,q.hit,q.locked,q.incoming=s.lastLaunch,s.lastMissileHit,locked,incoming
        while story[q.index] and story[q.index][1]<t-.6 do q.index=q.index+1 end
    end
    if q.gear and not gear and not p.runway then q.departed=t end
    q.gear=gear
    if s.wave~=q.wave then
        q.wave,q.arrival=s.wave,waves[s.wave] and t
    end
    if s.remaining~=q.remaining then
        q.remaining=s.remaining
        q.number,q.scored=reports[s.objectives-s.remaining],t
    end
    if not incoming then q.tracked=nil elseif not q.incoming then q.tracked=true end
    if locked and locked~=q.locked then q.acquired=q.ready and t or nil end
    q.locked,q.incoming=locked,incoming
    if s.lastLaunch and q.launch~=s.lastLaunch then
        q.launch,q.shot=s.lastLaunch,nil
        if s.lastRack==1 then q.shot="vlaunch"
        elseif s.racks[2].code=="XMA4" then q.shot="vfox" end
    end
    if s.lastMissileHit and q.hit~=s.lastMissileHit then q.hit=s.lastMissileHit end
    if q.name then return end

    -- Keep the most recent count when several bombers fall in one volley.
    -- A timed line can wait for a short event, but never cut off its audio.
    if q.number and t>=q.quietUntil and t-q.scored<10 then
        local line=q.number
        q.number=nil
        return play(q,line,t)
    end
    if q.arrival and t-q.arrival<10 then
        q.arrival=nil
        local line=q.wave==1 and s.remaining<s.objectives and "vformation" or waves[q.wave]
        return play(q,line,t)
    end
    if q.departed and t>=q.quietUntil and t-q.departed<12 then
        q.departed=nil
        return play(q,"vlift",t)
    end
    if q.ready and q.channel.entry and t>=q.quietUntil then
        return play(q,"vsupport",t)
    end
    local cue=story[q.index]
    while cue and cue[1]<=t do
        q.index=q.index+1
        if t-cue[1]<8 and applies(cue[2],p,s) then return play(q,cue[2],t) end
        cue=story[q.index]
    end
    if t<18 or t<q.quietUntil or cue and cue[1]-t<4.1 then return end
    if t>=q.check then contacts(q,p,s,t) end
    if q.ready and t>=q.warning then
        if q.tracked then
            q.tracked,q.warning=nil,t+18
            return play(q,"vtracked",t)
        elseif q.tail then
            q.warning=t+23
            return play(q,"vtail",t)
        end
    end
    if t>=q.advice then
        local line
        if q.close and not q.city then q.city,line=true,"vcity"
        elseif q.close and not q.bombing then q.bombing,line=true,"vbombing"
        elseif q.threat and not q.intercept then q.intercept,line=true,"vintercept" end
        if line then q.advice=t+28 return play(q,line,t) end
    end
    if t>=q.combat then
        local line
        if q.ready and q.hit and q.hit>=q.channel.next and s.tick-q.hit<144 then line="vhit"
        elseif s.lastCannonHit and s.tick-s.lastCannonHit<144 and s.cannonVictim.health>0
            and not q.fire then q.fire,line=true,"vunderfire"
        elseif q.ready and q.shot and q.launch>=q.channel.next and s.tick-q.launch<144 then line=q.shot
        elseif q.ready and locked and q.acquired and t-q.acquired<.65 then line="vlock"
        elseif q.breaking and not q.dodge then q.dodge,line=true,"vbreak"
        elseif q.tail and q.tail.health>0 and not q.pursuit then
            q.pursuit,q.chaser,line=true,q.tail,"vright"
        elseif q.escaped and t-q.escaped<4 and not q.shaken then q.shaken,line=true,"vshake"
        elseif s.remaining==5 and q.scored and t-q.scored<14 and not q.holdline then
            q.holdline,line=true,"vholdline"
        end
        if line then q.combat=t+6 return play(q,line,t) end
    end
end
AC6VitozeRadio=R
