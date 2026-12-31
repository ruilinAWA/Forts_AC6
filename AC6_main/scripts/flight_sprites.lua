-- The database and the renderer must enumerate the same states in order.
-- Slots can change from sea to cloud to geometry as the depth order changes.
-- Use a common sprite so this never requires rebinding a texture by path.
AC6FlightSpriteName="AC6_All"
function AC6FlightSprites(emit)
    local index=0
    local function add(file)
        index=index+1
        -- Inland sprites need just a Normal frame. Keep them out
        -- of the shared state lookup used by all missions.
        if file:find("^bay/vitoze/") or file:find("^bay/sipli/") or file:find("^bay/barto/") then
            emit(nil,file,"AC6_Land_"..index)
            return
        end
        -- Hot M02 layers also have a directly bindable Normal frame.
        local ground=file=="solid" or file:find("^corner%d+$") or file:find("^w%d+$")
            or file:find("^bay/rail%d+$") or file:find("^hud_%d$")
            or file:find("^vapor/p") or file:find("^bay/sea/air")
            or file:find("^hud_") or file:find("^f16/") or file:find("^deg%d")
            or file:find("^mir/") or file:find("^a10/")
            or file:find("^bar%d") or file:find("^dash%d") or file=="bay/smoke"
            or file=="cockpit" or file=="vee" or file=="pole" or file=="nose" or file=="flame"
        emit("K"..index,file,ground and ("AC6_Land_"..index) or nil)
    end
    local function series(prefix,count,first)
        for i=0,count-1 do add(prefix..(i+(first or 0))) end
    end
    add("solid")
    series("corner",4)
    series("w",60,4)
    for i=0,2 do series("vapor/p"..i.."_",72) end
    for i=0,3 do
        series("bay/towers/b"..i.."_",72)
        for j=0,1 do series("bay/sea/swell"..i.."_"..j.."_",36) end
    end
    for i=0,1 do series("bay/sea/crest"..i.."_",36) end
    series("bay/sea/air",128)
    series("bay/rail",100,4)
    series("hud_w_trail",48)
    series("hud_w_ray",24)
    -- Roll changes the pitch ladder and the number of visible brackets.
    -- Keep the following instruments on the same native sprite as well.
    series("deg",19)
    series("bar",60)
    series("dash",60)
    for _,file in ipairs({"nose","vee","pole","flame","hud_alert_warning","hud_stall",
        "hud_w_windhover","hud_w_assigned","hud_w_ground","hud_w_ground_lock","hud_w_blocked",
        "hud_w_seeker_diamond","hud_w_seeker_cross","hud_w_next","hud_w_ground_sp","hud_w_gpb_lock",
        "hud_w_caution","hud_w_garuda2","hud_w_wingman","hud_w_blast","hud_r_overview",
        "hud_r_range","hud_r_charge","hud_r_standby","hud_r_attack","hud_r_cover",
        "hud_r_all_attack","hud_r_all_cover","hud_r_ask_attack","hud_r_ask_cover","hud_r_no_support"}) do
        add(file)
    end
    for _,variant in ipairs({"","alert_"}) do
        local h,r,w="hud_"..variant,"hud_r_"..variant,"hud_w_"..variant
        series(h,10)
        series(h.."dir",8)
        series(h.."speed",5)
        series(h.."alt",5)
        add(h.."ab")
        for _,name in ipairs({"simple","full","orbit"}) do
            add(h..name)
            add(h..name.."_retreat")
        end
        for _,name in ipairs({"scope","scope_wide","scope_near","mission","destroyed"}) do add(r..name) end
        series(r.."op",4,1)
        series(r.."sipli",4)
        for _,name in ipairs({"mssl","xma4","ready","empty","level","high_g","hit","kill","gunsight","wpn1","wpn2"}) do
            add(w..name)
        end
    end
    for _,name in ipairs({"b52","mir","uh9","f14","f18","rafale","ac130","ah64","f4e","f16","su33","c17","abn","ifv","tank","launcher","aaa","howitzer","sam","tent","apc","tower","sub","container","storage","vehicle",
        "watch","gate","pillbox","armory","barracks","antenna","water","bridge","train","gunpost","radar4","tunnel","radome","flak"}) do
        add("hud_w_"..name)
        add("hud_r_"..name)
    end
    series("hud_w_sipli",7,1)
    add("hud_w_radar")
    for _,name in ipairs({"warlock","quox","steel","yellow","avalanche","snake","saker","blizzard"}) do add("hud_w_"..name) end
    for _,key in ipairs({"field","sky","monitor","shade"}) do add("hud_r_barto_"..key) end
    series("hud_r_sheet",16)
    series("hud_r_digit",10)
    series("hud_r_missile",18)
    series("hud_r_withdraw",36)
    series("hud_r_jet",36)
    add("hud_r_ring")
    add("hud_r_esm")
    add("hud_r_esm_bracket")
    add("hud_w_esm")
    series("hud_w_esm_lv",3,1)
    for _,name in ipairs({"mssl","xma4"}) do
        add("hud_w_esm_"..name)
        add("hud_w_alert_esm_"..name)
    end
    for _,name in ipairs({"friendly_air","friend","target","tgt","primary","secondary","lock","special"}) do
        add("hud_w_"..name)
    end
    add("hud_w_drone")
    series("hud_w_drone",35,1)
    add("hud_w_spark")
    add("hud_w_exhaust")
    add("bay/smoke")
    add("cockpit")
    series("f16/pit_",10)
    for _,name in ipairs({"panel","static","disc","index","search","track","missile"}) do
        add("f16/pit_"..name)
    end
    add("f16/body")
    series("f16/store",6,1)
    for _,part in ipairs({"flapl","flapr","rudder","stabl","stabr","brake"}) do
        series("f16/"..part,part:sub(1,4)=="stab" and 61 or 33)
    end
    series("f16/gear",33)
    add("f16/gear_down") add("f16/gear_up")
    add("bay/vitoze/overview")
    series("bay/vitoze/arc",100)
    for i=0,16 do series("bay/vitoze/b"..i.."_",36) end
    series("bay/sipli/air",128)
    add("bay/sipli/sun")
    add("bay/sipli/overview")
    -- Append new states without renumbering the terrain or existing HUD.
    series("f16/ugb",4,3)
    series("f16/rcl",2,5)
    local function plate(prefix,name)
        for _,key in ipairs({"mssl","sp","switch","ready","dry"}) do
            add(prefix..name.."_"..key)
        end
        add(prefix.."esm_"..name.."_mssl")
        add(prefix.."esm_"..name.."_sp")
    end
    for _,prefix in ipairs({"hud_w_","hud_w_alert_"}) do
        add(prefix.."ccip")
        for _,name in ipairs({"ugb","rcl"}) do plate(prefix,name) end
    end
    for _,prefix in ipairs({"hud_w_","hud_w_alert_"}) do
        for _,name in ipairs({"lasm","gpb","sffs","faeb","xagm"}) do plate(prefix,name) end
        for _,name in ipairs({"mir_xma4","a10_rcl"}) do
            for _,suffix in ipairs({"_mssl","_sp"}) do
                add(prefix..name..suffix)
                add(prefix.."esm_"..name..suffix)
            end
        end
    end
    for _,dir in ipairs({"mir/","a10/"}) do
        add(dir.."body")
        series(dir.."gear",33)
        series(dir.."store",6,1)
        for _,side in ipairs({"l","r"}) do
            series(dir.."flap"..side,33)
            series(dir.."brake"..side,25)
            series(dir.."stab"..side,41)
            if dir=="a10/" then series(dir.."rudder"..side,33) end
        end
        if dir=="mir/" then
            series(dir.."rudder",33)
            for _,name in ipairs({"gpb","sffs","lasm"}) do series(dir..name,2,5) end
        else
            series(dir.."faeb",2,5)
            series(dir.."rcl",4,3)
        end
    end
    series("bay/barto/air",128)
    add("bay/barto/sun")
    add("bay/barto/overview")
    series("bay/barto/scrub",30)
    for _,code in ipairs({"mssl","ugb","rcl","lasm","gpb","sffs","faeb","xagm"}) do
        series("hud_reload/"..code,47,1)
    end
    -- Generic light/shadow coverage, shared by every inspection view.
    emit("BayLight","menu/hangar_ui/falloff","AC6_BayLight")
end
