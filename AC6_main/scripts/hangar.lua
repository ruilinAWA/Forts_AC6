-- Local inventory. Like AC6Sortie, it lives in this Forts session. Replaying
-- an old checkpoint must not revert a purchase or credit the same sale twice.
local H={planes=AC6HangarCatalog, credits=0, inventory={[1]={}}, index=1}
local unlocked={[1]=true}
local floor=math.floor
-- Achievements refer to a stable aircraft code, not the highlighted menu row.
-- Keep earned liveries separate from aircraft and weapon resale transactions.
local byCode,liveries={},{}
for i,plane in ipairs(H.planes) do
    byCode[plane.code]=i
    liveries[i]={[2]="locked",[3]="locked"}
end
function H.unlockAircraft(code)
    local i=byCode[code]
    if not i then return false end
    unlocked[i]=true
    return true
end
function H.aircraftState(code)
    local i=byCode[code]
    if not i then return end
    if not unlocked[i] then return "locked" end
    return H.inventory[i] and "owned" or "available"
end
-- Unknown on the flight line until purchased, even if the shop can sell it.
local function hidden(i)
    return not unlocked[i] or (H.sortie and not H.inventory[i])
end
function H.liveryState(code,slot)
    local i=byCode[code]
    if not i then return end
    if slot==1 then return H.aircraftState(code) end
    return liveries[i][slot]
end
function H.unlockLivery(code,slot,grant)
    local i=byCode[code]
    if not i or (slot~=2 and slot~=3) then return false end
    local stock=liveries[i]
    if stock[slot]~="owned" then stock[slot]=grant and "owned" or "available" end
    return true
end
local function item()
    return H.planes[H.index]
end
local function selected()
    return H.slot and item().weapons[H.slot]
end
local function owned(i,slot)
    local stock=H.inventory[i]
    if not stock then return false end
    if not slot then return true end
    local w=H.planes[i].weapons[slot]
    return w and (w.price==0 or stock[w.code]==true)
end
-- The shop can inspect every row. Sortie selection only visits usable stock.
local function selectable(i,slot)
    return not H.sortie or (unlocked[i] and owned(i,slot))
end
-- A complete airframe sale includes the options fitted to this type only.
local function quote()
    if hidden(H.index) then return 0,"locked" end
    if H.sortie then return 0 end
    local p,w=item(),selected()
    local price=w and w.price or p.price
    if price==0 then return 0,w and "included" or "starter" end
    if w and not H.inventory[H.index] then return -price,"needPlane" end
    if owned(H.index,H.slot) then
        local extras=0
        if not w then
            for _,entry in ipairs(p.weapons) do
                if H.inventory[H.index][entry.code] then extras=extras+entry.price end
            end
        end
        return price+extras,nil,extras
    end
    if H.credits<price then return -price,"funds" end
    return -price
end
H.quote=quote

local function resetPanel()
    H.dialog,H.notice,H.choice,H.timeout,H.order=nil,nil,1,0,nil
end

function H.enter(plane,slot,wing)
    resetPanel()
    H.wing=wing
    H.sortie=plane~=nil
    H.index=plane or H.storeIndex or 1
    if not selectable(H.index) then H.index,slot=1,slot and 1 end
    if slot and not selectable(H.index,slot) then slot=1 end
    H.slot,H.page=slot,1
end
local function notify(key)
    resetPanel()
    H.notice,H.timeout=key,2.35
end
local function selectPlane(index)
    if index~=H.index then
        H.index,H.slot,H.page=index,nil,1
        if not H.sortie then H.storeIndex=index end
        resetPanel()
    end
end
local function changeSlot(slot)
    if H.slot~=slot then
        H.slot,H.page=slot,1
        resetPanel()
    end
end
local function openWeapons()
    -- Focus the first optional weapon, leaving the standard item inspectable.
    changeSlot(2)
end
local function requestTrade()
    local delta,blocked=quote()
    if blocked then notify(blocked) return end
    H.dialog,H.choice="confirm",1
    H.order={index=H.index,slot=H.slot,delta=delta}
end
local function commit()
    local order=H.order
    local delta,blocked=quote()
    if blocked then notify(blocked) return end
    if not order or order.index~=H.index or order.slot~=H.slot or order.delta~=delta then
        resetPanel()
        return
    end
    local w=selected()
    if w then
        H.inventory[H.index][w.code]=delta<0 or nil
    else
        H.inventory[H.index]=delta<0 and {} or nil
    end
    H.credits=H.credits+delta
    notify(delta<0 and "bought" or "sold")
