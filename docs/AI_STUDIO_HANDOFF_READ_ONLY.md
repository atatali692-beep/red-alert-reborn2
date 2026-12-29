# RED ALERT REBORN — Complete Read-Only AI Studio Project Handoff Document

> **DOCUMENT CLASSIFICATION: READ-ONLY REFERENCE**  
> **Do not treat this file as an instruction to start coding, refactor architecture, or modify existing systems.**  
> **Document Created:** `2026-12-29`  
> **Repository State Described:** Post-**Stage 5** implementation (Stages 0–5 completed/documented; Stages 1–5 **locally static-verified**, **awaiting Godot 4.8 runtime verification, APK build & real-device profiling**, and **STOPPED awaiting explicit Project Owner approval before Stage 6**).  
> **Target Repository:** `RED_ALERT_REBORN/` inside workspace root `/` (originating from GitHub repo `atatali692-beep/red-alert-reborn`, `main` branch; `.git` directory is **not** present in this container).  
> **Web Dossier Sibling:** Root `/` also contains a React + Vite + TypeScript technical research dossier (`src/`, `index.html`, `package.json`) that builds/lints independently and is separate from the Godot 4.8 game project in `RED_ALERT_REBORN/`.

---

## Table of Contents

1. [Executive Summary & Exact Current State](#1-executive-summary--exact-current-state)
2. [Complete Game Vision & Legal Boundaries](#2-complete-game-vision--legal-boundaries)
3. [Technical Architecture (Implemented vs Planned)](#3-technical-architecture-implemented-vs-planned)
4. [Complete Repository Inventory & Data Catalogs](#4-complete-repository-inventory--data-catalogs)
5. [Complete Stage-by-Stage History & Roadmap (Stage 0 – Stage 14)](#5-complete-stage-by-stage-history--roadmap-stage-0--stage-14)
6. [Missing / Discrepancy Report on the Original Master Roadmap](#6-missing--discrepancy-report-on-the-original-master-roadmap)
7. [Critical Established Decisions, ADRs & Non-Negotiable Rules](#7-critical-established-decisions-adrs--non-negotiable-rules)
8. [Current Verification Status & Known Issues](#8-current-verification-status--known-issues)
9. [Android Build, CI Pipeline & Tooling Configuration](#9-android-build-ci-pipeline--tooling-configuration)
10. [Mandatory Instructions for the New AI Studio Instance](#10-mandatory-instructions-for-the-new-ai-studio-instance)

---

## 1. Executive Summary & Exact Current State

**RED ALERT REBORN** is an Android-first, offline single-player, classic **2D isometric/dimetric real-time strategy (RTS)** game built with **100% original intellectual property** (**Aegis Alliance** vs **Iron Pact**) in **Godot Engine 4.8 Stable** (`gl_compatibility` / OpenGL ES 3.0) using **GDScript**.

### Important State Note for Incoming AI Instance
Even if an older prompt note mentions Stage 5 as "next", **the actual repository inspected on `2026-12-29` already has Stage 5 implemented and locally static-verified** (`docs/STAGE5_REPORT.md`, `RED_ALERT_REBORN/scripts/core/fog_manager.gd`, `RED_ALERT_REBORN/tests/run_stage5_tests.gd`, `docs/preview_stage5.png`, Row 3 of `buildings_atlas.png`, `aegis_defense_turret`, upgraded `ai_manager.gd`).

| Milestone | Status in Actual Repository (`2026-12-29`) |
| :--- | :--- |
| **Stage 0** (Baseline CI + Godot 4.8 import + APK) | Historical baseline reported by Project Owner as PASS (commit `1eb2d630917ef1f30f9bb1d8c2f424aeacd0108f`, CI run `52532609505`, APK ~26.19 MB). Not directly verifiable inside container. |
| **Stage 1** (2D Isometric Art Vertical Slice + RA2 Study) | **IMPLEMENTED & LOCALLY STATIC-VERIFIED** (`docs/RA2_REFERENCE_STUDY.md`, `docs/STAGE1_VISUAL_REPORT.md`, 8 RGBA sprite atlases, `validate_assets.py` PASS). Runtime/APK unverified. |
| **Stage 2** (Core World & Isometric Rendering — 3 Maps) | **IMPLEMENTED & LOCALLY STATIC-VERIFIED** (`docs/STAGE2_REPORT.md`, `frontier_crossing`, `twin_canyons`, `delta_bastion`, `512×512` `terrain_atlas.png`, `8×8` chunk culling). Runtime/APK unverified. |
| **Stage 3** (Units, Formations, Orders & Combat Foundations) | **IMPLEMENTED & LOCALLY STATIC-VERIFIED** (`docs/STAGE3_REPORT.md`, combined-arms formations, scatter, FIFO waypoints, stances, `G1–G3`, bursts, high-ground `+12%`, `SpatialHash2D` splash, veterancy). Runtime/APK unverified. |
| **Stage 4** (Economy, Harvester Loop, Power & Production Sidebar) | **IMPLEMENTED & LOCALLY STATIC-VERIFIED** (`docs/STAGE4_REPORT.md`, `ResourceManager`, `ProductionManager`, harvester auto-loop, ore regrowth, build radius, repair/sell, collapsible right-edge sidebar). Runtime/APK unverified. |
| **Stage 5** (Dedicated Building Art, Defenses, Fog of War & Smart AI) | **IMPLEMENTED & LOCALLY STATIC-VERIFIED** (`docs/STAGE5_REPORT.md`, dedicated `refinery_aegis`, `factory_aegis`, `turret_aegis` in Row 3 of `1024×1024` `buildings_atlas.png` with **0.00 MB extra VRAM**, powered `aegis_defense_turret`, `FogManager` 3-state shroud, upgraded `AIManager` waves). **STOPPED before Stage 6 awaiting Project Owner approval.** Runtime/APK unverified. |
| **Stages 6–14** | **NOT STARTED** — locked pending explicit Project Owner approval (and Stage 6–14 roadmap clarification where repo docs are incomplete; see Section 6). |

---

## 2. Complete Game Vision & Legal Boundaries

### Core Identity
- **Title:** **RED ALERT REBORN**
- **Genre:** Classic **2D Isometric/Dimetric Real-Time Strategy (RTS)** inspired as closely as technically and legally possible by *Command & Conquer: Red Alert 2* (2000) and *Yuri's Revenge* (2001).
- **Platform:** **Android-first** (landscape, offline single-player, API 28+ / Android 9+, ARM64 `arm64-v8a`, 3 GB RAM min / 4 GB preferred).
- **Anti-Generic Mandate:** This is **not** a small prototype, simplified mobile lane battler, or geometric-shape RTS. Every final asset, combat interaction, base-building loop, economy mechanic, naval battle, and UI surface must deliver the feel and silhouette clarity of a classic 2D isometric RTS.

### Original Intellectual Property & Clean-Room Legal Rules
- **100% Original IP:** Zero EA/Westwood source code, sprites (`.shp`), voxels (`.vxl`/`.hva`), terrain tiles (`.tmp`), maps (`.map`/`.mpr`/`.yrm`), audio (`.bag`/`.idx`/`.wav`), music, string tables (`.csf`), videos (`.bik`), or trademarks are included, inspected, or extracted.
- **GPLv3 Separation (ADR-003):** OpenRA (`OpenRA/OpenRA`), Phobos (`Phobos-developers/Phobos`), and EA's 2025 GPLv3 source releases (TD, RA1, Renegade, Generals/Zero Hour — note RA2/TS were **not** released) are architectural references **only**. Zero GPLv3 code may be copied.
- **Godot Engine 4.8 Stable:** MIT License (attribution kept in `RED_ALERT_REBORN/LICENSES.md`).
- **Original Assets:** All 8 baked RGBA sprite atlases are original project works generated via the offline pipeline (`tools/bake_isometric_assets.py`) from original source plates stored in `assets/source/` (excluded from APK via `.gdignore`) and tracked with SHA-256 hashes and license metadata in `RED_ALERT_REBORN/assets/assets_manifest.json`.

### Two Original Launch Factions (`data/factions/factions.json`)
1. **Aegis Alliance (`aegis_alliance`)** — Cobalt blue (`#2563EB` / `#93C5FD` / `#1E3A8A`). Role: *Technology, precision weapons, advanced defenses, air superiority*. Strengths: precision AP cannons, fast turret tracking, efficient shields/optics.
2. **Iron Pact (`iron_pact`)** — Crimson red (`#DC2626` / `#FCA5A5` / `#7F1D1D`). Role: *Heavy armored warfare, durable hulls, heavy artillery, aggressive expansion*. Strengths: thick reactive armor, high splash damage, low-cost infantry swarms.

### Visual Identity (2:1 Dimetric Art Bible — `docs/RA2_REFERENCE_STUDY.md`)
- **Projection:** 2:1 dimetric (`128×64 px` HD base diamond tile, ~2.13× scale vs RA2's `60×30 px` for high-DPI phones).
- **Camera:** Fixed orthographic 2:1 dimetric `Camera2D` with smooth pinch-zoom (`0.45x`–`1.65x`), two-finger pan, minimap tap-to-jump, and dynamic world-edge clamping.
- **Lighting:** Fixed directional sun from **top-left / NW** (`[-0.58, -0.52, 0.63]` normalized) with cool SE shadows.
- **Palette (Temperate):** Muted olive-meadow grass (`#486234`–`#5A753F`), weathered slate asphalt roads (`#54595F`), blue river water (`#1B567D`), amber-gold ore (`#F0B429` / `#C47B14`), high-contrast cobalt (`#2563EB`) and crimson (`#DC2626`) team accents.
- **No Primitive Placeholders:** No real-time 3D battlefield, untextured polygons, boxes, cylinders, or colored grid cells as final visuals. Offline 3D/voxel models are permitted **only** as source inputs to bake 2D sprite atlases.

### Intended Full-Game Systems (20-System Target from `docs/RA2_REFERENCE_STUDY.md`)
1. **Main Menu & Navigation** — Military metallic menu: Campaign, Skirmish, Load Game, Options (Language/Audio/Sim Hz), Exit.
2. **Campaign & Skirmish** — Aegis Alliance & Iron Pact story campaigns with lightweight animated in-engine briefings (no heavy `.bik` video blobs), plus configurable skirmish (map, opponents, AI difficulty, starting credits, win rules).
3. **Battlefield Camera** — Pinch-zoom, 2-finger pan, keyboard pan, minimap jump, map-edge clamping.
4. **Terrain & Maps** — Temperate, snow, urban, and desert biomes; cliffs, ramps, rivers, destructible/repairable bridges, ore/gem fields, coastal navigable water.
5. **Buildings & Construction** — Construction Yard anchor radius, footprint checks, scaffolding rise animations, damage/fire states, wrench repair ticks, sell refunds.
6. **Infantry & Vehicles** — Troopers, AT specialists, engineers, MBTs, heavy armor, artillery, anti-air, harvesters, aircraft, support vehicles, infantry-crushing by tanks, prone/death animations.
7. **Movement & Pathfinding** — `AStarGrid2D` (`CELL_SHAPE_ISOMETRIC_DOWN`), `SpatialHash2D` local separation, group flow-field upgrade for large squads (`> 6` units).
8. **Production Sidebar** — Classic **right-side collapsible overlay sidebar** (4 tabs: Structures, Defense, Infantry, Vehicles/Navy), queues, progress sweeps, low-funds stall, cancel refunds, repair/sell, `>= 44×44 dp` touch targets.
9. **Economy & Ore** — Renewable ore & higher-value gems, automated harvesters (empty vs loaded visuals), multiple refineries, progressive credit drain during production, pause/resume on shortfall, refunds.
10. **Power System** — Vertical green/yellow/red power gauge; `low_power` slows production, disables radar/minimap, and takes powered defenses offline.
11. **Building Placement** — Green/red isometric diamond ghost preview (`build_grid_ok` / `build_grid_bad`), terrain/collision/radius checks, touch confirm/cancel flow.
12. **Unit Selection & Orders** — Tap, drag-box (with one-handed `Select | Pan` toggle resolving **KI-007**), double-tap same type, control groups, move, attack-move, scatter, guard, hold, stop, deploy, waypoint queue, rally points.
13. **Combat Mechanics** — Data-driven `Weapon -> Projectile -> Warhead (Verses %)` pipeline, splash falloff, multi-shot bursts, elevation high-ground bonus, line-of-sight, veterancy promotions.
14. **Explosions & VFX** — 16-frame explosion atlas, muzzle flashes, sparks, shockwaves, drifting smoke, damaged building fires, persistent scorch craters.
15. **Fog of War & Radar** — 3-state shroud/explored/visible grid (upgradable to `R8` texture shader), radar dome gating minimap availability/jamming.
16. **Minimap** — Interactive radar screen with terrain, faction dots, fog mask, live camera box, tap-to-jump, offline/static state when unpowered.
17. **AI Opponents** — Multi-layer strategic AI: economy keeper, base builder, power safety, threat assessor, counter-unit producer, multi-prong squads, naval AI, difficulty via decision cadence (not unfair stat cheats).
18. **Naval Warfare (MANDATORY)** — Coastal maps, Shipyards, gunboats/destroyers/carriers/submarines, shoreline bombardment, water wakes, **separate water navigation layer**.
19. **Victory & Defeat** — Match lifecycle (Start, Pause, Resume, Restart, Surrender, Victory, Defeat, Stats, Campaign progression).
20. **Save / Load** — Local offline snapshots in `user://saves/` with schema version & checksum validation covering tick, orders, credits, buildings, queues, units, fog, camera, and AI state.

---

## 3. Technical Architecture (Implemented vs Planned)

### Pinned Runtime Stack (`RED_ALERT_REBORN/project.godot` & `export_presets.cfg`)
- **Engine:** **Godot Engine `4.8-stable`** (strictly pinned; no dev/beta/RC).
- **Language:** Typed **GDScript** (`gdtoolkit==4.*` / `gdlint`, max 100 chars/line, tabs, canonical member order).
- **Renderer:** **`gl_compatibility`** (OpenGL ES 3.0) for both desktop and mobile (`renderer/rendering_method.mobile="gl_compatibility"`).
- **Texture Compression:** `textures/vram_compression/import_etc2_astc=true`, `msaa_2d=0`, `default_clear_color=Color(0.08, 0.1, 0.12, 1)`.
- **Viewport:** `1280×720`, stretch mode `canvas_items`, aspect `expand`, handheld orientation `6` (sensor landscape).
- **Touch Emulation:** `emulate_touch_from_mouse=false`, `emulate_mouse_from_touch=false`.
- **Android Export:** `package/unique_name="com.redalertreborn.rts"`, `package/name="Red Alert Reborn"`, `arm64-v8a` **only**, `use_gradle_build=false`, `min_sdk=""`, `target_sdk=""` (template defaults: `minSdk 24` supporting Android 9+ / API 28+, `targetSdk 36`), `permissions/internet=false` (100% offline), `screen/immersive_mode=true`, `export_filter="all_resources"`, `include_filter="data/*.json,data/**/*.json"`.
- **Autoloads (`project.godot`):** `DataRegistry` (`*res://scripts/core/data_registry.gd`) and `GameManager` (`*res://scripts/core/game_manager.gd`).
- **Critical Headless Compatibility Pattern (`Services`):** Bare `DataRegistry` / `GameManager` identifiers fail under `godot --headless -s` test execution. Every script **MUST** use `Services.data_registry(self)` / `Services.game_manager(self)` (or `set_dependencies()` injection) and `preload("res://scripts/core/game_manager.gd").GameState`.

### Core Manager Architecture: Implemented vs Planned

| Manager / Component | Path (if implemented) | Status | Responsibility |
| :--- | :--- | :--- | :--- |
| `Services` | `scripts/core/services.gd` | **IMPLEMENTED** | Safe runtime autoload lookup for gameplay + headless tests |
| `DataRegistry` | `scripts/core/data_registry.gd` | **IMPLEMENTED** | Loads JSON catalogs (`factions`, `weapons`, `warheads`, `units`, `buildings`, `MAP_CATALOG` maps); `compute_damage()` with `Verses` & falloff |
| `GameManager` | `scripts/core/game_manager.gd` | **IMPLEMENTED** | State machine (`ACTIVE`/`PAUSED`/`VICTORY`/`DEFEAT`), `sim_hz` (`20`/`30`/`60`), `game_speed`, faction IDs, synced `credits` |
| `SimulationManager` | `scripts/core/simulation_manager.gd` | **IMPLEMENTED** | Fixed-tick loop (`20`/`30`/`60 Hz` live switch), `SpatialHash2D` rebuild, tick timing (`Time.get_ticks_usec()`), orchestrates AI -> movement -> combat -> projectiles -> resources -> repairs -> production -> fog -> effects -> victory check |
| `SpatialHash2D` | `scripts/core/spatial_hash_2d.gd` | **IMPLEMENTED** | Cell size `3.5`, O(1) neighbor queries for targeting, separation, and splash damage |
| `WorldManager` | `scripts/world/world_manager.gd` | **IMPLEMENTED** | JSON map loader, 2:1 dimetric math (`128×64`), `GRASS`/`DIRT`/`ROAD`/`WATER`/`BRIDGE`/`CLIFF`/`RAMP`/`ORE`, `ore_amount`, auto-tile bitmasks (`shore_mask`, `road_mask`, `cliff_edge_mask`, `buildable_mask`), `8×8` chunk bounds/dirty flags, `AStarGrid2D` pathfinding, `iso_to_grid_accurate()` |
| `IsometricRenderer` | `scripts/world/isometric_renderer.gd` | **IMPLEMENTED** | Custom `_draw()` sprite-atlas renderer (zero per-unit physics/sprite nodes), `8×8` chunk frustum culling, exposed-only cliff skirts, water shimmer, shorelines, curved roads, weighted ore, depth-sorted buildings/units, order lines, rally lines, placement ghost, cargo bars, repair crosses, rank badges, `LOW PWR` badge, turret range arc, 3-state Fog shroud overlay |
| `UnitManager` | `scripts/units/unit_manager.gd` | **IMPLEMENTED** | Data-driven unit dicts, direction-aligned combined-arms formations, scatter, FIFO waypoint queue (cap 8), `guard`/`hold` stances, `guard_origin`, elevation step guard, stuck repath, veterancy (`XP_VETERAN=120`, `XP_ELITE=300`, healing, buffs) |
| `BuildingManager` | `scripts/buildings/building_manager.gd` | **IMPLEMENTED** | Footprints, `build_radius`, `power_delta` ledger, `low_power` (`0.5×` speed), repair ticks, `50% × hp_ratio` sell refund, rally points, spawn cell finder, weapon/turret fields (`sight_range`, `weapon_id`, `cooldown`, `turret_angle`) |
| `ResourceManager` | `scripts/core/resource_manager.gd` | **IMPLEMENTED** | Per-faction credit ledgers, automated harvester FSM (`seeking_ore -> harvesting -> returning -> unloading`, `manual_override`), slow ore regrowth (`12s` cycle up to `75%` / cap `680`), rolling 60s `+/m` income window |
| `ProductionManager` | `scripts/core/production_manager.gd` | **IMPLEMENTED** | Per-faction queues (`building`/`infantry`/`vehicle`, max 6), prerequisites, proportional credit drain, stall at `0` credits, cancel refunds, `ready_to_place` buildings, free `aegis_harvester` on Refinery placement |
| `CombatManager` | `scripts/combat/combat_manager.gd` | **IMPLEMENTED** | Staggered `SpatialHash2D` scans, turret tracking, multi-shot bursts, high-ground `+12%` range & damage, unarmed harvester skip, **`_step_defense_buildings()`** (powered defenses go offline under `low_power`) |
| `ProjectileManager` | `scripts/combat/projectile_manager.gd` | **IMPLEMENTED** | Pooled projectiles (`rail_bolt`, `tracer`, `shell`), `SpatialHash2D` splash damage, `Verses` armor matrix, kill XP attribution |
| `EffectManager` | `scripts/combat/effect_manager.gd` | **IMPLEMENTED** | Pooled muzzle flashes, sparks, 16-frame explosions, shockwaves, smoke, order rings, craters |
| `FogManager` | `scripts/core/fog_manager.gd` | **IMPLEMENTED** | Flat `PackedByteArray` 3-state shroud (`UNEXPLORED=0`, `EXPLORED=1`, `VISIBLE=2`), throttled `0.25s` refresh, zero per-tile nodes |
| `AIManager` | `scripts/ai/ai_manager.gd` | **IMPLEMENTED** | Stage 5 tactical AI: `22/s` passive credit drip, capped reinforcement spawning (`MAX_AI_UNITS=14`), damaged-base defense response, escalating waves (`FIRST_WAVE_DELAY=6.0s`, `WAVE_INTERVAL=18.0s`) |
| `SelectionManager` | `scripts/core/selection_manager.gd` | **IMPLEMENTED** | Tap, marquee, double-tap, `G1–G3` control groups w/ dead-unit pruning, queue mode, scatter, attack-move, building placement ghost & rally point, repair/sell commands |
| `CameraManager` | `scripts/core/camera_manager.gd` | **IMPLEMENTED** | Pan, pinch-zoom, `set_bounds_from_world()`, `get_visible_iso_rect()`, minimap focus |
| `MobileInputController` | `scripts/mobile/mobile_input_controller.gd` | **IMPLEMENTED** | Touch gesture handling, `select`/`pan` mode toggle (`KI-007`), drag-box vs two-finger pan/pinch |
| `HudController` | `scripts/interface/hud_controller.gd` | **IMPLEMENTED** | Code-built landscape HUD: top operational bar (`Cr (+N/m)`, `Pwr`, `LOW!`, `Map:`, `Grid`, `Fog*`, `Build*`, `Sim: Hz`, `Speed`, `Pause`), collapsible right-edge Production Sidebar (`Bld`/`Inf`/`Veh`, `offset_bottom=456` fitting 5 `Bld` items), bottom-right 2-row `>= 44px` command deck, Victory/Defeat banner |
| `MinimapView` | `scripts/interface/minimap_view.gd` | **IMPLEMENTED** | Terrain/elevation colors, faction dots, Fog-of-War masking (hides unspotted enemy units & unexplored enemy structures), live camera viewport box, tap/drag jump |
| `main.gd` | `scripts/core/main.gd` | **IMPLEMENTED** | Scene bootstrapper wiring all 20 managers/controllers, map cycling, keyboard shortcuts (`1–3`, `Ctrl+1–3`, `X`, `Esc`), stress wave spawner |
| **Flow-Field Pathfinding** | *(planned)* | **PLANNED** | Shared BFS/Dijkstra flow field for large squads (`> 6` units) |
| **Separate Naval Navigation & Ships** | *(planned)* | **PLANNED** | Water A* layer, Shipyards, ships, coastal combat, water wakes |
| **`R8` Shader Fog of War** | *(planned)* | **PLANNED** | Upgrade current polygon Fog overlay to single low-res `R8` texture shader if profiling warrants |
| **`AudioManager`** | *(planned)* | **PLANNED** | Pooled throttled SFX/voices, music crossfade, priority channels (original OGG/WAV) |
| **`SaveManager`** | *(planned)* | **PLANNED** | Checksummed JSON/binary snapshots in `user://saves/` |
| **`MissionManager` & Campaign** | *(planned)* | **PLANNED** | Scripted objectives, triggers, briefings, campaign progression |
| **Main Menu & Skirmish Setup UI** | *(planned)* | **PLANNED** | Full menu, map/AI/credits selector, options screen |
| **English + Arabic RTL Localization** | *(planned)* | **PLANNED** | `TranslationServer` UTF-8 CSV/PO tables, `LAYOUT_DIRECTION_RTL` UI mirroring (world stays LTR) |

---

## 4. Complete Repository Inventory & Data Catalogs

### Project Structure (27 `.gd` files, 10 `.json` files, 8 sprite `.png`s, 1 scene)
- **Scene:** `RED_ALERT_REBORN/scenes/main/main.tscn`
- **Configs:** `RED_ALERT_REBORN/project.godot`, `RED_ALERT_REBORN/export_presets.cfg`, `RED_ALERT_REBORN/icon.svg`, `RED_ALERT_REBORN/LICENSES.md`, `RED_ALERT_REBORN/README.md` (KI-009 stale API 35 note), `.github/workflows/godot-android-ci.yml`
- **Scripts (22 gameplay/system scripts):**
  - `ai/`: `ai_manager.gd`
  - `buildings/`: `building_manager.gd`
  - `combat/`: `combat_manager.gd`, `effect_manager.gd`, `projectile_manager.gd`
  - `core/`: `camera_manager.gd`, `data_registry.gd`, `fog_manager.gd`, `game_manager.gd`, `main.gd`, `production_manager.gd`, `resource_manager.gd`, `selection_manager.gd`, `services.gd`, `simulation_manager.gd`, `spatial_hash_2d.gd`
  - `interface/`: `hud_controller.gd`, `minimap_view.gd`
  - `mobile/`: `mobile_input_controller.gd`
  - `units/`: `unit_manager.gd`
  - `world/`: `isometric_renderer.gd`, `world_manager.gd`
- **Tests (5 headless GDScript suites):** `run_stage1_tests.gd`, `run_stage2_tests.gd`, `run_stage3_tests.gd`, `run_stage4_tests.gd`, `run_stage5_tests.gd`
- **Offline Tooling (`RED_ALERT_REBORN/tools/`):** `bake_isometric_assets.py`, `validate_assets.py`, `render_stage2_previews.py`, `render_stage3_preview.py`, `render_stage4_preview.py`, `render_stage5_preview.py`
- **Source Art (`RED_ALERT_REBORN/assets/source/`):** 27 files including `.gdignore` (excludes raw JPEGs from Godot import & APK).
- **Documentation (`docs/`):** `ARCHITECTURE.md`, `DECISIONS.md`, `KNOWN_ISSUES.md`, `PROJECT_STATUS.md`, `RA2_REFERENCE_STUDY.md`, `RESEARCH_REPORT.md`, `STAGE1_VISUAL_REPORT.md`, `STAGE2_REPORT.md`, `STAGE3_REPORT.md`, `STAGE4_REPORT.md`, `STAGE5_REPORT.md`, `TEST_REPORT.md`, plus 6 offline composite previews (`preview_stage1_battlefield.png`, `preview_stage2_battlefield.png`, `preview_stage2_maps.png`, `preview_stage3_combat.png`, `preview_stage4_economy.png`, `preview_stage5.png`), and this file (`AI_STUDIO_HANDOFF_READ_ONLY.md`).

### Baked Runtime Sprite Atlases (`assets/sprites/`, `atlases_meta.json` v1.3.0)
Measured directly via `validate_assets.py` (**PASS**, exit `0`): **9 registered assets | 3.82 MB disk | 14.25 MB uncompressed RGBA VRAM | ~1.78 MB est. ETC2/ASTC 4bpp**:

| Asset ID | File | Dims | Raw VRAM | Contents |
| :--- | :--- | :--- | ---: | :--- |
| `terrain_temperate_atlas` | `terrain_atlas.png` | `512×512` | 1.00 MB | Seamless grass (3), dirt (3), straight/cross/curved roads, ore ground, animated water (2), directional bridges (2), cliff top & skirts (2), shorelines (4), ramps (2), build grid ok/bad (2), crater, selection ring |
| `ore_patch_golden_atlas` | `ore_atlas.png` | `512×128` | 0.25 MB | 4 golden crystal density stages (`128×128`) |
| `stage1_buildings_atlas` | `buildings_atlas.png` | `1024×1024` | 4.00 MB | **8 dedicated structures:** Row 1: `hq_aegis`, `hq_pact`; Row 2: `barracks_aegis`, `power_aegis`, `barracks_pact`; Row 3 (Stage 5): `refinery_aegis`, `factory_aegis`, `turret_aegis` |
| `vfx_explosion_16f_atlas` | `explosion_atlas.png` | `512×512` | 1.00 MB | 16-frame fiery explosion & billowing smoke (`128×128`) |
| `unit_vanguard_tank_8dir` | `vanguard_tank_atlas.png` | `1024×512` | 2.00 MB | 8 compass directions (`SE,S,SW,W,NW,N,NE,E`), `256×256` |
| `unit_ironclad_tank_8dir` | `ironclad_tank_atlas.png` | `1024×512` | 2.00 MB | 8 compass directions, `256×256` |
| `unit_harvester_8dir` | `harvester_atlas.png` | `1024×512` | 2.00 MB | 8 compass directions (ore-loaded visual), `256×256` |
| `unit_infantry_8dir_2state` | `infantry_atlas.png` | `1024×512` | 2.00 MB | `infantry_aegis` & `infantry_pact` × 8 dirs × idle/fire (`128×128`) |
| `atlases_frame_metadata` | `atlases_meta.json` | JSON (6.9 KB) | — | Schema `1.3.0`, exact rects, anchors, direction orders |

### Active Data Catalogs (`RED_ALERT_REBORN/data/`)
- **Maps (`data/maps/`, all `biome: "temperate"`, `default_sim_hz: 30`):**
  - `frontier_crossing.json` — `"Frontier Crossing"`, `32×32`, 16 chunks, `starting_credits: 2500`, 16 features
  - `twin_canyons.json` — `"Twin Canyons"`, `40×40`, 25 chunks, `starting_credits: 3000`, 19 features
  - `delta_bastion.json` — `"Delta Bastion"`, `48×48`, 36 chunks, `starting_credits: 3500`, 18 features
- **Legacy Mission:** `data/missions/stage1_skirmish.json` (`32×32`, fallback if catalog empty)
- **Buildings (`data/buildings/buildings.json` — 8 entries):**
  - Player (`aegis_alliance`): `aegis_command_hub` (3×3, HQ, +120 pwr), `aegis_power_core` (2×2, $800, +150 pwr), `aegis_barracks` (2×2, $500, -30 pwr, produces `infantry`), `aegis_refinery` (3×2, $2000, -30 pwr, `is_refinery`, free `aegis_harvester`, `refinery_aegis`), `aegis_war_factory` (3×2, $2000, -25 pwr, produces `vehicle`, `factory_aegis`), `aegis_defense_turret` (1×1, $600, -20 pwr, `weapon_id: aegis_rail_turret`, `sight_range: 7.8`, `turret_aegis`).
  - Enemy (`iron_pact`): `iron_outpost_hq` (3×3, +100 pwr, `is_refinery: true`), `iron_depot` (2×2, -40 pwr, produces `vehicle`).
- **Units (`data/units/units.json` — 5 entries):** `aegis_vanguard` ($850, rail cannon), `aegis_striker` ($200, pulse rifle 2-shot burst), `aegis_harvester` ($1400, unarmed, `is_harvester`), `iron_brawler` ($950, heavy shell), `iron_conscript` ($150, assault rifle 2-shot burst).
- **Weapons & Warheads (`data/weapons/weapons.json`):** 4 warheads (`ap_precision`, `kinetic_rifle`, `heavy_he`, `auto_cannon`) and 5 weapons (`aegis_rail_cannon`, `aegis_pulse_rifle`, `pact_heavy_shell`, `pact_assault_rifle`, `aegis_rail_turret`).
- **TODO/FIXME/HACK Markers:** `0` found across `RED_ALERT_REBORN/` and `docs/`.

---

## 5. Complete Stage-by-Stage History & Roadmap (Stage 0 – Stage 14)

> **Important Honesty Note:** No standalone `MASTER_ROADMAP.md` exists inside the repository. Stages 0–5 below are reconstructed from actual stage reports and source files; Stages 6–14 reflect **only** what is explicitly documented in `docs/RA2_REFERENCE_STUDY.md` and `docs/PROJECT_STATUS.md`. Any missing roadmap detail is explicitly flagged **`[NOT IN REPO]`** rather than guessed.

| Stage | Documented Objective / Scope | Status (`2026-12-29`) | Completed | Remaining / Deferred | Dependencies | Verification / Acceptance Gate |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| **Stage 0** | Environment audit, CI pipeline, Godot 4.8 baseline import & ARM64 APK proof | **HISTORICAL BASELINE** (owner-reported) | Phase 0 container audit; GitHub Actions SDK 36/36.1.0 & `export_presets.cfg` fixes; `Services` autoload fix; owner reported CI run `52532609505` passed (APK ~26.19 MB) | Container has no `.git`/`gh` to re-verify; `validate_assets.py` not yet added to CI (`KI-012`); stale `README.md` (`KI-009`) | None | Godot 4.8 headless import + `run_stage1_tests.gd` + ARM64 debug APK |
| **Stage 1** | 2D Isometric Art Vertical Slice + Section 14 RA2 Reference Study | **IMPLEMENTED & STATIC-VERIFIED** | `docs/RA2_REFERENCE_STUDY.md` (20 systems); `bake_isometric_assets.py`; `validate_assets.py`; `assets_manifest.json`; 8 RGBA sprite atlases; `IsometricRenderer` sprite integration; `docs/STAGE1_VISUAL_REPORT.md` + `preview_stage1_battlefield.png` | Live Godot screenshots; Godot 4.8 import & `run_stage1_tests.gd` re-run; APK build; 16/32 split hull+turret (`KI-011`) | Stage 0 | Asset manifest/SHA-256 PASS (done); Godot import, live screenshots, VRAM/draw-call capture, owner sign-off |
| **Stage 2** | Core World & Isometric Rendering (multiple maps, terrain, culling, camera) | **IMPLEMENTED & STATIC-VERIFIED** | 3 JSON maps (`frontier_crossing`, `twin_canyons`, `delta_bastion`); `512×512` `terrain_atlas.png`; `DIRT`/`RAMP`/shorelines/road curves/directional bridges/cliff skirts; `8×8` chunk culling; `Grid` toggle; dynamic camera bounds; minimap frame; `run_stage2_tests.gd`; `docs/STAGE2_REPORT.md` | Destructible bridges, extra biomes (snow/urban/desert), props/doodads, flow fields, Godot runtime check, live screenshots | Stage 1 | 3-map dry-path/collision PASS (done); Godot import, `run_stage2_tests.gd`, profiler metrics |
| **Stage 3** | Units, Formations, Orders & Combat Foundations | **IMPLEMENTED & STATIC-VERIFIED** | Combined-arms formations, scatter (`X`), FIFO waypoint queue (cap 8), `guard`/`hold` stances, `G1–G3` control groups, bursts, high-ground `+12%`, `SpatialHash2D` splash, veterancy (Veteran/Elite perks & badges), tactical order lines, `run_stage3_tests.gd`, `docs/STAGE3_REPORT.md` | Infantry crush/prone/die anims, multi-frame walk cycles, split vehicle turrets (`KI-011`), Godot runtime check | Stages 1–2 | Static audit PASS (done); Godot `run_stage3_tests.gd`, live combat feel check |
| **Stage 4** | Economy, Automated Harvester Loop, Power, Base Construction & Sidebar | **IMPLEMENTED & STATIC-VERIFIED** | `ResourceManager` credits + `+/m` income + auto harvester loop + slow ore regrowth; `ProductionManager` (`Bld`/`Inf`/`Veh` queues, prerequisites, stall, cancel refund, free Refinery harvester); build-radius placement ghost; `low_power` `0.5×` speed; repair ticks; `50%` sell refund; rally lines; collapsible right sidebar; `run_stage4_tests.gd`; `docs/STAGE4_REPORT.md` | Empty-hopper harvester sprite variant; live phone-width touch testing; Godot runtime check | Stages 1–3 | Static audit PASS (done); Godot `run_stage4_tests.gd`, live placement/sidebar UX check |
| **Stage 5** | Dedicated Building Art, Base Defenses, Fog of War & Smart AI | **IMPLEMENTED & STATIC-VERIFIED** *(STOPPED awaiting approval for Stage 6)* | Row 3 dedicated sprites (`refinery_aegis`, `factory_aegis`, `turret_aegis`, **0.00 MB extra VRAM**); `aegis_defense_turret` + `aegis_rail_turret` (offline under `low_power`, cyan range arc); `FogManager` 3-state shroud (`PackedByteArray`, hides unspotted enemies, minimap mask, `Fog*` toggle); 5-slot sidebar height fix; upgraded `AIManager` (drip, cap 14, base defense, escalating waves); `run_stage5_tests.gd`; `docs/preview_stage5.png`; `docs/STAGE5_REPORT.md` | Multi-dir turret sprite rotation (currently single-angle painted sprite); live Godot screenshot of Fog polygon ordering & phone sidebar fit; Godot runtime & APK verification | Stages 1–4 | `validate_assets.py` PASS + static audit PASS (done); Godot `run_stage5_tests.gd`, live visual/device review |
| **Stage 6** | Partial doc ref: Production Sidebar expansion (`docs/RA2_REFERENCE_STUDY.md` #8 mentions "Stage 6, 12" for 4-tab sidebar; note core 3-tab sidebar was delivered early in Stage 4) | **NOT STARTED** | None beyond Stage 4–5 collapsible 3-tab sidebar | Full Stage 6 scope/spec **`[NOT IN REPO]`** — requires owner confirmation before starting (possible candidates noted across docs: Iron Pact playability/buildings, Radar Dome, 4th `Defense` tab, empty harvester sprite, CI `validate_assets.py`) | Stage 5 approval | To be defined upon owner authorization |
| **Stage 7** | Partial doc ref (`docs/RA2_REFERENCE_STUDY.md` #6, #13, #14): Expanded infantry/vehicles (prone, death, crush), combat expansion (LOS, full armor/warhead matrix), damaged building fires & VFX | **NOT STARTED** | Baseline combat/bursts/splash/veterancy already built in Stage 3; 16-frame explosion atlas in Stage 1 | Remaining Stage 7 roster & exact asset list **`[NOT IN REPO]`**; prone/death cycles, crushing, LOS, smoke/fire loops, optional split turrets (`KI-011`) | Stages 5–6 | Owner approval + combat/VFX tests + device profiling |
| **Stage 8** | Partial doc ref (`docs/RA2_REFERENCE_STUDY.md` #17, `KNOWN_ISSUES.md` KI-008): Strategic AI expansion & release keystore signing prep | **NOT STARTED** | Stage 5 AI baseline (drip, unit cap, defense trigger, waves) already implemented | Full multi-layer AI (build orders, power safety, harvester replacement, threat assessor, counter-production, multi-prong squads); release keystore secrets (`KI-008`); full Stage 8 doc **`[NOT IN REPO]`** | Stages 5–7 | AI skirmish tests + signing prep |
| **Stage 9** | Partial doc ref (`docs/RA2_REFERENCE_STUDY.md` #15, #16): Fog of War `R8` texture shader & Radar Dome gating minimap (offline static state when unpowered) | **NOT STARTED** | Flat `PackedByteArray` 3-state Fog of War + minimap masking already built in Stage 5 | `R8` texture shader upgrade (if profiling dictates), Radar Dome structure gating minimap, radar static/offline VFX; full Stage 9 doc **`[NOT IN REPO]`** | Stages 5–8 | Shader/CPU profile + radar power-off check |
| **Stage 10** | **MANDATORY Naval Warfare** (`docs/RA2_REFERENCE_STUDY.md` #17, #18): Coastal maps, Shipyards, ships/subs, shoreline bombardment, water wakes, **separate water A* navigation**, naval AI | **NOT STARTED** | Water terrain & animated shorelines exist in Stage 2 | Complete naval unit roster, Shipyards, separate water pathing grid, coastal defenses, naval AI, water wake VFX; exact unit list **`[NOT IN REPO]`** | Stages 2, 5–9 | Water pathing & naval combat tests + coastal map verification |
| **Stage 11** | Partial doc ref (`docs/RA2_REFERENCE_STUDY.md` #2, #19): Campaign & Skirmish structure (`MissionManager`, briefings, objectives, triggers, configurable skirmish) | **NOT STARTED** | 3 skirmish maps + basic victory/defeat check exist | Aegis & Iron Pact campaigns, animated in-engine briefing panels, scripted triggers, skirmish config screen; mission count/scripts **`[NOT IN REPO]`** | Stages 6–10 | End-to-end mission/objective completion tests |
| **Stage 12** | Partial doc ref (`docs/RA2_REFERENCE_STUDY.md` #1, #8, #16): Main Menu, Options (Language/Audio/Sim Hz), full 4-tab metallic RA2 sidebar polish, Arabic RTL layout mirroring | **NOT STARTED** | Functional code-built in-match HUD & collapsible sidebar built in Stages 1–5 | Main Menu scene, Options menu, metallic nine-patch frames, `AudioManager`/SFX/music/voices (note: Audio stage number is **`[NOT IN REPO]`**), full `TranslationServer` EN/AR RTL | Stages 4–11 | EN LTR + AR RTL UI tests, touch target audit (`>= 44 dp`), audio throttling |
| **Stage 13** | Partial doc ref (`docs/RA2_REFERENCE_STUDY.md` #19, #20; `STAGE2_REPORT.md`): Victory/Defeat stats, `SaveManager` (`user://saves/` exact snapshot + checksum + corrupt-file handling) | **NOT STARTED** | Basic Victory/Defeat banner & Restart button exist | Match stats screen, Surrender button, full simulation save/load serialization & corruption tests; full Stage 13 doc **`[NOT IN REPO]`** | Stages 5–12 | Save/load round-trip determinism & corrupt-file tests |
| **Stage 14** | Referenced in `PROJECT_STATUS.md` ("Release") & `RA2_REFERENCE_STUDY.md` header ("Stages 1–14") | **NOT STARTED** | None | **Full Stage 14 release checklist is `[NOT IN REPO]`** (expected: final optimization, thermal/battery/RAM sign-off, signed AAB/APK, Play Store readiness) | Stages 0–13 | Full device matrix QA + signed release build |

---

## 6. Missing / Discrepancy Report on the Original Master Roadmap

To preserve strict epistemic honesty, incoming AI instances **must** be aware of these exact documentation gaps found during the `2026-12-29` repository audit:

1. **No verbatim `MASTER_ROADMAP.md` file in repo:** Only scattered stage references exist in `docs/RA2_REFERENCE_STUDY.md`, `docs/PROJECT_STATUS.md`, and stage completion reports (`STAGE1`–`STAGE5`). Full original descriptions for **Stages 6, 7, 8, 9, 10, 11, 12, 13, and 14** — plus exact placement of **Audio/Music/SFX**, **Superweapons**, **Air Units**, **Destructible Bridges**, **Extra Biomes (Snow/Desert/Urban)**, and **Engineers/Tech Buildings** — are **not stored on disk**. Do not fabricate them silently; ask the Project Owner to confirm the exact authorized scope before beginning Stage 6.
2. **Stage Number Drift Between Reference Study & Actual Execution:** `docs/RA2_REFERENCE_STUDY.md` originally mapped Economy to Stage 5, Sidebar to Stage 6/12, and Fog/Radar to Stage 9. In practice, the Project Owner authorized Stages 2–5 sequentially so that Economy/Sidebar landed in **Stage 4** and Dedicated Building Art + Defense Turrets + Fog of War + Upgraded AI landed in **Stage 5**. Always rely on the **actual repository code** as the source of truth for what is already built.
3. **Stale `RED_ALERT_REBORN/README.md` (`KI-009`):** Line 16 still cites `API 35 target`, whereas `.github/workflows/godot-android-ci.yml` and Godot `4.8-stable` require **API 36 / `build-tools/36.1.0`**. Left intentionally untouched per Project Owner directive.
4. **Handoff Prompt Timing Discrepancy:** This handoff task's prompt template mentions "Stage 5 has been authorized and is the next development stage", whereas **the repository already contains completed Stage 5 implementation code, baked Row-3 sprites, tests, preview, and `docs/STAGE5_REPORT.md`** created immediately before this handoff request. No gameplay files were modified while creating this document.

---

## 7. Critical Established Decisions, ADRs & Non-Negotiable Rules

### Architecture Decision Records (`docs/DECISIONS.md`)
- **ADR-001 (Approved):** 100% original IP — **Aegis Alliance** vs **Iron Pact**.
- **ADR-002 (Approved):** Pin strictly to **Godot Engine 4.8 Stable** + **`gl_compatibility` (OpenGL ES 3.0)** + Android 9+ (API 28+), ARM64 (`arm64-v8a`), 3 GB RAM min / 4 GB preferred.
- **ADR-003 (Approved):** Clean-room separation from GPLv3 references (OpenRA, Phobos, EA 2025 releases).
- **ADR-004 (Approved):** Configurable live simulation tick rate (**20 / 30 / 60 Hz**) with real `Time.get_ticks_usec()` benchmarking.
- **ADR-005 (Superseded by ADR-007):** Historical Stage 1 procedural polygon plan (retained for audit history only).
- **ADR-006 (Approved):** GitHub Actions CI workflow (`.github/workflows/godot-android-ci.yml`) for headless import, tests, and debug APK export.
- **ADR-007 (Implemented):** Mandatory baked 2D dimetric RGBA sprite atlases (`assets/sprites/*.png` + `atlases_meta.json`), with raw source art kept in `assets/source/` behind `.gdignore`.

### Non-Negotiable Design & Engineering Rules
1. **Classic 2D Isometric/Dimetric Presentation** — No real-time 3D battlefield or primitive geometric shapes as final art. 3D/voxel models allowed **only** offline to bake 2D sprites.
2. **Right-Side Collapsible Production Sidebar** — Preserves classic RA2 muscle memory while maximizing battlefield space on narrow phones (`>= 44×44 dp` touch targets).
3. **Progressive Resource Deduction** — Credits drain continuously during construction/production, pause cleanly at `0` credits, and refund on cancel.
4. **Mandatory Naval Warfare** — Full game must include coastal maps, Shipyards, ships/subs, shoreline bombardment, and a **separate water navigation grid**.
5. **English Default + Complete Arabic RTL** — All future UI strings through Godot `TranslationServer`; UI switches to `LAYOUT_DIRECTION_RTL` for Arabic while the world canvas remains strictly LTR.
6. **Android-First & Offline-First** — `permissions/internet=false`, touch-first ergonomics (`Select | Pan` toggle), target budgets from `docs/ARCHITECTURE.md`:
   - Frame Rate: **60 FPS** target (30 FPS low-end fallback)
   - Active Units: **120–200** mid-range (80–120 low-end)
   - Sim Tick Budget: **<= 4 ms** (20 Hz) mid-range (**<= 8 ms** low-end)
   - Draw Calls: **<= 120** mid-range (**<= 80** low-end)
   - RAM Footprint: **<= 500 MB** mid-range (**<= 350 MB** low-end)
   - APK Size: **<= 150 MB** offline build
   - Network Requests: **0**
7. **Zero Waste Engineering** — Continuously monitor CPU, GPU, RAM, draw calls, texture memory (e.g., packing Stage 5 buildings into unused Row 3 cost **0.00 MB extra VRAM**), battery, thermal load, object pooling, frustum/chunk culling, and zero unnecessary per-frame allocations or per-unit scene nodes.
8. **Preserve Prior Stages & Enforce Stop Gates** — Never delete or overwrite working systems from earlier stages without explicit technical justification and approval; never proceed to the next stage without explicit sign-off.
9. **Strict Epistemic Honesty** — Never claim an unverified feature, Godot import, screenshot, APK, or device test passed.
10. **Git Safety** — Zero commits, pushes, deployments, or destructive operations without explicit Project Owner permission.

---

## 8. Current Verification Status & Known Issues

### Passed Locally Inside This Container (`2026-12-29`)
- `python3 RED_ALERT_REBORN/tools/bake_isometric_assets.py` — **PASS** (`24.69 s`; 8 RGBA PNG atlases, `atlases_meta.json` v1.3.0, `assets_manifest.json`)
- `python3 RED_ALERT_REBORN/tools/validate_assets.py` — **PASS** (exit `0`; 9 assets, `3.82 MB` disk, `14.25 MB` raw VRAM, `~1.78 MB` est. ETC2/ASTC 4bpp, SHA-256 + license + PNG header checks)
- `python3 RED_ALERT_REBORN/tools/render_stage2_previews.py` — **PASS** (3 maps: `0` spawn collisions, valid dry BFS paths: `17 / 30 / 36` steps)
- `python3 RED_ALERT_REBORN/tools/render_stage3_preview.py`, `render_stage4_preview.py`, `render_stage5_preview.py` — **PASS** (offline composites generated & visually inspected — **NOT** live Godot screenshots)
- Static Python audit across all **10 JSON + 27 `.gd` files** — **PASS** (`0` errors: JSON parse, bracket balance, `res://` existence, line length `<= 100`, zero bare `DataRegistry`/`GameManager`)
- Web Dossier (`compile_applet` + `lint_applet`) — **PASS** (`vite build` + `tsc --noEmit`)

### NOT YET VERIFIED (Missing Tools in Container)
Local static checks and offline previews are **NOT** equivalent to runtime verification. The following remain **unverified** for Stages 1–5 because Godot 4.8, `gdlint`, JDK, Gradle, Android SDK, `adb`, and physical Android devices are absent here:
1. **Godot 4.8 headless project import** (including updated `buildings_atlas.png` and `fog_manager.gd`)
2. **Official `gdlint` CLI validation** across all 27 `.gd` files
3. **Headless automated test execution:** `run_stage1_tests.gd`, `run_stage2_tests.gd`, `run_stage3_tests.gd`, `run_stage4_tests.gd`, and `run_stage5_tests.gd` (plus real `20 / 30 / 60 Hz` tick timings)
4. **Live in-engine Godot screenshots** (especially verifying Fog polygon layering, 5-item sidebar fit on phone aspect ratios, and HUD safe areas)
5. **Post-Stage-0 Android ARM64 debug APK export**
6. **Physical Android device testing & profiling** (FPS, draw calls, compressed ETC2/ASTC VRAM, RAM, battery, thermal load, touch ergonomics)

### Open Known Issues (`docs/KNOWN_ISSUES.md` + Stage 5 Notes)
- **KI-001 (High):** Godot 4 binary not installed in container.
- **KI-002 (High):** Android SDK, JDK, Gradle, `adb` unavailable in container.
- **KI-003 (Medium):** No `.git` remote / `gh` CLI in container.
- **KI-004 (Medium):** No retail RA2/YR archives inspected (public specs only).
- **KI-005 (Info):** Official RA2 source remains closed-source.
- **KI-006 (High):** 60 FPS target with 120–200 units unverified on hardware.
- **KI-007 (Medium):** Box selection vs single-finger drag conflict mitigated by `Select | Pan` toggle.
- **KI-008 (Medium):** Release keystore & signing secrets not configured.
- **KI-009 (Low):** `RED_ALERT_REBORN/README.md` line 16 still says `API 35 target` (untouched per directive).
- **KI-010 (High):** Live Godot screenshots & Android profiling unavailable in container.
- **KI-011 (Medium):** Vehicles currently use 8 unified painted directions (no separate 16/32-dir turret layer); infantry use 2 states (idle/fire) + walk bob; Stage 5 `turret_aegis` uses a single-angle painted sprite even though `turret_angle` and rail projectiles track dynamically.
- **KI-012 (Low):** `.github/workflows/godot-android-ci.yml` does not yet invoke `python3 RED_ALERT_REBORN/tools/validate_assets.py` or `run_stage2..5_tests.gd` (currently runs `run_stage1_tests.gd` only).

---

## 9. Android Build, CI Pipeline & Tooling Configuration

### GitHub Actions CI (`.github/workflows/godot-android-ci.yml`)
- Triggers on `push` (`main`, `develop`), `pull_request` (`main`), and `workflow_dispatch`.
- Pins `GODOT_VERSION: "4.8-stable"`, `PROJECT_DIR: "RED_ALERT_REBORN"`, `EXPORT_PRESET: "Android"`, `APK_OUTPUT: "build/android/red-alert-reborn-debug.apk"`.
- Steps: verify `project.godot` -> Python 3.11 + `gdlint` (`gdtoolkit==4.*`, **strict, no `|| true`**) -> Temurin JDK 17 -> `android-actions/setup-android@v4` -> install `platform-tools`, `platforms;android-36`, `build-tools;36.1.0`, `cmdline-tools;latest` -> verify `adb`/`apksigner` -> download/cache Godot `4.8-stable` + export templates -> generate debug keystore + `editor_settings-4.8.tres` -> `godot --headless --editor --quit` -> `run_stage1_tests.gd` -> `--export-debug "Android"` -> upload artifact (14-day retention).
- **Verified CI Root-Cause Fixes Already Applied:** Godot `4.8-stable` hard-requires SDK `36` / `build-tools/36.1.0` / `cmdline-tools/latest` and rejects non-empty `gradle_build/min_sdk` or `target_sdk` when `use_gradle_build=false`. Do **not** revert these settings.

### Local Verification Commands (for external workstation / CI)
```bash
# Asset manifest, licenses, SHA-256 & PNG headers
python3 RED_ALERT_REBORN/tools/validate_assets.py

# GDScript linting
gdlint RED_ALERT_REBORN/scripts RED_ALERT_REBORN/tests

# Godot 4.8 headless import & test suites
godot --headless --editor --quit --path RED_ALERT_REBORN
godot --headless --path RED_ALERT_REBORN -s res://tests/run_stage1_tests.gd
godot --headless --path RED_ALERT_REBORN -s res://tests/run_stage2_tests.gd
godot --headless --path RED_ALERT_REBORN -s res://tests/run_stage3_tests.gd
godot --headless --path RED_ALERT_REBORN -s res://tests/run_stage4_tests.gd
godot --headless --path RED_ALERT_REBORN -s res://tests/run_stage5_tests.gd

# Android ARM64 debug APK export
mkdir -p build/android
godot --headless --verbose --path RED_ALERT_REBORN --export-debug "Android" "$PWD/build/android/red-alert-reborn-debug.apk"
```

---

## 10. Mandatory Instructions for the New AI Studio Instance

1. **Read this entire document before taking any action.**
2. **Inspect the actual repository** (`RED_ALERT_REBORN/`, `docs/`, `.github/workflows/godot-android-ci.yml`) to confirm the documented state before editing anything.
3. **Understand the complete original game vision and roadmap** — including the 2:1 dimetric art bible, original IP factions (**Aegis Alliance** vs **Iron Pact**), mandatory naval warfare, collapsible right-side sidebar, progressive economy, and English + Arabic RTL support.
4. **Continue from the actual current development stage** — Stages 0–5 are already implemented in the repository (static-verified, pending external Godot 4.8 runtime/APK checks). **Do NOT restart from Stage 0 or re-implement Stages 1–5.**
5. **Preserve all completed stages and existing systems** — especially `project.godot`, `export_presets.cfg`, `.github/workflows/godot-android-ci.yml`, `Services` autoload helper pattern, `run_stage1`–`run_stage5_tests.gd`, baked Row-1/2/3 atlases, and `RED_ALERT_REBORN/README.md` (`KI-009`) unless explicitly asked to update them.
6. **Never replace existing architecture without explicit Project Owner approval.**
7. **Never simplify the game into a generic RTS** or substitute geometric placeholder shapes for finished art.
8. **Follow Zero Waste Engineering** — measure/guard CPU, GPU, RAM, draw calls, texture VRAM, battery, thermal load, object pooling, chunk culling, and `<= 100`-char clean typed GDScript.
9. **Complete only the currently authorized stage** (ask the Project Owner to confirm the exact scope of **Stage 6** before coding Stage 6, since no standalone verbatim Stage 6–14 roadmap file is present in this repo).
10. **Request explicit approval before moving to the next stage**, and present honest *Implemented / Tested / Not Yet Verified* status tables.
11. **Never commit, push, deploy, or perform destructive changes without explicit permission.**

---

*End of Read-Only AI Studio Project Handoff Document (`docs/AI_STUDIO_HANDOFF_READ_ONLY.md`).*
