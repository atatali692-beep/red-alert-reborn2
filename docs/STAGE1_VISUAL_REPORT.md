# Stage 1 Visual, Performance & Verification Report

**Date:** 2026-12-29  
**Stage:** Stage 1 — 2D Isometric Art Vertical Slice  
**Renderer Target:** Godot 4.8 Stable · Compatibility (`gl_compatibility` / OpenGL ES 3.0) · Android ARM64  
**Preview Artifact:** `docs/preview_stage1_battlefield.png` (**OFFLINE PIPELINE COMPOSITE PREVIEW ONLY — NOT a live Godot runtime screenshot**)

---

## 1. Status Classification (Strict Epistemic Discipline)

| Deliverable | Status | Notes |
| :--- | :--- | :--- |
| RA2 Visual & Gameplay Reference Study (`docs/RA2_REFERENCE_STUDY.md`) | **IMPLEMENTED** | All 20 systems, 2:1 dimetric art bible, asset inventory, UI comparison, legal boundaries |
| Asset Manifest (`RED_ALERT_REBORN/assets/assets_manifest.json`) | **TESTED (PASS)** | 9 registered entries with creator, license, attribution, source ref, dims, and SHA-256 |
| License / SHA-256 / PNG Validator (`RED_ALERT_REBORN/tools/validate_assets.py`) | **TESTED (PASS)** | Exit code `0`; verifies headers, hashes, license flags, cross-refs, and catches orphan PNGs |
| Offline Baking Pipeline (`RED_ALERT_REBORN/tools/bake_isometric_assets.py`) | **TESTED (PASS)** | Python 3.11 stdlib + ImageMagick `convert`; zero pip deps; ran in **22.57 s** |
| Stage 1 Baked 2D RGBA Atlases (`RED_ALERT_REBORN/assets/sprites/`) | **TESTED & INSPECTED** | All 8 RGBA PNG atlases + `atlases_meta.json` visually inspected |
| Raw Source Exclusion (`RED_ALERT_REBORN/assets/source/.gdignore`) | **IMPLEMENTED** | Prevents Godot importing ~15 MB raw JPEGs or bundling them into APKs |
| `IsometricRenderer` Sprite Integration | **IMPLEMENTED & STATIC-CHECKED** | Zero primitive polygon tanks/buildings/infantry; frustum culling enabled |
| Showcase Ore Harvester (`units.json` + `stage1_skirmish.json`) | **IMPLEMENTED & STATIC-CHECKED** | Unarmed unit (`weapon_id: ""`); safely skipped by `CombatManager` |
| Static GDScript & JSON Cross-Reference Audit | **TESTED (PASS)** | 20 `.gd` files, 5 JSON catalogs, `atlases_meta.json` — 0 errors, 0 lines > 100 chars |
| Godot 4.8 Headless Project Import | **NOT YET VERIFIED** | Godot 4.8 binary absent in this container (run locally or in GitHub Actions CI) |
| Live In-Engine Godot Screenshots | **NOT YET VERIFIED** | Cannot launch Godot window in this container |
| `tests/run_stage1_tests.gd` Execution (updated with atlas checks) | **NOT YET VERIFIED** | Requires Godot 4.8 runner |
| Android ARM64 Debug APK Export & Real-Device Profiling | **NOT YET VERIFIED** | Android SDK / JDK / device absent here; packaging config left untouched |

---

## 2. Measured Atlas Metrics & VRAM Estimates

Measured directly from disk and PNG headers via `RED_ALERT_REBORN/tools/validate_assets.py`:

| Asset ID | File | Atlas Size | Disk Size | Uncompressed RGBA VRAM | Est. ETC2/ASTC (4 bpp) | Contents |
| :--- | :--- | :--- | ---: | ---: | ---: | :--- |
| `terrain_temperate_atlas` | `terrain_atlas.png` | `512×256` | 166.4 KB | 0.50 MB | 0.06 MB | 12 × `128×64` dimetric tiles + 2 cliff walls + crater + selection ring |
| `ore_patch_golden_atlas` | `ore_atlas.png` | `512×128` | 71.5 KB | 0.25 MB | 0.03 MB | 4 golden amber crystal density stages (`128×128` cells) |
| `stage1_buildings_atlas` | `buildings_atlas.png` | `1024×1024` | 775.8 KB | 4.00 MB | 0.50 MB | Aegis Command Hub, Arc Reactor, Barracks, Iron Pact HQ, Armor Depot |
| `vfx_explosion_16f_atlas` | `explosion_atlas.png` | `512×512` | 288.9 KB | 1.00 MB | 0.13 MB | 16-frame fireball + billowing smoke animation (`128×128` cells) |
| `unit_vanguard_tank_8dir` | `vanguard_tank_atlas.png` | `1024×512` | 571.6 KB | 2.00 MB | 0.25 MB | 8 exact compass directions (`256×256` HD painted cells) |
| `unit_ironclad_tank_8dir` | `ironclad_tank_atlas.png` | `1024×512` | 587.3 KB | 2.00 MB | 0.25 MB | 8 exact compass directions (`256×256` HD painted cells) |
| `unit_harvester_8dir` | `harvester_atlas.png` | `1024×512` | 641.3 KB | 2.00 MB | 0.25 MB | 8 exact compass directions, ore-loaded (`256×256` HD painted cells) |
| `unit_infantry_8dir_2state` | `infantry_atlas.png` | `1024×512` | 330.0 KB | 2.00 MB | 0.25 MB | Striker Trooper & Pact Trooper × 8 directions × idle/fire (`128×128`) |
| `atlases_frame_metadata` | `atlases_meta.json` | JSON | 5.1 KB | — | — | Exact frame rects, anchors, direction order |
| **TOTAL (Runtime)** | **9 assets** | **8 textures** | **3.36 MB** | **13.75 MB** | **1.72 MB** | Well under 500 MB RAM / 150 MB APK targets |

