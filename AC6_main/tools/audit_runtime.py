"""Offline reachability estimate. Run in AC6 with the same dependencies as check.py.
Reports logical bytes. Never deletes assets, and never invokes a live game or stream.
"""
from pathlib import Path
from collections import Counter
import argparse
import csv
import os
import re
import string

dev = Path(__file__).resolve().parents[1]
cli = argparse.ArgumentParser()
cli.add_argument('--release', action='store_true')
cli.add_argument('--report', type=Path, help='write a per-file CSV including unused candidates')
args = cli.parse_args()
if args.report:
    args.report = args.report.resolve()
root = dev.parent/'.build/AC6_main' if args.release else dev
os.chdir(root)
base = (dev/'tools/check.py').read_text(encoding='utf8').split('tex={}')[0]
env = {}
exec(base, env)
lua = env['lua']
# Load the real sprite registry. Walk the menu using mocked Forts controls.
# Do not rely on the subset drawn during just one test flight.
atlas = lua.execute(r"""
local D,M,H,S=AC6Draw,AC6Menu,AC6Hangar,AC6Settings
M.stats={123456,7890,10,0,0}
local function show(k,r,status)
    M.page,M.time,M.row,M.status=k,.5,r or 1,status
    M.draw(0,{})
end
AC6Radar.pause=function() end -- world textures are registered at script load
AC6Coop.canRestore=function() return false end
for _,locale in ipairs({"zh","en","ru"}) do
    S.locale=locale H.enter() H.index=2 show("store",2)
end
for _,locale in ipairs({"zh","en","ru"}) do
    S.locale=locale
    M.free=true
    AC6Sortie.saved={}
    M.profile.mission=nil
    show("main") show("campaign",1)
    M.profile.mission=5
    show("main")
    M.profile.mission=3
    for k,n in pairs({main=4,campaign=6,difficulty=6,prep=7,gallery=7,options=5,
        controller=3,subtitles=5,language=4,display=2,audio=5,loadout=3,
        map=15,hangar=15,player=40,stats=1,online=1,intro=1}) do
        for r=1,n do
            if not (k=="campaign" and r==5 or k=="prep" and r==4 or k=="gallery" and r~=7 and r~=3 and r~=4) then
                if k=="hangar" then H.enter(r)
                elseif k=="loadout" then H.enter(1,r) end
                show(k,r)
            end
        end
    end
    for level=1,6 do
        M.level,M.weapon=level,1+level%2
        show("prep") show("map",2,13)
    end
    H.enter(1,1,true) show("wingloadout")
    M.plane,M.slot,M.wingPlane,M.wingSlot=1,1,1,1
    M.standby,M.free=true,true
    show("wingloadout")
    M.free=false show("loadout")
    M.standby=false
    S.display,S.instruments,S.fortsMusic=2,2,2
    show("display",2) show("audio",5)
    S.display,S.instruments,S.fortsMusic=1,1,1
    S.pitch,S.fxMode=2,2
    show("controller") show("audio",4)
    S.pitch,S.fxMode=1,1
    show("player",1,15) show("player",1,16)
    local log=AC6Gallery.log
    log.reached=3
    show("results")
    for i=1,3 do show("battle",i) end
    for level=1,6 do
        log.missions[3]={level=level,aircraft="F/A-18F",ticks=12345,
            score=100,damage=5,grade="S",ranks={"A","B",nil,"S"},
            share=80,weapons={[0]=10,20,70,0},wing=level%2==1}
        show("battle",3)
    end
    log.missions[3]=nil
    M.profile.mission=nil
    AC6Sortie.saved=nil
    show("main")
    AC6Coop.active=true show("main",2)
    for variant=1,3 do
        local s={objectives=variant==2 and 0 or 12,wave=2,remaining=0,awaitingRetreat=variant==3}
        AC6Coop.active=variant==1
        AC6Sortie.save=variant==3 and {} or nil
        for i=1,5 do M.row=i M.overlay({weapons=s},0) end
    end
    AC6Coop.active=false
    for i,plane in ipairs(H.planes) do
        H.unlockAircraft(plane.code)
        H.enter() H.index=i
        H.inventory[i]=nil
        for page=1,plane.pages do H.page=page show("store") end
        H.inventory[i]={}
        H.page=1
        -- Exercise both sides of the shop as well as the included stores.
        for j,w in ipairs(plane.weapons) do
            H.slot=j
            for page=1,w.pages do H.page=page show("store") end
            H.page=1
            if j>1 then
                H.dialog="confirm" show("store")
                H.inventory[i][w.code]=true
                show("store") H.dialog=nil
            end
        end
        H.slot=nil
        for owned=1,2 do
            if owned==2 then H.inventory[i]=nil end
            H.dialog="actions" H.choice=1 show("store")
            H.choice=2 show("store")
            H.dialog="confirm" show("store")
        end
    end
    H.inventory[1]={}
    H.enter()
    for _,key in ipairs({"starter","needPlane","included","funds","already","none","bought","sold","unowned","unsupported"}) do
        H.notice=key show("store")
    end
    -- Scripted briefing fallback, translations, six difficulty levels and all subtitle phases.
    local B=AC6Briefing
    B.start()
    for level=1,6 do
        M.level,M.free=level,level%2==0
        for _,pos in ipairs({1,3,6,8,11}) do
            B.clip,B.position="report",pos show("brief")
        end
    end
    for _,clip in ipairs({"deploy","orbit","outro"}) do B.clip,B.position=clip,1 show("brief") end
    for idx,n in ipairs({6,16,9,9}) do
        B.line,B.since=idx,0
        for phase=1,n do B.time=(phase-1)/60 show("brief") end
    end
    B.stop()
    M.mission,M.free=2,false
    for level=1,5 do M.level=level show("prep") end
    AC6Departure.ready=true show("departure") AC6Departure.ready=false
    B.start(2)
    B.clip,B.position,B.time="report",4,4
    show("brief")
    B.stop()
    M.free=true
    for level=1,5 do
        M.level=level
        show("intro") show("prep") show("map",2)
        AC6Departure.ready=true show("departure") AC6Departure.ready=false
        B.start(2)
        for _,t in ipairs({0,2,6,9,11}) do
            B.clip,B.position,B.time="report",t,t show("brief")
        end
        B.clip,B.position,B.time="deploy",1,19 show("brief")
        B.clip,B.position,B.time="orbit",1,22 show("brief")
        B.position,B.time=14,35 show("brief")
        for idx,n in ipairs({7,10,16,16,10,20}) do
            B.line,B.since=idx,0
            for phase=1,n do B.time=(phase-1)/60 show("brief") end
        end
        B.advance() show("brief")
        B.stop()
    end
    M.overlay({weapons={raid=1,objectives=10}},0)
    H.enter(1) show("hangar")
    H.enter(1,1) show("loadout")
    M.standby=true show("loadout")
    M.standby=false
    M.mission,M.free=3,false
    for level=1,5 do M.level=level show("prep") end
    AC6Departure.ready=true show("departure",1) AC6Departure.ready=false
    B.start(3)
    B.clip,B.position,B.time="report",6,6
    show("brief")
    B.stop()
    M.free=true
    for op=0,3 do M.overlay({weapons={sipli={},operation=op,objectives=35}},0) end
    M.overlay({weapons={sipli={sweepTick=0},operation=0,objectives=16}},0)
    M.overlay({weapons={sipli={regroup=true},operation=0,objectives=57}},0)
    M.level=6 show("map",3)
    M.level=2 show("intro") show("map",3)
    for level=1,6 do
        M.level=level
        if level<6 then show("prep") end
        AC6Departure.ready=true
        for start=1,3 do show("departure",start) end
        AC6Departure.ready=false
    end
    M.level=2
    H.enter(1) show("hangar")
    H.enter(1,1) show("loadout")
    M.standby=true show("loadout")
    M.standby=false
    B.start(3)
    for _,t in ipairs({0,9,12,18}) do B.clip,B.position,B.time="report",t,t show("brief") end
    B.clip,B.position,B.time="deploy",1,33 show("brief")
    B.clip,B.position,B.time="orbit",1,38 show("brief")
    B.position,B.time=15,52 show("brief")
    for idx,n in ipairs({6,16,13,11,16,17,15,11,16,11,12,4}) do
        B.line,B.since=idx,0
        for phase=1,n do B.time=(phase-1)/60 show("brief") end
    end
    B.advance() show("brief")
    B.stop()
    M.free=true
    show("map",4)
    B.start(4)
    for _,t in ipairs({0,11.5,16,24,31}) do B.clip,B.position,B.time="report",t,t show("brief") end
    B.clip,B.position,B.time="deploy",1,34.5 show("brief")
    B.clip,B.position,B.time="orbit",1,37.5 show("brief")
    B.position,B.time=20,56.5 show("brief")
    for idx,n in ipairs({9,13,8,13,18,25,17,12,17,21,13,15}) do
        B.line,B.since=idx,0
        for phase=1,n do B.time=(phase-1)/60 show("brief") end
    end
    B.advance() show("brief")
    B.stop()
    M.mission=1
end
for i=1,16 do
    local name,files=debug.getupvalue(D.texture,i)
    if name=="images" then return files end
end
""")
assert atlas and len(atlas)>2000
# Legacy numeric slots remain in draw.lua for id stability. The new cloud and
# airframe paths do not use these old pictures. Keep all angle and LOD families.
unused_slots = {6, 7, 69, 213, 214, 215, 216, 217}
used = {Path(f).as_posix() for index,f in atlas.items() if index not in unused_slots}
used.update(re.findall(r'dofile\(path\.\."/([^"]+\.lua)"\)', Path('script.lua').read_text(encoding='utf8')))
used.update(['mod.lua','displayname.lua','script.lua'])
used.update('media/'+s+'.mp3' for s in ['gameover_1','gameover_2','impact','switch_mssl','switch_xma4'])
used.update('media/weapons/'+s+'.mp3' for s in ('gun','lock','mssl','xma4','ugb','rcl','tracked','inbound1','inbound2','inbound3'))
used.update('media/menu/'+s+'.mp3' for s in ('select','confirm','back','garuda','reveal','wingplane','wingweapon','wingready'))
used.update(f'media/menu/{mission}/{locale}/standby.png' for mission in ('m02','m03') for locale in ('zh','en','ru'))
used.update('media/menu/m01/line%d.mp3'%i for i in range(6))
used.add(Path(lua.globals().AC6Media('menu/m01/departure_card.png')).as_posix())
for mission in ('m01','m02','m03','m04'):
    for name in ('report.ogv','deploy.ogv','orbit.ogv','outro.ogv','screen.png'):
        item=Path(lua.globals().AC6Media(f'menu/{mission}/{name}'))
        used.add(item.as_posix())
