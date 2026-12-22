-- Orthogonal triangle sprites cover a sloped edge in a single call.
-- No pixel buffer, sorting of screen pixels or per-frame texture generation.
local D = {}
local floor,min,max,abs = math.floor,math.min,math.max,math.abs
local root,probe = "ac6_flight","ac6_corner"
local base = path.."/media/"
local states,registry={}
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
    images[i]=base..file..".png"
end
function D.texture(file,folder,ext)
    images[#images+1]=(folder or base)..file..(ext or ".png")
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
local chartFrame,paintFrame=nil,0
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
    chartFrame=nil
    -- Forts installs the UI functions after loading the script modules.
    -- Resolve the native states here, including all previously assigned IDs.
    if not registry and SetSpriteState and AC6FlightSprites then
        registry={}
        AC6FlightSprites(function(state,file)
            registry[base..file..".png"]=state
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
    count=0
    airspaceUsed=false
end
function D.count() return count end
-- Append to a frozen frame without invalidating the cached airframe or gap.
-- Reuse the same boundary on edits and truncate back to it on close.
function D.overlay(boundary)
    -- A paint error may leave appended controls visible before finish().
    if boundary then used=max(used,min(count,#slots)) end
    count=boundary or used
    airspaceUsed=true
    return count
end
-- Keep the aircraft in the same sibling slots even if the ocean, islands
-- or clouds need a different number of controls. Never create a second root.
function D.airspace(reuse)
    airspaceUsed=true
    -- The opening flight uses up to 206 scenery and world markers. Leave
    -- some headroom but defer allocating larger pools until they are used.
    local start=count<=224 and 224 or 64*floor((count+63)/64)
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
    for i=#slots+1,start do
        local id="ac6_slot_"..i
        AddSpriteControl(root,id,states[1] and AC6FlightSpriteName or images[1],ANCHOR_TOP_LEFT,Vec3(1,1),Vec3(0,0,-44),false)
        slots[i]={id=id,kind=1,x=0,y=0,w=1,h=1}
        if states[1] then SetSpriteState(root,id,states[1]) end
        ShowControl(root,id,false)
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
    local o=slots[count]
    if not o then
        local id="ac6_slot_"..count
        AddSpriteControl(root,id,states[kind] and AC6FlightSpriteName or images[kind],ANCHOR_TOP_LEFT,Vec3(width,height),Vec3(x,y,-44),false)
        if states[kind] then SetSpriteState(root,id,states[kind]) end
        o={id=id,x=x,y=y,w=width,h=height,kind=kind}
        slots[count]=o
        if hidden then ShowControl(root,id,false) o.hidden=true end
    else
        local wasHidden=o.hidden or count>used or (count>gapStart and count<=gapEnd)
        if hidden then
            if not wasHidden then ShowControl(root,o.id,false) end
            o.hidden=true
            return root,o.id
        end
        if wasHidden then ShowControl(root,o.id,true) o.hidden=nil end
        if o.kind~=kind or (wasHidden and states[kind]) then
            local state=states[kind]
            if state and states[o.kind] then
                SetSpriteState(root,o.id,state)
            else
                SetControlSpriteByParent(root,o.id,state and AC6FlightSpriteName or images[kind])
                if state then SetSpriteState(root,o.id,state) end
            end
            -- A new frame can reset the control tint, even within one sprite.
            o.col=nil
            o.kind=kind
        end
        if o.w~=width or o.h~=height then
            SetControlSize(root,o.id,Vec3(width,height))
            o.w,o.h=width,height
        end
        if o.x~=x or o.y~=y then
            SetControlRelativePos(root,o.id,Vec3(x,y,-44))
            o.x,o.y=x,y
        end
    end
    if o.col~=color then SetControlColour(root,o.id,color); o.col=color end
    return root,o.id
end
D.sprite=sprite

-- Only the terrain behind the cockpit tracks can be retained. A changed
-- viewport, slot range or intervening page forces a complete redraw.
function D.chartTerrain(map,paint)
    local x,z=round(map.ox*map.scale),round(map.oz*map.scale)
    local f=chartFrame
    if f and f.frame==paintFrame-1 and f.first==count and f.last<=used
        and f.x==x and f.z==z and f.cx==map.cx and f.cy==map.cy and f.side==map.side then
        f.frame,count=paintFrame,f.last
        return
    end
    local ox,oz=map.ox,map.oz
    map.ox,map.oz=x/map.scale,z/map.scale
    chartFrame={frame=paintFrame,first=count,x=x,z=z,cx=map.cx,cy=map.cy,side=map.side}
    paint(map)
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
    local n=cut(x,y,count,bx,by,left or 0,1)
    if n<3 then return end
    n=cut(bx,by,n,ax,ay,right or w,-1)
    if n<3 then return end
    n=cut(ay,ax,n,by,bx,top or 0,1)
    if n<3 then return end
    n=cut(by,bx,n,ay,ax,bottom or h,-1)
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

