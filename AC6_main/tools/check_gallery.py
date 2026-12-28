"""Gallery input, real damage credit, saved game and checkpoint regression."""
from pathlib import Path
from PIL import Image

import os, sys
base = Path("tools/check.py").read_text(encoding="utf8").split("tex={}")[0]
if '--release' in sys.argv:
    os.chdir('../.build/AC6_main')
exec(base.replace("AC6Menu.home=function() AC6Music.startMatch() end", ""))

root = Path("media/menu/logbook")
for key in ("pick", "slot", *(lang + "/" + key for lang in ("zh", "en", "ru")
                               for key in ("title", "caption"))):
    for i in range(1, 16):
        with Image.open(root / f"{key}{i}.png") as im:
            assert im.mode == "RGBA" and im.getbbox(), (key, i)
# Old lettering may be removed locally, but a band of solid fill must never
# obscure the original header or the music player's hint strip.
for key in ("ui/playerInk", "ui/cardInk", "ui/zh/musicbuttons", "m01/zh/campaign"):
    with Image.open(root.parent / (key + ".png")) as im:
        alpha = im.getchannel("A")
        assert alpha.getextrema()[0] == 0 and alpha.getbbox(), key
        assert not any(alpha.crop((0, y, im.width, y + 1)).getextrema()[0] > 0
                       for y in range(im.height)), key

lua.execute("""
local G,M,W,R,P=AC6Gallery,AC6Menu,AC6Weapons,AC6Sortie,AC6Sipli
local function tap(...)
    for _,key in ipairs({...}) do OnKey(key,true) OnKey(key,false) run(2) end
end
local function click(x,y)
    function GetMousePos() return Vec3(x*screenW/1920,y*screenH/1080) end
    run(2) tap("mouse left") GetMousePos=nil
end
local function visible(key) return active("menu/logbook/"..key) end
assert(G.count()==1 and G.log.sorties==0 and G.log.ticks==0)
assert(G.totals()==nil and G.clock(120*90061,true)=="25:01:01")
tap("enter","up","enter","enter")
assert(M.page=="results" and visible("sky") and visible("zh/results"))
click(1580,1000)
assert(M.page=="gallery" and M.row==3)
tap("down","enter","right","left","d")
assert(M.page=="battle" and M.row==1 and visible("pick1") and not visible("slot2"))
assert(not visible("route2") and not visible("route3") and not visible("zh/level1"))
click(275,344) assert(M.row==1)
G.reach(2)
tap("right")
assert(M.row==2 and visible("route2") and visible("zh/title2") and not visible("route3"))
tap("right") assert(M.row==1)
G.reach(3) G.reach(1) G.reach(15) assert(G.count()==3)
for _,locale in ipairs({"zh","en","ru"}) do
    AC6Settings.locale=locale
    click(328,344)
    assert(M.row==3 and visible("route3") and visible(locale.."/title3"))
    click(378,344)
    assert(M.row==3 and not visible("slot4") and not visible("pick4"))
    tap("d") assert(M.row==1 and visible(locale.."/caption1"))
    tap("left") assert(M.row==3)
    click(275,344) assert(M.row==2 and visible("pick2"))
end
tap("mouse right") assert(M.page=="gallery" and M.row==4)
tap("enter")
assert(M.page=="battle" and M.row==3 and visible("pick3"))
print("Three languages: real menu, unlocked routes, keyboard, mouse and hidden future chapters OK")

M.close()
G.load(true)
local p={mission=3,score=0}
P.reset(p) W.reset(p)
local s=p.weapons
M.mission,M.plane,M.slot,M.weapon,M.level=3,1,1,1,2
M.configure(p) R.start()
assert(s.aircraftCode=="F-16C" and G.log.sorties==1 and G.count()==3)
local function target(state,kind)
    local o={kind=kind,zone=1,model=kind=="air" and "f4e" or "tank",
        points=100,health=2,id=#state.targets+1,x=0,y=300,z=0}
    state.targets[o.id]=o
    return o
end
for i=0,2 do
    local o=target(s,i==1 and "air" or "ground")
    assert(W.damage(p,o,2,"player",false,i))
    assert(not W.damage(p,o,2,"player",false,i))
end
local o=target(s,"ground")
assert(not W.damage(p,o,1,"player",false,0))
assert(W.damage(p,o,1,"player",false,2))
assert(W.damage(p,target(s,"air"),2,"ally"))
assert(W.damage(p,target(s,"air"),2,"wing"))
assert(s.wingman)
o=target(s,"ground")
W.splash(p,{kind=2,ally=true,source=s.wingman,x=0,y=300,z=0,
    profile={radius=10,damage=4}},o,P)
assert(W.damage(p,target(s,"ground"),2,"skip"))
assert(W.damage(p,target(s,"air"),2,"player",true,1))
local k=G.log.kills
assert(k.air==1 and k.ground==3 and k.team==3 and k.wingAir==1 and k.wingGround==1)
local share,perc=G.totals()
assert(share==57)
for i=0,3 do assert(perc[i]==25 and k.types[i]==1) end
G.log.sorties=2
local rendered={}
G.draw(function(key,x,y)
    if type(key)~="string" then return end
    local c=key:match("logbook/g(%d+)$")
    if not c then return end
    local row=y+16
    local col=x>1100 and "right" or "left"
    local k=col..row
    rendered[k]=(rendered[k] or "")..string.char(tonumber(c))
end,"results")
assert(rendered.right277=="4/2" and rendered.right314=="1/0" and rendered.right351=="3/1")
assert(rendered.right525=="2/1" and rendered.right562=="1/0" and rendered.right599=="1/0")
assert(rendered.left525=="57%43%" and rendered.left562=="25%" and rendered.left673=="25%")
G.log.sorties=1
s.sipli.cleared=1 R.advance(p,3)
assert(R.save and R.save.cleared==1)
G.log.ticks=4567
for i=1,2 do
    W.damage(p,target(p.weapons,"air"),2,"player",false,1)
    assert(G.log.kills.air==2)
    p=R.restore(false)
    assert(G.log.kills.air==1 and G.log.ticks==4567 and G.log.sorties==1)
end
R.leave(p,3,false) R.prepare()
p=R.restore(true)
assert(G.log.kills.wingGround==1 and G.log.kills.air==1 and G.log.sorties==1)
local saved=data.ac6Gallery
G.log=nil G.load(false)
assert(G.log==saved and G.log.kills.types[0]==1 and G.log.reached==3)
G.load(true)
assert(G.log~=saved and G.log.ticks==0 and G.log.sorties==0 and G.count()==1)
print("Real impacts: weapon shares, wingman, duplicate hit, skip, shared world, checkpoint and game save OK")
""")
