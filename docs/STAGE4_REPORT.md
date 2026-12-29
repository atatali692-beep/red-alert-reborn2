# Stage 4 Completion Report — Economy, Harvester Loop, Power, Base Construction & Production Sidebar

**Date:** 2026-12-29  
**Engine Target:** Godot Engine **4.8 Stable** (`gl_compatibility` / OpenGL ES 3.0)  
**Target Platform:** Android 9+ (API 28+), ARM64 (`arm64-v8a`)  
**Current Gate:** **STOPPED awaiting explicit Project Owner approval before Stage 5.**

## 1. Scope Implemented

All Stage 1, Stage 2, and Stage 3 deliverables, maps, sprite atlases, tests, and build configs were preserved intact (`project.godot`, `export_presets.cfg`, `.github/workflows/godot-android-ci.yml`, `RED_ALERT_REBORN/README.md`, `run_stage1_tests.gd`, `run_stage2_tests.gd`, `run_stage3_tests.gd`).

### A. Economy & Production Data Configs
- `RED_ALERT_REBORN/data/buildings/buildings.json`: enriched all existing building definitions with `short_name`, `cost`, `build_time`, `buildable`, `is_refinery`, `produces`, and `prerequisite`. Added two player-buildable structures:
  - `aegis_refinery` (`3×2`, `$2000`, `9.5s`, `-30` power, `is_refinery: true`, spawns free `aegis_harvester`, requires `aegis_power_core`, warm amber `role_tint` reusing verified `hq_aegis` atlas region until dedicated Stage 5+ art is baked).
  - `aegis_war_factory` (`3×2`, `$2000`, `11.0s`, `-25` power, `produces: "vehicle"`, requires `aegis_refinery`, cool steel `role_tint` reusing verified `barracks_aegis` atlas region until dedicated art is baked).
- `RED_ALERT_REBORN/data/units/units.json`: enriched all units with `short_name`, `buildable`, `prerequisite`, and `is_harvester` fields (zero hardcoded stats in GDScript).

### B. Resource & Automated Harvester Loop (`scripts/core/resource_manager.gd`)
- **Per-Faction Credit Ledgers:** synchronized with `GameManager.credits` for full Stage 1–3 compatibility.
- **Automated Ore Harvester State Machine:** `seeking_ore -> harvesting -> returning -> unloading` (plus `idle` and `manual_override` so explicit player move orders are always respected until arrival).
  - Depletes real `world.ore_amount` (`HARVEST_RATE = 140/s`, `MAX_CARGO = 500`), transitioning exhausted cells cleanly to `DIRT` via `WorldManager.set_ore_amount()`.
  - Returns to the nearest alive friendly Refinery (falling back to HQ on legacy maps without a placed refinery).
  - Unloads cargo (`UNLOAD_RATE = 350/s`), awarding credits and updating a rolling 60-second **income-per-minute** window.
- **Slow Ore Regrowth:** regenerates partially depleted ore fields every `12.0s` up to `75%` of baseline (capped at `680`), keeping long skirmishes viable without soft-locks.

### C. Base Structures, Power, Repair, Sell & Build Radius (`scripts/buildings/building_manager.gd`)
- **Build-Radius Placement Validation:** `can_place_structure()` enforces flat walkable terrain (`world.can_place_building()`) **and** proximity to an alive friendly structure's `build_radius`.
- **Low-Power Penalty:** `get_production_speed_mult()` returns `0.5` when drained power exceeds produced power (`low_power == true`).
- **Repair Ticks:** `toggle_repair()` + `step_repairs()` restore HP (`48 HP/s`, halved under low power) while draining proportional credits, stopping automatically at max HP.
- **Sell Refunds:** `sell_building()` refunds `50% × hp_ratio`, frees the footprint in `WorldManager`, and emits `building_sold`.
- **Producer & Rally Support:** `has_building_type()`, `find_producer_building()`, `get_nearest_refinery()`, `get_spawn_cell_near()`, and `set_rally_point()`.

### D. Production Queues & Placement Flow (`scripts/core/production_manager.gd`)
- Classic RA2-style per-faction queues across **`building`**, **`infantry`**, and **`vehicle`** tabs (`MAX_QUEUE_LEN = 6`, single active structure build at a time).
- Prerequisite checks via `BuildingManager.has_building_type()`.
- Real-time proportional credit drain with clean **shortfall stall** (`stalled == true` at `0` credits) and **cancel refunds** (`cancel_item()`).
- Completed buildings enter `ready_to_place` state; placing them via `place_ready_building()` validates build radius + footprint and immediately grants the free `aegis_harvester` for `aegis_refinery`.
- Completed units spawn adjacent to their producer building (`Barracks` / `War Factory`) and automatically move to its `rally_point`.

