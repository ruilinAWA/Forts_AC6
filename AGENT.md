# Forts AC6 contributor guide

## Where to work

- [AC6_main](AC6_main/) contains the Lua 5.1 flight simulation, cooperative mission, rendering assets and offline tools. Start with [script.lua](AC6_main/script.lua) for lifecycle callbacks and [coop.lua](AC6_main/scripts/coop.lua) for multiplayer.
- [AC6_map](AC6_map/) contains the terrain, clouds and briefing maps for all four missions. Keep aircraft, audio and localized overlays in the main package. [map_assets.lua](AC6_main/scripts/map_assets.lua) reads maps from Workshop item `3861990452` for both local and Workshop installations of the main mod.
- [AC6_music](AC6_music/) is a passive resource pack. [catalog.lua](AC6_music/catalog.lua) maps playback keys to 43 numbered MP3s. [audio.lua](AC6_main/scripts/audio.lua) in the main package owns playback. Preserve the metadata archive in [the music README](AC6_music/README.md).
- Keep the [English](README.md), [Chinese](README.zh-CN.md) and [Russian](README.ru.md) player guides in sync when controls, installation or mission behavior changes. The [flight manual](AC6_main/README.md) contains additional technical detail in Chinese.

## Simulation boundaries

1. Keep replicated input in the Forts script event path. Use `Update(frame)` for multiplayer state. Use `OnUpdate` for rendering, input transmission and local audio. Screen size and camera movement must not change hits or spawn order.
2. Client 0 leads. Other players have separate flight controls, seeker state and ammunition, including players on the same fort. Keep one shared mission clock, enemy health table and score. Resolve lethal hits once.
3. Keep 120 Hz flight steps independent of display rate. After changes to targeting or damage, exercise different cameras, simultaneous hits, respawns and both reinforcement waves.
4. Keep Workshop dependencies `3858208257` (music) and `3861990452` (maps) in the distributed main mod. Keep the map ID in `mod.lua` and `scripts/map_assets.lua` in sync. Only the offline test harness maps Workshop paths to the sibling source folder. Avoid committing generated Workshop IDs, cache files, test images or private source recordings.

## Sandbox console

Keep [console.lua](AC6_main/scripts/console.lua) restricted to local Sandbox. Test the shortcut and stage jumps after changing mission progression. Jumping must never award kills, points or support charge. The [player guide](README.md#sandbox-debug-commands) lists the commands.

## Run the checks

Use Python 3.10 or newer with Pillow, NumPy and a build of lupa that provides `lupa.lua51`. Put FFmpeg on PATH or set `FFMPEG` to the executable path. Some asset generators use Windows fonts. Run these commands in PowerShell from the repository root.

```powershell
Set-Location AC6_main
python -m pip install Pillow numpy lupa
foreach ($suite in 'check', 'check_bay', 'check_combat', 'check_weapons', 'check_loadout', 'check_radar', 'check_mission', 'check_session', 'check_coop', 'check_console', 'check_finale', 'check_music', 'check_vitoze_raid', 'check_vitoze_radio', 'check_sipli', 'check_bartolomeo', 'check_fortress', 'check_aircraft', 'check_aircraft_sortie', 'check_handling', 'check_weapon_timing', 'check_freelook', 'check_reload') {
    python "tools/$suite.py"
    if ($LASTEXITCODE -ne 0) { throw $suite }
}
```

For a release check, stay in `AC6_main` and run the following commands.

```powershell
./tools/package_main.ps1
python tools/check_release.py
python tools/check_coop.py --release
python tools/check_console.py --release
python tools/check_finale.py --release
python tools/check_resupply.py --release
python tools/check_resupply_render.py --release
python tools/check_hangar_scene.py --release
python tools/check_gallery.py --release
python tools/check_vitoze_raid.py --release
python tools/check_sipli.py --release
python tools/check_fortress.py --release
python tools/check_bartolomeo.py --decode
python tools/audit_runtime.py --release
```

The packager writes to `.build/AC6_main` and `.build/AC6_map` under the repository root and verifies copied files. Publish Workshop map updates before the main package. Keep the passive music pack separate. The offline checks simulate three clients. For live verification, join the same Steam lobby from two machines, check leader and wing labels, destroy a shared target and confirm that only the crashed pilot respawns.

## Assets and rights

Keep the original [MIT license](LICENSE) for project code. The copyright holders reserve all rights in the music, arrangements, recordings and other third-party assets. Preserve the rights notices when editing the documentation. The tools for importing audio require separate local source material. Never commit private originals or embed credentials in paths or scripts.
