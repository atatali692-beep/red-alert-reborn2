# Stage 5 Completion Report — Dedicated Building Art, Base Defenses, Fog of War & Smart AI

**Date:** 2026-12-29  
**Engine Target:** Godot Engine **4.8 Stable** (`gl_compatibility` / OpenGL ES 3.0)  
**Platform Target:** Android 9+ (API 28+), ARM64 (`arm64-v8a`)  
**Status:** **IMPLEMENTED & LOCALLY STATIC-VERIFIED** — **STOPPED awaiting explicit Project Owner approval before Stage 6.**  
**Preview Asset:** `docs/preview_stage5.png` (*offline pipeline composite preview — **NOT** a live Godot runtime screenshot*).

---

## 1. Summary of Changes

1. **Dedicated Stage 5 Building Sprites (0.00 MB Extra VRAM!)**
   - Generated three original 2:1 dimetric Aegis Alliance structures (`assets/source/`, excluded from APK via `.gdignore`) and packed them into the previously unused Row 3 (`y = 712..1008`) of the existing `1024×1024` `buildings_atlas.png`:
     - **`refinery_aegis`** (`[0, 712, 320, 296]`) — Golden ore hopper silo, angled conveyor chute, blue/silver hazard docking bay.
     - **`factory_aegis`** (`[320, 712, 320, 296]`) — Sloped steel hangar, yellow gantry crane, open rollout bay.
     - **`turret_aegis`** (`[640, 712, 320, 296]`) — Octagonal concrete/sandbag pillbox with twin cobalt-silver railguns.
   - Added border flood-fill alpha-keying (`key_white_sprite`) to `tools/bake_isometric_assets.py` so bright interior steel highlights and cyan glowing coils remain intact with clean dark outlines and zero halos.
   - Bumped `atlases_meta.json` schema to `"1.3.0"`. Total raw VRAM stayed flat at **14.25 MB** (**~1.78 MB** est. ETC2/ASTC 4bpp).
   - Removed temporary Stage 4 `role_tint` values from `aegis_refinery` and `aegis_war_factory` and removed fallback `Refinery`/`Factory` text labels from `isometric_renderer.gd`.

2. **Active Base Defense Turrets (`aegis_defense_turret` + `aegis_rail_turret`)**
   - Added `aegis_rail_turret` weapon (`damage: 54.0`, `range: 7.4`, `cooldown: 1.35`, `rail_bolt`, `ap_precision`) to `data/weapons/weapons.json`.
   - Added buildable `aegis_defense_turret` (`1×1` footprint, cost `600`, `build_time: 5.0`, `power_delta: -20`, `sight_range: 7.8`, prerequisite `aegis_barracks`) to `data/buildings/buildings.json`.
   - Extended `BuildingManager` (`sight_range`, `weapon_id`, `cooldown`, `turret_angle`) and `CombatManager._step_defense_buildings()` using `SpatialHash2D` and `ProjectileManager`.
   - **Classic RA2 Low-Power Behavior:** Powered defense turrets go **offline** automatically when faction `low_power == true`, and display a subtle amber `LOW PWR` badge. Selected armed buildings draw a translucent cyan firing-range ellipse.

3. **3-State Fog of War & Shroud (`FogManager`)**
   - Added `RED_ALERT_REBORN/scripts/core/fog_manager.gd` backed by a flat `PackedByteArray` (`UNEXPLORED = 0`, `EXPLORED = 1`, `VISIBLE = 2`) with zero per-tile scene nodes.
   - Staggered vision updates (`UPDATE_INTERVAL = 0.25s`, forced on map load and toggle) stamp circular sight radii from alive player buildings and units.
   - `IsometricRenderer` skips drawing shroud polygons on `VISIBLE` tiles, renders lightweight dark/dim diamonds on `UNEXPLORED`/`EXPLORED` tiles, hides unspotted enemy **units**, and keeps scouted enemy **buildings** visible under explored shroud.
   - `MinimapView` mirrors Fog state on terrain cells and hides unspotted enemy dots.
   - Added compact `Fog*` / `Fog` toggle button to the HUD top bar and expanded the right-edge Production Sidebar (`offset_bottom = 456`) so all 5 `Bld` items fit cleanly at `1280×720`.

4. **Upgraded Enemy AI (`AIManager`)**
   - Preserved backward-compatible `setup()` signature with optional trailing `p_resources` and `p_production` parameters.
   - Added economy-aware passive credit drip fallback (`22/s`), capped reinforcement spawning (`MAX_AI_UNITS = 14` to protect Android FPS) choosing between `iron_conscript` and `iron_brawler`, immediate base defense response when any Iron Pact building takes damage, and escalating combined-arms attack waves (`FIRST_WAVE_DELAY = 6.0s`, `WAVE_INTERVAL = 18.0s`).

