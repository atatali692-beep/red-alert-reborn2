# Project Status Tracker

**Last Updated:** 2026-12-29  
**Pinned Engine:** Godot Engine **4.8 Stable** (`gl_compatibility` / OpenGL ES 3.0)  
**Target Platform:** Android 9+ (API 28+), ARM64 (`arm64-v8a`), 3 GB RAM min / 4 GB preferred  
**Current Gate:** Stage 2 (Core World & Isometric Rendering — 3 data-driven maps, `512×512` seamless terrain/shoreline/road/bridge/ramp atlas, `8×8` chunk culling, dynamic camera bounds & minimap frame) **IMPLEMENTED & LOCALLY STATIC-VERIFIED** in `RED_ALERT_REBORN/` — **STOPPED awaiting explicit Project Owner approval before Stage 3.** Godot 4.8 import, headless test execution, live in-engine screenshots, and Android APK export/device profiling remain **NOT YET VERIFIED** in this container.

Allowed Status Values: `NOT STARTED` | `RESEARCHING` | `IN DEVELOPMENT` | `IMPLEMENTED` | `TESTING` | `VERIFIED` | `BLOCKED`

| Phase / Stage | Deliverable | Status | Notes |
| :--- | :--- | :--- | :--- |
| Phase 0 | Environment Capability & Access Audit | VERIFIED | Godot 4.8, `gdlint`, JDK, Android SDK, `.git`, `gh` absent in container |
| Phase 1–3 | RA2 Format, Systems & Open-Source Research | IMPLEMENTED | `docs/RESEARCH_REPORT.md`; approved by Project Owner |
| Section 14 | RA2 Visual & Gameplay Reference Study | IMPLEMENTED | `docs/RA2_REFERENCE_STUDY.md` (20 systems, 2:1 dimetric art bible, legal boundaries) |
| Phase 4–6 | Architecture, Android UX & Performance Plan | IMPLEMENTED | `gl_compatibility` / GLES3, `use_gradle_build=false`, 20/30/60 Hz benchmark rules |
| Phase 7 | Godot 4.8 Project Structure (`RED_ALERT_REBORN/`) | IMPLEMENTED | 21 `.gd` files, 1 scene, 10 JSON files, `project.godot`, `export_presets.cfg` |
| Stage 1 · Art Pipeline | Offline Baker, Validator & Manifest | TESTED (PASS) | `bake_isometric_assets.py` (23.00 s), `validate_assets.py` (exit `0`), `assets_manifest.json` |
| Stage 1 · Atlases | 8 Baked 2D RGBA Sprite Atlases | IMPLEMENTED | 3.46 MB disk / 14.25 MB raw VRAM / ~1.78 MB est. ETC2/ASTC (`terrain_atlas` now `512×512`) |
| Stage 1 · Input/Combat | Touch/Camera, Pathing, Combat, Sim Bench | IMPLEMENTED | Verified locally via static audit; **unverified on device** |
| Stage 1 · Visual Report | Offline Composite Preview & Report | IMPLEMENTED | `docs/STAGE1_VISUAL_REPORT.md` + `docs/preview_stage1_battlefield.png` |
| Stage 2 · Map Catalog | 3 Data-Driven JSON Playable Maps | TESTED (PASS) | `frontier_crossing` (32×32), `twin_canyons` (40×40), `delta_bastion` (48×48); 0 spawn collisions |
| Stage 2 · World & Layers | `WorldManager` Auto-Tiles, Elevation, Buildability | IMPLEMENTED | `DIRT`/`RAMP`, `ore_amount`, `shore_mask`, `road_mask`, `cliff_edge_mask`, `buildable_mask`, chunks |
| Stage 2 · Renderer | Chunked `8×8` Isometric Culling & Grid Overlay | IMPLEMENTED | Exposed cliff skirts, directional bridges, curved roads, sandy/foam shorelines, `Grid` toggle |
| Stage 2 · Camera/HUD | Dynamic Bounds, Map Switcher, Minimap Frame | IMPLEMENTED | `set_bounds_from_world()`, `Map:` button, live viewport box on minimap |
| Stage 2 · Report/Previews | Stage 2 Report + 2 Offline Previews | IMPLEMENTED | `docs/STAGE2_REPORT.md`, `preview_stage2_battlefield.png`, `preview_stage2_maps.png` |
| Stage 1–2 · Tests | `run_stage1_tests.gd` & `run_stage2_tests.gd` | BLOCKED | Static-audited locally; awaiting Godot 4.8 headless runner |
| Stage 1–2 · APK | Android Debug APK (`arm64-v8a`, API 28+) | BLOCKED | Owner reported Stage 0 baseline APK passed (run `52532609505`); Stage 1/2 APK unbuilt |
| Stage 3–14 | Units, Economy, Construction, AI, Naval, RTL, Save/Load, Release | NOT STARTED | Locked until explicit Project Owner approval |


