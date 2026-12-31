-- Presentation reads the shared finale but never advances a network clock.
local D,V,A,S,F=AC6Draw,AC6Video,AC6Music,AC6Settings,AC6Finale
local E={}
local floor,min,max,abs=math.floor,math.min,math.max,math.abs
local white=Colour(255,255,255,255)
local ice=Colour(207,211,229,255)
local black=Colour(0,0,0,255)
local ids={}
local function id(name)
    if not ids[name] then ids[name]=D.texture("finale/"..name) end
    return ids[name]
end
E.strigon=id("strigon")
local glow=D.texture("crash/glow")
local puff={}
for n=0,47 do puff[n]=id("puff"..n) end
local orange=Colour(255,124,5,105)
local function box(key,x,y,w,h,c)
    local k=min(D.w/1920,D.h/1080)
    return D.sprite(key and id(key) or 1,(D.w-1920*k)/2+x*k,(D.h-1080*k)/2+y*k,w*k,h*k,-70,c or white)
end
-- Right-align actual totals, padding only the clock and bracketed counts.
local function numbers(right,y,n,count)
    if n==nil then box("missing",right-34,y-16,34,32) return end
    local v=floor(max(0,n)+.5)
    local digits=0
    repeat
        box("d"..(v%10),right-19-digits*17,y-16,20,32,ice)
        v,digits=floor(v/10),digits+1
    until v==0 and digits>=(count or 1)
end
local function shade(alpha)
    D.sprite(1,0,0,D.w,D.h,-70,alpha and Colour(0,0,0,min(255,floor(255*alpha))) or black)
end
function E.plot(f,cx,cy,ox,oz,ca,sa,scale,side,draw)
    local half=side/2
    for _,a in ipairs(f.zones) do
        local radius,wx,wz=F.warningCircle(a,f.time)
        if radius then
            local u,v=(wx-ox)*scale,(wz-oz)*scale
            local x,y=u*ca-v*sa,-v*ca-u*sa
            local r=max(2,radius*scale)
            if max(abs(x),abs(y))+r<=half then
                draw(id("zone"),cx+x-r,cy+y-r,2*r,2*r,white)
            elseif max(abs(x),abs(y))<half+r then
                -- Clip the same circle at the scope edge without shrinking it.
                local step=max(1,r/10)
                local low=max(-half,y-r)
                local high=min(half,y+r)
                for top=low,high-0.01,step do
                    local h=min(step,high-top)
                    local dx=math.sqrt(max(0,r*r-(top+h/2-y)^2))
                    local l,b=max(-half,x-dx),min(half,x+dx)
                    if b>l then draw(1,cx+l,cy+top,b-l,h,orange) end
                end
            end
        end
    end
end

-- Project every lobe independently. The turbulence follows projected
-- world up, so neither its silhouette nor its detail is fixed to the HUD.
local shells={}
for seed=1,12 do
    local shape={}
    for j=1,12 do
        local y=(j-.5)/6-1
        local q=j*2.39996+seed*1.73
        local r=math.sqrt(1-y*y)
        local d=F.radius*(.34+.055*((j*7+seed)%8))
        shape[j]={x=d*r*math.sin(q),y=d*y,z=d*r*math.cos(q),
            size=F.radius*(.42+.047*((j+seed)%6)),lag=((j+seed*3)%5)*.044}
    end
    shells[seed]=shape
end
local function dot(mark,x,y,r,col)
    local size=min(2*D.h,r)
    if size>=.7 then mark(glow,x,y,size,size,col) end
end
-- Bake light and soot detail into small oriented sprites. Project the
-- centres in world space, cull clipped layers and thin out distant plumes.
local ember,body,trail={},{},AC6Missile.trails
for i=0,47 do
    if i<24 then ember[i]=id("ember"..i) end
    body[i]=id("cruise"..i)
end
local sqrt,atan2=math.sqrt,math.atan2
local function visible(x,y,w)
    local h=w*.5
    return w>=.8 and x>=-h and x<=D.w+h and y>=-h and y<=D.h+h