end
local function cancel()
    if H.sortie then return "back"
    elseif H.dialog then resetPanel()
    elseif H.slot then changeSlot(nil)
    else return "back" end
end
local function accept()
    if hidden(H.index) then return end
    if H.sortie then
        if not selectable(H.index,H.slot) then return end
        -- Only the flight model and special rack actually implemented in combat.
        if not H.wing and (item().code~="F-16C" or (H.slot and selected().code~="XMA4")) then
            notify("unsupported")
            return
        end
        return H.slot and "confirm" or "loadout"
    end
    if H.dialog=="confirm" then
        if H.choice==1 then commit() else cancel() end
    elseif H.dialog=="actions" then
        if H.choice==2 then openWeapons() else requestTrade() end
    elseif H.slot then
        requestTrade()
    else
        resetPanel()
        H.dialog,H.choice="actions",H.index==1 and 2 or 1
    end
end
function H.key(key)
    if key=="mouseright" or key=="backspace" or key=="b" then return cancel() end
    if key=="enter" or key=="space" or key=="mouseleft" then return accept() end
    if key=="tab" or key=="y" then
        if not H.dialog and not hidden(H.index) then
            H.page=H.page%(selected() or item()).pages+1
            H.notice,H.timeout=nil,0
        end
        return
    end
    local dy=(key=="up" or key=="w") and -1 or (key=="down" or key=="s") and 1 or 0
    local dx=(key=="left" or key=="a") and -1 or (key=="right" or key=="d") and 1 or 0
    local dir=dx+dy
    if dir==0 then return end
    if H.dialog then
        if H.dialog~="actions" or H.index~=1 then H.choice=3-H.choice end
    elseif H.slot or dy~=0 then
        local count=H.slot and #item().weapons or #H.planes
        for step=1,count-1 do
            local n=((H.slot or H.index)-1+step*dir)%count+1
            if H.slot then
                if selectable(H.index,n) then changeSlot(n) return end
            elseif selectable(n) then selectPlane(n) return end
        end
    end
end

-- Button order is aircraft/weapon across, purchase/sale down.
local function enabled(n)
    if H.sortie or not unlocked[H.index] then return false end
    local stock=H.inventory[H.index]
    if n==1 then return not stock end
    if n==3 then return stock and H.index~=1 end
    if not stock then return false end
    for i,w in ipairs(item().weapons) do
        if i>1 and (not H.slot or i==H.slot) and (not stock[w.code])==(n==2) then return true end
    end
    return false
end
local function shortcut(n)
    if H.sortie or not unlocked[H.index] then return end
    if not enabled(n) then
        if n%2==0 and not H.inventory[H.index] then notify("needPlane")
        elseif n==3 and H.index==1 then notify("starter")
        elseif H.slot==1 then notify("included")
        else notify(n<=2 and "already" or "none") end
        return
    end
    if n%2==1 then changeSlot(nil) requestTrade()
    elseif H.slot then requestTrade()
    else
        for i,w in ipairs(item().weapons) do
            if i>1 and (not H.inventory[H.index][w.code])==(n==2) then changeSlot(i) return end
        end
    end
end
function H.pointer(x,y,click)
    if y>=967 and y<1040 and click then
        if x>=1510 and x<1786 then return "b" end
        if x>=1018 and x<1238 and not H.dialog and not hidden(H.index) then return "tab" end
    end
    if H.dialog then
        if x>=548 and x<1373 and y>=350 and y<476 then
            local row=y<413 and 1 or 2
            if H.dialog~="actions" or row==2 or H.index~=1 then H.choice=row
            elseif click then return end
        end
    elseif click and x>=1472 and x<1778 and y>=61 and y<155 then
        shortcut(1+(x>=1625 and 1 or 0)+(y>=108 and 2 or 0))
        return
    elseif H.slot then
        if x>=151 and x<151+110*#item().weapons and y>=399 and y<=498 then
            local slot=1+floor((x-151)/110)
            if not selectable(H.index,slot) then return end
            changeSlot(slot)
        end
    elseif x>=1464 and x<1784 and y>=207 and y<207+#H.planes*37.5 then
        local index=1+floor((y-207)/37.5)
        if not selectable(index) then return end
        selectPlane(index)
    elseif click and x>=143 and x<510 and y>=367 and y<485 then
        -- The three boxes are read-only, including when a livery is earned.
        return
    end
    if click then return "enter" end
