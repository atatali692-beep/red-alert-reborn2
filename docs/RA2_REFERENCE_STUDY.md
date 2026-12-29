# Red Alert 2 Visual & Gameplay Reference Study — RED ALERT REBORN

**Date:** 2026-12-29  
**Purpose:** Mandatory design, visual, and gameplay fidelity reference for all development stages (Stages 1–14).  
**Legal Boundary:** *Command & Conquer: Red Alert 2* (2000) and *Yuri's Revenge* (2001) are studied strictly as public gameplay and visual-language references. Zero EA/Westwood source code, sprites, voxels, textures, palettes, audio, music, maps, or trademarks are copied or extracted. All production assets for **RED ALERT REBORN** are original (**Aegis Alliance** vs **Iron Pact**).

---

## 1. Visual Reference Specification (2:1 Dimetric Art Bible)

Derived from publicly documented engine specs (`ModEnc`, `Shikadi ModdingWiki`, `PPM Forums`) and visual analysis of classic RA2 gameplay presentation.

| Visual Parameter | Red Alert 2 Reference Spec | RED ALERT REBORN Standard |
| :--- | :--- | :--- |
| **Projection** | 2:1 dimetric (`60×30 px` base diamond tile, ~26.565° ground edge angle) | 2:1 dimetric (**128×64 px** HD base diamond tile, ~2.13× mobile-DPI scale) |
| **Camera Angle** | Fixed orthographic dimetric view, slight overhead feel showing roofs + two visible wall faces | Fixed orthographic 2:1 dimetric `Camera2D` with smooth pinch-zoom (`0.45x`–`1.65x`) |
| **Global Light Vector** | Fixed directional sun from **top-left / NW**, cool ambient shadow to bottom-right / SE | Fixed directional sun NW (`[-0.58, -0.52, 0.63]` normalized), SE grounded contact shadows |
| **Surface Shading** | Baked NW/SE face contrast, panel rivets, weathered concrete, crisp 1 px dark silhouette edges | Pre-baked diffuse + crevice AO + subtle metallic specular highlights + crisp dark ink outline |
| **Color Palette (Temperate)** | Sunlit olive-meadow greens, desaturated slate asphalt roads, saturated royal blue/red team accents, rich amber-gold ore | Olive-meadow grass (`#486234`–`#5A753F`), weathered slate asphalt (`#54595F`), river blue (`#1B567D`), amber-gold ore (`#F0B429` / `#C47B14`), Aegis cobalt (`#2563EB`), Iron Pact crimson (`#DC2626`) |
| **Unit Facings** | Vehicles: **32** voxel facings (`hull` + `turret` + `barrel` limbs); Infantry: **8** directional facings | Stage 1: Vehicles **16** baked facings (hull + independent turret layer, expandable to 32); Infantry **8** facings |
| **Unit-to-Tile Scale** | Infantry ~0.45 tile tall; MBT ~0.95–1.15 tile long; Harvester ~1.2 tile long; Barracks 2×2; ConYard/HQ 3×3–4×4 | Infantry ~34 px tall (~0.53 tile H); Vanguard/Ironclad Tank ~88–96 px span; Harvester ~104 px span; Barracks 2×2 (`256×128` base); Command Hub 3×3 (`384×192` base) |
| **Infantry Animations** | Multi-state SHP sequences: Idle, Walk (6 frames/dir), Fire (6 frames/dir), Prone, Die | Stage 1: Idle, Walk (4 frames/dir), Fire (2 frames/dir) across 8 directions; prone/death sequences planned for Stage 7 |
| **Shadows** | Flat dark translucent ground shadows projected SE (`~35%–45%` alpha) | Grounded SE elliptical/projected shadows (`~38%` alpha) baked on base or shadow pass |
| **VFX (Explosions & Smoke)** | Bright yellow-white core expanding to fiery orange puffs, fading to dark charcoal smoke & lasting scorch craters | 16-frame 2D RGBA explosion atlas (bright core -> orange fireballs -> black billowing smoke), ground shockwave ring, persistent crater decals |
| **Battlefield Composition** | High silhouette contrast against muted terrain; readable army clusters from zoom-out | Low-frequency, muted sunlit terrain so bright cobalt/crimson units, gold ore, and fiery combat blasts pop instantly |
| **Interface Layout** | Right-side metallic military sidebar (minimap/radar at top, credits bar, vertical power meter, 4 category tabs `Q/W/E/R`, 2-column icon grid) | Android-adapted classic **right-side collapsible overlay sidebar** (44×44 dp min touch targets, persistent expand/collapse handle so map expands when hidden; English LTR & Arabic RTL mirror support) |