end
local function plume(a,c,project,mark,t,rotation)
    local x,y,k=project(c,a.x,a.y,a.z)
    local size=x and k*F.radius or D.h
    if x and not visible(x,y,4*size) then return end
    if not x and (a.x-c.x)^2+(a.y-c.y)^2+(a.z-c.z)^2>(1.6*F.radius)^2 then return end
    local fade=1-t*120/F.smokeTicks
    local hot=max(0,1-t/1.65)
    local flash=max(0,1-t/.46)
    local shape=shells[a.seed%12+1]
    local ash=Colour(52,54,66,floor(215*min(1,fade*1.65)))
    local fire=Colour(255,248,245,floor(244*min(1,hot*1.85)))
    local core=Colour(255,245,212,floor(232*hot))
    local stride=(size<42 or t>2.2) and 4 or (size<145 or t>1.1) and 2 or 1
    -- Interleave shell heights when sampling fewer particles.
    for j=1,12,stride do
        local i=((j-1)*5+a.seed)%12+1
        local l=shape[i]
        local age=t-l.lag
        if age>=0 then
            local d=1-math.exp(-5*(age+.045))
            local sx,sy,scale=project(c,a.x+l.x*d,a.y+l.y*d+age*age*13,a.z+l.z*d)
            if sx then
                local w=min(D.h*1.12,l.size*scale*(.52+d+.13*age))
                if visible(sx,sy,w) then
                    local n=(rotation+i*17+a.seed)%48
                    if t>.48 or i%3==0 then mark(puff[n],sx,sy,w,w,ash) end
                    if hot>0 then
                        local width=w*(.68+.38*hot)
                        mark(ember[floor(n/2)],sx,sy,width,width,fire)
                        if i%3==1 then dot(mark,sx,sy,width*1.18,core) end
                    end
                end
            end
        end
    end
    if x and hot>0 then
        dot(mark,x,y,size*(1.6+min(1,t*3)),Colour(255,135,123,floor(204*hot)))
        if flash>0 then dot(mark,x,y,size*(.9+flash),Colour(255,255,242,floor(255*flash))) end
    end
end
local iceTrail=Colour(224,235,246,144)
local exhaust=Colour(255,236,205,249)
local function incoming(a,c,project,mark,time)
    local px,py,pz=F.position(a,time)
    if not px then return end
    local x,y,k=project(c,px,py,pz)
    if not x then return end
    local seconds=min(.36,(time-a.launch)/120)
    local u,v=project(c,px-a.vx*seconds,py-a.vy*seconds,pz-a.vz*seconds)
    if not u then return end
    local dx,dy=x-u,y-v
    local width=sqrt(dx*dx+dy*dy)
    local angle=atan2(dy,dx)
    if width>2 and width<D.w*2 then
        local tex=trail[floor(angle*48/math.pi+.5)%48]
        local count=min(5,1+floor(width/105))
        local w=width*1.26/count
        for j=1,count do
            local t=(j-.5)/count
            local sx,sy=x-dx*t,y-dy*t
            if visible(sx,sy,w) then mark(tex,sx,sy,w,w,iceTrail) end
        end
    end
    local length=min(D.h*.23,17*k,width*.45)
    if visible(x,y,max(10,length)) then
        dot(mark,x,y,min(32,max(4,k*7)),exhaust)
        if length>4 then mark(body[floor(angle*24/math.pi+.5)%48],x,y,length,length,white) end
    end
end
function E.bursts(p,c,project,mark)
    local f=p.weapons.finale
    if #f.zones==0 then return end
    local rotation=floor(atan2(c.ry,c.uy)*24/math.pi+.5)
    for _,g in ipairs(f.zones) do
        for _,a in ipairs(g.shots) do
            local age=f.time-a.at
            if age<0 then incoming(a,c,project,mark,f.time)
            elseif age<F.smokeTicks then plume(a,c,project,mark,age/120,rotation) end
        end
    end
end
local function caption(name,x,y,w,h)
    local _,lang=S.dialogue()
    if lang then box(lang..name,x,y,w,h) end
end
local operation={}
for i=1,7 do operation[i]=D.texture("hud_w_sipli"..i) end
for i=1,3 do operation[i+7]=D.texture("hud_w_barto_lost"..i) end
local function sipliHud(s)
    local ops=s.sipli
    if ops.sweepTick then
        if s.tick-ops.sweepTick<360 then
            if not ops.updated then
                ops.updated=true
                if ops.barto then A.play("04B") end
                A.missionEffect("update")
            end
            box("update",810,441,300,44)
        end
        return
    end
    local msg=ops.message
    if msg and s.tick<ops.untilTick then
        if msg<=3 and not ops.zones[msg].sounded then
            ops.zones[msg].sounded=true
            A.missionEffect("mission_clear")
        end
    elseif ops.cleared==2 and s.tick<ops.complete+720 then msg=4
    else return end
    local k=min(D.w/1920,D.h/1080)
    D.sprite(operation[msg],D.w*.5-225*k,D.h*.5-99*k,450*k,40*k,-70,white)
