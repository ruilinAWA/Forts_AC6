"""Exercise the shop via the actual Lua screen and key handlers (no game needed)."""
from pathlib import Path
import os,sys
from PIL import Image,ImageChops
base=Path('tools/check.py').read_text().split('tex={}')[0]
base=base.replace('AC6Menu.home=function() AC6Music.startMatch() end','')
if '--release' in sys.argv:os.chdir('../.build/AC6_main')
exec(base)
lua.execute("""
H,M,S=AC6Hangar,AC6Menu,AC6Settings
function Log(s) if not s:find('playing') and not s:find('loaded') and not s:find('draw=') then error(s) end end
local id=0
function StartStream(file,volume)
    if file:find('/media/menu/') then return 9000 end
    id=id+1 music=file return id
end
function StopStream(ch) if ch==id then music=nil end end
function tap(...)
    for _,k in ipairs({...}) do
        assert(OnKey(k,true))
        OnKey(k,false)
        run(2)
    end
end
function shown(key)
    return active('menu/hangar_ui/'..S.locale..'/'..key)
end
screenW,screenH=1920,1080
Load(true) run(10)
tap('enter','enter','enter','enter','space')
assert(M.page=='prep')
tap('down','return') run(12)
assert(M.page=='store' and H.index==1 and not H.slot and H.inventory[1] and H.quote()==0)
assert(music:find('/music/36.mp3') or music:find('/music/37.mp3'),music)
assert(AC6HangarScene.lead==1 and active("menu/hangar_ui/falloff") and shown('desc1_1') and locked)
assert(not active("menu/hangar_f16/overlay") and not active("menu/hangar_ui/plan1"))
assert(H.credits==0 and H.aircraftState('F-16C')=='owned' and not H.unlockAircraft('bad'))
assert(#H.planes==15)
function checkPage(id,page)
    assert(H.page==page and shown('desc'..id..'_'..page),tostring(id).." page "..page)
    for _,key in ipairs({'airKeys','spKeys','askKeys','inStock','notOwned','withPlane','available','owned'}) do
        assert(not shown(key),key)
    end
end
function checkPages(id,entry)
    assert(entry.pages==2 or entry.pages==3)
    checkPage(id,1)
    for pg=2,entry.pages do tap('tab') checkPage(id,pg) end
    tap('y') checkPage(id,1)
end
assert(H.liveryState("F-16C",1)=="owned" and H.liveryState("Mirage2000-5",1)=="locked")
assert(not H.unlockLivery("bad",2) and not H.unlockLivery("F-16C",1))
assert(H.liveryState("F-16C",2)=="locked" and H.liveryState("F-16C",3)=="locked")
""")

def preview(name,ui_only=False):
    if '--preview' not in sys.argv:return
    canvas=Image.new('RGBA',(g.screenW,g.screenH),0 if ui_only else 'black')
    for c in sorted([v for _,v in g.controls.items() if v.show and v.file and v.parent],key=lambda o:o.serial):
        if ui_only and c.file.endswith('/hangar_ui/fadeX.png'):
            canvas=Image.new('RGBA',canvas.size)
            continue
        w,h=round(c.size.x),round(c.size.y)
        if w<=0 or h<=0:continue
        with Image.open(c.file) as sheet:tex=sheet.convert('RGBA')
        if tex.size!=(w,h):tex=tex.resize((w,h),Image.Resampling.LANCZOS)
        tint=tuple(c.color[j] for j in range(1,5))
        if tint!=(255,)*4:tex=ImageChops.multiply(tex,Image.new('RGBA',(w,h),tint))
        canvas.alpha_composite(tex,(round(c.pos.x),round(c.pos.y)))
    (canvas if ui_only else canvas.convert('RGB')).save(out/('hangar-'+name+'.png'))

