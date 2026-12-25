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

-- Forts can composite entire sibling groups in front of the rest of
-- the scene. Keep one flat painter's list: the first sprite always
-- fills the viewport, the last always belongs to the active view/HUD.
local slots,used,count={},0,0
local gapStart,gapEnd=0,0
local retainedEnd,retainedStart,spareFrames=0,0,0
local airspaceUsed=false
local radarStart,radarSpare=0,0
local chartFrames,chartStops,paintFrame={},{},0
local bands,land,padding={},{},0
local batch,building={}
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
end
function D.destroy()
    if ControlExists("",root) then DeleteControl("",root) end
    if ControlExists("",probe) then DeleteControl("",probe) end
    w,h,slots,used,count=nil,nil,{},0,0
end
function D.begin()
    paintFrame=paintFrame+1
    count,padding,building,groundPass,radarPass=0,0,nil,false,false
    D.groundTime,D.submitTime,D.binds=0,0,0
    airspaceUsed,inland=false,false
end
function D.count() return count end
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
local function reserveSlot(i,name)
    local id="ac6_slot_"..i
    local size,pos=Vec3(1,1),Vec3(0,0,-44)
    AddSpriteControl(root,id,name or (states[1] and AC6FlightSpriteName or images[1]),ANCHOR_TOP_LEFT,size,pos,false)
    slots[i]={id=id,kind=1,x=0,y=0,w=1,h=1,size=size,pos=pos,single=name}
    if states[1] and not name then SetSpriteState(root,id,states[1]) end
    ShowControl(root,id,false)
