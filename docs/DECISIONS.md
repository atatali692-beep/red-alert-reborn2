# Architecture Decision Records (ADRs)

## ADR-001: Original IP & Two Factions (Aegis Alliance vs Iron Pact)
- **Decision:** Build 100% original IP. Launch with **Aegis Alliance** (technology, precision AP weapons, advanced defenses/aircraft) vs **Iron Pact** (heavy armor, durable hulls, splash artillery, aggressive expansion).
- **Status:** **Approved by Project Owner (2026-12-29).**

## ADR-002: Godot Engine 4.8 Stable & Compatibility Renderer (OpenGL ES 3.0)
- **Decision:** Pin strictly to **Godot Engine 4.8 Stable** (`4.8-stable`, no dev/beta/RC). Default renderer set to `gl_compatibility` (OpenGL ES 3.0) for both desktop and mobile (`renderer/rendering_method.mobile="gl_compatibility"`). Keep shaders/draw paths clean for future `Mobile` (Vulkan) evaluation.
- **Target Hardware:** Android 9+ (API 28+), ARM64 (`arm64-v8a`), 3 GB RAM minimum / 4 GB preferred.
- **Status:** **Approved by Project Owner (2026-12-29).**

## ADR-003: Clean-Room Separation from GPLv3 References
- **Decision:** OpenRA, Phobos, and EA's 2025 GPLv3 releases remain reference-only. No GPLv3 code copied.
- **Status:** **Approved.**

## ADR-004: Configurable Simulation Tick Rate (20 / 30 / 60 Hz Benchmark)
- **Decision:** Do **not** permanently lock simulation to 20 Hz without measurement. `SimulationManager` supports live runtime switching between **20 Hz**, **30 Hz**, and **60 Hz** with real `Time.get_ticks_usec()` tick profiling in the Stage 1 HUD and headless benchmark script (`tests/run_stage1_tests.gd`).
- **Status:** **Approved by Project Owner (2026-12-29).**

## ADR-005: Stage 1 Rendering Strategy (Procedural HD 2D Isometric -> Baked Atlases)
- **Decision:** Stage 1 uses crisp procedural HD 2D isometric polygon rendering inside `IsometricRenderer` so the prototype imports and runs cleanly on Godot 4.8 with zero external asset dependency errors. Stage 2+ transitions to baked directional sprite atlases compressed with ETC2/ASTC.
- **Status:** **Implemented (Stage 1).**

## ADR-006: GitHub Actions CI for Godot 4.8 Validation & ARM64 Debug APK
- **Decision:** `.github/workflows/godot-android-ci.yml` downloads official `Godot_v4.8-stable_linux.x86_64.zip` and `Godot_v4.8-stable_export_templates.tpz`, runs headless import, executes `tests/run_stage1_tests.gd`, exports `red-alert-reborn-debug.apk`, and uploads it as an artifact.
- **Status:** **Approved & Configured (Unexecuted until pushed to GitHub).**

## ADR-007: Stage 1 Baked 2D Dimetric Sprite Atlases (Supersedes ADR-005)
- **Decision:** Per the Master Project Directive, primitive procedural polygons are strictly forbidden as final visuals. `IsometricRenderer` now renders 8 baked 2D RGBA PNG sprite atlases (`terrain_atlas.png`, `ore_atlas.png`, `buildings_atlas.png`, `explosion_atlas.png`, `vanguard_tank_atlas.png`, `ironclad_tank_atlas.png`, `harvester_atlas.png`, `infantry_atlas.png`) indexed by `atlases_meta.json` with viewport frustum culling. Raw source plates sit in `assets/source/` with `.gdignore` so Godot skips importing them and excludes them from APKs.
- **Status:** **Implemented (Stage 1); pending Godot 4.8 runtime & CI import verification.**