preview('fleet')
preview('f16-ui',True)
lua.execute("""
for i=2,15 do
    assert(H.aircraftState(H.planes[i].code)=='locked' and not active('menu/hangar_ui/row'..i))
    tap('down','tab','enter','space')
    assert(H.index==i and not H.dialog and not H.slot and H.page==1 and shown('unknown'))
    assert(not shown('plane'..i) and not shown('desc'..i..'_1') and not active('menu/hangar_ui/plan'..i))
    assert(not active('menu/hangar_ui/radar'..i) and not AC6HangarScene.lead and not AC6HangarScene.wing)
    assert(select(2,H.quote())=='locked' and not H.inventory[i])
end
H.pointer(1530,80,true) assert(not H.dialog)
""")
preview('locked')
lua.execute("""
tap('down','enter','enter','enter')
assert(H.slot==2 and shown('funds') and not H.dialog and not H.inventory[1].UGB and H.credits==0)
assert(active('menu/hangar_ui/empty') and active('menu/hangar_ui/iconXMA4'))
assert(not active('menu/hangar_ui/iconUGB') and not active('menu/hangar_ui/iconRCL'))
tap('right','enter')
assert(H.slot==3 and shown('funds') and not H.dialog and not H.inventory[1].RCL)
tap('b')
-- Simulate later campaign rewards only after checking the real initial inventory.
for i=2,15 do assert(H.unlockAircraft(H.planes[i].code)) end
assert(H.aircraftState('F-22A')=='available' and H.liveryState('Mirage2000-5',1)=='available')
initial=7897130 H.credits=initial
tap('up','up')
assert(H.index==14 and active('menu/hangar_ui/paint_available') and not active('menu/hangar_ui/checkOn'))
""")
preview('available')
g.tap('down','down')
g.tap('enter','enter')
for code in ('UGB','XMA4','RCL'):
    assert g.AC6HangarScene.leadWeapon==code and g.AC6HangarScene.phase=='weapon'
    assert not g.active('menu/hangar_ui/profile'+code)
    preview('f16-'+code)
    g.tap('left')
g.tap('b')
lua.execute("""
assert(H.unlockLivery("F-16C",2))
tap('a','right','d','left')
assert(active("menu/hangar_ui/paint_owned") and active("menu/hangar_ui/paint_available"))
assert(active("menu/hangar_ui/paint_locked") and not H.paint and not H.dialog)
assert(H.liveryState("F-16C",2)=="available" and H.liveryState("F-16C",3)=="locked")
tap('TAB')
checkPage(1,2)
tap('tab','tab') checkPage(1,1)
tap("s","s","s","s","s")
assert(H.index==6 and H.page==1)
assert(AC6HangarScene.lead==6 and not active('menu/hangar_ui/base') and not active('menu/hangar_ui/plan6'))
assert(not active('menu/hangar_f16/overlay'))
""")
for pg in range(1,4):
    preview('f2-page'+str(pg))
    g.tap("tab")
lua.execute('tap("w","w","w","w","w") run(65)')
if '--profile' in sys.argv:
    # Count actual control writes in the Lua callback. The mock does not
    # measure GPU rendering, native decoding or input latency.
    lua.execute("""
    local names={"AddSpriteControl","SetControlSpriteByParent","SetControlColour",
                 "SetControlSize","SetControlRelativePos","ShowControl"}
    local count,swaps=0,0
    for _,name in ipairs(names) do
        local old=_G[name]
        _G[name]=function(...)
            count=count+1
            if name=="SetControlSpriteByParent" then swaps=swaps+1 end
            return old(...)
        end
    end
    local function profile(n,cycle)
        count,swaps=0,0
        for i=1,n do
            if cycle then H.key("tab") end
            M.draw(0,{})
        end
        print("frozen hangar",cycle and "TAB" or "idle","slots",AC6Draw.count(),"frames",n,"writes",count,"sprite changes",swaps)
        assert(swaps==(cycle and n or 0) and (cycle or count==0))
    end
    profile(600,false)
    profile(60,true)
    """)