end

local white=Colour(240,249,241,255)
local dim=Colour(133,157,185,180)
local muted=Colour(86,112,141,148)
local glow=Colour(202,244,235,255)
local warm=Colour(255,211,122,255)
local alert=Colour(255,139,123,255)
local navy=Colour(7,23,43,255)
local veil=Colour(0,6,19,102)
local function art(key,x,y,w,h,c)
    H.box("hangar_ui/"..key,x,y,w,h,c)
end
local function label(key,x,y,w,h,c)
    art(AC6Settings.locale.."/"..key,x,y,w,h,c)
end
local function pageLabel(key)
    if AC6Menu.mission==2 or AC6Menu.mission==3 then
        H.box((AC6Menu.mission==3 and "m03/" or "m02/")..AC6Settings.locale.."/"..(key=="solo" and "hangar" or key),0,0,1920,1080)
    else label(key,0,0,1920,1080) end
end
local function digits(n,right,y,color,percent)
    local value=tostring(math.abs(n))
    for i=#value,1,-1 do
        right=right-18
        art("n"..value:sub(i,i),right,y,18,31,color)
    end
    if n<0 then art("minus",right-22,y,18,31,color) end
    if percent then art("percent",right+18*#value,y,22,31,color) end
end
local function account(delta,blocked)
    local color=blocked=="funds" and alert or delta>0 and glow or white
    digits(H.credits,1410,200,white)
    if delta==0 then art("dash",1306,232,104,31,dim)
    else
        art(delta<0 and "minus" or "plus",1246,232,18,31,color)
        digits(math.abs(delta),1410,232,color)
    end
    digits(H.credits+delta,1410,274,color)
end
local function sidebar()
    for i=1,H.sortie and 0 or 4 do
        local active=enabled(i)
        local selectedType=H.slot and i%2==0 or not H.slot and i%2==1
        label("action"..i,1476+152*((i-1)%2),66+46*floor((i-1)/2),143,39,
              active and (selectedType and white or dim) or muted)
    end
    for i=1,#H.planes do
        local focus=H.index==i
        if not H.slot or focus then
            local y=207+(i-1)*37.5
            if focus then art("focus",1464,y-1,320,39) end
            local state=hidden(i) and "locked" or H.aircraftState(H.planes[i].code)
            local color=focus and white or dim
            if state=="locked" then
                art("paint_locked",1476,y+7,23,23)
                art("dash",1513,y+3,104,31,navy)
            else
                local mark=state=="owned" and (focus and "checkOn" or "check") or "paint_available"
                art(mark,1476,y+7,23,23,color)
                art("row"..i,1476,y,288,37,color)
            end
        end
    end
end
local function panel(stats,scene)
    local i=H.index
    if not scene then art("plan"..i,638,246,546,352,glow) end
    label("plane"..i,152,200,1020,154)
    -- Keep the top caption below the nose of the parked aircraft.
    local scale,cy=scene and .875 or 1,scene and 697 or 668
    art("radar"..i,405-116*scale,cy-116*scale,232*scale,232*scale)
    label("meter",405-253*scale,cy-173*scale,610*scale,326*scale)
    for slot=1,3 do
        art("paint_"..H.liveryState(item().code,slot),158+(slot-1)*38,446,24,24)
    end
    local sorties,kills=i==1 and stats[1] or 0,i==1 and stats[3] or 0
    digits(sorties,1196,654,white)
    digits(stats[1]>0 and floor(100*sorties/stats[1]+.5) or 0,1174,687,white,true)
    digits(kills,1196,720,white)
end
local function weaponPanel(w,stock,scene)
    label("name"..w.code,152,200,1060,125)
    if not scene then art("profile"..w.code,678,314,520,220) end
    for i,q in ipairs(item().weapons) do
        local x=164+(i-1)*110
        local focus=i==H.slot
        if focus then art("choice",146+(i-1)*110,405,118,94) end
        local held=stock and (i==1 or stock[q.code])
        art(held and "icon"..q.code or "empty",x,410,82,82,focus and navy or held and white or dim)
        if held then
            if i==1 then art("fixed",x,410,82,82,focus and navy or dim) end
            art("dot",x+35,502,11,11,glow)
        end
    end
    label("attrs"..w.code,155,561,278,194)
    art("guide"..w.code,447,563,190,190)
end
local function inventory(stock)
    local current=selected()
    digits(item().missiles,1410,654,white)
    for i,w in ipairs(item().weapons) do
        local y=654+33*i
        local c=w==current and warm or white
        if stock and (i==1 or stock[w.code]) then art("dot",1234,y+10,9,9,glow) end
        art("code"..w.code,1250,y,108,31,c)
        digits(w.ammo,1410,y,c)
    end
end
local function modal(w,delta,extra)
    H.box(false,0,0,1920,1080,veil)
    art("dialog",532,336,856,314)
    local actions=H.dialog=="actions"
    local key=actions and (delta<0 and "buyPlane" or "sellPlane") or (delta<0 and "buy" or "sell")
    for i=1,2 do
        local y=356+(i-1)*62
        local active=H.choice==i
        local off=actions and H.index==1 and i==1
        if not off then
            art(active and "checkOn" or "check",561,y+11,38,38,active and white or dim)
            label(i==1 and key or actions and "trade" or "cancel",615,y,697,58,active and white or dim)
        end
    end
    if actions then
        local help=H.choice==2 and "tradeHint" or delta<0 and "buyHint" or "sellHint"
        label(help,560,500,788,112)
    else
        art(w and "short"..w.code or "short"..H.index,560,499,557,49,glow)
        art(delta>0 and "plus" or "minus",1141,509,18,31,white)
        digits(math.abs(delta),1349,509,white)
        if extra and extra>0 then
            label("refund",560,555,555,50,warm)
            digits(extra,1349,564,warm)
        else label("confirmHint",560,555,765,50) end
    end
end
-- One precomposited static background per view. Neither the active model
-- nor the weapon list needs a player, a clock, or a full-screen light mask.
local function backdrop(w)
    if item().code~="F-16C" then
        art("base",0,0,1920,1080)
        return false
    end
    H.box(w and "hangar_f16/"..w.code or "hangar_f16/aircraft",0,0,1920,1080)
    return true
end
function H.standby(box,plane,slot,wing,wingSlot,departing)
    H.box=box
    box(wing and "hangar_f16/formation" or "hangar_f16/solo",0,0,1920,1080)
    art("shade",0,0,1920,1080)
    pageLabel(wing and "standby" or "solo")
    local function loadout(i,j,y)
        art("short"..i,150,y,792,69,white)
        art("short"..H.planes[i].weapons[j].code,150,y+63,710,62,white)
    end
    loadout(plane,slot,198)
    if wing then loadout(wing,wingSlot,370) end
    label(departing and "deploy_order" or "deploy_question",150,822,1548,60)
    if not departing then
        label("deploy_buttons",0,937,1920,143)
        box("ui/"..AC6Settings.locale.."/buttons",1270,976,530,60)
    end
    H.box=nil
end
function H.draw(box,dt,stats)
    H.box=box
    if hidden(H.index) then
        art("base",0,0,1920,1080)
        pageLabel("unknown")
        if H.sortie then label(H.wing and "wing" or "pilot",273,115,630,38) end
        sidebar()
        account(0)
        label("buttons",1018,972,762,68)
        H.box=nil
        return
    end
    local w,stock=selected(),H.inventory[H.index]
    local delta,blocked,extra=quote()
    if H.timeout>0 then
        H.timeout=H.timeout-dt
        if H.timeout<=0 then H.notice=nil end
    end
    local scene=backdrop(w)
    pageLabel(w and "weapons" or "aircraft")
    if H.sortie or w then label(H.wing and "wing" or "pilot",273,115,630,38) end
    sidebar()
    account(delta,blocked)
    if w then weaponPanel(w,stock,scene) else panel(stats,scene) end
    inventory(stock)
    if H.notice then
        label(H.notice,152,830,1285,142,(H.notice=="funds" or H.notice=="needPlane") and warm or white)
    else
        label("desc"..(w and w.code or H.index).."_"..H.page,152,830,1285,142,white)
    end
    label(H.dialog and "buttons" or "keys",1018,972,762,68)
    if H.dialog then modal(w,delta,extra) end
    H.box=nil
end
AC6Hangar=H
