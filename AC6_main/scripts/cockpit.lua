-- Pilot's panel. All coordinates refer to the undistorted 1536 x 1024 cutout.
-- No gauges modify flight, sensor, camera or multiplayer state.
local D,F,R=AC6Draw,AC6Flight,AC6Radar
local min,max,sin,cos,sqrt,abs,floor=math.min,math.max,math.sin,math.cos,math.sqrt,math.abs,math.floor
local white=Colour(255,255,255,255)
local needle=Colour(255,233,172,255)
local lime=Colour(164,255,129,255)
local amber=Colour(255,190,61,255)
local hot=Colour(255,82,55,255)
local sky=Colour(19,65,117,255)
local earth=Colour(122,51,16,255)
local master=Colour(255,168,25,112)
local threat=Colour(255,53,30,144)
local art={}
for _,name in ipairs({"panel","static","disc","index","search","track","missile"}) do
    art[name]=D.texture("f16/pit_"..name)
end
local staticLocal=D.texture("hud_r_sheet9")
local staticWorld=D.texture("hud_r_overview")
local bezel=Colour(28,30,32,255)
local rangeDigits={}
for j=0,9 do rangeDigits[j]=D.texture("hud_r_digit"..j) end
local k,left,top
local function round(v) return floor(v+.5) end
local function X(x) return round(left+k*x) end
local function Y(y) return round(top+k*y) end
local function box(id,x,y,w,h,color)
    local l,t=X(x),Y(y)
    D.sprite(id,l,t,max(1,X(x+w)-l),max(1,Y(y+h)-t),-70,color or white)
end
local function stroke(x,y,u,v,width,col)
    local id,l,t,w,h=D.lineBounds(X(x),Y(y),X(u),Y(v),max(1,width*k))
    D.sprite(id,l,t,w,h,-70,col)
end
local function dial(x,y,r,t)
    local a=math.rad(276*min(1,max(0,t))-138)
    stroke(x,y,x+sin(a)*r,y-cos(a)*r,3,needle)
    box(art.disc,x-5,y-5,10,10,needle)
end

-- Draw two flat fields through the smooth aperture on the instrument face.
-- The rotation comes from the aircraft basis, including inverted flight.
local xs,ys={},{}
local function standby(p)
    local norm=sqrt(p.uy*p.uy+p.ry*p.ry)
    local u,v=1,0
    if norm>.00001 then u,v=p.uy/norm,p.ry/norm end
    local pitch=math.deg(math.asin(min(1,max(-1,p.fy))))
    local cx,cy=X(1077),Y(643)
    local radius=round(k*31)
    local half=round(radius*80/66)
    local edge=radius+1
    local function field(i,dx,dy)
        xs[i]=cx+u*dx-v*dy
        ys[i]=cy+v*dx+u*dy
    end
    local function bar(h,w,thickness)
        local a,b=cx-v*h,cy+u*h
        local id,l,t,bw,bh=D.lineBounds(a-w*u,b-w*v,a+w*u,b+w*v,thickness)
        D.sprite(id,l,t,bw,bh,-70,white)
    end
    local horizon=radius*pitch/45
    D.sprite(1,cx-edge,cy-edge,edge*2,edge*2,-70,horizon<=-radius and earth or sky)
    if abs(horizon)<radius then
        local span=2*edge
        field(1,-span,horizon)
        field(2,span,horizon)
        field(3,span,span)
        field(4,-span,span)
        D.face(xs,ys,4,-70,earth,false,cx-edge,cy-edge,cx+edge,cy+edge)
        bar(horizon,radius+1,max(1.4,k*1.6))
    end
    -- Ten-degree pitch ticks on the standby instrument.
    local first=max(-80,math.ceil((pitch-33)/10)*10)
    for deg=first,min(80,pitch+33),10 do
        local h=radius*(pitch-deg)/45
        if deg~=0 and abs(h)<radius*.72 then
            bar(h,radius*.28,max(1,k*1.7))
        end
    end
    -- This dot follows world up against the fixed bank scale.
    if norm>.00001 then
        local mark=max(3,round(radius*.12))
        D.sprite(art.disc,round(cx+v*radius*.76-mark*.5),round(cy-u*radius*.76-mark*.5),
            mark,mark,-70,amber)
    end
    D.sprite(art.index,cx-half,cy-half,half*2,half*2,-70,white)
end

