"""Check local and Workshop installs without a data/mods/AC6_map fallback."""
from pathlib import Path
from PIL import Image
import os
import re
import subprocess
source=Path.cwd()
pack=source.parent/'.build/AC6_main'
maps=pack.parent/'AC6_map'
map_source=source.parent/'AC6_map'
map_id='3861990452'
assert f'Include = {{"3858208257","{map_id}"}}' in (pack/'mod.lua').read_text('utf8')
for asset in (maps/'media').rglob('*'):
    if not asset.is_file(): continue
    rel=asset.relative_to(maps)
    assert not (pack/rel).exists(),rel
    assert re.fullmatch(r'media/(?:(?:bay|vapor)/.+\.png|menu/chart\.png|menu/m0[1234]/[^/]+\.(?:png|ogv))',rel.as_posix()),rel
    assert asset.read_bytes()==(map_source/rel).read_bytes(),rel
assert not any(f.is_file() for f in (pack/'media/menu/hangar_f16').rglob('*'))
bay=Path('media/menu/hangar_ui')
for lang in ('zh','en','ru'):
    assert not (pack/bay/lang/'review.png').exists()
    for label in ('camera','display'):
        rel=bay/lang/(label+'.png')
        assert (source/rel).read_bytes()==(pack/rel).read_bytes(),rel
for mask in ('falloff','fadeX','fadeY'):
    rel=bay/(mask+'.png')
    assert (source/rel).read_bytes()==(pack/rel).read_bytes(),rel
for pat in ('base.png','shade.png','plan[0-9]*.png','profile*.png'):
    assert not list((pack/bay).glob(pat)),pat
for name in ('f16','mir','a10','weapons'):
    for file in (source/'media'/name).glob('*.png'):
        assert file.read_bytes()==(pack/file.relative_to(source)).read_bytes(),file
assert (pack/'media/cockpit.png').read_bytes()==(source/'media/cockpit.png').read_bytes()
assert (pack/'media/finale/mission_clear.mp3').is_file()
assert not (pack/'media/finale/strike.mp3').exists()
for pattern in ('finale/breport*.mp3','finale/*breport*.png','radio/bt*.mp3','radio/*_bt*.png','radio/motion/b*.png'):
    assets=list((source/'media').glob(pattern))
    assert assets,pattern
    for file in assets:
        assert file.read_bytes()==(pack/file.relative_to(source)).read_bytes(),file
music=source.parent/'AC6_music'
assert (music/'catalog.lua').exists()
os.chdir(pack)
entry = Path("script.lua").read_text(encoding="utf-8")
modules = set(re.findall(r'dofile\(path\.\."/([^"]+\.lua)"\)', entry))
assert modules and all(p.startswith("scripts/") and Path(p).is_file() for p in modules)
assert {'scripts/hangar_'+part+'.lua' for part in ('scene','aircraft','geometry')} <= modules
assert {'scripts/gallery.lua','scripts/resupply.lua','scripts/resupply_view.lua','scripts/resupply_clips.lua'} <= modules
assert {'scripts/aircraft.lua','scripts/bartolomeo.lua','scripts/fortress.lua','scripts/fortress_clips.lua'} <= modules
assert modules == {p.as_posix() for p in Path("scripts").glob("*.lua")}
assert not ({p.name for p in Path(".").glob("*.lua")} -
            {"script.lua","mod.lua","displayname.lua","itemversion.lua","publishedfileid.lua"})
if os.environ.get('LUAPLUSC'):
    subprocess.run([os.environ['LUAPLUSC'], '-p', 'script.lua', 'displayname.lua', 'mod.lua',
                'db/sprites.lua', *sorted(modules)], check=True)
print(len(modules),"nested modules found, root entries preserved")
assert not (pack/'media/menu/m01/departure.ogv').exists()
for name in ('report.ogv','deploy.ogv','orbit.ogv','outro.ogv','screen.png','departure.png','intro.png',*(f'line{i}.mp3' for i in range(1,8))):
    file = Path('media/menu/m02') / name
    owner=pack if name.endswith(".mp3") else maps
    assert (owner/file).read_bytes()==((source if owner==pack else map_source)/file).read_bytes(),file
for folder,prefix,indices in [('menu/m03','line',range(1,14)),('finale','sreport',range(5))]:
    for index in indices:
        file=Path('media')/folder/f'{prefix}{index}.mp3'
        assert (pack/file).read_bytes()==(source/file).read_bytes(),file
for file in (source/'media/menu/m04').rglob('*'):
    if not file.is_file(): continue
    rel=file.relative_to(source)
    assert not (file.parent.name=='m04' and file.suffix in ('.png','.ogv')),rel
    assert file.read_bytes()==(pack/rel).read_bytes(),rel
for sound in ('select','confirm','back','garuda','reveal','wingplane','wingweapon','wingready'):
    file = Path('media/menu') / (sound + '.mp3')
    assert file.stat().st_size > 4096 and file.read_bytes() == (source / file).read_bytes()