### Forbidden Visuals (Contract Compliance)
- No real-time 3D battlefield, tanks, buildings, or infantry during gameplay.
- No flat untextured polygons, boxes, cylinders, or circles as final visual entities.
- No replacing sprites with abstract UI icons or colored grid cells.
- Offline 3D/voxel models may exist **only** as source inputs to the 2D sprite-baking pipeline.

---

## 2. 20-System Gameplay Behavior Comparison

| # | System | Original Red Alert 2 Behavior | RED ALERT REBORN Intended Behavior | Stage | Technical Differences / Notes |
| :- | :--- | :--- | :--- | :-: | :--- |
| 1 | **Main Menu & Navigation** | Full-screen dark military menu: Single Player, Campaign, Skirmish, Load, Options, Exit | Classic military metallic menu with Campaign, Skirmish, Load Game, Options (Language/Audio/Sim Hz), Exit | 12 | Touch-friendly sizing (`>= 44 dp`); Arabic RTL mirror support |
| 2 | **Campaign & Skirmish** | Two-faction story campaigns, mission briefings, objectives, scripted triggers; configurable skirmish | Aegis Alliance vs Iron Pact campaigns + configurable Skirmish (map, opponents, AI difficulty, credits, victory rules) | 11 | In-engine comic/briefing panels instead of large Bink video files to keep APK `<= 150 MB` |
| 3 | **Battlefield Camera** | Smooth edge/drag scrolling, fixed zoom | Smooth 2-finger pan, pinch-to-zoom (`0.45x`–`1.65x`), keyboard pan, minimap jump, map-edge clamping | 2 | Zoom added for smartphone screen clarity |
| 4 | **Terrain & Maps** | Temperate/urban/snow/desert biomes, cliffs, ramps, rivers, bridges, ore/gems, coastal water | 2:1 dimetric terrain atlas with cliffs, ramps, rivers, destructible bridges, ore fields, coastal navigable water | 1–2 | Uses `128×64` HD tiles instead of `60×30` for high-DPI mobile displays |
| 5 | **Buildings & Construction** | ConYard anchor, build radius, footprint checks, scaffolding rise animation, damage states, repair/sell | Identical core rules: anchor radius, footprint collision, build animation, damaged/fire states, wrench repair, sell refund | 4 | Grid overlay preview tailored for touch drag-placement confirmation |
| 6 | **Infantry & Vehicles** | Distinct classes (troopers, AT, engineers, tanks, artillery, AA, harvesters); tanks crush infantry | Same taxonomy and rock-paper-scissors armor/warhead matrix (`Verses`), plus directional sprite animations & recoil | 1, 3, 7 | Infantry-crushing and prone stance scheduled in Stages 3 & 7 |
| 7 | **Movement & Pathfinding** | Isometric grid pathing with obstacle avoidance & facing turn speeds | `AStarGrid2D` (`CELL_SHAPE_ISOMETRIC_DOWN`) + `SpatialHash2D` separation + group flow-field upgrade for large squads | 2–3 | Flow fields reduce CPU spikes on Android vs N separate A* searches |
| 8 | **Production Sidebar** | Right-hand fixed sidebar with 4 tabs (Structures, Defense, Infantry, Vehicles/Navy), queues, progress sweeps | Right-side **collapsible** overlay sidebar matching classic 4-tab layout, queues, progress radial/bar, pause-on-no-funds, repair/sell | 6, 12 | Collapsible drawer preserves battlefield area on narrow phone screens |
| 9 | **Economy & Ore** | Ore/gems grow on map; miners harvest automatically, dock at refinery, trigger progressive credit drain | Identical loop: ore fields, depletion, auto-harvest, multiple refineries, progressive per-tick deduction, pause/resume on low funds, refunds | 5 | Authoritative single economy ledger prevents free-unit/duplicate-deduction bugs |
| 10 | **Power System** | Green/yellow/red vertical power bar; low power slows production & powers down radar & active defenses | Identical power balance ledger (`produced - drained`); low power slows build rate and disables powered radar/defenses | 5 | Clear icon + audio cue for mobile readability |
| 11 | **Building Placement** | Green/red cell footprint preview; must be within build radius on flat walkable ground | Exact same footprint validity shading, terrain check, collision check, proximity check + touch confirm button | 4 | Explicit confirm/cancel buttons prevent accidental mobile mis-taps |
| 12 | **Unit Selection & Orders** | Left-click/drag box, right-click context move/attack, double-click type, attack-move, guard, stop, deploy, control groups | Tap, drag-box (with `Select/Pan` toggle for one-hand use), double-tap same type, group move, attack-move, guard, stop, deploy, rally points | 3 | Touch-mode toggle resolves pan vs marquee conflict (KI-007) |
| 13 | **Combat Mechanics** | Weapon -> Projectile -> Warhead (`Verses` % vs armor), range, ROF, turret tracking, splash, veterancy | Exact same data-driven pipeline (`weapons.json` + warheads), splash radius, falloff, line-of-sight, armor matrix, veterancy | 7 | Already partially active in Stage 1 prototype; expanded in Stage 7 |
| 14 | **Explosions & VFX** | Multi-frame fireballs, shockwaves, scorch craters, drifting smoke, damaged building fires | Baked 16-frame explosion sprite atlas, pooled smoke/sparks/muzzle flashes, shockwave ring, persistent crater decals | 1, 7 | Pooled arrays avoid GC/allocation spikes on mobile |
| 15 | **Fog of War & Radar** | Black shroud (unexplored), dim fog (explored), live vision radius; Radar Dome powers minimap | Same 3-state shroud/fog/visible grid driven by low-res `R8` texture shader; powered Radar unlocks full minimap | 9 | Shader blend cuts CPU cost vs per-tile redraws |
| 16 | **Minimap** | Interactive radar screen inside top of sidebar showing terrain, units, buildings, pings, camera box | Interactive top-sidebar minimap with tap-to-jump camera, faction dots, radar static/offline state when unpowered | 9, 12 | Touch-friendly padded border for accurate thumb navigation |
| 17 | **AI Opponents** | Builds bases, harvests ore, manages power, defends, scouts, sends coordinated attack taskforces | Modular strategic AI (economy, base layout, power safety, counter-production, defense, scouting, multi-prong squads, naval) | 8, 10 | Difficulty scales intelligence/decision cadence, not unfair stat cheats |
| 18 | **Naval Warfare** | Coastal maps, Shipyards, gunboats/destroyers/carriers/subs, naval combat & shoreline bombardment | Mandatory full naval layer: navigable water pathing, Shipyards, surface/sub ships, coastal defenses, naval AI, water wakes | 10 | Separate A* navigation layer for water cells |
| 19 | **Victory & Defeat** | Eliminate all enemy structures (or configured conditions); mission objectives in campaign | Match lifecycle: Start, Pause, Resume, Restart, Surrender, Victory, Defeat, Match Stats, Campaign progression | 11, 13 | Supports configurable skirmish win rules |
| 20 | **Save / Load** | Exact simulation state snapshot in local save slots | Exact snapshot of tick, credits, buildings, queues, units, fog, camera, AI state; graceful corrupt-file error handling | 13 | Stored under `user://saves/` with schema version & checksum validation |