### E. Renderer, Selection, Sidebar HUD & Input Wiring
- `simulation_manager.gd`: optional trailing `p_resources` and `p_production` args (100% backward compatible with Stage 1–3 tests); ticks harvesters, repairs, and production inside `run_single_tick()`.
- `selection_manager.gd`: building placement ghost mode (`arm_building_placement`, `update_placement_hover`, `cancel_placement`), tap-to-place validation, friendly producer rally-point setting on ground tap, plus `command_repair_building()` and `command_sell_building()`.
- `isometric_renderer.gd`: isometric **`build_grid_ok` / `build_grid_bad` placement ghost** + cyan build-radius ellipse during placement, **amber harvester cargo bar**, **pulsing repair cross** on damaged buildings being repaired, selected producer **rally line**, and subtle role tint/labels for `Refinery`/`Factory`.
- `hud_controller.gd`: collapsible RA2-style right-edge **Production Sidebar** (`Build` toggle, `Bld` / `Inf` / `Veh` tabs, `>= 44px` touch buttons, `%` progress / `(No Cr)` stall / `[PLACE]` ready states, `Cancel`), contextual **`Repair`** and **`Sell`** buttons when a friendly building is selected, plus rolling **`(+N/m)`** income rate and **`LOW!`** power indicator in the top strip.
- `main.gd`: wires `ResourceManager` and `ProductionManager`, tracks placement hover on mouse/touch drag, cancels placement with `Escape`, and resets economy/production cleanly on map cycle/restart.

## 2. Files Created & Modified

**Created:**
- `RED_ALERT_REBORN/scripts/core/resource_manager.gd`
- `RED_ALERT_REBORN/scripts/core/production_manager.gd`
- `RED_ALERT_REBORN/tests/run_stage4_tests.gd`
- `RED_ALERT_REBORN/tools/render_stage4_preview.py`
- `docs/preview_stage4_economy.png` (**offline pipeline composite preview — NOT a live Godot screenshot**)
- `docs/STAGE4_REPORT.md`

**Modified:**
- `RED_ALERT_REBORN/data/buildings/buildings.json`
- `RED_ALERT_REBORN/data/units/units.json`
- `RED_ALERT_REBORN/scripts/buildings/building_manager.gd`
- `RED_ALERT_REBORN/scripts/core/simulation_manager.gd`
- `RED_ALERT_REBORN/scripts/core/selection_manager.gd`
- `RED_ALERT_REBORN/scripts/world/isometric_renderer.gd`
- `RED_ALERT_REBORN/scripts/interface/hud_controller.gd`
- `RED_ALERT_REBORN/scripts/core/main.gd`
- `docs/PROJECT_STATUS.md`
- `docs/TEST_REPORT.md`

## 3. Verification Honesty Matrix

| Item | Status | Notes |
| :--- | :--- | :--- |
| Asset manifest & SHA-256 (`validate_assets.py`) | **TESTED (PASS)** | Exit `0`; 9 assets, 3.46 MB disk, 14.25 MB raw VRAM, ~1.78 MB est. ETC2/ASTC |
| Static JSON & GDScript audit | **TESTED (PASS)** | 10 JSON files, 25 `.gd` files, 0 parse/syntax errors, 0 bare autoloads, 0 missing `res://`, balanced brackets, all lines `<= 100` chars |
| Offline Stage 4 economy composite | **INSPECTED** | `docs/preview_stage4_economy.png` generated & visually inspected (pipeline composite only) |
| Web dossier build & type check | **TESTED (PASS)** | `compile_applet` + `lint_applet` |
| Godot 4.8 headless import & `run_stage1/2/3/4_tests.gd` | **NOT YET VERIFIED** | Godot 4.8 CLI is absent in this container |
| `gdlint` CLI | **NOT YET VERIFIED** | `gdlint` is absent in this container (mirrored via Python static audit) |
| Live in-engine Godot screenshots & profiler | **NOT YET VERIFIED** | No display/Godot runtime in this container |
| Android ARM64 debug APK export & device testing | **NOT YET VERIFIED** | JDK, Gradle, Android SDK, and `adb` are absent in this container |

## 4. Remaining Limitations & Deferred Items (Stage 5+)

- **Dedicated Art for New Structures:** `aegis_refinery` and `aegis_war_factory` currently reuse verified `hq_aegis` / `barracks_aegis` atlas regions with distinct role tints and labels so zero broken textures exist; dedicated baked RGBA sprites should replace them in the next art pass.
- **Enemy AI Economy & Base Building:** `AIManager` still sends its Stage 1 probe wave; full AI harvesting, building placement, and production waves are deferred to Stage 5+.
- **Defensive Structures & Tech Tree Expansion:** turrets, walls, radar dome, and faction-specific superweapons/tech tiers remain deferred.
- **Fog of War / Shroud, Audio/SFX, Localization (EN/AR RTL), and Save/Load:** deferred to subsequent roadmap stages.

**No git commit, push, or deployment has been performed.** Awaiting explicit Project Owner approval to proceed to Stage 5.