lua.execute("""
tap('space')
assert(H.dialog=='actions' and H.choice==2)
tap('tab') assert(H.page==1 and not shown("askKeys"))
tap('up','mouse left')
assert(H.slot==2 and not H.dialog and shown('descUGB_1'))
tap('a')
assert(H.slot==1 and shown('descXMA4_1'))
tap('enter')
assert(not H.dialog and H.credits==initial and shown('included'))
tap('right','tab','tab')
assert(H.slot==2 and shown('descUGB_1'))
tap('space')
assert(H.dialog=='confirm' and H.quote()==-3900)
tap('mouse right') assert(not H.dialog and H.credits==initial)
tap('enter','down','enter') assert(not H.dialog and H.credits==initial)
tap('space')
assert(OnKey('space',true))
assert(OnKey('space',true))
OnKey('space',false) run(2)
assert(H.inventory[1].UGB and not H.dialog and H.credits==initial-3900 and shown('bought'))
assert(active('menu/hangar_ui/iconUGB') and not active('menu/hangar_ui/iconRCL'))
tap('backspace','mouse right') assert(M.page=='prep' and M.row==2)
tap('mouse left')
assert(M.page=='store' and H.inventory[1].UGB)
tap('enter','enter','space','enter')
assert(not H.inventory[1].UGB and H.credits==initial and shown('sold'))
assert(not active('menu/hangar_ui/iconUGB'))
tap('b','s')
assert(H.index==2 and H.quote()==-49500)
-- Checking an unowned aircraft's optional equipment should never buy it.
tap('enter','down','enter','enter')
assert(H.slot==2 and shown('needPlane') and not H.dialog and H.credits==initial)
tap('b')
H.credits=49499
tap('enter','enter')
assert(not H.inventory[2] and H.credits==49499 and shown('funds'))
H.credits=initial
tap('enter','enter','backspace')
assert(not H.inventory[2] and H.credits==initial)
tap('enter','enter','enter')
assert(H.inventory[2] and H.credits==initial-49500)
assert(H.liveryState("Mirage2000-5",1)=="owned")
assert(H.unlockLivery("Mirage2000-5",3,true) and H.unlockLivery("Mirage2000-5",3))
tap('enter','down','enter','tab')
assert(H.slot==2 and H.quote()==-6300 and shown('descXMA4_2'))
""")
preview('weapon')
lua.execute("""
tap('enter','space','d','enter','enter')
assert(H.inventory[2].XMA4 and H.inventory[2].GPB and H.credits==initial-61600)
tap('b','enter','enter')
local delta,reason,extra=H.quote()
assert(H.dialog=='confirm' and delta==61600 and not reason and extra==12100)
""")
preview('sale')
lua.execute("""
tap('enter')
assert(not H.inventory[2] and H.credits==initial and H.inventory[1])
assert(H.liveryState("Mirage2000-5",1)=="available" and H.liveryState("Mirage2000-5",3)=="owned")
-- Visit every paid and included store, in each language. Check that buying
-- a second airframe does not change holdings on a previously purchased one.
local n=0
for lang,locale in ipairs({'zh','en','ru'}) do
    S.language=lang+1 S.refresh() run(1)
    while H.index~=1 do tap('up') end
    for i,p in ipairs(H.planes) do
        if i~=1 then
            tap('down','enter','space','enter')
            assert(H.inventory[i] and H.index==i)
        end
        if H.notice then run(150) end
        checkPages(i,p)
        if i==1 then tap('enter','enter') else tap('enter','s','enter') end
        tap('left')
        for j,w in ipairs(p.weapons) do
            assert(H.slot==j and shown('name'..w.code))
            checkPages(w.code,w)
            if j==1 then assert(H.quote()==0)
            else
                local prev=H.credits
                assert(H.quote()==-w.price)
                tap('space','mouse left')
                assert(H.inventory[i][w.code] and H.credits==prev-w.price)
                n=n+1
                if i==1 or j==2 then
                    tap('mouse left','return')
                    assert(not H.inventory[i][w.code] and H.credits==prev)
                end
            end
            tap('right')
        end
        tap('backspace')
    end
    assert(H.inventory[6].XMA4 and not H.inventory[2].XMA4)
    for i=15,2,-1 do
        tap('enter','enter','enter','up')
        assert(not H.inventory[i])
    end
    assert(H.credits==initial and H.index==1)
end
assert(n==105)
tap('tab','up')
assert(H.index==15 and shown('desc15_1'))
""")
preview('russian')