---

## 3. Original Stage 1 Asset Inventory (Vertical Slice)

| Asset ID | Category | Atlas / File | Dimensions & Frames | Status |
| :--- | :--- | :--- | :--- | :--- |
| `terrain_temperate_12` | Biome Terrain (12 tiles) | `assets/sprites/terrain_atlas.png` | 12 × `128×64` dimetric tiles (`512×256` atlas) | Produced & Baked (Stage 1) |
| `ore_patch_golden` | Resource Overlay | `assets/sprites/ore_atlas.png` | 3 density stages (`128×96` frames, `512×128` atlas) | Produced & Baked (Stage 1) |
| `building_aegis_command_hub` | Building (3×3) | `assets/sprites/buildings_atlas.png` | `384×320` baked 2D dimetric sprite + radar sweep | Produced & Baked (Stage 1) |
| `building_aegis_barracks` | Building (2×2) | `assets/sprites/buildings_atlas.png` | `256×224` baked 2D dimetric sprite | Produced & Baked (Stage 1) |
| `building_aegis_power_core` | Building (2×2) | `assets/sprites/buildings_atlas.png` | `256×224` baked 2D dimetric sprite (in-scene match) | Produced & Baked (Stage 1) |
| `building_iron_outpost_hq` | Building (3×3) | `assets/sprites/buildings_atlas.png` | `384×320` baked 2D dimetric sprite (in-scene match) | Produced & Baked (Stage 1) |
| `building_iron_depot` | Building (2×2) | `assets/sprites/buildings_atlas.png` | `256×224` baked 2D dimetric sprite (in-scene match) | Produced & Baked (Stage 1) |
| `unit_vanguard_tank` | Vehicle (Aegis MBT) | `assets/sprites/vanguard_tank_atlas.png` | 16-dir hull + 16-dir turret (`96×96` cells, `1024×512` atlas) | Produced & Baked (Stage 1) |
| `unit_ironclad_tank` | Vehicle (Iron Pact Heavy) | `assets/sprites/ironclad_tank_atlas.png` | 16-dir hull + 16-dir turret (`104×104` cells, `1024×512` atlas) | Produced & Baked (Stage 1) |
| `unit_aegis_harvester` | Vehicle (Ore Harvester) | `assets/sprites/harvester_atlas.png` | 16-dir empty + 16-dir ore-loaded (`104×104` cells, `1024×512` atlas) | Produced & Baked (Stage 1) |
| `unit_aegis_striker` | Infantry (Aegis) | `assets/sprites/infantry_atlas.png` | 8 dir × 4 states (idle/walkA/walkB/fire) (`48×64` cells) | Produced & Baked (Stage 1) |
| `unit_iron_conscript` | Infantry (Iron Pact) | `assets/sprites/infantry_atlas.png` | 8 dir × 4 states (idle/walkA/walkB/fire) (`48×64` cells) | Produced & Baked (Stage 1) |
| `vfx_explosion_main` | VFX Atlas | `assets/sprites/explosion_atlas.png` | 16 animated frames (`128×128` cells, `512×512` atlas) | Produced & Baked (Stage 1) |