end
function E.hud(p)
    local f=p.weapons.finale
    if p.weapons.sipli and not f then return sipliHud(p.weapons) end
    if not f or f.phase=="hold" then return end
    if f.phase=="egress" then
        if E.cleared~=f then
            E.cleared=f
            A.stopCombat()
            A.missionEffect("mission_clear")
        end
        if (f.exitTicks or F.exitTicks)-f.exitLeft<360 then box("clear",732,441,456,44) end
        if not f.sipli and f.exitLeft<120 then shade(1-f.exitLeft/120) end
        return
    end
    if f.phase=="nimbus" or f.phase=="escape" then
        if E.battle~=f then
            E.battle,E.blast=f,nil
            A.stopCombat()
        end
        if not E.scoreStarted then A.play("01B") E.scoreStarted=true end
        if f.phase=="nimbus" then
            if f.burstTick and f.burstTick~=E.blast then
                E.blast=f.burstTick
                A.missionEffect("burst")
            end
        elseif not E.order then
            A.missionEffect("update")
            E.order=true
        end
        if f.phase=="escape" then
            if f.left>35640 then box("update",810,441,300,44) end
        end
    end
end
-- Half-open source frame ranges. Playback and fallback share the same clock.
local filmCues={
    {232,312},{318,418},{532,618},{644,852},
    {1328,1502},{1526,1602},{1674,1754},{1804,1842},
    {1878,1918},{1942,1982},{2002,2040},{2062,2096},
    {2127,2167},{2195,2257},{2865,3059},{3087,3149}
}
local function movie(dt,paused)
    local duration=F.filmTicks/120
    local t=E.time
    D.begin()
    shade()
    if not E.fallback then
        local parent,name=box("nimbus_surface",0,0,1920,1080)
        if not E.open then
            E.open=V.start(parent,name,path.."/media/finale/nimbus",duration,paused)
            E.fallback=not E.open
        else
            V.pause(paused)
            local pos,idle=V.update(dt,true)
            if pos then t=pos else
                -- The original mix kept playing during a decoder stall.
                if E.sounding then t=t+max(0,(idle or 0)-dt) end
                E.fallback=true
            end
        end
    end
    if E.fallback then
        t=t+dt
        local i=0
        for _,at in ipairs({15,21.5,31,36.3,40,49}) do if t>=at then i=i+1 end end
        box("nimbus"..i,0,0,1920,1080)
    end
    if t==0 then shade() end
    if t>0 and not E.sounding then A.missionEffect("nimbus") E.sounding=true end
    local frame=floor(t*60+.0001)
    for i,cue in ipairs(filmCues) do
        if frame>=cue[1] and frame<cue[2] then
            caption("film"..i,180,886,1560,136)
            break
        end
    end
    if E.tail and not E.tail(t) then E.tail=nil end
    D.finish()
    E.time=t
    return t>=duration-.018
end
local function stage(k)
    V.close()
    E.tail=AC6Radio.handoff(k)
    if E.tail then A.stopCombat() else A.stop() end
    E.phase,E.time,E.open,E.fallback,E.sounding,E.hidden=k,0,nil,nil,nil,false
    E.paused,E.nextDraw=false,0
    E.line,E.done=0,false
    if k=="report" then A.play("RESULT") end
end
function E.reset()
    if E.phase or E.battle then stage(nil) end
    E.order,E.blast,E.cleared=nil,nil,nil
    E.mission,E.narration,E.licenses=nil,nil,nil
    E.replay,E.attackIndex,E.timeline,E.at=nil,nil,nil,nil
    E.battle,E.scoreStarted,E.skip,E.f,E.stats,E.rows=nil,nil,nil,nil,nil,nil
end
function E.gradeFor(ticks)
    local t=floor(ticks/120)
    return t<=180 and "S" or t<=225 and "A" or t<=300 and "B" or t<=420 and "C" or "D"
