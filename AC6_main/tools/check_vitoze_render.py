"""Compare M02 or M04 sprites and every order-dependent overlap, ignoring hidden slots.

By default compare with the unbatched, shared-state renderer.
--baseline DIR compares to another full AC6 checkout. Timings in the Lua
harness are not representative of native hitches, so count calls instead.
"""
from pathlib import Path
import argparse
import os
from PIL import Image
from statistics import mean

parser = argparse.ArgumentParser()
parser.add_argument('--baseline', type=Path)
parser.add_argument('--frames', type=int, default=180)
parser.add_argument('--release', action='store_true')
parser.add_argument('--fortress', action='store_true', help='test Bartolomeo routes, layers and pool transitions')
args = parser.parse_args()
root = Path.cwd()
reference = args.baseline.resolve() if args.baseline else None
# Reuse the native sprite and tint reset simulator from the flight tests.
exec((root/'tools/check_render.py').read_text(encoding='utf8').split('scene = """')[0])
candidate = Path.cwd()

for name in ['solid', *(f'corner{i}' for i in range(4)), *(f'w{i}' for i in range(4,64))]:
    with Image.open(candidate/f'media/{name}.png') as im:
        rgba=im.convert('RGBA')
        # Only the coverage channel may change in the visible mask.
        assert Image.composite(rgba.convert('RGB'), Image.new('RGB',im.size,'white'), rgba.getchannel('A')).getextrema()==((255,255),)*3, name