end
-- Adding hundreds of controls in one radar pass stalls the whole frame.
-- Allocate the usual M02 high water mark in small batches while staging.
-- A skipped paint may finish the pool if the briefing was skipped too.
function D.prepareVitoze(staging)
    local limit=AC6Settings.instruments==2 and 2752 or 2160
    if #slots>=limit then return end
    local deadline=GetRealTime()+(staging and .002 or .001)
    local n=min(limit,#slots+(staging and 12 or 2))
    local name=groundNames[states[1]]
    for i=#slots+1,n do
        reserveSlot(i,name)
        if GetRealTime()>=deadline then break end
    end
end
function D.capacity() return #slots end

-- Keep the aircraft in the same sibling slots even if the ocean, islands
-- or clouds need a different number of controls. Never create a second root.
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
        ShowControl(root,slots[i].id,false)
    end
    for i=max(count,gapEnd)+1,min(start,used) do
        ShowControl(root,slots[i].id,false)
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
        if not slots[i].hidden then ShowControl(root,slots[i].id,true) end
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
    for i=count+1,used do ShowControl(root,slots[i].id,false) end
    used=count
    return used
end

local function sprite(kind,x,y,width,height,layer,color,hidden)
    if width<=0 or height<=0 or x>=w or y>=h or x+width<=0 or y+height<=0 then return end
    count=count+1
    if building then
        local q=batch[count]
        if not q then q={} batch[count]=q end
        q.kind,q.x,q.y,q.w,q.h,q.col,q.hidden=kind,x,y,width,height,color,hidden
        q.r,q.b=x+width+1,y+height+1
        q.mask=kind<=5 or (kind>=9 and kind<=68)
        return
    end
    local o=slots[count]
    if not o then
        local id="ac6_slot_"..count
        -- Each slot owns two native vectors for its full lifetime. Reusing
        -- them avoids thousands of transient userdata objects during a roll.
        local size,pos=Vec3(width,height),Vec3(x,y,-44)
        local state=states[kind]
        local name=(inland or groundPass or radarPass) and groundNames[state or images[kind]]
        local file=name or (state and AC6FlightSpriteName or images[kind])
        AddSpriteControl(root,id,file,ANCHOR_TOP_LEFT,size,pos,false)
        if state and not name then SetSpriteState(root,id,state) end
        o={id=id,x=x,y=y,w=width,h=height,kind=kind,size=size,pos=pos,single=name}
        slots[count]=o
        if hidden then ShowControl(root,id,false) o.hidden=true end
    else
        local wasHidden=o.hidden or count>used or (count>gapStart and count<=gapEnd)
        if hidden then
            if not wasHidden then ShowControl(root,o.id,false) end
            o.hidden=true
            return root,o.id
        end
        if wasHidden then
            ShowControl(root,o.id,true)
            o.hidden=nil
            if o.single then o.col=nil end
        end
        if o.kind~=kind or (wasHidden and not o.single and states[kind]) then
            local state=states[kind]
            local name=(inland or groundPass or radarPass) and groundNames[state or images[kind]]
            if name or o.single or not state or not states[o.kind] then
                if name then D.binds=D.binds+1 end
                SetControlSpriteByParent(root,o.id,name or (state and AC6FlightSpriteName or images[kind]))
            end
            if state and not name then SetSpriteState(root,o.id,state) end
            o.single=name
            -- A new frame can reset the control tint, even within one sprite.
            o.col=nil
            o.kind=kind
        end
        if o.w~=width or o.h~=height then
            local v=o.size
            v.x,v.y=width,height
            SetControlSize(root,o.id,v)
            o.w,o.h=width,height
        end
        if o.x~=x or o.y~=y then
            local v=o.pos
            v.x,v.y=x,y
            SetControlRelativePos(root,o.id,v)
            o.x,o.y=x,y
        end
    end
    if o.col~=color then SetControlColour(root,o.id,color); o.col=color end
    return root,o.id
end
D.sprite=sprite

-- Terrain masks in slots 1..5 and 9..68 are white coverage masks.
-- Same-colour coverage commutes, including along a shared triangle edge.
-- For any other pair keep their exact depth order wherever the two
-- screen rectangles could touch, including a pixel of filter padding.
local function canAdvance(cmd,first,last)
    local l,t,r,b=cmd.x,cmd.y,cmd.r,cmd.b
    for i=first,last do
        local q=batch[i]
        if not q.hidden and l<q.r and t<q.b and r>q.x and b>q.y and
            (q.col~=cmd.col or not q.mask or not cmd.mask) then return false end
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
    D.groundTime=GetRealTime()
    building=count
end
function D.endGround()
    local first,last=building+1,count
    count,building=building,nil
    if not land.flexible then arrange(first,last,land.y and land.y>2400) end
    local ready=GetRealTime()
    D.groundTime=ready-D.groundTime
    if land.flexible then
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
    if building and land.flexible then return end
    local band=bands[key]
    if not band then
        band={stop=0,age=0}
        bands[key]=band
    end
    if key=="traffic" and (count>band.stop or band.stop-count>168) then
        band.stop=math.min(1472,64*floor((count+103)/64))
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
    if inland and airspaceUsed then D.landBand(key) end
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
    a.rx,a.ry,a.rz=cam.rx,cam.ry,cam.rz
    a.ux,a.uy,a.uz=cam.ux,cam.uy,cam.uz
    -- A fixed runway has persistent field and building boundaries.
    -- In open flight clipping changes too quickly for those fixed bands.
    a.turning=turning
    a.flexible=stations==AC6Sipli or (turning and not shadowZ and cam.y>160)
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
local function wedge(y,height,x,a,b,flip,z,col)
    if height<=0 or a>=b or y+height<=0 or y>=h then return end
    if x>=a and x<=b then
        sprite(5-flip,a,y,x-a,height,z,col)
        sprite(4-flip,x,y,b-x,height,z,col)
    elseif x<a then
        local j=floor(16*(a-x)/(b-x))
        sprite(j==0 and (4-flip) or (5+4*j+flip),x,y,b-x,height,z,col)
    else
        local j=floor(16*(x-b)/(x-a))
        sprite(j==0 and (5-flip) or (6+4*j+flip),a,y,x-a,height,z,col)
    end
end

local function tri(x1,y1,x2,y2,x3,y3,z,col,seal)
    if max(x1,x2,x3)<0 or min(x1,x2,x3)>w or max(y1,y2,y3)<0 or min(y1,y2,y3)>h then return end
    if y1>y2 then x1,y1,x2,y2=x2,y2,x1,y1 end
    if y2>y3 then x2,y2,x3,y3=x3,y3,x2,y2 end
    if y1>y2 then x1,y1,x2,y2=x2,y2,x1,y1 end
    if y3<=y1 then return end
    local t=round(x1+(x3-x1)*(y2-y1)/(y3-y1))
    local a,b=min(x2,t),max(x2,t)
    -- Adjacent ground masks are alpha-filtered independently by Forts.
    -- Overlap their shared edges slightly so the dark ocean cannot show
    -- through. Never enlarge small models, HUD marks or translucent faces.
    if seal and b>a then
        if y2>y1 then
            wedge(y1-1,y2-y1+2,x1,a-2,b+2,0,z,col)
        end
        if y3>y2 then
            wedge(y2-1,y3-y2+2,x3,a-2,b+2,2,z,col)
        end
        return
    end
    wedge(y1,y2-y1,x1,a,b,0,z,col)
    wedge(y2,y3-y2,x3,a,b,2,z,col)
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
function D.face(x,y,count,z,col,seal,left,top,right,bottom)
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