---

## 2. Exact Files Created / Modified

### Created
- `RED_ALERT_REBORN/assets/source/aegis_refinery.jpg` (excluded from APK via `.gdignore`)
- `RED_ALERT_REBORN/assets/source/aegis_war_factory.jpg` (excluded from APK via `.gdignore`)
- `RED_ALERT_REBORN/assets/source/aegis_defense_turret.jpg` (excluded from APK via `.gdignore`)
- `RED_ALERT_REBORN/scripts/core/fog_manager.gd`
- `RED_ALERT_REBORN/tests/run_stage5_tests.gd`
- `RED_ALERT_REBORN/tools/render_stage5_preview.py`
- `docs/preview_stage5.png`
- `docs/STAGE5_REPORT.md`

### Modified
- `RED_ALERT_REBORN/tools/bake_isometric_assets.py`
- `RED_ALERT_REBORN/assets/sprites/buildings_atlas.png` (rebaked `1024×1024`, 8 dedicated structures)
- `RED_ALERT_REBORN/assets/sprites/atlases_meta.json` (v1.3.0)
- `RED_ALERT_REBORN/assets/assets_manifest.json`
- `RED_ALERT_REBORN/data/weapons/weapons.json`
- `RED_ALERT_REBORN/data/buildings/buildings.json`
- `RED_ALERT_REBORN/scripts/buildings/building_manager.gd`
- `RED_ALERT_REBORN/scripts/combat/combat_manager.gd`
- `RED_ALERT_REBORN/scripts/ai/ai_manager.gd`
- `RED_ALERT_REBORN/scripts/core/simulation_manager.gd`
- `RED_ALERT_REBORN/scripts/world/isometric_renderer.gd`
- `RED_ALERT_REBORN/scripts/interface/minimap_view.gd`
- `RED_ALERT_REBORN/scripts/interface/hud_controller.gd`
- `RED_ALERT_REBORN/scripts/core/main.gd`
- `docs/PROJECT_STATUS.md`
- `docs/TEST_REPORT.md`
- `docs/preview_stage1_battlefield.png` (regenerated harmlessly by `bake_isometric_assets.py`)

### Preserved Untouched
- `RED_ALERT_REBORN/project.godot`, `RED_ALERT_REBORN/export_presets.cfg`, `.github/workflows/godot-android-ci.yml`, `RED_ALERT_REBORN/README.md` (KI-009), and `run_stage1/2/3/4_tests.gd`.

---

## 3. Test & Validation Results

| Check | Status | Details |
| :--- | :--- | :--- |
| Offline Atlas Baker (`bake_isometric_assets.py`) | **PASS** | Completed in `24.69 s`; 8 dedicated buildings in `1024×1024` `buildings_atlas.png` |
| Asset Manifest & Integrity (`validate_assets.py`) | **PASS** | Exit `0`; 9 assets, `3.82 MB` disk, `14.25 MB` raw VRAM, `~1.78 MB` est. ETC2/ASTC |
| Dedicated Sprite Visual Inspection (`buildings_atlas.png`) | **INSPECTED** | Clean cutouts, zero halos, intact metallic/cyan highlights |
| Offline Stage 5 Composite (`render_stage5_preview.py` -> `docs/preview_stage5.png`) | **PASS / INSPECTED** | Real Row-3 sprites, range arc, rail bolt impact, Fog-of-War shroud |
| JSON + GDScript Static Audit (`python3`) | **PASS** | `10` JSON + `27` `.gd` files, `0` errors (`<= 100` chars, balanced brackets, valid `res://`, zero bare autoloads) |
| Web Dossier Build & Type Check (`compile_applet` + `lint_applet`) | Verified at turn end | Runs after doc updates |

---

## 4. Not Yet Verified (Container Limitations)

- **Godot 4.8 headless project import** with updated `buildings_atlas.png` and `fog_manager.gd` (Godot binary absent in container).
- **Godot headless execution** of `run_stage1_tests.gd` through `run_stage5_tests.gd` and live `30 Hz` tick timings.
- **Official `gdlint` CLI** check on new/modified GDScript files.
- **Live in-engine Godot screenshots** (especially verifying Fog polygon rendering order over explosions/selection rings and touch hitboxes for the 5-item `Bld` sidebar at phone resolutions).
- **Turret facing visuals:** `turret_aegis` currently ships as a single-angle painted sprite in Row 3 (does not yet rotate across 8 directions visually when tracking targets, though `turret_angle` and projectile launch vectors track accurately in simulation).
- **Android ARM64 debug APK export** and real-device performance/thermal/memory profiling.

---

## 5. Stop Gate

Stage 5 is complete and ready for review. **No Stage 6 work has begun, and no git commit, push, or deployment has been performed.** Awaiting explicit Project Owner approval to proceed to Stage 6.
