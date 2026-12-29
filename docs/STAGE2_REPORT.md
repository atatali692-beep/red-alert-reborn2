# Stage 2 Completion Report — Core World & Isometric Rendering

**Date:** 2026-12-29  
**Stage:** Stage 2 — Core World & Isometric Rendering  
**Renderer Target:** Godot 4.8 Stable · Compatibility (`gl_compatibility` / OpenGL ES 3.0) · Android ARM64  
**Preview Artifacts (OFFLINE PIPELINE COMPOSITES — NOT live Godot screenshots):**
- `docs/preview_stage2_battlefield.png` (`Frontier Crossing` 2:1 dimetric composite)
- `docs/preview_stage2_maps.png` (side-by-side tactical overview of all 3 playable maps)

---

## 1. Explicit Owner Questions Answered

### 1. Does Stage 2 include improvements to the battlefield map and terrain?
**Yes.** Stage 2 replaces the hardcoded Stage 1 map generator with a data-driven JSON map loader (`WorldManager.load_map_data()`), upgrades `terrain_atlas.png` from `512×256` to `512×512` (1.00 MB raw RGBA VRAM / ~0.13 MB est. ETC2/ASTC), eliminates meadow tile diamond seams, adds `DIRT` and `RAMP` terrain types, precomputes `shore_mask` / `road_mask` / `cliff_edge_mask` / `buildable_mask` layers at load time, implements `8×8` spatial chunk frustum culling inside `IsometricRenderer`, exposes a live **Grid/Buildability overlay toggle**, adds elevation-accurate picking (`iso_to_grid_accurate()`), and dynamically scales camera bounds (`CameraManager.set_bounds_from_world()`) and minimap viewport frame.

### 2. Does it include multiple playable maps or only the initial map?
**Multiple playable maps — 3 distinct maps registered in `DataRegistry.MAP_CATALOG`**, switchable live from the top-bar `Map:` button:
1. **`Frontier Crossing` (`frontier_crossing.json`, `32×32`, 16 chunks):** Upgraded symmetric river crossing separating SW Aegis base and NE Iron Pact outpost, 2 crisp single-lane directional bridges, curved/T-junction road spine, flank cliffs with ramps, dirt riverbanks, and 3 golden ore fields (111 ore cells).
2. **`Twin Canyons` (`twin_canyons.json`, `40×40`, 25 chunks):** Elevated central ore basin (`elevation=1`) accessed via 4 walkable ramps, twin cliff chokepoints (`elevation=2`), perimeter highway loop + central straight avenue, twin flank lakes with bridges, and 4 golden ore fields (124 ore cells).
3. **`Delta Bastion` (`delta_bastion.json`, `48×48`, 36 chunks):** Large river delta skirmish with 3 directional bridge crossings, sweeping highway loop + central road, elevated corner fortress cliffs with ramps, sandy embankments, and 5 golden ore fields (157 ore cells).

Offline verification confirmed **0 spawn collisions** and **valid dry base-to-base paths** on all 3 maps (17, 30, and 36 steps respectively).

### 3. Are rivers, water, bridges, cliffs, ore fields, and terrain variation included?
**Yes — all 6 are included:**
- **Rivers & Water:** Diagonal rivers (`Frontier Crossing`, `Delta Bastion`) and elliptical lakes (`Twin Canyons`) with animated 2-frame water shimmer and **4-direction sandy bank + foam shoreline overlays** (`shore_ne`, `shore_se`, `shore_sw`, `shore_nw`).
- **Bridges:** Directional concrete/steel bridge decks (`bridge_nw_se`, `bridge_ne_sw`) with raised guardrails aligned precisely to the road crossing axis.
- **Cliffs & Ramps:** Multi-tier elevated plateaus (`elevation` 0, 1, 2) with **exposed-only vertical cliff rock skirts** shaded NW→SE plus distinct **walkable ribbed earth/concrete ramp tiles** (`ramp_nw_se`, `ramp_ne_sw`).
- **Ore Fields:** Weighted golden ore cells (`ore_amount` 225–1000) driving all 4 density stages of `ore_atlas.png`.
- **Terrain Variation:** 3 seamless meadow grass variants (`grass_a`, `grass_b`, `grass_wild`), 3 dirt/bank variants (`dirt_edge`, `dirt_patch_a`, `dirt_patch_b`), deterministic per-cell `variant_seed`, straight/cross/4-corner curved asphalt roads (`road_curve_*`), craters, and selection rings.

### 4. Which map-related features are deferred to later stages?
Explicitly **deferred** (not implemented in Stage 2):
- **Destructible & repairable bridges** (engineering gameplay — later tactical/combat stage)
- **Fog of war & shroud tile texture (`R8` shader)** (Stage 6/7)
- **Deep-water naval lanes, docks, and coastal shipyards** (Stage 10 — Naval Warfare)
- **Ore harvesting, depletion, regeneration, and Refinery economy loop** (Stage 4/5; `ore_amount` layer is prepared and ready)
- **In-game building placement ghost & live construction** (Stage 4/5; `can_place_building()` & `buildable_mask` are prepared and ready)
- **Additional biomes** (snow/urban/desert palettes beyond temperate)
- **Trees, ambient props, civilian buildings, and destructible map doodads**
- **Flow-field pathfinding for massive armies (`> 6` units)** (deferred until performance profiling dictates upgrade)
- **Full Godot `TileMapLayer` / custom in-game map editor** (chunked sprite-atlas rendering currently used for optimal zero-scene-overhead GLES3 batching)
- **Save/load serialization of modified map state** (Stage 13)