*Unverified runtime metrics (require Godot Profiler / real Android hardware):* Draw calls, GPU frame time, CPU simulation time, actual ETC2/ASTC compressed memory inside Godot `.ctex` cache, asset import time in Godot 4.8, thermal/battery behavior.

---

## 3. Exact Deviations & Known Limitations

1. **Offline composite preview instead of live Godot screenshot:** Godot 4.8 is unavailable inside this container, so `docs/preview_stage1_battlefield.png` is rendered offline using the exact baked PNG atlases on Stage 1's `128×64` dimetric layout. Live in-engine screenshots remain mandatory before Stage 2 approval.
2. **8-direction unified vehicles (vs 16/32 split hull+turret):** Painted 8-direction turntable sprites (`vanguard`, `ironclad`, `harvester`) achieve vastly higher visual fidelity than primitive or blocky voxels. Expanding to 16/32-direction independent hull + turret layers is tracked under **KI-011** for evaluation in Stages 2–7.
3. **Infantry animation states:** Stage 1 delivers 8 directions × 2 states (`idle` + `fire` with muzzle flash) plus runtime walk-bobbing inside `IsometricRenderer`. Dedicated multi-frame walk, prone, and death cycles are queued for Stages 3 & 7.
4. **Harvester empty/loaded variant:** Stage 1 ships the ore-loaded 8-direction Harvester sprite sheet for visual vertical-slice validation; empty-hopper variant and automated refinery harvesting loop belong to Stage 5.
5. **Stale `RED_ALERT_REBORN/README.md` API 35 line:** Intentionally untouched per directive and tracked as **KI-009**.
6. **Git state & CI:** No `.git` directory is present in this workspace; no commits, pushes, or deployments were performed. CI validation (`godot-android-ci.yml`) does not yet call `validate_assets.py` (**KI-012**).

---

## 4. Exact Files Created / Modified

**Created:**
- `docs/RA2_REFERENCE_STUDY.md`
- `docs/STAGE1_VISUAL_REPORT.md`
- `docs/preview_stage1_battlefield.png`
- `RED_ALERT_REBORN/tools/validate_assets.py`
- `RED_ALERT_REBORN/tools/bake_isometric_assets.py`
- `RED_ALERT_REBORN/assets/source/.gdignore`
- `RED_ALERT_REBORN/assets/source/*.jpg` (23 original source plates/sheets, excluded from Godot import/APK)
- `RED_ALERT_REBORN/assets/assets_manifest.json`
- `RED_ALERT_REBORN/assets/sprites/atlases_meta.json`
- `RED_ALERT_REBORN/assets/sprites/terrain_atlas.png`
- `RED_ALERT_REBORN/assets/sprites/ore_atlas.png`
- `RED_ALERT_REBORN/assets/sprites/buildings_atlas.png`
- `RED_ALERT_REBORN/assets/sprites/explosion_atlas.png`
- `RED_ALERT_REBORN/assets/sprites/vanguard_tank_atlas.png`
- `RED_ALERT_REBORN/assets/sprites/ironclad_tank_atlas.png`
- `RED_ALERT_REBORN/assets/sprites/harvester_atlas.png`
- `RED_ALERT_REBORN/assets/sprites/infantry_atlas.png`

**Modified:**
- `RED_ALERT_REBORN/scripts/world/isometric_renderer.gd` (full baked 2D atlas rendering + viewport frustum culling)
- `RED_ALERT_REBORN/data/units/units.json` (added `aegis_harvester` catalog entry)
- `RED_ALERT_REBORN/data/missions/stage1_skirmish.json` (added showcase `aegis_harvester`)
- `RED_ALERT_REBORN/tests/run_stage1_tests.gd` (added manifest + 8-atlas existence assertions)
- `docs/DECISIONS.md` (added ADR-007 without deleting ADR-005 history)
- `docs/KNOWN_ISSUES.md` (added KI-009 through KI-012)

**Explicitly Untouched:**
- `RED_ALERT_REBORN/README.md` (kept API 35 ref tracked as KI-009)
- `RED_ALERT_REBORN/export_presets.cfg` (`use_gradle_build=false`, `min_sdk=""`, `target_sdk=""`, `arm64-v8a`)
- `RED_ALERT_REBORN/project.godot` (`gl_compatibility` / OpenGL ES 3.0)
- `.github/workflows/godot-android-ci.yml`
- No Stage 2+ gameplay systems started; no git commits or pushes performed.
