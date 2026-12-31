-- Orthogonal triangle sprites cover a sloped edge in a single call.
-- No pixel buffer, sorting of screen pixels or per-frame texture generation.
local D = {}
local floor,min,max,abs = math.floor,math.min,math.max,math.abs
local root,probe = "ac6_flight","ac6_corner"
local base = path.."/media/"
local states,registry={}
local groundNames,groundPass,radarPass={},false,false
local inland=false
-- A registered Normal frame avoids the engine's large AC6_All state scan.
function D.radarPass(active) radarPass=active end
local images = {"solid","corner0","corner1","corner2","corner3","sun","jet","flame"}
for i=4,63 do images[i+5]="w"..i end
images[69],images[70]="clear","cockpit"
images[71],images[72],images[73]="nose","vee","pole"
for i=0,18 do images[74+i]="deg"..i end
for i=0,59 do images[93+i]="bar"..i images[153+i]="dash"..i end
for i=1,5 do images[212+i]="vapor"..i end
images[218],images[219]="hud_simple","hud_full"
for i=0,9 do images[220+i]="hud_"..i end
for i=0,7 do images[230+i]="hud_dir"..i end
images[238],images[239]="hud_ab","hud_stall"
for i=0,4 do
    images[240+i]="hud_speed"..i
    images[245+i]="hud_alt"..i
end
images[250]="hud_orbit"
for i,file in ipairs(images) do
    images[i]=AC6Media(file)..".png"