track = """
local D,V,C=AC6Draw,fortressRender and AC6Bartolomeo or AC6Vitoze,AC6Camera
local p={}
local function pose(x,y,z,a,b,r)
    local u,v,c,s=math.sin(a),math.cos(a),math.cos(b),math.sin(b)
    local t,h=math.sin(r),math.cos(r)
    p.x,p.y,p.z=x,y,z
    p.runway,p.gear,p.speed=nil,nil,340
    p.rx,p.ry,p.rz=v*h+u*s*t,-c*t,-u*h+v*s*t
    p.fx,p.fy,p.fz=u*c,s,v*c
    p.ux,p.uy,p.uz=v*t-u*s*h,c*h,-u*t-v*s*h
end
local routes={
 {'idle',function(i) end},
 {'taxi',function(i) p.z=i*.32 end},
 {'speed',function(i) p.z=400+i*1.9 end},
 {'low',function(i) pose(-270,110,i*3,0,-.065,0) end},
 {'roll',function(i) pose(-1130,820,i*2-840,.46,-.44,i*.026) end},
 {'valley',function(i) pose(500,2800,i*4+4800,-.4,-.2,i*.03) end},
 {'field',function(i) pose(-1130,820,i*2-840,.46,-.44,0) end},
 {'north',function(i) pose(0,410,2400+i*3,0,-.07,i*.032) end},
 {'back',function(i) pose(45,650,3500+i*2,math.pi,-.26,i*.032) end}}

if fortressRender then
routes={
 {'spawnA',function(i) pose(-23730,3764,-18480+i*6,.4,-.045,0) end},
 {'spawnB',function(i) pose(9030,3764,-15120+i*6,-.24,-.045,0) end},
 {'spawnC',function(i) pose(-6930,5288,-23310+i*6,.14,-.045,0) end},
 {'approach',function(i) pose(-9900+i*1.6,2120,-3780+i*7,.25,-.18,0) end},
 {'valley',function(i) pose(-8830,970,-2180+i*6,.26,-.09,i*.028) end},
 {'tower',function(i) pose(4040,2120,2750+i*5,-.15,-.32,0) end},
 {'bridge',function(i) pose(-6400,1540,5810+i*5,.40,-.26,0) end},
 {'north',function(i) pose(-4250,1800,11240+i*6,.34,-.16,i*.041) end},
 {'bank',function(i) pose(-570,3340,18140+i*4,.18,-.32,i*.036) end},
 {'fort',function(i) pose(-1240+i*2,2080,20610+i*6,.23,-.36,0) end},
 {'summit',function(i) pose(0,2020,21540+i*4,-.31,-.24,i*.04) end},
 {'wide',function(i) pose(1650,5120,15820+i*5,-.11,-.45,i*.025) end},
 {'sweep',function(i) pose(-3600,2900,-1780+i*4,i*.038,-.22,0) end},
 {'dive',function(i) pose(-770,6400,19580+i*6,-.12,-.88,0) end},
 {'turn',function(i) pose(4600,2800,-1080+i*6,i*.004,-.15,0) end},
 {'high',function(i) pose(-3500,6350,8950+i*5,.06,-.42,.25) end},
 {'ridgeRoll',function(i) pose(-23730,3520-i*.18,-13500+i*3,0,-.045,i*.065) end},
}

end
local function clone(v) return {x=v.x,y=v.y,z=v.z} end
local move,resize=SetControlRelativePos,SetControlSize
function SetControlRelativePos(parent,id,pos) move(parent,id,clone(pos)) end
function SetControlSize(parent,id,size) resize(parent,id,clone(size)) end
local swap=SetControlSpriteByParent
function SetControlSpriteByParent(parent,id,file)
    swap(parent,id,file)
    controls[id].color=nil
end
local serials,highest={},0
function testFrame(route,i,full,point,view)
    if i==1 then
        p={score=0,remainingTicks=144000,startPoint=point}
        V.reset(p) AC6Weapons.reset(p)
        C.reset()
    end
    local case=routes[route]
    local mode=view or (full and math.floor(i/20)%3+1 or 1)
    if point then
        if i==1 then
            D.begin()
            D.finish()
            if grouped then
                for j=1,240 do D.prepareVitoze(true,true,point,mode) end
            end
        end
        for j=1,2 do AC6Flight.step(p,{},1/120) end
    else
        case[2](i)
    end
    if full and not point then
        screenW,screenH=1920,1080
        if i%48>=24 then screenW,screenH=1280,960 end
        D.resize()
    end
    D.begin(false,grouped)
    local cam=C.view(p,mode)
    calls,changes,swaps=0,0,0
    local before=serial
    V.draw(cam,not point and (not full or i%32<16),p)
    if point and grouped then
        assert(D.binds<360,"excessive opening terrain binds: "..D.binds)
    end
    local boundary=D.count()
    local cost=D.worldCount and D.worldCount() or boundary
    if full then
        if fortressRender then
            -- Stress dense friend and enemy labels, including edge clipping.
            for _,o in ipairs(p.weapons.targets) do o.visible=not o.unmarked end
            for _,o in ipairs(p.weapons.friends) do o.visible=not o.unmarked end
            AC6Weapons.world(p,cam)
        end
        if mode==1 then D.jet(p,cam) else D.airspace() end
        p.weapons.radar=1+math.floor(i/10)%3
        C.hud(p,cam,mode,mode==2 and D.cockpit)
        AC6Weapons.hud(p,cam)
        AC6Radar.hud(p,cam.alert,cam.scopeLevel,1/60)
    end
    D.finish()
    highest=math.max(highest,D.count())
    local words={}
    for j=1,highest do
        local id=serials[j] or (grouped and 'ac6_range_' or 'ac6_slot_')..j
        serials[j]=id
        local c=controls[id]
        if c.show then
            local parent=grouped and string.format("ac6_ridge_%04d",math.max(1,68-math.floor((j-1)/96))) or "ac6_flight"
            assert(j<=D.count() and c.parent==parent,id)
            words[#words+1]=table.concat({c.file,c.pos.x,c.pos.y,c.pos.z,c.size.x,c.size.y,unpack(c.color)},',')
        end
        if j==boundary then assert(#words==cost) end
    end
    return case[1],table.concat(words,'|'),calls+changes+serial-before,changes+swaps,changes
end
-- Fly with the regular renderer, stage the mountain slots behind it and
-- switch back through a menu and hangar. Both pools must survive reuse.
function switchTest()
    local function visible(want)
        local seen=0
        for id,c in pairs(controls) do
            if c.show and c.file and (id:find("^ac6_slot_") or id:find("^ac6_range_") or id:find("^ac6_piece_")) then
                assert(id:find(want),id)
                seen=seen+1
            end
        end
        return seen
    end
    D.begin()
    D.sprite(1,0,0,20,20,-44,Colour(30,60,80,255))
    D.finish()
    -- A late change of launch marker must discard the old preview without
    -- replacing any visible controls or advancing the player's flight.
    local active=AC6Camera.scene
    for i=1,240 do D.prepareVitoze(true,true,1,1) end
    for i=1,240 do D.prepareVitoze(true,true,3,2) end
    assert(active==AC6Camera.scene)
    assert(visible("^ac6_slot_")==1)
    testFrame(3,1,true,3,2)
    assert(visible("^ac6_range_")>200)
    D.begin()
    D.sprite(1,0,0,20,20,-44,Colour(30,60,80,255))
    D.finish()
    assert(visible("^ac6_slot_")==1)
    testFrame(1,1,true)
    assert(visible("^ac6_range_")>200)
    D.begin(true)
    D.sprite(1,0,0,20,20,-44,Colour(30,60,80,255))
    D.finish()
    assert(visible("^ac6_piece_")==1)
    testFrame(2,1,true)
    assert(visible("^ac6_range_")>200)
    D.begin()
    D.sprite(1,0,0,20,20,-44,Colour(30,60,80,255))
    D.finish()
    assert(visible("^ac6_slot_")==1)
    D.destroy()
    for id in pairs(controls) do
        assert(not id:find("^ac6_ridge_") and not id:find("^ac6_range_"),id)
    end
end
-- Repeatedly pan off and back onto the runway in one sortie. There must
-- be no mid-flight control allocation or moving instrument baseline.
function sweepTest()
    local origin,capacity,peak,hangar,tower
    p={score=0,remainingTicks=144000}
    V.reset(p) AC6Weapons.reset(p) C.reset()
    screenW,screenH=1067,600
    D.resize()
    for i=1,240 do
        pose(90,670,3360,math.pi+math.sin(i*.05)*1.68,-.26,i*.011)
        D.begin()
        local cam=C.view(p,1)
        V.draw(cam,true,p)
        peak=math.max(peak or 0,D.worldCount())
        if not (hangar and tower) then
            for slot=1,D.count() do
                local c=controls['ac6_slot_'..slot]
                local view=c.show and tonumber(c.file:match('bay/vitoze/b(%d+)_'))
                if view then
                    if view>=13 then tower=true else hangar=true end
                end
            end
        end
        D.airspace(false)
        origin=origin or D.count()
        assert(D.count()==origin,i)
        C.hud(p,cam,1)
        AC6Weapons.hud(p,cam)
        AC6Radar.hud(p,cam.alert,cam.scopeLevel,1/60)
        D.finish()
        capacity=capacity or serial
        assert(serial==capacity,i)
    end
    assert(hangar and tower and peak>0 and origin>=peak,peak)
    print('240 airport sweep frames, fixed HUD position and no new controls after first paint')
end
"""