---

## 2. Verification Status (Strict Epistemic Discipline)

| Check | Status | Details |
| :--- | :--- | :--- |
| Asset Baker (`bake_isometric_assets.py`) | **TESTED (PASS)** | 23.00 s; `terrain_atlas.png` upgraded to `512×512` RGBA (265.2 KB disk, 1.00 MB raw VRAM) |
| Asset Validator (`validate_assets.py`) | **TESTED (PASS)** | Exit `0`; 9 assets, 3.46 MB disk, 14.25 MB raw RGBA VRAM, ~1.78 MB est. ETC2/ASTC 4bpp |
| Offline 3-Map Simulator & Previewer (`render_stage2_previews.py`) | **TESTED (PASS)** | All 3 maps: `spawn_collisions: 0`, valid dry BFS paths (`17 / 30 / 36` steps) |
| Static GDScript & JSON Audit | **TESTED (PASS)** | 10 JSON files + 21 `.gd` files; 0 errors, 0 lines > 100 chars, 0 bare autoloads |
| Web Dossier Build & Lint | **TESTED (PASS)** | `vite build` + `tsc --noEmit` clean (root web files untouched in Stage 2) |
| Godot 4.8 Headless Import (Stage 1 & 2) | **NOT YET VERIFIED** | Godot 4.8 binary absent in this container |
| Execution of `run_stage1_tests.gd` & `run_stage2_tests.gd` | **NOT YET VERIFIED** | Requires Godot 4.8 runner |
| Live In-Engine Godot Screenshots & Profiler Metrics | **NOT YET VERIFIED** | Cannot run Godot GUI here; offline composites supplied instead |
| Post-Stage-2 Android ARM64 Debug APK & Real-Device Profiling | **NOT YET VERIFIED** | Android SDK / JDK / physical device absent here |

---

## 3. Exact Files Created / Modified

**Created:**
- `RED_ALERT_REBORN/data/maps/frontier_crossing.json`
- `RED_ALERT_REBORN/data/maps/twin_canyons.json`
- `RED_ALERT_REBORN/data/maps/delta_bastion.json`
- `RED_ALERT_REBORN/tests/run_stage2_tests.gd`
- `RED_ALERT_REBORN/tools/render_stage2_previews.py`
- `docs/preview_stage2_battlefield.png`
- `docs/preview_stage2_maps.png`
- `docs/STAGE2_REPORT.md`

**Modified:**
- `RED_ALERT_REBORN/tools/bake_isometric_assets.py` (512×512 seamless terrain + shorelines + road corners + directional bridges + ramps + overlays)
- `RED_ALERT_REBORN/assets/sprites/terrain_atlas.png` (re-baked 512×512 RGBA)
- `RED_ALERT_REBORN/assets/sprites/atlases_meta.json` (bumped to `1.2.0`)
- `RED_ALERT_REBORN/assets/assets_manifest.json` (updated dims & SHA-256)
- `RED_ALERT_REBORN/scripts/world/world_manager.gd` (JSON map loader, `DIRT`/`RAMP`, `ore_amount`, auto-tile bitmasks, `buildable_mask`, chunk bounds/dirty tracking, `iso_to_grid_accurate()`, `get_world_iso_bounds()`)
- `RED_ALERT_REBORN/scripts/world/isometric_renderer.gd` (8×8 chunk frustum culling, shoreline/road/bridge/ramp/cliff-edge auto-tiling, weighted ore stages, `show_grid_overlay` toggle)
- `RED_ALERT_REBORN/scripts/core/data_registry.gd` (`MAP_CATALOG`, `get_map_catalog()`, `load_map()`)
- `RED_ALERT_REBORN/scripts/core/camera_manager.gd` (`set_bounds_from_world()`, `get_visible_iso_rect()`)
- `RED_ALERT_REBORN/scripts/core/selection_manager.gd` (`iso_to_grid_accurate()`)
- `RED_ALERT_REBORN/scripts/interface/minimap_view.gd` (`DIRT`/`RAMP`/elevation colors + live camera viewport box)
- `RED_ALERT_REBORN/scripts/interface/hud_controller.gd` (`Map:` switcher, `Grid` overlay toggle, chunk readout)
- `RED_ALERT_REBORN/scripts/core/main.gd` (multi-map loading, dynamic camera bounds, map cycle & grid signals)
- `docs/PROJECT_STATUS.md`, `docs/TEST_REPORT.md`, `docs/KNOWN_ISSUES.md`

**Explicitly Untouched / Preserved:**
- `RED_ALERT_REBORN/project.godot` (`gl_compatibility` / GLES3)
- `RED_ALERT_REBORN/export_presets.cfg` (`use_gradle_build=false`, `min_sdk=""`, `target_sdk=""`, `arm64-v8a`)
- `.github/workflows/godot-android-ci.yml`
- `RED_ALERT_REBORN/README.md` (`API 35` stale line tracked as **KI-009**)
- No git commits, pushes, or deployments performed. No Stage 3 features started.
