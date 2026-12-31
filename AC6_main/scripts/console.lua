-- Define the factory at initialization. Only a local sandbox gets an editor.
local W,F,R=AC6Weapons,AC6Finale,AC6Sortie
local D,glyph=AC6Draw,{}
-- Only register paths here. Forts loads the sprites on first use in Sandbox.
for n=33,126 do glyph[n]=D.texture("console/g"..n) end
local function allowed()
    return GetGameMode and GetGameMode()=="Sandbox" and Multiplayer~=true and not AC6Coop.active
        and not (InReplay and InReplay())
end

function AC6CreateConsole()
    if not allowed() then return nil end
    local C={open=false}
    local history,lines,mods,queue={},{},{},{}
    local input,cursor,position,draft="",0,1,""
    local pending={}
    local function slotFor(s,name)
        for slot,w in ipairs(AC6HangarCatalog[s.plane or 1].weapons) do
            if w.code:lower()==name then return slot end
        end
    end
    local function mode(s,name)
        if name=="mssl" then return 1 end
        if name=="sp" or name==s.racks[2].code:lower() then return 2 end
    end
    local function output(msg)
        lines[#lines+1]=tostring(msg):gsub("[%c]"," ")
        if #lines>10 then table.remove(lines,1) end
        C.dirty=true
    end
    local fields={
        "ammo","capacity","unlimited","reload","lock","lifetime","angle","locktime","damage","radius",
        "speed","accel","boost","multiplier","thrust","turn","lateral","lead","ignite","drop",
        "ramp","full","salvo","interval"
    }
    local seconds={lifetime=true,reload=true,locktime=true,thrust=true,ignite=true,ramp=true,full=true,interval=true}
    local integer={ammo=true,capacity=true,unlimited=true,salvo=true}
    local low={capacity=1,lifetime=1/120,multiplier=.01,radius=.01,salvo=1}
    local high={ammo=9999,capacity=9999,unlimited=1,speed=W.playerTop,lock=500000,angle=360,
        turn=120,multiplier=100,radius=10000,lead=60,damage=100000}
    local aliases={life="lifetime",ttl="lifetime",count="ammo",amount="ammo",lockrange="lock",lockdistance="lock",distance="lock",
        lockangle="angle",cooldown="reload",maxspeed="speed",acceleration="accel",infinite="unlimited",
        maxlocks="salvo",salvointerval="interval",ignition="ignite",turnrate="turn"}
    local function alias(k)
        k=k:lower():gsub("_","")
        return aliases[k] or k
    end
    local function values(r)
        local v={ammo=r.ammo,capacity=r.capacity,reload=r.delay/120}
        for _,k in ipairs(fields) do
            if not v[k] then v[k]=seconds[k] and r.profile[k]/120 or r.profile[k] end
        end
        return v
    end
    local function prepare(r,mode,edits)
        local v=values(r)
        for name,x in pairs(edits) do
            local k=alias(name)
            if v[k]==nil then error("Unknown field "..name,0) end
            local a,b=low[k] or 0,high[k] or (seconds[k] and 600) or 100000
            if k=="salvo" then b=r.profile.pods and r.profile.pods*6 or (r.code=="XMA4" or r.code=="XAGM") and 4 or 1 end
            if type(x)~="number" or x~=x or x<a or x>b or (integer[k] and x%1~=0) then
                error(k.." needs "..(integer[k] and "an integer " or "a number ")..a.." .. "..b,0)
            end
            v[k]=x
        end
        if v.full<v.ramp then error("full must be >= ramp (seconds)",0) end
        if edits.ammo~=nil and not edits.unlimited then v.unlimited=0 end
        local g={}
        for k,v0 in pairs(r.profile) do g[k]=v0 end
        if edits.locktime~=nil then g.fixedLock=true end
        for _,k in ipairs(fields) do
            if k~="ammo" and k~="reload" and k~="capacity" then
                g[k]=seconds[k] and math.floor(v[k]*120+.5) or v[k]
            end
        end
        g.cone=math.cos(math.rad(g.angle*.5))
        g.lock2=(g.lock*AC6Flight.metresPerFoot+1e-8)^2
        return function(s)
            r.profile,r.capacity=g,v.capacity
            local delay=math.floor(v.reload*120+.5)
            if delay~=r.delay then
                for i=1,#r do
                    if r[i]>0 then r[i]=math.ceil(r[i]*delay/r.delay) end
                end
                r.delay=delay
            end
            if edits.ammo~=nil or v.ammo~=r.ammo or (g.unlimited==1 and r.ammo<#r) then
                -- Re-arm all occupied stations now. A queued round must not
                -- consume ammunition from a newly edited loadout.
                r.ammo,r.next=math.max(g.unlimited*#r,v.ammo),1
                if mode==2 then s.queue,s.burst={},nil end
                for i=1,#r do r[i]=i<=r.ammo and 0 or -1 end
            end
            if mode==s.mode then
                s.scan,s.salvo=0,{}
                for _,o in ipairs(s.targets) do o.since,o.secondary,o.locked=nil,false,false end
            end
            W.syncMounts(s)
        end
    end
    local function apply(s,batch,staging)
        local actions={}
        for i=1,2 do
            if next(batch[i]) then actions[i]=prepare(s.racks[i],i,batch[i]) end
        end
        for i=1,2 do
            if actions[i] then
                actions[i](s)
                if staging then
                    for k,v in pairs(batch[i]) do staging[i][alias(k)]=v end
                    if batch[i].ammo~=nil then staging[i].unlimited=s.racks[i].profile.unlimited end
                end
            end
        end
    end
    -- Stage rack edits only for the next launch of the selected mission.
    function C.preview(p)
        local edits=pending[p.mission]
        if edits then
            local s=p.weapons
            local slot=edits.sp and slotFor(s,edits.sp)
            if slot then W.equip(s,slot) end
            -- Slot 1, for example, means three different weapons. Don't
            -- transfer edits to a different weapon when changing aircraft.
            local compatible=not edits.sp or slot
            apply(s,compatible and edits or {edits[1],{}},false)
        end
    end
    function C.start(p)
        if not allowed() then return end
        C.preview(p)
        pending[p.mission]=nil
    end

    -- Validate against this mission before starting or restoring anything.
    local stages={
        [1]={count=6,default=2,help="skip 1 TGT / 2 film / 3 Nimbus / 4 Strigon / 5 escape / 6 line"},
        [2]={count=1,default=1,help="skip or skip 1   /   Clear all bombers and finish Mission 02"},
        [3]={count=5,help="skip 1 clear A / 2 clear B / 3 clear C / 4 sweep / 5 clear sweep"},
        [4]={count=5,help="skip 1 Warlock / 2 Quox / 3 Snake Pit / 4 fortress / 5 finish"}
    }
    local aliases={tgt=1,film=2,nimbus=3,strigon=4,escape=5,retreat=5,line=6}
    local function hint(mission)
        return stages[mission] and stages[mission].help or "No skip available for this mission"
    end
    local function jump(mission,phase,start)
        local spec=stages[mission]
        if not spec then error(hint(mission),0) end
        local n=not phase and spec.default or tonumber((phase or ""):match("^%d+$") or "")
        if mission==1 then n=n or aliases[phase] end
        if not n or n<1 or n>spec.count then error(spec.help,0) end
        local p,view=start(mission)
        local s=p.weapons
        if mission==3 or mission==4 then
            if not AC6Operations(s).skip(s,p,n) then error("Operation unavailable in this phase",0) end
            R.advance(p,view)
            C.close()
            return
        end
        if mission==2 then
            -- W.damage omits kill credit for a skip. Cancel unspawned
            -- objectives too, then use the normal return call and report.
            for _,o in ipairs(s.targets) do
                if o.required and o.health>0 then W.damage(p,o,o.health,"skip") end
            end
            s.remaining,s.notice=0,0
            F.step(s,p)
            C.close()
            return
        end
        for pass=1,3 do
            if R.final(s) then break end
            for i=1,#s.targets do
                local o=s.targets[i]
                o.unmarked=false
                if o.required and o.health>0 then W.damage(p,o,o.health,"skip") end
            end
        end
        if not R.final(s) then error("No Mission 01 objectives",0) end
        s.notice,s.feed,s.queue,s.shots,s.airMissiles,p.incoming=0,{},{},{},{},nil
        F.step(s,p)
        R.advance(p,view)
        local f=s.finale
        if n>=2 then f.time=959 F.step(s,p) end
        if n>=3 then F.afterFilm(s) end
        if n==6 then
            p.x,p.y,p.z=F.west+600,1800,AC6Mission.centreZ
            p.fx,p.fy,p.fz=-1,0,0
            p.rx,p.ry,p.rz=0,0,1
            p.ux,p.uy,p.uz=0,1,0
            p.pitch,p.roll,p.yaw,p.heading=0,0,0,270
            p.trackX,p.trackY,p.trackZ=nil,nil,nil
        end
        if n>=4 then
            f.time=F.strigonTick-1
            F.step(s,p)
        end
        if n>=5 then
            f.time=12239
            F.step(s,p)
            p.remainingTicks=F.clock(s,p.remainingTicks)
        end
        C.close()
    end

    -- The engine can omit loadstring. Resolve only THIS Lua state via a
    -- harmless probe before giving Forts a local function to compile.
    local scriptFile,token
    local function compile(body)
        local text="function(p,s,mssl,xma4,print) local MSSL,XMA4=mssl,xma4\n"..body.."\nend"
        if type(loadstring)=="function" then
            local chunk,err=loadstring("return "..text,"AC6")
            if chunk then return chunk() end
            error(err,0)
        end
        if not ExecuteInScript then error("Lua compiler unavailable",0) end
        token=(token or 0)+1
        local matched,fn=false,nil
        local id=token
        AC6LocalCompiler=function(n,code)
            if n==id and C.open and allowed() then matched,fn=true,code end
        end
        if not scriptFile then
            local root=path:gsub("\\","/"):gsub("/+$","")
            local name=root:match("[^/]+$") or root
            for _,file in ipairs({"mods/"..name.."/script.lua",root.."/script.lua",name.."/script.lua","script.lua"}) do
                pcall(ExecuteInScript,file,TEAM_ANY,"if AC6LocalCompiler then AC6LocalCompiler("..id..") end")
                if matched then scriptFile=file break end
            end
        end
        local ok,reason=false,"Cannot resolve local AC6 script"
        if scriptFile then
            ok,reason=pcall(ExecuteInScript,scriptFile,TEAM_ANY,"AC6LocalCompiler("..id..","..text..")")
        end
        AC6LocalCompiler=nil
        if not ok or not fn then error(reason or "Lua compile failed. Check syntax.",0) end
        return fn
    end
    local function runLua(code,p,staging)
        if code:sub(1,1)=="=" then code="return "..code:sub(2) end
        local fn=compile(code)
        local s=p.weapons
        local a,b=values(s.racks[1]),values(s.racks[2])
        local before={values(s.racks[1]),values(s.racks[2])}
        local function echo(...)
            local t={...}
            for i=1,select("#",...) do t[i]=tostring(t[i]) end
            output(table.concat(t,"  "))
        end
        local result=fn(p,s,a,b,echo)
        local batch={{},{}}
        for i,v in ipairs({a,b}) do
            for k,x in pairs(v) do
                if before[i][k]~=x then batch[i][alias(k)]=x end
            end
            if s.racks[i].ammo~=before[i].ammo and not batch[i].ammo then
                batch[i].ammo=s.racks[i].ammo
            end
        end
        apply(s,batch,staging)
        output(result==nil and "Lua OK" or result)
    end
    local function show(s,i)
        local v=values(s.racks[i])
        for j=1,#fields,4 do
            local t={}
            for k=j,j+3 do
                local name=fields[k]
                t[#t+1]=name.."="..string.format("%.5g",v[name])
            end
            output(table.concat(t,"   "))
        end
    end
    -- This is the same session account the shop and result screen use.
    -- Apply the delta once here, never in the pending sortie or checkpoint.
    local function money(cmd)
        local h=AC6Hangar
        if cmd~="money" and cmd~="show money" then
            local sign,digits=cmd:match("^money%s*([+-]?)%s*(%d+)$")
            local amount=tonumber(digits)
            if not amount or amount>9999999999 then error("Use money +5000 or money -5000 (up to 10 digits)",0) end
            local balance=math.max(0,h.credits+(sign=="-" and -amount or amount))
            if balance>9999999999 and balance>h.credits then error("Balance exceeds 10 digits",0) end
            h.setCredits(balance)
            if h.notice=="funds" then h.notice,h.timeout=nil,0 end
        end
        output("Money = "..h.credits)
    end
    local function unlock(cmd)
        local name=cmd:sub(7):gsub("[%s_%-]","")
        if name=="4" or name=="04" or name=="aircraft" or name=="" then
            AC6Hangar.unlockForMission(4)
            output("Purchase enabled: Mirage2000-5 and A-10A")
        elseif name=="mirage" or name=="mirage2000" or name=="mirage20005" or name=="a10" or name=="a10a" then
            local code=name:sub(1,1)=="a" and "A-10A" or "Mirage2000-5"
            AC6Hangar.unlockAircraft(code)
            output("Purchase enabled: "..code)
        else error("Use unlock 4 / unlock mirage / unlock a10",0) end
    end
    local function execute(line,p,staging,start)
        if not C.open or not allowed() then return end
        line=line:match("^%s*(.-)%s*$")
        if line=="" then return end
        if history[#history]~=line then
            history[#history+1]=line
            if #history>48 then table.remove(history,1) end
        end
        position,draft=#history+1,""
        output("> "..line)
        local s=p.weapons
        local cmd=line:lower()
        if cmd=="help" or cmd=="?" then
            output(hint(p.mission))
            output("mssl ammo 999    xma4 lock 45000    xma4 lifetime 15")
            local names={}
            for _,w in ipairs(AC6HangarCatalog[s.plane or 1].weapons) do names[#names+1]=w.code end
            output("sp ["..table.concat(names," / ").."]    show sp    refill all    reset all")
            output("money    money +5000    money -5000    /    Hangar balance")
            output("unlock 4    unlock mirage    unlock a10    /    Enable purchase only")
            output("Lua: mssl.damage=8    p.damage=0    =s.tick/120")
            output("Distances: HUD ft    Times: s    Speed: m/s    Angle: deg")
            output("Up / Down: history    Ctrl+U: clear line    Esc: close")
        elseif cmd=="money" or cmd=="show money" or cmd:match("^money[%s+-]") then
            money(cmd)
        elseif cmd=="unlock" or cmd:match("^unlock%s") then
            unlock(cmd)
        elseif cmd:match("^sp%s+%w+$") then
            local name=cmd:match("%w+$")
            local slot=slotFor(s,name)
            if not slot then error("Store unavailable on "..AC6HangarCatalog[s.plane or 1].code,0) end
            W.equip(s,slot)
            if staging then staging.sp,staging[2]=name,{} end
            output(AC6HangarCatalog[s.plane or 1].code.." SP = "..s.racks[2].code)
        elseif cmd=="clear" then lines={}
        elseif cmd=="exit" or cmd=="close" then C.close()
        elseif cmd=="skip" or cmd:match("^skip%s") then
            jump(p.mission,cmd:match("^skip%s+(.+)"),start)
        elseif cmd=="reset" or cmd:match("^reset%s") or cmd=="refill" or cmd:match("^refill%s") then
            local name=cmd:match("^%w+%s+(.+)") or "all"
            if name~="all" and not mode(s,name) then error("Choose mssl / sp / all",0) end
            local batch={{},{}}
            for i=1,2 do
                if name=="all" or mode(s,name)==i then
                    if cmd:match("^refill") then
                        batch[i]={ammo=s.racks[i].capacity,unlimited=s.racks[i].profile.unlimited}
                    else
                        s.racks[i]=W.stockRack(i,s.level,s.slot,s.plane)
                        if staging then staging[i]={} end
                        if i==2 then s.queue,s.burst={},nil end
                    end
                end
            end
            apply(s,batch,staging)
            W.syncMounts(s)
            s.scan,s.salvo=0,{}
            output("Restored "..name)
        elseif cmd:match("^lua%s") then
            runLua(line:sub(5),p,staging)
        else
            local query=cmd:gsub("^show%s+",""):gsub("^get%s+",""):gsub("^set%s+","")
            local weapon,field,value=query:match("^(%w+)[%.%s]+([%w_]+)%s*=?%s*([%d%.e%+%-]*)$")
            local i=mode(s,weapon or query)
            if i and not field then show(s,i)
            elseif i and (value=="" or tonumber(value)) then
                field=alias(field)
                local x=tonumber(value)
                if x then
                    local batch={{},{}}
                    batch[i][field]=x
                    apply(s,batch,staging)
                end
                local result=values(s.racks[i])[field]
                if result==nil then error("Unknown field. Try show "..weapon,0) end
                output(s.racks[i].code.."."..field.." = "..string.format("%.6g",result))
            else
                runLua(line,p,staging)
            end
        end
    end

    local boundary
    function C.close()
        C.open=false
        queue={}
        if boundary then
            local frame=GetControlFrame()
            SetControlFrame(0)
            D.overlay(boundary)
            boundary=nil
            local ok,reason=pcall(D.finish)
            SetControlFrame(frame)
            if not ok and Log then Log("[AC6] Console cleanup: "..tostring(reason)) end
        end
        AC6Video.pause(false)
        AC6Music.pauseBrief(AC6Menu.paused==true and AC6Debrief.battle~=nil)
    end
    local palette={Colour(98,246,189,255),Colour(206,229,249,255),Colour(133,183,223,255)}
    local background,entry=Colour(5,13,27,246),Colour(14,43,61,255)
    local function paint(p,staging)
        local firstPaint=not boundary
        boundary=D.overlay(boundary)
        local cell=math.min(10,math.floor((D.w-56)/80),math.floor((D.h-32)/36))
        cell=math.max(3,cell)
        local step=math.floor(cell*2.25)
        local x,y=14,14
        local w=math.min(86*cell,D.w-28)
        C.width=math.floor(w/cell)-3
        D.sprite(1,x,y,w,step*16,0,background)
        D.sprite(1,x,y,w,2,0,palette[1])
        D.sprite(1,x,y+step*14,w,step*2,0,entry)
        local function row(i,text)
            local ink=palette[(i==1 or i==15) and 1 or i<=4 and 3 or 2]
            local top=y+(i-1)*step+math.floor((step-cell*2)/2)+(i==15 and math.floor(step/2) or 0)
            for j=1,math.min(#text,C.width) do
                local n=text:byte(j)
                if n~=32 then
                    D.sprite(glyph[n] or glyph[63],x+j*cell,top,cell,cell*2,0,ink)
                end
            end
        end
        row(1,"AC6   /   SANDBOX   /   LUA      "..(staging and "NEXT SORTIE" or "PAUSED").."      Enter  Run      Esc  Close")
        for i,r in ipairs(p.weapons.racks) do
            local fixed=(r.profile.bomb and r.code~="GPB") or r.code=="RCL"
            row(i+1,string.format(fixed and "%s    AMMO %s    BLAST %g m    LIFE %g s    DMG %g"
                or "%s    AMMO %s    LOCK %g ft    LIFE %g s    DMG %g",
                r.code,r.profile.unlimited==1 and "INF" or tostring(r.ammo),fixed and r.profile.radius or r.profile.lock,r.profile.lifetime/120,r.profile.damage))
        end
        row(4,"M"..p.mission.."  /  "..hint(p.mission).."  /  help")
        for i=1,10 do row(4+i,lines[#lines-10+i] or "") end
        local first=math.max(1,cursor-C.width+5)
        row(15,"> "..input:sub(first,cursor).."|"..input:sub(cursor+1))
        local total=D.finish()
        C.w,C.h,C.dirty=D.w,D.h,false
        if firstPaint and Log then
            Log(string.format("[AC6] Sandbox console HUD %dx%d slots=%d..%d",D.w,D.h,boundary+1,total))
        end
    end
    function C.update(p,staging,start)
        if not allowed() then C.close() return end
        if staging then
            pending[p.mission]=pending[p.mission] or {{},{}}
            staging=pending[p.mission]
        end
        for _,line in ipairs(queue) do
            local ok,err=pcall(execute,line,p,staging,start)
            if not ok then output("! "..tostring(err)) end
            if not C.open then return end
        end
        queue={}
        if C.dirty or C.w~=D.w or C.h~=D.h then paint(p,staging) end
    end

    local specials={space=" ",spacebar=" ",period=".",dot=".",decimal=".",equals="=",equal="=",
        plus="+",minus="-",hyphen="-",slash="/",divide="/",multiply="*",subtract="-",add="+",
        lbracket="[",rbracket="]",leftbracket="[",rightbracket="]",semicolon=";",comma=",",
        apostrophe="'",quote="'",backslash="\\",grave=string.char(96)}
    local shifted={}
    local from="1234567890-=[];'.,/\\"
    local to="!@#$%^&*()_+{}:\"><?|"
    for i=1,#from do shifted[from:sub(i,i)]=to:sub(i,i) end
    local function replace(s)
        input,cursor=s,#s
    end
    local function held(key)
        return mods[key] or mods["l"..key] or mods["r"..key]
    end
    function C.release()
        mods={}
    end
    function C.key(key,down)
        local raw=key:lower()
        local k=raw:gsub("[^%w]",""):gsub("^dik",""):gsub("^keypad","num"):gsub("^key","")
            :gsub("^left(%a+)","l%1"):gsub("^right(%a+)","r%1"):gsub("control","ctrl"):gsub("menu","alt")
        if k:match("^[lr]?ctrl$") or k:match("^[lr]?alt$") or k:match("^[lr]?shift$") then
            mods[k]=down or nil
            return C.open
        end
        local chord=k:match("insert$") or k:match("ins$")
        if chord and ((held("ctrl") and held("alt") and held("shift"))
            or (k:find("ctrl") and k:find("shift") and k:find("alt"))) then
            if down and not mods.ins and allowed() then
                mods.ins=true
                if C.open then C.close()
                else
                    C.open,C.dirty=true,true
                    position,draft=#history+1,""
                    replace("")
                    AC6Video.pause(true)
                    AC6Music.pauseBrief(true)
                    if #lines==0 then output("unlock 4    show sp    refill all    money +5000    help") end
                end
            elseif not down then mods.ins=nil end
            return true
        end
        if chord and not down then mods.ins=nil end
        if not C.open then return false end
        if not down then return true end
        C.dirty=true
        -- Forts key names can be DIK_ADD, NumPad +, or Keypad Plus.
        local sign=k:match("^num") and raw:match("([+-])$")
        k=k:gsub("^numpad",""):gsub("^num(%d)","%1")
        if k=="esc" or k=="escape" then C.close()
        elseif k=="return" or k=="enter" or k=="numenter" then
            if input~="" then queue[#queue+1]=input replace("") end
        elseif held("ctrl") and k=="u" then replace("")
        elseif held("ctrl") and k=="l" then lines={}
        elseif held("ctrl") or held("alt") then return true
        elseif k=="caps" or k=="capslock" or k=="capital" then C.caps=not C.caps
        elseif k=="left" or k=="larrow" or k=="arrowleft" then cursor=math.max(0,cursor-1)
        elseif k=="right" or k=="rarrow" or k=="arrowright" then cursor=math.min(#input,cursor+1)
        elseif k=="home" then cursor=0
        elseif k=="end" then cursor=#input
        elseif k=="up" or k=="uparrow" or k=="arrowup" then
            if position>#history then draft=input end
            position=math.max(1,position-1)
            replace(history[position] or draft)
        elseif k=="down" or k=="downarrow" or k=="arrowdown" then
            position=math.min(#history+1,position+1)
            replace(history[position] or draft)
        elseif k=="backspace" or k=="back" then
            if cursor>0 then input=input:sub(1,cursor-1)..input:sub(cursor+1) cursor=cursor-1 end
        elseif k=="del" or k=="delete" then input=input:sub(1,cursor)..input:sub(cursor+2)
        else
            local char=sign or #raw==1 and raw or #k==1 and k or specials[k:gsub("^oem",""):gsub("^num","")]
            if char and #input<1024 then
                if char:match("%a") then
                    if (not not held("shift"))~=(not not C.caps) then char=char:upper() end
                elseif held("shift") then char=shifted[char] or char end
                input=input:sub(1,cursor)..char..input:sub(cursor+1)
                cursor=cursor+1
            end
        end
        return true
    end
    return C
end
