# Stage 3 Completion Report — Units, Formations, Orders & Combat Foundations

**Date:** 2026-12-29  
**Engine Target:** Godot Engine **4.8 Stable** (`gl_compatibility` / OpenGL ES 3.0)  
**Target Platform:** Android 9+ (API 28+), ARM64 (`arm64-v8a`)  
**Current Gate:** **STOPPED awaiting explicit Project Owner approval before Stage 4.**

## 1. Scope Implemented

All Stage 1 and Stage 2 deliverables, atlases, maps, tests, and build configs were preserved intact (`project.godot`, `export_presets.cfg`, `.github/workflows/godot-android-ci.yml`, `RED_ALERT_REBORN/README.md`, `run_stage1_tests.gd`, `run_stage2_tests.gd`).

### A. Data Configs
- `RED_ALERT_REBORN/data/weapons/weapons.json`: added `burst_delay` across all 4 weapons and enabled 2-round bursts on `aegis_pulse_rifle` (`burst: 2`, `burst_delay: 0.12`, `cooldown: 0.85`) and `pact_assault_rifle` (`burst: 2`, `burst_delay: 0.11`, `cooldown: 0.82`).
- `RED_ALERT_REBORN/data/units/units.json`: added `xp_value` across all 5 units (`aegis_vanguard: 100`, `aegis_striker: 35`, `iron_brawler: 120`, `iron_conscript: 30`, `aegis_harvester: 140`).

### B. Unit Formations, Orders, Stances & Veterancy (`unit_manager.gd`)
- **Direction-Aligned Combined-Arms Formations:** `issue_group_move()` ranks vehicles ahead of infantry along the vector from group centroid to destination.
- **Scatter Order:** `issue_scatter_order()` disperses selected units radially outward from their centroid to evade splash damage.
- **Waypoint Queueing:** FIFO `queued_orders` array (capped at 8 orders), auto-popped on `_on_path_complete()`.
- **Stances & Guard Anchor:** `guard` vs `hold` stance (`issue_stop_order()` enters `hold`; `issue_guard_order()` restores `guard`), plus `guard_origin` anchor.
- **Elevation & Stuck Recovery:** `world.can_step_elevation(cur_cell, next_cell)` guard and `STUCK_CHECK_INTERVAL = 1.2s` single-shot repath check.
- **Veterancy System:** `XP_VETERAN = 120`, `XP_ELITE = 300`, `unit_promoted` signal, damage multiplier (`1.0 / 1.15 / 1.35`), fire-rate multiplier (`1.0 / 0.85 / 0.72`), armor reduction (`1.0 / 0.90 / 0.80`), speed boost (`1.0 / 1.09 / 1.18`), instant heal on rank-up (`+25%`), and passive self-repair (`2.4 / 5.5 HP/s`).
- **Selection Summary:** `get_selected_summary()` reporting `total`, `vehicles`, `infantry`, `veterans`, and `elites`.

### C. Combat, Projectiles & Simulation (`combat_manager.gd`, `projectile_manager.gd`, `simulation_manager.gd`)
- **Multi-Shot Burst Firing:** `CombatManager` consumes `burst` and `burst_delay` from weapon definitions with veterancy fire-rate scaling and safe skipping for unarmed units (`aegis_harvester`).
- **Elevation High-Ground Bonus:** Firing downhill grants `+12%` effective range and `+12%` damage (`HIGH_GROUND_RANGE_MULT = 1.12`, `HIGH_GROUND_DAMAGE_MULT = 1.12`).
- **Hold Stance Compliance:** Holding units still auto-acquire and fire within range without breaking formation to chase distant enemies.
- **Zero-Waste SpatialHash2D Splash & XP Attribution:** `ProjectileManager` adds a preallocated `_splash_candidates` scratch array, queries `SpatialHash2D` instead of scanning all units (with a backward-compatible fallback when `spatial_hash == null`), applies `damage_mult`, and awards kill XP (`unit.xp_value` or `BUILDING_KILL_XP = 150`) to `owner_unit_id`.
- `SimulationManager` passes `world` to `combat.step(...)` and `spatial_hash` to `projectiles.step(...)`.

### D. Selection, Visual Indicators, HUD & Keyboard Shortcuts
- `selection_manager.gd`: Control Groups `1–3` (`assign_control_group`, `recall_control_group`, `get_control_group_count`, auto-pruning destroyed units), `command_scatter()`, `queue_mode` (`Shift` or HUD `Queue` toggle), `group_assign_mode` (`Set` toggle), and `filter_selected_by_category()`.
- `isometric_renderer.gd`: Subtle tactical order lines for **selected units only** (cyan move, amber attack-move, faint cyan queued segments, red attack line) plus crisp veterancy badges next to unit health bars (amber chevron for Veteran, gold diamond for Elite — always visible when promoted).
- `hud_controller.gd`: Two compact `>= 44px` touch rows in the bottom-right command deck (`Sel: N (V/I, *)`, `Set`, `G1–G3`, `Queue`, `Mode`, `Attack-Move`, `Scatter`, `Guard`, `Stop`, `+10 Units`).
- `main.gd`: Desktop keyboard convenience shortcuts (`1/2/3` recall, `Ctrl+1/2/3` assign, `X` scatter).

## 2. Files Created & Modified

**Created:**
- `RED_ALERT_REBORN/tests/run_stage3_tests.gd`
- `RED_ALERT_REBORN/tools/render_stage3_preview.py`
- `docs/preview_stage3_combat.png` (**offline pipeline composite preview — NOT a live Godot screenshot**)
- `docs/STAGE3_REPORT.md`

**Modified:**
- `RED_ALERT_REBORN/data/weapons/weapons.json`
- `RED_ALERT_REBORN/data/units/units.json`
- `RED_ALERT_REBORN/scripts/units/unit_manager.gd`
- `RED_ALERT_REBORN/scripts/combat/combat_manager.gd`
- `RED_ALERT_REBORN/scripts/combat/projectile_manager.gd`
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
| Static JSON & GDScript audit | **TESTED (PASS)** | 10 JSON files, 22 `.gd` files, 0 parse/syntax errors, 0 bare autoloads, 0 missing `res://`, all lines `<= 100` chars |
| Offline tactical combat composite | **INSPECTED** | `docs/preview_stage3_combat.png` verified via image viewer (pipeline composite only) |
| Web dossier build & type check | **TESTED (PASS)** | `compile_applet` + `lint_applet` |
| Godot 4.8 headless import & `run_stage1/2/3_tests.gd` | **NOT YET VERIFIED** | Godot 4.8 CLI is absent in this container |
| `gdlint` CLI | **NOT YET VERIFIED** | `gdlint` is absent in this container (mirrored via Python static audit) |
| Live in-engine Godot screenshots & profiler | **NOT YET VERIFIED** | No display/Godot runtime in this container |
| Android ARM64 debug APK export & device testing | **NOT YET VERIFIED** | JDK, Gradle, Android SDK, and `adb` are absent in this container |

## 4. Known Deferred Items (Stage 4+)

- Economy loop: automated harvester mining/dumping/credit flow, ore regrowth, refineries.
- Production sidebar & base construction placement ghost preview.
- Fog of war / shroud, radar jamming, and naval warfare.
- Smarter AI waves, build orders, and attack timing.
- Audio/SFX, localized UI/RTL support, and save/load persistence.

**No git commit, push, or deployment has been performed.** Awaiting explicit Project Owner approval to proceed to Stage 4.
