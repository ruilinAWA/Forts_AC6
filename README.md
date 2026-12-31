**English** · [简体中文](README.zh-CN.md) · [Русский](README.ru.md)

# Forts AC6

Fly the F-16C in *Forts* and defend Gracemeria alone or with friends. In the single-player campaign, intercept the Vitoze bomber raid, cover the crossing at Sipli Field and lead the assault on Bartolomeo Fortress. This is an unofficial fan project.

![Three F-16Cs flying over Gracemeria Bay](AC6_main/preview.jpg)

## Install

| Folder | Contents | Steam Workshop |
| --- | --- | --- |
| [AC6_main](AC6_main/) | Flight controls, aircraft, weapons, missions, HUD, radio and multiplayer | [Main mod](https://steamcommunity.com/sharedfiles/filedetails/?id=3858831687) |
| [AC6_map](AC6_map/) | Terrain, airfields, clouds and briefing maps for all four missions | [Map pack](https://steamcommunity.com/sharedfiles/filedetails/?id=3861990452) |
| [AC6_music](AC6_music/) | 43 numbered MP3s and a [track catalog](AC6_music/README.md). The main mod controls playback. | [Audio pack](https://steamcommunity.com/sharedfiles/filedetails/?id=3858208257) |

**Steam Workshop.** Subscribe to all three items. Enable **Ace Combat 6** under Misc, disable older test builds and start a new match. The main mod loads the map and audio packs.

**Local main mod.** Subscribe to the map and music packs above and let Steam finish downloading them. Copy only `AC6_main` to `Forts/data/mods/` and enable one copy of the main mod. Keep both Workshop IDs in `mod.lua`. The local main reads maps from `steamapps/workshop/content/410900/3861990452`. The repository’s `AC6_map` directory is for building the package.

## Campaign progress

During the same Forts match, **Resume campaign** continues your last campaign until you clear Mission 04. **New game with saved data** restarts at Mission 01 with your credits, equipment, purchase unlocks, mission records and gallery intact. **New game** clears that data when you confirm the difficulty. Backing out of difficulty selection keeps your progress. Free missions do not advance the campaign.

## Mission 01 · Fly together

Join the same lobby as players. The host flies as **LEAD 01**. Other players fly their own aircraft as **WING 02**, **WING 03**, and so on. Players can share a fort or start on opposite Forts teams. Spectators do not spawn aircraft.

On the hangar standby screen, left-click to deploy or right-click to cancel. Hangar music continues under the Garuda call and stops when the mission map opens. Left-click again to launch.

In the 3D hangar, use numpad **4 / 6** to rotate and **8 / 2** to change camera height. **V** toggles the interface. **Tab** cycles through the description.

Hidden aircraft appear 30 seconds into the mission. Each C-17 drops one infantry fighting vehicle at a time. When enemy numbers run low, two non-TGT formations can arrive from the east. Only the selected target blinks on radar. The medium map stays centered on your aircraft, and radar zoom prioritizes the combat boundary as you approach it.

The squad shares enemies, the mission clock, objectives and score. Each pilot controls their own aircraft, camera, target selection and ammunition. A crash or leaving the combat area resets only that pilot. Destroy the first 15 **TGT** aircraft within four minutes of takeoff to bring in four F/A-18Fs, followed by four Rafale Ms. If you take longer, both waves are skipped. On either route, eight Su-33s arrive with the reinforcement warning in phase two. Evade Nimbus and Strigon, then cross the dashed western line. Turn back before you reach the solid boundary. You retain control for 15 seconds. Results separate your kills from the team score.

## Mission 02 · Vitoze

Confirm the Mission 01 results in the campaign to start the next briefing, or select Mission 02 in Free Mission. Hold Shift to accelerate. At 170, pull up with S or let the aircraft lift off automatically. SHAMROCK takes off first and joins you when your landing gear finishes retracting.

Destroy all ten B-52s marked **TGT** within 20 minutes. Each overlapping blue ESM zone adds one level, up to three. Each level shortens the initial straight flight of your missiles by 20% and improves their turning ability by 15%. The bonus is set at launch.

## Mission 03 · Sipli Field

Confirm the Mission 02 results to start the next campaign briefing. Choose an airborne starting point with **1 / 2 / 3**. In flight, press **← / →** to cycle through ALL and sectors A, B and C. When you select a sector, targets in other sectors dim and cannot be locked.

Complete any two sectors to start the second phase. Each completed sector saves a checkpoint with the current state of both forces. After a crash, you can retry from the latest checkpoint. Only the two successful groups advance. Destroy the remaining **TGT** units and the debrief opens after the last radio call. Confirm the campaign results to start the Mission 04 briefing. Progress lasts for the current Forts session.

To resupply, cross the southern dashed line heading south. The mission and its music pause. Use **Ctrl** to slow down and **S** to flare. Stop on the runway to repair and rearm, then select special weapons for yourself and your surviving wingman. Accelerate with **Shift** and pull up with **S** at 170. **Space** skips the approach or takeoff.

## Mission 04 · Bartolomeo Fortress

Choose a starting point and complete any two operations within 40 minutes. Each success saves a checkpoint.

- **A** Cover Warlock along the western railway. Destroying the armored train is optional.
- **B** Help Quox breach the eastern defenses and shoot down the reinforcement helicopters marked **TGT**.
- **C** Protect Snake Pit. Intercept two pairs of F-14Ds, followed by two pairs of F/A-18Fs.

In A and B, clear the current group of **TGT** units to reveal the next group. Terrain dims obstructed target markers. Regain line of sight to lock on.

When AWACS updates the mission, you have 20 minutes to destroy the 30 fortress **TGT** units. You can use the southern return line in either phase. Clearing Mission 04 in the campaign lets you buy the Mirage 2000-5 and A-10A in the hangar. Friendly and hostile ESM markers and pulses stay at full brightness on the radar when you select one operation.

## Mission results

In Missions 01 and 02, the results screen replays your flight path in light blue and your missile and cannon fire in orange. Red dots mark hits. In all four missions, press **X** to hide or show the results panel while the replay continues.

While you still control the aircraft after mission success, you can keep firing. The score is already final. The Gallery tracks flight time, sorties, kills and mission statistics during the current game.

## Sandbox debug commands

**Single-player Sandbox only.** Open the console from the AC6 menu or in flight with **Ctrl + Shift + Alt + Insert**. Press Enter to run one command at a time. Esc or `exit` closes the console. Flight pauses while you type. The console is disabled in skirmishes, multiplayer, the editor and replays.

The stage number applies to the current mission. To test the ending of Mission 01, run `skip 6`, cross the dashed line and turn back. A jump from the main menu replaces the current sortie. Skipped targets award no kills, points or support charge.

| Command | Effect |
| --- | --- |
| `help` · `clear` | Show commands or clear the output |
| `money` · `money +5000` · `money -5000` | Check hangar funds, add 5,000 or deduct 5,000. The balance cannot drop below zero. |
| 01 · `skip 1` | Clear the remaining objectives and wait for the cutscene |
| 01 · `skip 2` / `skip` | Start the Nimbus cutscene |
| 01 · `skip 3` · `skip 4` | Jump to the first airburst warning or the Su-33 arrival |
| 01 · `skip 5` · `skip 6` | Start the withdrawal timer or spawn 600 m east of the exit line |
| 02 · `skip 1` / `skip` | Clear the bombers, cancel further waves and proceed to the debrief |
| 03 / 04 · `skip 1` / `skip 2` / `skip 3` | Clear enemies in A, B or C respectively |
| 03 / 04 · `skip 4` / `skip 5` | Start phase two / clear all remaining enemies in phase two and start the return calls |
| `unlock 4` · `unlock mirage` · `unlock a10` | Allow purchase of both aircraft or just one. Credits and ownership stay unchanged |
| `show mssl` · `show xma4` | Inspect the weapon settings |
| `mssl ammo 999` · `xma4 ammo 40` | Set the ammunition count |
| `xma4 lock 45000` · `xma4 lifetime 15` | Set lock distance in feet and flight time in seconds |
| `refill all` · `reset all` | Refill both weapons or restore difficulty defaults |
| `=s.tick/120` · `lua p.damage=0` | Read elapsed flight time in seconds or repair the aircraft |

Weapon settings entered in the menu apply to the next fresh sortie. Use only trusted Lua code. See the [full parameter table in Chinese](AC6_main/README.md#调整导弹).

## Controls

| Input | Action |
| --- | --- |
| A / D · W / S · Q / E | Roll left/right · pitch down/up · yaw left/right |
| Shift / Ctrl | Accelerate / brake |
| Hold Q + E | Level the aircraft while retaining manual control |
| Hold Ctrl + Shift | High G. Accelerate in straight flight and trade speed for tighter turns. |
| V · hold C and move the mouse | Switch views · look around in chase or HUD view. The cockpit stays fixed |
| X · R | Cycle visible targets · switch radar and map scales |
| Tab · 1 / 2 | Toggle weapons · select MSSL / SP |
| Left mouse · right mouse or Space | Fire the cannon · use the selected weapon |
| Tap ↑ / ↓ | Order the wingman to attack / cover |
| Hold ↑ / ↓ for 0.6 s | Spend one support segment on allied attack (20 s) / cover (30 s) |
| ← / → | Cycle sectors or select ALL |

In campaign missions 02–04 and every Free Mission, choose your aircraft and special weapon first, then do the same for SHAMROCK. Both pilots can use the same purchased equipment. Each has separate ammunition. In campaign mission 01, SHAMROCK flies an F-16C with XMA4.

The F-16C carries one special weapon. XMA4 engages air targets. UGB bombs have a 297 m blast radius. RCL fires 12 rockets per salvo, each with a blast radius of 153 m. Aim unguided weapons with the central dot in the sight. SHAMROCK can use both against ground targets on attack orders. Damage falls off with distance. A green X marks incompatible targets. A red TGT label still identifies an objective.

The Mirage 2000-5 rolls at 200°/s and can carry LASM, XMA4, GPB or SFFS. The A-10A has no afterburner and can carry RCL (24 rockets per salvo), FAEB or XAGM. Each weapon icon fills from the bottom as its mount reloads. Unpowered bombs travel 50% faster. The impact predictor accounts for this change. The FAEB blast radius is 2,808 m.

Allied attack assigns up to four targets near the issuing pilot’s aim when the command takes effect. Turning or changing locks keeps the assignments intact. Only aircraft whose target disappears, lands or is destroyed receive a new one. SHAMROCK uses MSSL at close range and compatible guided SP stores beyond 2.5 km, within the selected weapon’s range.

Player missiles reach 1,500 m/s. MSSL lasts 10 seconds, XMA4 lasts 15 seconds and cannon rounds last 1.5 seconds. Enemy air-to-air missiles reach 1,200 m/s. Enemy frames fade with distance. The F-16 cockpit starts with static instruments. Enable live gauges in Display settings and Forts music in Sound settings.

Each new sortie starts with **MSSL** selected. Radio calls include animated portraits and subtitles. The radar smoothly zooms from level 3 to level 2 as soon as a threat approaches. It zooms back out after two seconds clear. A steady tone warns of an enemy lock. Incoming missiles trigger three pulse rates that get faster as the nearest missile closes. The HUD turns red at any altitude over a Nimbus warning circle.

On radar, blue marks allies, green marks regular enemies and red marks objectives. Radar rectangles show your missiles, bombs and individual rockets in white, allied rounds in blue and enemy missiles in green. Cannon fire is omitted.

## Development and rights

See [developer notes](AGENT.md) and the [detailed flight guide in Chinese](AC6_main/README.md). Three simulated clients have been tested offline. Live Steam multiplayer still needs verification.

The [MIT license](LICENSE) covers the project's original code. **All rights reserved by the respective copyright holders** for the music, arrangements, recordings and other third-party assets. The code license grants no redistribution rights to those assets.