# Restore the requested order by adjacent exchanges. Unchanged sprites,
# depth, count and multiplicity must match. Every exchange must involve
# separated bounds or white coverage masks with exactly the same tint.
def compare(a, b, route, frame):
    if a == b:
        return
    expected, actual = a.split('|'), b.split('|')
    assert len(expected)==len(actual), (route, frame, 'sprite count')
    def unpack(word):
        file,x,y,z,w,h,*color=word.split(',')
        assert file.startswith(('./media/','../AC6_map/media/')) and z=='-44'
        name=file.split('/media/',1)[1][:-4]
        mask=name=='solid' or name.startswith('corner') or (name.startswith('w') and name[1:].isdigit())
        x,y,w,h=map(float,(x,y,w,h))
        return x,y,x+w+1,y+h+1,color if mask else None
    for i,word in enumerate(actual):
        if word==expected[i]:
            continue
        j=expected.index(word,i+1)
        x,y,r,b,tint=unpack(word)
        for before in expected[i:j]:
            u,v,s,t,ink=unpack(before)
            assert (x>=s or y>=t or u>=r or v>=b or (ink and ink==tint)), (route, frame, word, before)
        expected.insert(i,expected.pop(j))

def setup(folder, plain=False):
    os.chdir(folder)
    env = {}
    program = fixture.replace('Load(true)', 'swaps=0 changes=0\n'+native+'\nLoad(true)')
    if plain:
        program=program.replace('Load(true)', """
            local each=AC6FlightSprites
            function AC6FlightSprites(emit)
                each(function(key,file) emit(key,file) end)
            end
            Load(true)""")
    exec(program.replace('1280 screenH=720','1067 screenH=600'), env)
    engine = env['lua']
    if plain:
        engine.execute('AC6Draw.beginGround=function() end AC6Draw.endGround=function() end')
    elif folder==candidate:
        engine.execute("""
            local db={}
            for _,sprite in ipairs(Sprites) do
                assert(not db[sprite.Name],sprite.Name)
                db[sprite.Name]=sprite.States
            end
            local groups,charts,buildings,arcs,overview,sipli,stores=0,0,0,0,0,0,0
            local mir,a10,jetHud,barto=0,0,0,0
            local fortLabels={bridge=1,f14=1,watch=1,gate=1,pillbox=1,armory=1,barracks=1,antenna=1,water=1,train=1,
                gunpost=1,radar4=1,flak=1,tunnel=1,radome=1,snake=1,saker=1,blizzard=1}
            local newLabels,reload=0,0
            AC6FlightSprites(function(key,file,name)
                if file:find("^hud_reload/") then assert(name and key) reload=reload+1 end
                if file:find("^bay/sipli/") then assert(name and not key) sipli=sipli+1 end
                if file:find("^bay/barto/") then assert(name and not key,file) barto=barto+1 end
                if fortLabels[file:match("^hud_w_(%w+)$")] then assert(name and key,file) newLabels=newLabels+1 end
                if file:find("^mir/") then assert(name and key,file) mir=mir+1 end
                if file:find("^a10/") then assert(name and key,file) a10=a10+1 end
                if file:find("^hud_w_") and (file:find("mir_") or file:find("a10_") or
                    file:find("lasm_") or file:find("gpb_") or file:find("sffs_") or file:find("faeb_") or file:find("xagm_")) then
                    assert(name and key,file)
                    jetHud=jetHud+1
                elseif file:find("^f16/ugb") or file:find("^f16/rcl") or
                   file:find("^hud_w_.*ugb_") or file:find("^hud_w_.*rcl_") or file:find("^hud_w_.*ccip$") then
                    assert(name and key,file)
                    stores=stores+1
                end
                if file=="bay/vitoze/overview" then assert(name and not key) overview=overview+1 end
                if file:find("^hud_r_") then assert(name,file) charts=charts+1 end
                if file:find("^bay/vitoze/b") then assert(name,file) buildings=buildings+1 end
                if file:find("^bay/vitoze/arc") then assert(name,file) arcs=arcs+1 end
                if name then
                    groups=groups+1
                    local texture=db[name].Normal.Frames[1].texture
                    if key then assert(texture==db[AC6FlightSpriteName][key].Frames[1].texture,name)
                    else assert((file:find("^bay/vitoze/") or file:find("^bay/sipli/") or file:find("^bay/barto/")) and texture==AC6Media(file)..".png",file) end
                end
            end)
            assert(buildings==17*36 and arcs==100 and overview==1 and charts>0)
            assert(db.AC6_BayLight.Normal.Frames[1].texture==AC6Media("menu/hangar_ui/falloff")..".png")
            assert(mir==277 and a10==310 and jetHud==87)
            assert(barto==160 and newLabels==18 and reload==8*47)
            assert(sipli==130 and stores==36 and groups==1239+barto+newLabels+reload+charts+buildings+arcs+overview+sipli+stores+mir+a10+jetHud,groups)
        """)
    engine.globals().fortressRender = args.fortress
    engine.globals().grouped = args.fortress and not plain and folder == candidate
    engine.execute(track)
    return engine.globals()