-- A local rendering pass, sharing the radar's track visibility and ownership.
-- Search contacts use a compressed 12 km scale. Threats beyond it stay on
-- the rim. Locks and inbound missiles take precedence over search symbols.
local marks={}
local function receiver(p,cam)
    local s=p.weapons
    local a=math.rad(p.heading or 0)
    local ca,sa=cos(a),sin(a)
    local n,tracking=0,false
    for _,o in ipairs(s.targets) do
        if o.health>0 and o.kind=="air" and not o.unmarked and R.tracked(o,s) then
            local dx,dz=o.x-p.x,o.z-p.z
            local lock=o.tracked and o.tracked>=s.tick-8 and o.clientId==(p.client or 0)
            if lock or dx*dx+dz*dz<=144000000 then
                n=n+1
                local m=marks[n] or {}
                marks[n]=m
                local d=sqrt(dx*dx+dz*dz)
                local q=min(51,8+43*sqrt(d/12000))/max(1,d)
                m.x,m.y=414+(dx*ca-dz*sa)*q,569-(dx*sa+dz*ca)*q
                m.lock=lock
                if lock then tracking=true end
            end
        end
    end
    for i=1,n do
        local m=marks[i]
        if not m.lock then box(art.search,m.x-8,m.y-8,16,16,lime) end
    end
    if tracking then
        for i=1,n do
            local m=marks[i]
            if m.lock then box(art.track,m.x-10,m.y-10,20,20,amber) end
        end
    end
    for _,o in ipairs(s.airMissiles) do
        if R.inbound(p,o) then
            local dx,dz=o.x-p.x,o.z-p.z
            local d=sqrt(dx*dx+dz*dz)
            local q=min(50,10+40*d/4800)/max(1,d)
            box(art.missile,403+(dx*ca-dz*sa)*q,558-(dx*sa+dz*ca)*q,22,22,hot)
        end
    end
    if cam.alert or p.stalled or (not p.easyFlight and (p.speed<F.aircraft(p).caution or F.altitude(p.y,p)>=F.spec.warning)) then
        box(1,242,557,68,36,master)
    end
    if cam.missileAlert or tracking or (p.incoming and p.incoming>=s.tick) then
        box(1,244,608,67,34,threat)
    end
end

function D.pitScale() return min(D.h/1216,D.w/1670) end
-- Top edge of the opaque dashboard, in 32 px steps across cockpit.png.
-- Exclude the clear combiner and upright supports above the dash.
local edge={871,721,661,608,562,520,488,470,460,453,446,440,437,437,437,437,
    433,430,426,423,420,417,417,417,417,417,417,418,420,424,428,432,
    436,438,438,438,438,441,448,456,463,473,493,527,569,615,669,731,871}
function D.behindPanel(c,x,y)
    if not c.cockpit or not k or y<top+417*k then return false end
    local u=(x-left)/(32*k)
    if u<0 or u>=48 then return false end
    local i=floor(u)+1
    return y>=top+k*(edge[i]+(edge[i+1]-edge[i])*(u-i+1))
end
-- The fixed HSD/MAP labels on the panel refer to the capital.
local function valleyScale(cx,span)
    local km=round(span/1000)
    box(1,cx+77,706,30,15,bezel)
    for j=2,0,-1 do
        box(rangeDigits[km%10],cx+80+j*8,708,8,12,lime)
        km=floor(km/10)
    end
end
function D.cockpit(p,cam)
    k=D.pitScale()
    -- Clip just below the keypad, before the lower gauge bank. The glass
    -- rim and dash sit at 36% and 70% of a widescreen view respectively.
    left,top=D.cx-768*k,D.h-778*k
    local side,y=round(140*k),Y(696)
    local lx,rx=X(364)-floor(side/2),X(1174)-floor(side/2)
    local dynamic=AC6Settings.instruments==2
    box(70,0,0,1536,1024)
    box(dynamic and art.panel or art.static,0,480,1536,320)
    if not dynamic then
        D.sprite(staticLocal,lx,y,side,side,-70,white)
        D.sprite(staticWorld,rx,y,side,side,-70,white)
        return
    end
    if p.weapons then
        R.ddi(p,lx,y,side,2,cam.alert)
        R.ddi(p,rx,y,side,3,cam.alert)
        if p.mission==2 then
            valleyScale(364,516*AC6Brillante.scale)
            valleyScale(1174,AC6Vitoze.overview.span)
        elseif p.mission==3 or p.mission==4 then
            local region=p.mission==4 and AC6Bartolomeo or AC6Sipli
            valleyScale(364,region.medium)
            valleyScale(1174,region.overview.span)
        end
        receiver(p,cam)
    end
    dial(1400,755,34,.5+.5*(p.throttle or 0))
    standby(p)
end