*Future Stages (12+ planned original asset groups):* Advanced Power Plant, Ore Refinery + dock animations, War Factory, Radar Dome, Repair Facility, Tech Center, Naval Shipyard, Defensive Turrets/Walls, Artillery, Anti-Air, Engineer, Support Vehicles, Coastal/Naval Vessels, Snow/Desert/Urban biomes, Water/Bridge animated tiles, Smoke/Fire loops, Original SFX/Voice/Music packs, HUD Metallic Nine-Patch frames & Icons.

---

## 4. Planned Interface Comparison vs Classic RA2

| Area | Classic RA2 (Desktop 4:3) | RED ALERT REBORN (Android Landscape 16:9–20:9) | Reason for Adaptation |
| :--- | :--- | :--- | :--- |
| **Sidebar Placement** | Always-visible right column (~168 px wide on 800×600) | Right-side **collapsible overlay** sidebar with persistent grab/tab handle | Preserves exact RA2 identity while letting narrow phones reclaim 100% map view during combat |
| **Minimap** | Top of sidebar, radar-gated | Top of sidebar, radar-gated; compact quick-minimap corner when sidebar is collapsed | Keeps battlefield navigation instant at all times |
| **Power Meter** | Vertical segmented green/yellow/red bar along left edge of sidebar | Vertical segmented green/yellow/red bar along sidebar edge | Direct visual match to classic RA2 silhouette |
| **Production Tabs** | 4 iconic tabs (`Structures`, `Defense`, `Infantry`, `Vehicles/Navy`) | Same 4 tabs (plus Navy filter within Vehicles or 5th icon when Shipyard built) | Familiar muscle memory with `>= 44 dp` touch hitboxes |
| **Controls** | Mouse left/right click + hotkeys | Tap, drag-box, `Select/Pan` toggle, double-tap, 2-finger pan, pinch-zoom, compact order strip | Eliminates mouse-only assumptions on touchscreens |
| **Localization** | Fixed LTR (multiple language builds) | Live English (`LTR`) / Arabic (`RTL`) toggle; world canvas stays strictly LTR | Full Arabic RTL requirement without breaking isometric math |

---

## 5. Key Technical Differences & Honest Limitations

1. **Sprite Baking Instead of Runtime Voxels (`.vxl`)**: Godot GLES3 mobile builds benefit massively from pre-baked 2D RGBA sprite atlases (`ETC2/ASTC` VRAM compression, minimal draw calls, zero per-pixel software rasterization cost). Stage 1 uses **16 vehicle facings** (upgradeable to 32 if memory/APK budget permits after device profiling).
2. **Offline Baking Pipeline Tooling in Container**: Blender and Godot 4.8 are unavailable in this container. Therefore, Stage 1 builds a self-contained **Python 3 stdlib + ImageMagick offline dimetric baker** (`RED_ALERT_REBORN/tools/bake_isometric_assets.py`) that performs voxel-to-dimetric 16-direction rendering (mirroring Westwood's VXL normal-lit software rasterizer!), alpha chroma-key cleanup, bottom-center anchor alignment, contact-shadow baking, and power-of-two atlas packing — zero external pip dependencies required.
3. **Terrain Rendering Optimization**: Classic RA2 pre-blitted static terrain cells into a viewport buffer. Stage 1 upgrades `IsometricRenderer` from drawing every polygon unculled each frame to **viewport-culled `draw_texture_rect_region` atlas sampling** with pre-computed tile layout data (ready for Stage 2 chunk/TileMapLayer baking).
4. **Live In-Engine Screenshots**: Because Godot 4.8 is not installed in this container, visual verification inside this environment uses offline pipeline composite renders of the exact baked atlases arranged on the `128×64` dimetric map. True in-engine Godot runtime screenshots and real Android device profiling remain mandatory external verification gates before approving Stage 2.