lua.execute("""
-- Actual pointer conversion on wide and tall displays, including both modals.
S.language=3 S.refresh()
local x,y=0,0
function GetMousePos() return Vec3(x,y) end
function move(u,v)
    local scale=math.min(screenW/1920,screenH/1080)
    x,y=(screenW-1920*scale)/2+u*scale,(screenH-1080*scale)/2+v*scale
    run(2)
end
function click(u,v)
    move(u,v)
    tap('mouse left')
end
screenW,screenH=2560,1080
move(1570,264)
assert(H.index==2 and shown('desc2_1'))
click(1570,264) assert(H.dialog=='actions')
click(678,384) assert(H.dialog=='confirm' and H.credits==initial)
click(678,446) assert(not H.dialog and H.credits==initial)
click(1537,80) assert(H.dialog=='confirm')
click(702,381) assert(H.inventory[2] and H.credits==initial-49500)
click(1690,78) assert(H.slot==2)
screenW,screenH=1024,768
click(425,447)
assert(H.slot==3 and H.dialog=='confirm')
click(698,379)
assert(H.inventory[2].GPB and H.credits==initial-55300)
click(1642,1001) assert(not H.slot and M.page=='store')
click(1526,133)
assert(H.dialog=='confirm')
click(637,380)
assert(not H.inventory[2] and H.credits==initial)
tap('tab') assert(H.page==2 and shown('desc2_2'))
click(1126,1002) assert(H.page==1 and shown('desc2_1'))
for slot=1,3 do click(170+38*(slot-1),458) end
tap('a','d') assert(not H.paint and H.page==1 and not H.dialog and H.index==2)
screenW,screenH=1920,1080
move(962,540)
tap('enter')
""")
preview('actions')
lua.execute("""
tap('mouse right','backspace')
assert(M.page=='prep' and M.row==2 and music:find('/music/41.mp3'))
GetMousePos=nil
tap('enter','up','enter','enter','enter','enter')
assert(H.inventory[1].UGB and H.credits==initial-3900)
tap('backspace','backspace','up','enter')
assert(M.page=='hangar' and M.row==1)
tap('enter','enter','enter') run(310) tap('enter') run(5)
assert(not M.page and M.stats[1]==1)
tap('enter','down','down','down','enter')
-- Exit Mission returns to this mission's preparation menu.
assert(M.page=='prep' and M.mission==1 and M.row==1 and H.credits==initial-3900)
tap('down','enter')
assert(M.page=='store' and H.inventory[1].UGB and H.credits==initial-3900)
assert(not H.dialog and not H.slot)
tap('enter','enter','space','enter')
assert(H.credits==initial and not H.inventory[1].UGB)
function allTextures()
    for j=1,32 do
        local k,v=debug.getupvalue(AC6Draw.sprite,j)
        if k=='images' then return v end
    end
end
OnExit()
assert(not next(controls) and not locked)
""")
for _,uri in g.allTextures().items():assert Path(uri).is_file(),uri
assets=list(Path('media/menu/hangar_ui').rglob('*.png'))
pages=[p for p in assets if p.stem.startswith('desc') and '_' in p.stem]
assert len(pages)==3*81
for page in pages:
    with Image.open(page) as img:
        left,top,right,bottom=img.getbbox()
        assert 0<left<right<img.width and 0<top<bottom<img.height,page
for uri in assets:
    with Image.open(uri) as img:img.verify()
for i in range(1,16):
    with Image.open(Path('media/menu/hangar_ui')/f'row{i}.png') as row:
        assert row.getbbox()[0]>23
with Image.open('media/menu/hangar_ui/focus.png') as focus:
    assert focus.getpixel((23,19))==focus.getpixel((65,19))
print('Hangar: 15 aircraft, 50 mounts, 3 languages, TAB pages, three read-only livery slots and sales passed')
print('Mouse scaling, keyboard, controller aliases, ownership after sortie and',len(assets),'UI sprites verified')