with Image.open('preview.jpg') as im:
    assert im.width*9==im.height*16 and im.format=='JPEG'
    im.verify()
workshop='../../../workshop/content/410900'
prefix=workshop+'/9999999999'
base=(source/'tools/check.py').read_text().split("tex={}")[0]
base=base.replace("path='.'","path='"+prefix+"'").replace('    if s:sub(1,5)=="mods/" then return raw("../"..s:sub(6)) end',"""
    if s:sub(1,#path+1)==path.."/" then return raw(s:sub(#path+2)) end
    if s:find("^mods/") then error("virtual path unavailable") end
    if s:find("/3858208257/") then return raw("../../AC6_music/"..s:match("/3858208257/(.*)$")) end
""")
exec(base)
map_prefix=prefix.rsplit('/',1)[0]+'/'+map_id
def resolves(uri):
    for folder,owner in ((prefix,pack),(map_prefix,maps)):
        if uri.startswith(folder+'/'):
            return (owner/uri[len(folder)+1:]).is_file()
    return False
for mission in ('m01','m02','m03','m04'):
    for clip in ('report','deploy','orbit','outro'):
        assert resolves(g.AC6Media('menu/'+mission+'/'+clip)+'.ogv')
assert resolves(g.AC6Media('menu/chart')+'.png')
assert resolves(g.AC6Media('f16/body')+'.png')
lua.execute('Sprites={} dofile(path.."/db/sprites.lua")')
assert g.Sprites[1].Name == g.AC6FlightSpriteName
names=set()
for sprite in g.Sprites.values():
    assert sprite.Name not in names, sprite.Name
    names.add(sprite.Name)
    for state in sprite.States.values():
        uri=state.Frames[1].texture
        assert resolves(uri),uri
lua.execute("""
data={}
function GetGameMode() return 'Multiplayer' end
function GetLocalClientIndex() return 0 end
function GetLocalTeamId() return 101 end
function StartMusic(f) bgm=f return 1 end
function Log(x) if x:find("lua:") then error(x) end end
function SendScriptEvent(name,params,file,self)
    assert(file=="mods/9999999999/script.lua" and self)
    local args={}
    for v in params:gmatch("%d+") do table.insert(args,tonumber(v)) end
    _G[name](unpack(args))
end
OnRestart() run(2) Update(0) OnUpdate(0,.5)
assert(data.ac6Flight.pilots[0] and locked)
function atlas()
    for i=1,40 do
        local k,v=debug.getupvalue(AC6Draw.sprite,i)
        if k=="images" then return v end
    end
end
""")
assert g.bgm==workshop+'/3858208257/music/1.mp3' and (music/'music/1.mp3').is_file(),g.bgm
atlas=g.atlas()
assert atlas and len(atlas)>500
for i,uri in atlas.items():
    assert resolves(uri),(i,uri)
for owner in (pack,maps):
    for png in (owner/'media').rglob("*.png"):
        with Image.open(png) as im: im.verify()
# Run the shipped resolver directly, bypassing the test harness. Both types
# of main must read every terrain texture and briefing movie from Workshop.
resolver=(pack/'scripts/map_assets.lua').read_text('utf8')
media={p.relative_to(maps/'media') for p in (maps/'media').rglob('*') if p.is_file()}
assert {Path('bay/barto/overview.png'),Path('bay/barto/scrub29.png'),Path('menu/m04/orbit.ogv')} <= media
assert media and media=={p.relative_to(map_source/'media') for p in (map_source/'media').rglob('*') if p.is_file()}
apps='X:/Steam Library/steamapps'
for root,base in (
    ('mods/AC6_main',workshop),
    ('mods/9999999999',workshop),
    (prefix,workshop),
    (apps+'/common/Forts/data/mods/AC6_main',apps+'/workshop/content/410900'),
    (apps+'/workshop/content/410900/9999999999',apps+'/workshop/content/410900'),
    ((apps+'/common/Forts/data/mods/AC6_main').replace('/','\\'),apps+'/workshop/content/410900'),
):
    g.path=root
    lua.execute(resolver)
    for asset in media:
        key=asset.with_suffix('').as_posix()
        expected=f'{base}/{map_id}/media/{key}'
        assert g.AC6Media(key)==expected,(root,key,g.AC6Media(key))
    for key in ('menu/m03/zh/c12','menu/m01/zh/ready','f16/body','mir/body','a10/body','menu/hangar_ui/falloff','menu/m04/zh/intro','menu/m04/zh/c12','menu/m04/zh/objective4','finale/breport1','radio/btAssault','hud_w_esm_xagm_sp'):
        assert g.AC6Media(key)==root+'/media/'+key,(root,key)
print(len(media),"map files resolved through Workshop",map_id,"for local and subscribed main")
print("Numeric event route, Steam music, cover and PNG integrity passed;",len(atlas),"texture bindings resolved")