end
-- Narration and the RESULT music have independent clocks. Each cut
-- advances one caption, including the two opening sentences on one card.
local reports={
    {starts={2.92,8.01,13.16,16.56,24.06,27.48,33.18,39.26,49.51},finish=55,prefix="report"},
    {starts={2.90,9.78,14.91},finish=17.12,prefix="vreport"},
    {starts={.7,4.69,10.99,18.79,23.20},finish=27.7,prefix="sreport"},
    {starts={.7,4.12,14.16},finish=19.4,prefix="breport"},
}
local function speak(n)
    if n==E.line and not E.done then return end
    E.line=n
    A.reportLine(n-1,E.mission)
end
local function finishSpeech()
    E.done,E.time,E.line=true,max(E.time,E.narration.finish),#E.narration.starts
    A.reportLine(nil)
end
local function advanceSpeech()
    local starts=E.narration.starts
    if E.line==#starts then finishSpeech() return end
    E.time=starts[E.line+1]
    speak(E.line+1)
end
-- Allocate rounding points to the largest remainders so the shown
-- percentages add up to 100, including the mixed-weapon category.
function E.weaponShares(a,sipli)
    local last=sipli and 3 or 2
    if a.own==0 or a.types[0]+a.types[1]+a.types[2]+(a.types[3] or 0)~=a.own then return {} end
    local out,rem,left={},{},100
    for i=0,last do
        local n=100*(a.types[i] or 0)
        out[i],rem[i]=floor(n/a.own),n%a.own
        left=left-out[i]
    end
    for j=1,left do
        local best=0
        for i=1,last do if rem[i]>rem[best] then best=i end end
        out[best],rem[best]=out[best]+1,-1
    end
    return out
end
local function percent(x,y,value)
    if value then
        numbers(x,y,value)
        box("percent",x+1,y-16,20,32)
    else numbers(x,y,nil) end
end
-- Project the short trails of the flight leads onto the after-action
-- grid. The overlay can be hidden with X without losing the replay clock.
local flightNames={"garuda1","garuda2","windhover","avalanche","mir","ah64","mir","mir","f4e"}
local fortressNames={"garuda1","garuda2","windhover","avalanche","snake","warlock","quox",
    "train","f14","f18","f4e","ah64","su33","mir","f16","f14","f18"}
local trackInk={Colour(183,216,255,160),Colour(43,128,248,156),Colour(255,76,63,155)}
-- Keep long missile segments inside the same 16:9 canvas as the grid.
local tracer=Colour(255,196,97,206)
local function traceLine(x,y,u,v,k,ink)
    local dx,dy=u-x,v-y
    local a,b=0,1
    if dx>0 then a,b=max(a,-x/dx),min(b,(1920-x)/dx)
    elseif dx<0 then a,b=max(a,(1920-x)/dx),min(b,-x/dx)
    elseif x<0 or x>1920 then return end
    if dy>0 then a,b=max(a,-y/dy),min(b,(1080-y)/dy)
    elseif dy<0 then a,b=max(a,(1080-y)/dy),min(b,-y/dy)
    elseif y<0 or y>1080 then return end
    if b<=a then return end
    local kind,l,top,w,h=D.lineBounds((x+a*dx)*k,(y+a*dy)*k,(x+b*dx)*k,(y+b*dy)*k,max(1,2*k))
    D.sprite(kind,(D.w-1920*k)/2+l,(D.h-1080*k)/2+top,w,h,-70,ink)
end