used.update('media/menu/m04/line%d.mp3'%i for i in range(1,13))
used.update('media/menu/m03/line%d.mp3'%i for i in range(1,14))
used.update('media/menu/m03/'+code+'/unknown.png' for code in ('zh','en','ru'))
used.update('media/menu/m02/line%d.mp3'%i for i in range(1,8))
used.update('media/menu/m02/'+code+'/unknown.png' for code in ('zh','en','ru'))
used.update('media/finale/'+code+'vitoze.png' for code in ('zh','en','ru'))
# Future achievement calls also use the available state when the aircraft isn't owned.
used.update('media/menu/hangar_ui/paint_'+state+'.png' for state in ('owned','available','locked'))
used.add('db/sprites.lua')
lua.execute("Sprites={} dofile('db/sprites.lua')")
for sprite in lua.globals().Sprites.values():
    for state in sprite.States.values():
        used.add(Path(state.Frames[1].texture).as_posix())
assert 'scripts/cockpit.lua' in used and 'media/f16/pit_static.png' in used
assert {'scripts/gallery.lua','media/menu/logbook/map.png','media/menu/logbook/sky.png'} <= used
# Scores and aircraft codes are variable. The later mission art is packed
# in advance, but must not be reachable through the current menu.
used.update(f'media/menu/logbook/g{ord(c)}.png' for c in string.ascii_uppercase+string.digits+':%/-.')
for i in range(4,16):
    for key in ('pick','slot',*(lang+'/'+k for lang in ('zh','en','ru') for k in ('title','caption'))):
        name=f'media/menu/logbook/{key}{i}.png'
        assert name not in used, name
        used.add(name)