end
function D.texture(file,folder,ext)
    images[#images+1]=(folder and folder..file or AC6Media(file))..(ext or ".png")
    if registry then states[#images]=registry[images[#images]] end
    return #images
end
-- Register paired instrument sprites once. Contact and IFF artwork stays intact.
D.red={}
function D.warningSkin(id)
    local name=images[id]:sub(#base+1,-5)
    local prefix=name:match("^hud_[rw]_") or "hud_"
    D.red[id]=D.texture(prefix.."alert_"..name:sub(#prefix+1))
end
for i=218,250 do if i~=239 then D.warningSkin(i) end end
D.warningInk=Colour(255,132,133,248)
local white=Colour(255,255,255,255)
local w,h,cx,cy,focal
local function round(x) return floor(x+0.5) end

-- Normalized anti-aliased line masks shared by the bridge and the
-- rotating radar. One sprite per clipped segment, regardless of length.
local beams={}
for i=4,103 do beams[i]=D.texture("bay/rail"..i) end
function D.lineBounds(ax,ay,bx,by,thick)
    local w,h=abs(ax-bx),abs(ay-by)
    local kind=1
    local major,minor=max(w,h),min(w,h)
    local pad=thick*.5
    if minor>.5 and major>1 then
        pad=pad*math.sqrt(1+(minor/major)^2)
        local j=round(3*math.log(1+minor/(2*pad))/.69314718)
        kind=beams[4*min(25,j)+(w<h and 2 or 0)+((bx-ax)*(by-ay)<0 and 1 or 0)] or 1
    end
    local px,py=w<h and pad or .6,w<h and .6 or pad
    local left,top=round(min(ax,bx)-px),round(min(ay,by)-py)
    return kind,left,top,max(1,round(max(ax,bx)+px)-left),max(1,round(max(ay,by)+py)-top)
end

-- Forts composites whole sibling groups. Keep the flight scene and
-- instruments in one flat painter's list: the first sprite always
-- fills the viewport, the last always belongs to the active view/HUD.
local slots,used,count={},0,0
local gapStart,gapEnd=0,0
local retainedEnd,retainedStart,spareFrames=0,0,0
local airspaceUsed=false
local radarStart,radarSpare=0,0
local chartFrames,chartStops,paintFrame={},{},0
local sceneRoot=0
local bands,land,padding={},{},0
local batch,building={}
-- A moving inspection camera can write several thousand transforms per
-- frame. Bound the native child lookup for these writes. Each group owns
-- a contiguous interval of the painter's list, including the menu on top.
local flightSlots,bayParents,standby
-- Two Thunderbolts plus masked standby slots need about 7,000 slots.
-- Reserve the window order up front. Sprite controls still grow on demand.
local groupSize,groupCount=96,96
-- Bartolomeo regularly exceeds two thousand terrain masks before the
-- first aircraft. Like the hangar, give each contiguous run a bounded
-- native child list. Forts draws the first top-level window in front and
-- its children back to front. A single frame never mixes these two pools.
local ridge,flat
local ridgeCount=68
local function ridgePool()
    if not ridge then
        ridge={parents={},pool={}}
        for i=1,ridgeCount do
            local name=string.format("ac6_ridge_%04d",i)
            AddTextControl("",name,"",ANCHOR_CENTER_CENTER,Vec3(0,0,0),false,"Normal")
            SetControlSize("",name,Vec3(w,h))
            ridge.parents[i]=name
        end
    end
    return ridge.pool
end
local function ridgeParent(i)
    return ridge.parents[max(1,#ridge.parents-floor((i-1)/groupSize))]
end
local function switchPool(mountain)
    if (not not flat)==(not not mountain) then return end
    for i=1,used do
        local o=slots[i]
        if not o.hidden then ShowControl(o.parent,o.id,false) end
    end
    if mountain then
        flat,slots=slots,ridgePool()
        ridge.opening=nil
    else
        slots,flat=flat,nil
    end
    used,count,gapStart,gapEnd=0,0,0,0
    retainedEnd,retainedStart,spareFrames=0,0,0
    radarStart,radarSpare=0,0
    chartFrames,chartStops,bands,land={},{},{},{}
    sceneRoot=sceneRoot+1
end
local function clearRidge()
    if not ridge then return end
    for i=#ridge.parents,1,-1 do DeleteControl("",ridge.parents[i]) end
    ridge,flat=nil,nil
end

local function parentFor(i)
    if flat then return ridgeParent(i) end
    if not flightSlots then return root end
    -- A larger scene can grow the frontmost batch without a hard cap.
    return bayParents[max(1,groupCount-floor((i-1)/groupSize))]
end
local function leaveBay()
    if not flightSlots then return end
    for i=#bayParents,1,-1 do DeleteControl("",bayParents[i]) end
    standby,D.bayPrepared=nil,0
    slots,flightSlots,bayParents,used,count=flightSlots,nil,nil,0,0
    sceneRoot=sceneRoot+1
end
local function viewport(horizontal)
    if not ScreenToWorld or not IsPointVisible then return 0 end
    local lo,hi=0,16384
    for i=1,15 do
        local m=(lo+hi)*.5
        local point=horizontal and Vec3(m,1) or Vec3(1,m)
        if IsPointVisible(ScreenToWorld(point),"") then lo=m else hi=m end
    end
    return round((lo+hi)*.5)
end
function D.create()
    leaveBay()
    clearRidge()
    sceneRoot=sceneRoot+1
    chartFrames,chartStops={},{}
    bands,land={},{}
    -- Forts installs the UI functions after loading the script modules.
    -- Resolve the native states here, including all previously assigned IDs.
    if not registry and SetSpriteState and AC6FlightSprites then
        registry={}
        AC6FlightSprites(function(state,file,name)
            local png=AC6Media(file)..".png"
            registry[png]=state
            groundNames[state or png]=name
        end)
        for i,file in ipairs(images) do states[i]=registry[file] end
    end
    AddSpriteControl("",probe,images[1],ANCHOR_BOTTOM_RIGHT,Vec3(1,1),Vec3(0,0,0),false)
    SetControlColour("",probe,Colour(255,255,255,0))
    -- Anchor the entire viewport to the real screen centre, including
    -- while Forts is still resolving the HUD size at the start of a match.
    AddTextControl("",root,"",ANCHOR_CENTER_CENTER,Vec3(0,0,0),false,"Normal")
    slots,used,count={},0,0
    gapStart,gapEnd,retainedEnd,retainedStart=0,0,0,0
    radarStart,radarSpare,spareFrames=0,0,0
    D.resize()
end

function D.resize()
    local pos,size=GetControlAbsolutePos("",probe),GetControlSize("",probe)
    local a,b=round(pos.x+size.x),round(pos.y+size.y)
    if a<320 or b<240 then
        a,b=viewport(true),viewport(false)
        if a<320 or b<240 or a>=16384 or b>=16384 then
            if w then return end
            a,b=1067,600
        end
    end
    if a==w and b==h then return end
    w,h,cx,cy,focal=a,b,a*.5,b*.465,b*.96
    D.w,D.h,D.cx,D.cy,D.focal=w,h,cx,cy,focal
    SetControlSize("",root,Vec3(w,h))
    if ridge then
        for _,name in ipairs(ridge.parents) do SetControlSize("",name,Vec3(w,h)) end
    end
    if bayParents then
        for _,name in ipairs(bayParents) do SetControlSize("",name,Vec3(w,h)) end
    end
end
function D.destroy()
    leaveBay()
    clearRidge()
    if ControlExists("",root) then DeleteControl("",root) end
    if ControlExists("",probe) then DeleteControl("",probe) end
    w,h,slots,used,count=nil,nil,{},0,0
end
function D.begin(inBay,mountain)
    if flightSlots and not inBay then leaveBay() end
    switchPool(mountain)
    if inBay and not flightSlots then
        for i=1,used do ShowControl(slots[i].parent,slots[i].id,false) end
        -- Forts composites the first window in front, but siblings *inside*
        -- that window paint in insertion order. Create the front windows
        -- first. Populate them from back to front as the scene grows.
        flightSlots,slots,bayParents,used=slots,{},{},0
        for j=1,groupCount do
            local name=string.format("ac6_bay_%04d",j)
            AddTextControl("",name,"",ANCHOR_CENTER_CENTER,Vec3(0,0,0),false,"Normal")
            SetControlSize("",name,Vec3(w,h))
            bayParents[j]=name
        end
        gapStart,gapEnd=0,0
        sceneRoot=sceneRoot+1
    end
    paintFrame=paintFrame+1
    count,padding,building,groundPass,radarPass=0,0,nil,false,false
    D.groundTime,D.submitTime,D.binds=0,0,0
    D.bayUpdated=false
    airspaceUsed,inland=false,false
end
function D.count() return count end
-- The menu polls input faster than the inspection camera moves. Reuse only
-- an uninterrupted run of slots, in this viewport and on this control root.
function D.reuseScene(range,revision)
    if range.revision==revision and range.frame==paintFrame-1 and range.owner==sceneRoot
        and range.w==w and range.h==h and range.first==count and range.last<=used then
        range.frame,count,padding=paintFrame,range.last,range.padding
        return true
    end
    range.first,range.w,range.h,range.owner=count,w,h,sceneRoot
    return false
end
function D.saveScene(range,revision)
    range.revision,range.frame,range.last,range.padding=revision,paintFrame,count,padding
end
-- Performance tiers count the same visible scene as the compact list.
function D.worldCount() return count-padding end
-- Append to a frozen frame without invalidating the cached airframe or gap.
-- Reuse the same boundary on edits and truncate back to it on close.
function D.overlay(boundary)
    -- A paint error may leave appended controls visible before finish().
    if boundary then used=max(used,min(count,#slots)) end
    count=boundary or used
    airspaceUsed=true
    return count
end
local function reserveSlot(i,name,kind,q,pool)
    pool=pool or flightSlots or slots
    local mountain=ridge and pool==ridge.pool
    local parent=mountain and ridgeParent(i) or root
    local id=(mountain and "ac6_range_" or "ac6_slot_")..i
    kind=kind or 1
    local size,pos=Vec3(q and q.w or 1,q and q.h or 1),Vec3(q and q.x or 0,q and q.y or 0,-44)
    AddSpriteControl(parent,id,name or (states[kind] and AC6FlightSpriteName or images[kind]),ANCHOR_TOP_LEFT,size,pos,false)
    pool[i]={id=id,parent=parent,kind=kind,x=pos.x,y=pos.y,w=size.x,h=size.y,size=size,pos=pos,single=name}
    if states[kind] and not name then SetSpriteState(parent,id,states[kind]) end
    ShowControl(parent,id,false)
end
-- Collect the opening terrain's texture order without touching any visible
-- controls, the player's pose, the combat clock or the current camera. A
-- different start marker, view or viewport invalidates only this plan.
local function openingPlan(point,view)
    local plan=ridge.opening
    if plan and plan.point==point and plan.view==view and plan.w==w and plan.h==h then return plan end
    local cam={startPoint=point}
    AC6Bartolomeo.reset(cam)
    -- Both spawn cameras are clear of the mountains and have no look offset.
    local back=view==1 and 15.5 or -2.8
    local lift=view==1 and back*(.765*h-cy)/focal or .8
    cam.y,cam.z=cam.y+cam.uy*lift-cam.fy*back,cam.z+cam.uz*lift-cam.fz*back
    plan={point=point,view=view,w=w,h=h,cursor=0}
    local previous,stops,n,oldPadding,active,pass=land,bands,count,padding,inland,groundPass
    land,bands,building,count,padding={preview=plan},{},0,0,0
    AC6Bartolomeo.draw(cam,false)
    land,bands,building,count,padding,inland,groundPass=previous,stops,nil,n,oldPadding,active,pass
    ridge.opening=plan
    return plan
end
-- Allocate the usual high water mark over several staging frames. When the
-- player changes starts late, update only hidden masks within the same budget.
function D.prepareVitoze(staging,mountain,point,view)
    local pool=mountain and ridgePool() or flat or flightSlots or slots
    local limit=mountain and ridgeCount*groupSize or AC6Settings.instruments==2 and 2752 or 2160
    local plan=staging and mountain and point and not flat and not building and openingPlan(point,view)
    local allocated=#pool
    local cursor=plan and plan.cursor or allocated
    if cursor>=limit then return end
    local deadline=GetRealTime()+(staging and .002 or .001)
    local n=min(limit,cursor+(staging and (mountain and 28 or 12) or 2))
    for i=cursor+1,n do
        local kind=plan and plan[i] or 1
        local o=pool[i]
        if not o then
            reserveSlot(i,groundNames[states[kind] or images[kind]],kind,nil,pool)
        elseif plan and plan[i] and o.kind~=kind then
            local single=groundNames[states[kind] or images[kind]]
            if single then
                SetControlSpriteByParent(o.parent,o.id,single)
                o.kind,o.single,o.col=kind,single,nil
            end
        end
        if plan then
            plan.cursor=i
            if i>=#plan and allocated>i then plan.cursor=allocated break end
        end
        if GetRealTime()>=deadline then break end
    end
end
function D.capacity() return #slots end

-- The first external shot uses many more pieces than the fixed chase jet.
-- Project it once into a disposable batch, then bind only unused controls
-- behind the live HUD. A missed deadline never blocks the actual crossing.
function D.prepareField(job,pilot,cam,art)
    if not w or flightSlots or building then return end
    -- Keep the shot after the present HUD. Pin this boundary even when
    -- the pilot cycles the radar or an incoming call changes the HUD.
    local start=max(1536,retainedStart,job.start or min(2112,64*floor((used+111)/64)))
    if job.owner~=sceneRoot or job.w~=w or job.h~=h or job.start~=start then
        local live,n=batch,count
        batch,count,building={},0,0
        D.projectJet(pilot,cam)
        job.pieces,job.start,job.cursor=batch,start,0
        job.owner,job.w,job.h=sceneRoot,w,h
        -- Allow for the extending wheels, captions and cue overlays.
        job.limit=start+count+96
        batch,count,building=live,n,nil
        return
    end
    if not job.pieces then return end
    local deadline=GetRealTime()+.00075
    job.cursor=max(job.cursor,used,min(start,#slots))
    for i=job.cursor+1,min(job.cursor+12,job.limit) do
        local q=job.pieces[i-start]
        local kind=q and q.kind or art[job.limit-i+1] or 1
        local single=groundNames[states[kind] or images[kind]]
        local o=slots[i]
        if not o then
            reserveSlot(i,single,kind,q)
        else
            if o.kind~=kind or o.single~=single then
                SetControlSpriteByParent(o.parent,o.id,single or (states[kind] and AC6FlightSpriteName or images[kind]))
                if states[kind] and not single then SetSpriteState(o.parent,o.id,states[kind]) end
                o.kind,o.single,o.col=kind,single,nil
            end
            if q then
                o.w,o.h,o.x,o.y=q.w,q.h,q.x,q.y
                o.size.x,o.size.y=q.w,q.h
                o.pos.x,o.pos.y=q.x,q.y
                SetControlSize(o.parent,o.id,o.size)
                SetControlRelativePos(o.parent,o.id,o.pos)
            end
        end
        job.cursor=i
        if GetRealTime()>=deadline then break end
    end
    if job.cursor>=job.limit then job.pieces=nil end
end

-- Keep the aircraft in the same sibling slots even if the ocean, islands
-- or clouds need a different number of controls. Keep the active pool.
function D.airspace(reuse)
    airspaceUsed=true
    -- The opening flight uses up to 206 scenery and world markers. Leave
    -- some headroom but defer allocating larger pools until they are used.
    local start=count<=224 and 224 or 64*floor((count+63)/64)
    -- M02 can swing from a nearly empty sky to over 1200 ground sprites
    -- in a single turn. Reserve the runway view once at entry so that
    -- turning back does not allocate hundreds of controls mid-flight or
    -- move the aircraft and instruments every time the valley leaves view.
    local mountainFlight=land.frame==paintFrame
    if mountainFlight then start=max(1536,start,retainedStart) end
    -- A roll can cross several allocation thresholds twice a second.
    -- Grow immediately, shrink only after sustained spare capacity.
    if retainedStart>start and gapEnd>0 then
        spareFrames=spareFrames+1
        if spareFrames<90 then start=retainedStart else spareFrames=0 end
    else
        spareFrames=0
    end
    -- Only hide newly exposed edges of the gap. Existing hidden slots
    -- between those edges are already in the right state.
    for i=count+1,min(start,gapStart,used) do
        ShowControl(slots[i].parent,slots[i].id,false)
    end
    for i=max(count,gapEnd)+1,min(start,used) do
        ShowControl(slots[i].parent,slots[i].id,false)
    end
    -- Keep room for clipped ESM circles when the pilot turns toward a site.
    -- Reserved slots beyond the aircraft retain the general HUD sprite.
    local reserve=mountainFlight and land.stations
    for i=#slots+1,start+(reserve and 192 or 0) do
        reserveSlot(i,mountainFlight and i<=start and groundNames[states[1]])
    end
    -- A smaller reservation can move the jet/HUD into last frame's
    -- hidden gap. Restore its tail before the new gap overwrites it.
    for i=max(start,gapStart)+1,gapEnd do
        if not slots[i].hidden then ShowControl(slots[i].parent,slots[i].id,true) end
    end
    gapStart,gapEnd=count,start
    if reuse and retainedStart==start and retainedEnd>start then
        count=retainedEnd
        return true
    end
    retainedEnd,retainedStart,count=0,start,start
    return false
end
function D.retain() retainedEnd=count end
function D.finish()
    if not airspaceUsed then
        retainedEnd,gapStart,gapEnd=0,0,0
        radarStart,radarSpare,spareFrames=0,0,0
    end
    for i=count+1,used do
        local o=slots[i]
        if not o.hidden then ShowControl(o.parent,o.id,false) end
    end
    used=count
    return used
end

local function sprite(kind,x,y,width,height,layer,color,hidden)
    if width<=0 or height<=0 or x>=w or y>=h or x+width<=0 or y+height<=0 then return end
    count=count+1
    if building then
        if land.preview then
            local plan=land.preview
            -- Two triangles may become three as an edge enters the frustum.
            -- Seed alternating corner masks in the spare positions so a small
            -- movement at launch need not shift the whole preloaded scene.
            if plan.start and (count-plan.start)%3==0 then
                plan[count]=2+count%2
                count=count+1
            end
            plan[count]=kind
            return
        end
        local q=batch[count]
        if not q then q={} batch[count]=q end
        q.kind,q.x,q.y,q.w,q.h,q.col,q.hidden=kind,x,y,width,height,color,hidden
        q.r,q.b=x+width+1,y+height+1
        q.mask=kind<=5 or (kind>=9 and kind<=68)
        return
    end
    local o=slots[count]
    if not o then
        local parent=parentFor(count)
        local id=(flat and "ac6_range_" or flightSlots and "ac6_piece_" or "ac6_slot_")..count
        -- Each slot owns two native vectors for its full lifetime. Reusing
        -- them avoids thousands of transient userdata objects during a roll.
        local size,pos=Vec3(width,height),Vec3(x,y,-44)
        local state=states[kind]
        local name=(inland or groundPass or radarPass) and groundNames[state or images[kind]]
        local file=name or (state and AC6FlightSpriteName or images[kind])
        AddSpriteControl(parent,id,file,ANCHOR_TOP_LEFT,size,pos,false)
        if state and not name then SetSpriteState(parent,id,state) end
        o={id=id,parent=parent,x=x,y=y,w=width,h=height,kind=kind,size=size,pos=pos,single=name}
        slots[count]=o
        if hidden then ShowControl(parent,id,false) o.hidden=true end
    else
        local parent=o.parent
        local wasHidden=o.hidden or count>used or (count>gapStart and count<=gapEnd)
        if hidden then
            if not wasHidden then ShowControl(parent,o.id,false) end
            o.hidden=true
            return parent,o.id
        end
        if wasHidden then
            ShowControl(parent,o.id,true)
            o.hidden=nil
            if o.single then o.col=nil end
        end
        if o.kind~=kind or (wasHidden and not o.single and states[kind]) then
            local state=states[kind]
            local name=(inland or groundPass or radarPass) and groundNames[state or images[kind]]
            if name or o.single or not state or not states[o.kind] then
                if name then D.binds=D.binds+1 end
                SetControlSpriteByParent(parent,o.id,name or (state and AC6FlightSpriteName or images[kind]))
            end
            if state and not name then SetSpriteState(parent,o.id,state) end
            o.single=name
            -- A new frame can reset the control tint, even within one sprite.
            o.col=nil
            o.kind=kind
        end
        if o.w~=width or o.h~=height then
            local v=o.size
            v.x,v.y=width,height
            SetControlSize(parent,o.id,v)
            o.w,o.h=width,height
        end
        if o.x~=x or o.y~=y then
            local v=o.pos
            v.x,v.y=x,y
            SetControlRelativePos(parent,o.id,v)
            o.x,o.y=x,y
        end
    end
    if o.col~=color then SetControlColour(o.parent,o.id,color); o.col=color end
    return o.parent,o.id
end
D.sprite=sprite

-- Preserve a separate boundary for each wall section, airframe shell and
-- rack. An extra triangle then displaces only nearby controls. All visible
-- pieces keep their original order, even when the camera clips a wing.
local bayEnds,bayAnchors,part={},{},0
local function spareEnd(bound,n)
    return n==0 and bound or bound+floor(n*.15)+4
end
-- The launch camera faces the other side of the aircraft. While the
-- deployment prompt is still, collect only its first pose's mask IDs,
-- then bind small batches of invisible siblings. Never wait for them.
function D.prepareLaunch(build,box)
    if not flightSlots or (standby and standby.done) then return end
    if not standby then
        local saved=count
        count,building,part=1,1,0
        build(box)
        D.bayPart()
        count,building=saved,nil
        local masks,first,pos={},2,1
        for k=1,part do
            local last=bayEnds[k]
            local n=last-first+1
            for i=first,last do
                pos=pos+1
                masks[pos]=batch[i].kind
            end
            if k<part then pos=spareEnd(pos,n) end
            first=last+1
        end
        -- The first group includes the menu background. The last one
        -- includes the text. Only whole inner groups can be exchanged.
        standby={masks=masks,pool={},n=groupSize,limit=groupSize*floor(pos/groupSize),w=w,h=h}
        return
    end
    local p=standby
    local deadline=GetRealTime()+.0015
    for i=p.n+1,min(p.limit,p.n+groupSize) do
        local kind=p.masks[i] or 1
        local parent,id=parentFor(i),"ac6_launch_"..i
        local state=states[kind]
        local name=groundNames[state or images[kind]]
        local size,pos=Vec3(1,1),Vec3(0,0,-44)
        AddSpriteControl(parent,id,name or (state and AC6FlightSpriteName or images[kind]),
            ANCHOR_TOP_LEFT,size,pos,false)
        ShowControl(parent,id,false)
        p.pool[i]={parent=parent,id=id,kind=kind,x=0,y=0,w=1,h=1,size=size,pos=pos,single=name,hidden=true}
        p.n=i
        if i%4==0 and GetRealTime()>=deadline then break end
    end
    p.done=p.n>=p.limit
end
local function startLaunch(range)
    local p=standby
    standby=nil
    if not p or p.w~=w or p.h~=h then return end
    local last=groupSize*floor(p.n/groupSize)
    if last<=groupSize then return end
    D.bayPrepared=last-groupSize
    for i=groupSize+1,last do
        local old=slots[i]
        if old and i<=used and not old.hidden then ShowControl(old.parent,old.id,false) end
        slots[i]=p.pool[i]
    end
    bayAnchors,range.stop={},nil
end
function D.beginBay(launchRange)
    if launchRange then startLaunch(launchRange) end
    D.bayUpdated=true
    groundPass=true
    building=count
    part=0
end
function D.bayPart()
    if not building then return end
    part=part+1
    bayEnds[part]=count
end
function D.padTo(stop)
    if stop<=count then return end
    padding=padding+stop-count
    for i=count+1,stop do
        if slots[i] and slots[i].hidden then count=i else sprite(1,0,0,1,1,-70,white,true) end
    end
end
function D.endBay(range)
    D.bayPart()
    local first=building+1
    count,building=building,nil
    for k=1,part do
        local last,stop=bayEnds[k],bayAnchors[k]
        local n=last-first+1
        local bound=count+n
        if k==part then
            -- The last boundary also anchors the menu above the scene.
            stop=range.stop
            if not stop or bound>stop or stop-bound>n*.25+192 then
                stop=64*floor((bound+127+n*.12)/64)
            end
            range.stop=stop
        else
            -- Give a clipping wall or a disappearing pylon room to return.
            -- Collapsing its entire range shifts the aircraft and panel too.
            if not stop or bound>stop or stop-bound>n*.6+72 then
                stop=spareEnd(bound,n)
            end
            bayAnchors[k]=stop
        end
        local spare=stop-bound
        for i=first,last do
            local q=batch[i]
            local o=slots[count+1]
            -- Retinting is cheaper than replacing a sprite. At a camera
            -- cut, reuse adjacent mask pairs even when the lighting differs.
            -- Across a wider gap require a tint match to keep long runs stable.
            if spare>0 and o and o.kind~=q.kind then
                for j=count+2,count+1+min(8,spare) do
                    local v=slots[j]
                    if not v then break end
                    if v.kind==q.kind then
                        local v2=slots[j+1]
                        if (v.col==q.col and o.hidden) or (v2 and i<last and v2.kind==batch[i+1].kind and
                            (v.col==q.col or v2.col==batch[i+1].col or j<=count+4)) then
                            spare=spare-(j-count-1)
                            D.padTo(j-1)
                            break
                        end
                    end
                end
            end
            sprite(q.kind,q.x,q.y,q.w,q.h,-70,q.col)
        end
        D.padTo(stop)
        first=last+1
    end
    groundPass=false
end

-- Terrain masks in slots 1..5 and 9..68 are white coverage masks.
-- Same-colour coverage commutes, including along a shared triangle edge.
-- For any other pair keep their exact depth order wherever the two
-- screen rectangles could touch, including a pixel of filter padding.
local function canAdvance(cmd,first,last,queued)
    -- A later slot may ask about the same mask. Earlier commands only
    -- disappear from the queue: resume just after the last obstruction.
    if queued and cmd.blocker then
        if batch[cmd.blocker].ready then return false end
        first=max(first,cmd.blocker+1)
    end
    local l,t,r,b=cmd.x,cmd.y,cmd.r,cmd.b
    for i=first,last do
        local q=batch[i]
        if (not queued or q.ready) and not q.hidden and l<q.r and t<q.b and r>q.x and b>q.y and
            (q.col~=cmd.col or not q.mask or not cmd.mask) then
            if queued then cmd.blocker=i end
            return false
        end
    end
    return true
end

-- A short stable insertion recovers a previous material without moving
-- anything past the aircraft, UI, cloud or haze passes.
local function arrange(first,last,flexible)
    for i=first,min(used,last-1) do
        local o=slots[i]
        local a=batch[i]
        if not o.hidden and not a.hidden and (o.kind~=a.kind or not flexible and o.col~=a.col) then
            for j=i+1,min(last,i+16) do
                local c=batch[j]
                if c.kind==o.kind and (flexible or c.col==o.col) and not c.hidden and canAdvance(c,i,j-1) then
                    for k=j,i+1,-1 do batch[k]=batch[k-1] end
                    batch[i]=c
                    break
                end
            end
        end
    end
end

-- World-space models use the same small Normal sprites as terrain. Keep
-- their geometry out of the scenery cache and count the two passes separately.
function D.beginTraffic()
    groundPass=true
    D.landBand("traffic")
    building=count
end
function D.endTraffic()
    local first,last=building+1,count
    count,building=building,nil
    arrange(first,last,true)
    for i=first,last do
        local q=batch[i]
        sprite(q.kind,q.x,q.y,q.w,q.h,-61,q.col,q.hidden)
    end
    groundPass=false
end

-- Bartolomeo has many more fragments than the airfield. Index pending
-- masks by material once instead of repeatedly scanning and shifting
-- the batch. Leave capacity after the terrain for traffic and instruments.
local byKind={}
local function submitRange(first,last,spare)
    if last<first then return end
    for i=last,first,-1 do
        local q=batch[i]
        q.following,q.ready,q.blocker=byKind[q.kind],true,nil
        byKind[q.kind]=i
    end
    local reach,depth,slack,slopes,cap=18,11,1.16,40,3392
    if land.turning then
        reach,depth,slack=25,15,1.66
        -- During a bank, the sloped triangles change much more frequently
        -- than the corner pieces. Spend only preallocated capacity, leaving
        -- headroom for the aircraft, instruments and radar after the ground.
        if not spare and land.rotating and #slots>=4608 then
            reach,depth,slack,slopes=35,65,5,64
            cap=min(5408,#slots-1120)
        end
    end
    local room=spare or min(cap-last,floor((last-first)*slack))
    local i,held=first,nil
    while i<=last do
        local q=batch[i]
        local slot=slots[count+1]
        local skip=false
        if slot and slot.kind~=q.kind and not q.hidden then
            local kind=slot.kind
            local j=byKind[kind]
            -- The sloped wedge masks recur less often than the four corners.
            local limit=i+(kind>8 and slopes or reach)
            while j and j<=limit do
                local c=batch[j]
                if not c.hidden and canAdvance(c,i,j-1,true) then q=c break end
                j=c.following
                while j and not batch[j].ready do j=batch[j].following end
            end
            if q.kind~=kind and room>0 then
                -- Once the first pending mask has a slot ahead, keep
                -- that reservation until it is consumed.
                skip=held==i
                if not skip then
                    local radius=min(depth,room)
                    -- Avoid consuming all spare slots on the distant
                    -- terrain and forcing a mass rebind near the camera.
                    if depth>15 then radius=min(radius,6+floor(room*13/(last-i+1))) end
                    for k=count+2,count+1+radius do
                        local candidate=slots[k]
                        if not candidate then break end
                        if candidate.kind==q.kind then skip,held=true,i break end
                    end
                end
            end
        end
        if skip then
            if slot.hidden then count=count+1 else sprite(1,0,0,1,1,-45,white,true) end
            padding=padding+1
            room=room-1
        else
            q.ready=nil
            local j=byKind[q.kind]
            while j and not batch[j].ready do j=batch[j].following end
            byKind[q.kind]=j
            sprite(q.kind,q.x,q.y,q.w,q.h,-45,q.col,q.hidden)
            while i<=last and not batch[i].ready do i=i+1 end
        end
    end
end

-- Leave an existing slot idle when the next masks already occupy the
-- following slots. A clipped triangle then moves at most a short run of
-- siblings. Only disjoint rectangles or identically tinted masks commute.
local function submit(first,last)
    -- Short airport passes are mostly thin rails, strips and buildings.
    -- Prefer a wider search to leaving many gaps around those details.
    local n=last-first
    local reach,depth,slack=28,9,.9
    if land.stations==AC6Sipli then
        -- Rolling across the river exposes many different wedge slopes.
        -- Reuse more of the existing reserve before rebinding them.
        if land.turning then reach,depth,slack=24,19,1.65 end
    elseif n<520 then reach,depth=46,2 end
    local limit=min(n>=820 and 1472 or 1280,last+floor(n*slack))
    local room=max(0,limit-last)
    local i=first
    while i<=last do
        local q=batch[i]
        local slot=slots[count+1]
        local skip=false
        if slot and slot.kind~=q.kind and not q.hidden then
            local kind=slot.kind
            local matched=false
            for j=i+1,min(last,i+reach) do
                local b=batch[j]
                if b.kind==kind and not b.hidden and canAdvance(b,i,j-1) then
                    for k=j,i+1,-1 do batch[k]=batch[k-1] end
                    batch[i],q=b,b
                    matched=true
                    break
                end
            end
            if not matched and room>0 then
                local look=min(depth,room)
                for j=count+2,count+1+look do
                    local next=slots[j]
                    if not next then break end
                    if next.kind==q.kind then
                        skip=true
                        break
                    end
                end
            end
        end
        if skip then
            if slot.hidden then count=count+1 else sprite(1,0,0,1,1,-45,white,true) end
            padding=padding+1
            room=room-1
        else
            sprite(q.kind,q.x,q.y,q.w,q.h,-45,q.col,q.hidden)
            i=i+1
        end
    end
end
function D.beginGround()
    if land.preview then land.preview.start=count return end
    D.groundTime=GetRealTime()
    building=count
end
function D.endGround()
    if land.preview then land.preview.start=nil return end
    local first,last=building+1,count
    count,building=building,nil
    if not land.flexible then arrange(first,last,land.y and land.y>2400) end
    local ready=GetRealTime()
    D.groundTime=ready-D.groundTime
    if land.stations==AC6Bartolomeo then
        submitRange(first,last)
    elseif land.flexible then
        submit(first,last)
    else
        for i=first,last do
            local q=batch[i]
            sprite(q.kind,q.x,q.y,q.w,q.h,-45,q.col,q.hidden)
        end
    end
    D.submitTime=GetRealTime()-ready
end

-- Keep the scenery in painter order, but let a changing number of wedges
-- consume a little slack *before* shifting the next batch. Only fill a hole
-- when it opens. Bound both the gap and the lifetime of unused headroom.
function D.landBand(key,fine)
    if building and land.flexible and not land.preview then return end
    local band=bands[key]
    if not band then
        band={stop=0,age=0}
        bands[key]=band
    end
    if key=="traffic" and (count>band.stop or band.stop-count>168) then
        band.stop=min(land.stations==AC6Bartolomeo and 5600 or 1472,64*floor((count+103)/64))
    end
    local gap=band.stop-count
    if key~="traffic" and gap>(fine and 4 or 11) then band.age=band.age+1 else band.age=0 end
    if gap<0 then
        -- Small growth borrows space from the next batch. Allocating fresh
        -- slack at every overflow would shift the entire rest of the scene.
        local extra=gap< -12 and (fine and 2 or 5) or 0
        band.stop,band.age=count+extra,0
    elseif key~="traffic" and (gap>(fine and 9 or 32) or band.age>=45) then
        band.stop,band.age=count+(fine and 2 or 5),0
    end
    padding=padding+(band.stop-count)
    for i=count+1,band.stop do
        local o=slots[i]
        if not building and o and o.hidden then count=i
        else sprite(1,0,0,1,1,-45,white,true) end
    end
end

-- Keep changing pitch ticks and contact counts from rebinding the fixed
-- instruments. These gaps contain no visible controls.
function D.hudBand(key)
    -- The fixed loadout follows the seeker. A narrow gap absorbs NEXT
    -- and the capture cursor without pushing the radar into a new block.
    if not inland or not airspaceUsed then return end
    -- Keep clipped contacts from shifting the rest of the HUD on rolls.
    -- Finish this pass before the selected target and its fixed labels.
    if flat and key=="primary" and building then
        local first,last=building+1,count
        count,building=building,nil
        submitRange(first,last,8)
    end
    D.landBand(key,key=="ammo")
    if flat and key=="contacts" then building=count end
end

-- Only the leading, static scenery pass may be replayed. Camera fields are
-- copied because C.view mutates the same table even while looking around.
function D.landCached(cam,low,shadowZ,stations)
    inland=true
    local a=land
    local reuse=count==0 and a.frame==paintFrame-1 and a.last<=used
        and a.w==w and a.h==h and a.low==low and a.shadow==shadowZ and a.stations==stations
        and a.x==cam.x and a.y==cam.y and a.z==cam.z
        and a.fx==cam.fx and a.fy==cam.fy and a.fz==cam.fz
        and a.rx==cam.rx and a.ry==cam.ry and a.rz==cam.rz
        and a.ux==cam.ux and a.uy==cam.uy and a.uz==cam.uz
    a.frame=nil
    if reuse then
        count,padding,a.frame=a.last,a.padding,paintFrame
        return true
    end
    local turning=not a.rx or abs(a.rx-cam.rx)+abs(a.ry-cam.ry)+abs(a.rz-cam.rz)>.003
        or abs(a.fy-cam.fy)>.003
    a.w,a.h,a.low,a.shadow,a.stations=w,h,low,shadowZ,stations
    a.x,a.y,a.z=cam.x,cam.y,cam.z
    a.fx,a.fy,a.fz=cam.fx,cam.fy,cam.fz
    a.rotating=turning and a.rx~=nil
    a.rx,a.ry,a.rz=cam.rx,cam.ry,cam.rz
    a.ux,a.uy,a.uz=cam.ux,cam.uy,cam.uz
    -- A fixed runway has persistent field and building boundaries.
    -- In open flight clipping changes too quickly for those fixed bands.
    a.turning=turning
    a.flexible=stations==AC6Sipli or stations==AC6Bartolomeo or (turning and not shadowZ and cam.y>160)
    a.first=count
    groundPass=true
    return false
end
function D.landDone()
    groundPass=false
    if land.first==0 then land.frame,land.last,land.padding=paintFrame,count,padding end
end

-- Keep a clipping change at one map edge from shifting every later
-- control. Offsets are relative to this panel, including in the two DDIs.
function D.chartBand(m,group)
    local start=m.first
    local stops=chartStops[m.cacheKey]
    if not stops then stops={} chartStops[m.cacheKey]=stops end
    local n=count-start
    local last=stops[group]
    if not last or n>last or last-n>8 then
        last=n+2
        stops[group]=last
    end
    padding=padding+last-n
    for i=count+1,start+last do
        if slots[i] and slots[i].hidden then count=i
        else sprite(1,0,0,1,1,-70,white,true) end
    end
end

-- Cache the north-up terrain independently for each map. A changed
-- viewport, slot range or intervening page forces a complete redraw.
function D.chartTerrain(map,paint)
    local x,z=round(map.ox*map.scale),round(map.oz*map.scale)
    local key=map.cacheKey or 1
    local f=chartFrames[key]
    if f and f.frame==paintFrame-1 and f.first==count and f.last<=used and f.scale==map.scale and f.scene==map.inland
        and f.x==x and f.z==z and f.cx==map.cx and f.cy==map.cy and f.side==map.side then
        f.frame,count=paintFrame,f.last
        padding=padding+f.padding
        return
    end
    local ox,oz=map.ox,map.oz
    map.ox,map.oz=x/map.scale,z/map.scale
    local chartFrame={frame=paintFrame,first=count,x=x,z=z,cx=map.cx,cy=map.cy,side=map.side,scale=map.scale,scene=map.inland}
    chartFrames[key]=chartFrame
    local initial=padding
    paint(map)
    chartFrame.padding=padding-initial
    map.ox,map.oz=ox,oz
    chartFrame.last=count
end

-- Keep the chart and support controls in place when brackets or the pitch
-- ladder enter/leave the viewport. Padding uses the same hidden-slot path
-- as empty rails, so changing views and closing the map need no extra root.
function D.radarAnchor()
    if not airspaceUsed then return end
    -- Round up in groups of 16, reserving at least four spare slots.
    if count>radarStart then
        radarStart,radarSpare=16*floor((count+19)/16),0
    elseif count<radarStart-32 then
        radarSpare=radarSpare+1
        if radarSpare>=90 then radarStart,radarSpare=16*floor((count+19)/16),0 end
    else
        radarSpare=0
    end
    for i=count+1,radarStart do sprite(1,0,0,1,1,-70,white,true) end
end

-- Split at the middle vertex. A half triangle either uses two exact
-- right corners or one slanted mask. No recursive subdivision.
-- When dollying past a parked aircraft, choose the coverage mask using
-- the unrounded slope. Snap only its final bounds to the pixel grid.
local function bayMask(kind,x,y,width,height,z,col)
    if width<=0 or height<=0 then return end
    local l,t=round(x),round(y)
    sprite(kind,l,t,max(1,round(x+width)-l),max(1,round(y+height)-t),z,col)
end
local function wedge(y,height,x,a,b,flip,z,col,put)
    if height<=0 or a>=b or y+height<=0 or y>=h then return end
    if x>=a and x<=b then
        put(5-flip,a,y,x-a,height,z,col)
        put(4-flip,x,y,b-x,height,z,col)
    elseif x<a then
        local j=floor(16*(a-x)/(b-x))
        put(j==0 and (4-flip) or (5+4*j+flip),x,y,b-x,height,z,col)
    else
        local j=floor(16*(x-b)/(x-a))
        put(j==0 and (5-flip) or (6+4*j+flip),a,y,x-a,height,z,col)
    end
end

local function tri(x1,y1,x2,y2,x3,y3,z,col,seal,put)
    if max(x1,x2,x3)<0 or min(x1,x2,x3)>w or max(y1,y2,y3)<0 or min(y1,y2,y3)>h then return end
    if y1>y2 then x1,y1,x2,y2=x2,y2,x1,y1 end
    if y2>y3 then x2,y2,x3,y3=x3,y3,x2,y2 end
    if y1>y2 then x1,y1,x2,y2=x2,y2,x1,y1 end
    if y3<=y1 then return end
    local t=x1+(x3-x1)*(y2-y1)/(y3-y1)
    if not put then t=round(t) put=sprite end
    local a,b=min(x2,t),max(x2,t)
    -- Adjacent ground masks are alpha-filtered independently by Forts.
    -- Overlap their shared edges slightly so the dark ocean cannot show
    -- through. Never enlarge small models, HUD marks or translucent faces.
    if seal and b>a then
        if y2>y1 then
            wedge(y1-1,y2-y1+2,x1,a-2,b+2,0,z,col,put)
        end
        if y3>y2 then
            wedge(y2-1,y3-y2+2,x3,a-2,b+2,2,z,col,put)
        end
        return
    end
    wedge(y1,y2-y1,x1,a,b,0,z,col,put)
    wedge(y2,y3-y2,x3,a,b,2,z,col,put)
end

-- Clip large near-field projections before creating any controls. Two
-- alternating vertex arrays are enough for all four screen boundaries.
local ax,ay,bx,by={},{},{},{}
local function cut(x,y,n,u,v,edge,sign)
    local m=0
    local a,b=x[n],y[n]
    for i=1,n do
        local c,d=x[i],y[i]
        local inside=(c-edge)*sign>=0
        if inside~=((a-edge)*sign>=0) then
            m=m+1
            u[m],v[m]=edge,b+(d-b)*(edge-a)/(c-a)
        end
        if inside then
            m=m+1
            u[m],v[m]=c,d
        end
        a,b=c,d
    end
    return m
end
-- Clip a whole planar face once, keeping shared edges at subpixel precision.
function D.face(x,y,count,z,col,seal,left,top,right,bottom,subpixel)
    if count<3 then return end
    -- Most faces are entirely inside the viewport, or share one outside
    -- edge. Avoid four Sutherland-Hodgman array copies in those two cases.
    left,top,right,bottom=left or 0,top or 0,right or w,bottom or h
    local l,r,t,b=x[1],x[1],y[1],y[1]
    for i=2,count do
        local u,v=x[i],y[i]
        if u<l then l=u elseif u>r then r=u end
        if v<t then t=v elseif v>b then b=v end
    end
    if r<left or l>right or b<top or t>bottom then return end
    local n=count
    local ax,ay=ax,ay
    if l>=left and r<=right and t>=top and b<=bottom then
        ax,ay=x,y
    else
        n=cut(x,y,count,bx,by,left,1)
        if n<3 then return end
        n=cut(bx,by,n,ax,ay,right,-1)
        if n<3 then return end
        n=cut(ay,ax,n,by,bx,top,1)
        if n<3 then return end
        n=cut(by,bx,n,ay,ax,bottom,-1)
    end
    if n==4 and ax[1]==ax[2] and ax[3]==ax[4] and ay[1]==ay[4] and ay[2]==ay[3] then
        local a,b,c,d=round(ax[1]),round(ay[1]),round(ax[3]),round(ay[3])
        return sprite(1,min(a,c),min(b,d),abs(c-a),abs(d-b),z,col)
    end
    if subpixel then
        for i=3,n do
            tri(ax[1],ay[1],ax[i-1],ay[i-1],ax[i],ay[i],z,col,seal,bayMask)
        end
        return
    end
    for i=3,n do
        tri(round(ax[1]),round(ay[1]),round(ax[i-1]),round(ay[i-1]),round(ax[i]),round(ay[i]),z,col,seal)
    end
end
function D.tri(x1,y1,x2,y2,x3,y3,z,col)
    if min(x1,x2,x3)>=0 and max(x1,x2,x3)<=w and min(y1,y2,y3)>=0 and max(y1,y2,y3)<=h then
        return tri(x1,y1,x2,y2,x3,y3,z,col)
    end
    ax[1],ax[2],ax[3]=x1,x2,x3
    ay[1],ay[2],ay[3]=y1,y2,y3
    D.face(ax,ay,3,z,col)
end

AC6Draw=D