local function attacks(shots,now,project,k)
    local first=E.attackIndex or 1
    local since=now-18*120
    while first<=#shots and shots[first][#shots[first]-3]<since do first=first+1 end
    E.attackIndex=first
    for j=first,#shots do
        local row=shots[j]
        if row[1]>now then break end
        if row[#row-3]>=since then
            local x,y=project(row[2],row[3],row[4])
            for n=5,#row,4 do
                local u=min(1,(now-row[n-4])/max(1,row[n]-row[n-4]))
                local sx,sy=project(row[n-3]+(row[n+1]-row[n-3])*u,
                    row[n-2]+(row[n+2]-row[n-2])*u,row[n-1]+(row[n+3]-row[n-1])*u)
                traceLine(x,y,sx,sy,k,tracer)
                x,y=sx,sy
                if u<1 then break end
            end
            if row.hit and row[#row-3]<=now and x>3 and x<1917 and y>3 and y<1077 then
                box(nil,x-3,y-3,6,6,trackInk[3])
            end
        end
    end
end

-- Static defence positions come from the deployed sites. Suppress labels
-- after destruction / withdrawal, and keep adjacent bunker names legible.
local siteInk=Colour(150,167,203,118)
local siteDot=Colour(62,241,162,177)
local function sites(f,now,project,ox,oz)
    local rear=now>=f.sweepTick
    local occupied={}
    for _,o in ipairs(E.replay.sites) do
        local op=f.operations[o.zone]
        if (o.zone==4)==rear and (not o.fell or now<o.fell) and
            not (op and op.cleared and now>=op.cleared) and abs(o.x-ox)<9500 and abs(o.z-oz)<12500 then
            local x,y=project(o.x,o.y,o.z)
            if x>80 and x<1840 and y>30 and y<1060 then
                box(nil,x-2,y-2,4,4,siteDot)
                local ok=true
                for j=1,#occupied,2 do
                    if abs(x-occupied[j])<134 and abs(y-occupied[j+1])<23 then ok=false break end
                end
                if ok and #occupied<28 then
                    box("track_"..o.model,x-80,y-25,160,22,siteInk)
                    occupied[#occupied+1],occupied[#occupied+2]=x,y
                end
            end
        end
    end
end
local function replay(f,now)
    local frames=f.track or E.replay and E.replay.frames
    if not frames or #frames<2 then return end
    local i=E.sample or 1
    if now<frames[i][1] then i,E.attackIndex=1,nil end
    while i<#frames-1 and frames[i+1][1]<=now do i=i+1 end
    E.sample=i
    local a,b=frames[i],frames[i+1]
    local u=min(1,(now-a[1])/max(1,b[1]-a[1]))
    if b.cut and u<1 then u=0 end
    local oy=E.replay and max(0,a[3]+(b[3]-a[3])*u-3200) or 0
    local ox,oz=a[2]+(b[2]-a[2])*u,a[4]+(b[4]-a[4])*u
    local k=min(D.w/1920,D.h/1080)
    local function project(x,y,z)
        local dx,dz=x-ox,z-oz
        local depth=dz+.28*dx
        local s=11000/max(5000,11000+depth)
        return 960+(dx-.31*dz)*.137*s,632-(depth*.066+(y-oy)*.111)*s
    end
    if f.barto and E.replay and E.replay.sites then sites(f,now,project,ox,oz) end
    if E.replay then attacks(E.replay.shots,now,project,k) end
    local names=f.barto and fortressNames or flightNames
    for lead=1,(f.sipli and #names or 1) do
        local label=names[lead]
        local col=3*lead-1
        local ink=trackInk[lead==1 and 1 or lead<=(f.barto and 7 or 4) and 2 or 3]
        local px,py
        for j=max(1,i-(f.sipli and not f.barto and 6 or 18)),i+1 do
            local r=frames[j]
            if r[col] then
                local x,y,z=r[col],r[col+1],r[col+2]
                if j==i+1 and a[col] then
                    x=a[col]+(x-a[col])*u
                    y=a[col+1]+(y-a[col+1])*u
                    z=a[col+2]+(z-a[col+2])*u
                end
                local sx,sy=project(x,y,z)
                if r.cut and (j<=i or u==1) then px=nil end
                if px and E.replay then
                    traceLine(px,py,sx,sy,k,ink)
                elseif px and sx>0 and sx<1920 and sy>0 and sy<1080 then
                    local kind,l,top,w,h=D.lineBounds(px*k,py*k,sx*k,sy*k,max(1,2*k))
                    D.sprite(kind,(D.w-1920*k)/2+l,(D.h-1080*k)/2+top,w,h,-70,ink)
                end
                if j==i+1 and a[col] and sx>80 and sx<1840 and sy>30 and sy<1060 then
                    box(nil,sx-2,sy-2,4,4,ink)
                    box("track_"..label,sx-80,sy-25,160,22,ink)
                end
                if E.replay or (sx>=0 and sx<=1920 and sy>=0 and sy<=1080) then px,py=sx,sy
                else px=nil end
            else px=nil end
        end
    end
end
local function shares(a,sipli)
    local total=a.own+a.team
    if total>0 then a.share=floor(100*a.own/total+.5) end
    a.weapons=E.weaponShares(a,sipli)
    a.combo=a.weapons[3]
end
local function report(t)
    local f,a=E.f,E.stats
    -- Bartolomeo: the recorded debrief runs at four times flight speed.
    -- Advancing to final totals never affects the paid-out score.
    local dynamic=f.barto and E.replay and E.replay.events
    local at=dynamic and not E.done and min(f.endTick,floor(t*480)) or f.endTick
    E.at=at
    if not E.done and not E.paused then
        if t>=E.narration.finish and at==f.endTick then finishSpeech()
        else
            local line,starts=E.line,E.narration.starts
            while line<#starts and t>=starts[line+1] do line=line+1 end
            if line>E.line then speak(line) end
        end
    end
    D.begin()
    shade()
    box("grid",0,0,1920,1080)
    local frames=f.track or E.replay and E.replay.frames
    local now=dynamic and at or frames and frames[1] and
        frames[1][1]+(f.endTick-frames[1][1])*min(1,t/E.narration.finish)
    replay(f,now)
    if not E.hidden then
        local damage,wing=E.damage,f.wing
        if at<f.endTick then
            local count=E.timeline and E.timeline.count
            a=F.replayStats(dynamic,at,E.timeline)
            if count~=a.count then shares(a,true) end
            E.timeline=a
            local frame=frames and frames[E.sample or 1]
            if frame then damage,wing=frame.damage,frame.wing end
        end
        box(S.locale..(f.barto and "panel4" or "panel"),0,0,1920,1080)
        box(S.locale..(AC6Menu.free and "free" or "campaign"),322,52,700,36)
        if f.vitoze then box(S.locale.."vitoze",362,84,1040,32) end
        if f.sipli then
            box(S.locale..(f.barto and "barto" or "sipli"),362,84,1040,32)
            box(S.locale.."rank_sipli",206,275,480,140)
            for i=1,4 do
                local grade=E.ranks[i]
                if grade and at<f.endTick and (i==4 or f.operations[i].cleared>at) then grade=nil end
                local x=i==2 and 562 or 350
                local y=i==4 and 397 or i==3 and 327 or 292
                if grade then box("grade"..grade,x,y-18,32,36)
                else numbers(x+33,y,nil) end
            end
        end
        box("grade"..E.grade,350,235,32,36)
        numbers(581,485,at==f.endTick and f.bonus or 0)
        numbers(581,522,f.sipli and at==f.endTick and f.score or a.points)
        numbers(581,605,f.score)
        numbers(249,689,floor(at/7200),2)
        numbers(300,689,floor(at/120)%60,2)
        if damage then
            local right=215+(damage>=99.5 and 3 or damage>=9.5 and 2 or 1)*17
            numbers(right,769,damage)
            box("percent",right,753,20,32)
        else numbers(249,769,nil) end
        if wing==nil then numbers(491,769,nil)
        else box(S.locale..(wing and "alive" or "lost"),454,750,225,38) end
        if #E.rows==0 and not f.barto then numbers(767,253,nil) end
        local pos=0
        for _,name in ipairs(E.rows) do
            local row=a.tally[name]
            if row then
                local y=name=="grounds" and 592 or 253+pos*37.5
                box("row_"..name,732,y-18,240,36)
                box("brackets",975,y-16,88,32)
                numbers(1045,y,row.n,3)
                numbers(1174,y,row.value)
                pos=pos+1
            end
        end
        local zero=f.barto and 0 or nil
        percent(938,730,a.share and 100-a.share or zero)
        percent(938,769,a.share or zero)
        percent(1355,730,a.weapons[0] or zero)
        percent(1355,769,a.weapons[2] or zero)
        percent(1645,730,a.weapons[1] or zero)
        percent(1645,769,a.combo or zero)
        if E.phase=="report" then box(S.locale..(E.done and "proceed" or "advance"),520,975,1200,56) end
    end
    if E.phase=="thanks" then
        shade(.68)
        box(S.locale.."thanks",400,324,1120,432)
    elseif E.line>0 then caption(E.narration.prefix..(E.line-1),205,833,1540,f.barto and 152 or 104) end
    if E.tail and not E.tail(t) then E.tail=nil end
    D.finish()
end
local function victory(p,world)
    local f=world.finale
    E.grade=E.gradeFor(f.endTick)
    E.ranks,E.sample,E.attackIndex=nil,nil,nil
    E.replay=p.weapons.replay
    if f.sipli then
        -- Scale the campaign time bands to the two-front battle. Each
        -- operation is timed independently, from first entry to last TGT.
        E.grade=E.gradeFor(f.endTick*(f.barto and .54 or 2/3))
        E.ranks={[4]=E.gradeFor((f.endTick-f.sweepTick)*(f.barto and 1.45 or 1.8))}
        for i,op in ipairs(f.operations) do
            if op.cleared then E.ranks[i]=E.gradeFor((op.cleared-(op.started or 0))*(f.barto and 1.5 or 5)) end
        end
    end
    E.stats=F.results(world,p.client)
    E.timeline=nil
    shares(E.stats,f.sipli)
    E.damage=f.damage
    if f.damageByClient then E.damage=f.damageByClient[p.client] end
    E.rows={}
    local tally=E.stats.tally
    for name in pairs(tally) do E.rows[#E.rows+1]=name end
    table.sort(E.rows,function(a,b)
        if a=="grounds" or b=="grounds" then return a~="grounds" end
        if tally[a].n==tally[b].n then return a<b end
        return tally[a].n>tally[b].n
    end)
    E.mission=f.barto and 4 or f.sipli and 3 or f.vitoze and 2 or 1
    if E.awarded~=f then
        E.awarded=f
        AC6Menu.record(p,false)
        E.licenses=f.barto and not AC6Menu.free and not p.practice and
            (AC6Hangar.aircraftState("Mirage2000-5")=="locked" or AC6Hangar.aircraftState("A-10A")=="locked")
        AC6Gallery.report(E.mission,p,f,E)
        if f.sipli then AC6Menu.recordSipli(f,E.grade,E.ranks) end
        AC6Hangar.setCredits(AC6Hangar.credits+(f.score or 0))
        if not p.practice then AC6Menu.advanceCampaign(E.mission) end
    end
    AC6Sortie.clear()
    E.narration=reports[E.mission]
    stage("report")
end
function E.key(k)
    local phase=E.phase
    local ok=k=="enter" or k=="space" or k=="mouseleft"
    if phase=="timeout" then
        if k=="backspace" or k=="mouseright" or AC6Coop.active and ok then return "exit" end
        if ok then return "checkpoint" end
    elseif phase=="film" then
        if ok then
            if AC6Coop.active then AC6Coop.send({},"skip") else E.skip=true end
        end
    elseif phase=="report" then
        if k=="x" then E.hidden=not E.hidden
        elseif k=="mouseleft" and not E.done then
            if not E.paused then advanceSpeech() end
        elseif k=="space" then
            if not E.done then finishSpeech() end
        elseif ok then
            if AC6Coop.active then return "complete" end
            if AC6Menu.free then return E.mission>=3 and "sipliResults" or "complete" end
            if E.mission<#reports then return "nextMission" end
            -- Keep the result music under the modal, but silence narration.
            finishSpeech()
            E.phase,E.hidden,E.nextDraw=E.licenses and "licenses" or "thanks",false,0
        end
    elseif phase=="licenses" and ok then E.phase,E.nextDraw="thanks",0
    elseif phase=="thanks" and ok then return "complete" end
end
function E.update(p,dt,paused,room)
    local world=room and room.world or p.weapons
    local f=world.finale
    if not F.frozen(world) then
        if E.phase then E.reset() end
        return false
    end
    if room then AC6Coop.send({}) end
    D.resize()
    if not E.phase then
        E.f=f
        if f.phase=="clear" then victory(p,world)
        else
            stage(f.phase)
            if f.phase=="timeout" then A.failure() end
        end
    end
    if E.paused~=paused then E.paused=paused A.pauseBrief(paused) end
    if paused then dt=0 end
    if E.phase=="film" then
        if E.skip or movie(dt,paused) then
            if not room then F.afterFilm(world) E.reset() end
        end
    else
        E.time=E.time+dt
        if E.time<E.nextDraw then return true end
        local t=E.time
        E.nextDraw=t+1/60-.0001
        if E.phase=="report" or E.phase=="thanks" then report(t)
        elseif E.phase=="licenses" then
            D.begin()
            shade()
            box("grid",0,0,1920,1080)
            box(S.locale.."licenses",0,0,1920,1080)
            D.finish()
        elseif E.phase=="timeout" then
            D.begin()
            shade()
            box("grid",0,0,1920,1080)
            box("fail",800,420,320,44)
            box(S.locale..(f.lostOperations and "failed_ops" or world.sipli and "time_sipli" or room and "timeoutCoop" or "timeout"),300,710,1320,52)
            D.finish()
        end
    end
    return true
end
AC6Debrief=E