assert {'scripts/vitoze.lua','scripts/vitoze_raid.lua','scripts/airfield.lua','scripts/sipli.lua'} <= used
from radio_motion import takes
for key,(_,_,count) in takes.items():
    used.update(f'media/radio/motion/{key}{i}.png' for i in range(1,count+1))
for name,clip in lua.globals().AC6RadioClips.items():
    if not clip.textOnly: used.add(f'media/radio/{name}.mp3')
    for i in range(1,len(clip)+1):
        used.update(f'media/radio/{lang}_{clip[i][2]}.png' for lang in ('zh','en','ru'))
finale = {'grid','fail','zone','strigon','update','clear','nimbus_surface'}
finale.update('track_'+s for s in 'garuda1 garuda2 windhover avalanche mir ah64 f4e'.split())
finale.update('nimbus'+str(i) for i in range(7))
finale.update('ember'+str(i) for i in range(24))
finale.update('cruise'+str(i) for i in range(48))
finale.update('puff'+str(i) for i in range(48))
finale.update(['brackets','percent','missing'])
finale.update('d'+str(i) for i in range(10))
finale.update('grade'+letter for letter in 'SABCD')
finale.update('row_'+name for name in 'ac130 ah64 b52 f16 f18 f4e mir rafale su33 c17 abn ifv grounds'.split())
for code in ('zh','en','ru'):
    finale.update(code+s for s in 'alive lost panel proceed free campaign reinforce timeout timeoutCoop west sipli rank_sipli stats_sipli time_sipli'.split())
    finale.update(code+'sreport'+str(i) for i in range(5))
    finale.update(code+'film'+str(n) for n in range(1,17))
    finale.add(code+'thanks')
    finale.add(code+'advance')
    finale.update(code+'report'+str(i) for i in range(9))
    finale.update(code+'vreport'+str(i) for i in range(3))