if args.fortress:
    setup(candidate).switchTest()
else:
    setup(candidate).sweepTest()
route_count = 18 if args.fortress else 10
old = setup(reference or candidate, not reference)
new = setup(candidate)
if args.fortress:
    for point in (1,2,3):
        for view in (1,2,3):
            for i in range(1,11):
                frames = [fn(point,i,True,point,view) for fn in (old.testFrame,new.testFrame)]
                compare(frames[0][1],frames[1][1],('launch',point,view),i)
    print('90 prepared launch frames matched across three starts and all views')
print('route     avg writes, p95 writes, texture switches, SetSpriteState (before -> after)')
for route in range(1,route_count+1):
    full = route == route_count
    stats = [[], []]
    for i in range(1, args.frames+11):
        frames = [fn((8 if args.fortress else 5) if full else route, i, full) for fn in (old.testFrame,new.testFrame)]
        name = 'hud' if full else frames[0][0]
        compare(frames[0][1], frames[1][1], name, i)
        if i>10:
            for batch,frame in zip(stats,frames):
                batch.append(frame[2:])
    def summary(items):
        writes,changes,states = zip(*items)
        return [round(mean(writes)),sorted(writes)[int(.95*len(writes))],
                round(mean(changes)),round(mean(states))]
    a,b = map(summary, stats)
    print(f'{name:8}', ' '.join(f'{x:4} -> {y:4}' for x,y in zip(a,b)))
    if not args.fortress and name in ('taxi','speed','low','roll','field','north','back') and args.frames>=120:
        assert b[0]<a[0] and b[2]<a[2], name
    if not args.fortress and name in ("roll","north","back","field"):
        assert b[3]==0, (name,b)
print(route_count*(args.frames+10),'frames with matching sprites, bounds, colour and occlusion')