used.update('media/finale/sreport%d.mp3'%i for i in range(5))
used.update('media/finale/vreport%d.mp3'%i for i in range(3))
used.update('media/finale/report%d.mp3'%i for i in range(9))
used.update('media/finale/'+name+'.png' for name in finale)
used.update('media/finale/'+name+'.mp3' for name in 'nimbus burst update mission_clear'.split())
used.add('media/finale/nimbus.ogv')
used.update('media/menu/ui/'+code+'/'+tag+'.png' for code in ('zh','en','ru') for tag in ('survive','evac'))
assert len([p for p in used if '/hangar_ui/' in p and '/desc' in p])==243
assert not any('/hangar_f16/' in p or re.search(r'/hangar_ui/(base|shade|plan\d+|profile\w+)\.png$',p) for p in used)
for name in used:
    assert Path(name).is_file(),name

def group(p):
    for key in ['media/radio','media/finale','media/menu/m01','media/menu/m02','media/menu/m03','media/menu/m04','media/menu/hangar_ui','media/menu','media/bay/sea',
                'media/bay','media/crash','media/vapor','media/f16','media']:
        if p.startswith(key+'/'):return key
    return 'lua'

def collect(folder):
    return {f.relative_to(folder).as_posix():f.stat().st_size for f in folder.rglob('*') if f.is_file()}

def fmt(n):
    return f'{n:,} B  {n/1048576:.3f} MiB'

prefix='../AC6_map/'
map_used={p[len(prefix):] for p in used if p.startswith(prefix)}
used={p for p in used if not p.startswith(prefix)}
files = collect(root) if args.release else {p:Path(p).stat().st_size for p in used}
maps=collect(root.parent/'AC6_map')
if args.release:
    map_used.update({'mod.lua','displayname.lua'})
    assert {'media/bay/vitoze/overview.png','media/bay/sipli/overview.png','media/bay/barto/overview.png'} <= map_used and map_used<=set(maps)
    assert not (set(maps) & {p for p in files if p.startswith('media/')})
music = collect(dev.parent/'AC6_music')
catalog = (dev.parent/'AC6_music/catalog.lua').read_text(encoding='utf8')
tracks = dict(re.findall(r'\["([^"]+)"\]\s*=\s*"(music/\d+\.mp3)"', catalog))
sources = '\n'.join(Path(p).read_text(encoding='utf-8') for p in sorted(used) if p.startswith('scripts/'))
music_used = {'mod.lua','displayname.lua','catalog.lua'}
music_used.update(file for key,file in tracks.items() if f'"{key}"' in sources)
assert len(tracks)==43 and len(music_used)==41 and music_used<=set(music)
groups=Counter()
for p in used: groups[group(p)]+=files[p]
total=sum(groups.values())
songs=sum(music[p] for p in music_used)
print('AC6_main runtime',len(used),fmt(total))
environment=sum(maps[p] for p in map_used)
if maps: print('AC6_map runtime',len(map_used),fmt(environment))
print('AC6_music runtime',len(music_used),fmt(songs))
print('Entire 43-track library with scripts',fmt(songs+sum(music[f] for f in tracks.values() if f not in music_used)))
print('Total runtime',fmt(total+songs+environment))
for name,n in groups.most_common():print(name,fmt(n))
for p in sorted(used,key=lambda p:-files[p])[:12]:print(p,fmt(files[p]))
if args.release:
    print('Installed including metadata and unused candidates',fmt(sum(files.values())),fmt(sum(maps.values())),fmt(sum(music.values())))
    print('Outside runtime',len(files)-len(used),fmt(sum(files.values())-total))
if args.report:
    with args.report.open('w',encoding='utf-8-sig',newline='') as stream:
        csvout=csv.writer(stream)
        csvout.writerow(['模组','计入运行体积','分组','相对路径','字节','MiB'])
        for name,table,names in [('AC6_main',files,used),('AC6_map',maps,map_used),('AC6_music',music,music_used)]:
            for p in sorted(table,key=lambda p:(-table[p],p)):
                family='music' if name=='AC6_music' else group(p)
                if p not in names:
                    family='封面、文档或工坊信息' if p in ('preview.jpg','README.md','publishedfileid.lua','itemversion.lua') else '未发现运行引用'
                csvout.writerow([name,'是' if p in names else '否',family,p,table[p],f'{table[p]/1048576:.6f}'])
