# Project Status Tracker

**Last Updated:** 2026-12-29  
**Pinned Engine:** Godot Engine **4.8 Stable** (`gl_compatibility` / OpenGL ES 3.0)  
**Target Platform:** Android 9+ (API 28+), ARM64 (`arm64-v8a`), 3 GB RAM min / 4 GB preferred  
**Current Gate:** Stage 1 implemented in `RED_ALERT_REBORN/` — **BLOCKED from VERIFIED status until imported, tested, and exported via Godot 4.8 Stable / GitHub Actions CI.**

Allowed Status Values: `NOT STARTED` | `RESEARCHING` | `IN DEVELOPMENT` | `IMPLEMENTED` | `TESTING` | `VERIFIED` | `BLOCKED`

| Phase / Stage | Deliverable | Status | Notes |
| :--- | :--- | :--- | :--- |
| Phase 0 | Environment Capability & Access Audit | VERIFIED | Godot 4.8, `gdlint`, JDK, Android SDK, `gh` absent in container |
| Phase 1–3 | RA2 Format, Systems & Open-Source Research | IMPLEMENTED | Approved by Project Owner |
| Phase 4–6 | Architecture, Android UX & Performance Plan | IMPLEMENTED | Approved with 4.8 Stable + Compatibility + 20/30/60 Hz benchmark rules |
| Phase 7 | Godot 4.8 Project Structure (`RED_ALERT_REBORN/`) | IMPLEMENTED | Full modular tree, `project.godot`, `export_presets.cfg`, JSON catalogs |
| Stage 1 · World | Isometric Battlefield (`WorldManager` + `IsometricRenderer`) | IMPLEMENTED | 32×32 diamond map, water river, bridges, cliffs, ore; **unverified in Godot 4.8** |
| Stage 1 · Input | Camera Pan/Zoom + Touch Marquee/Tap/Pinch | IMPLEMENTED | `CameraManager`, `MobileInputController`, `SelectionManager`; **unverified on device** |
| Stage 1 · Base | Player Aegis Command Hub, Power Core, Barracks & Enemy Outpost | IMPLEMENTED | Footprints, power balance, health, destruction |
| Stage 1 · Units | Tanks & Infantry (Aegis Alliance vs Iron Pact) | IMPLEMENTED | Vanguard Tank, Striker Trooper, Ironclad Tank, Pact Trooper |
| Stage 1 · Pathing | `AStarGrid2D` + `SpatialHash2D` Separation | IMPLEMENTED | Avoids water, cliffs, buildings; O(1) neighbor queries |
| Stage 1 · Combat | Weapons, Pooled Projectiles, Warhead `Verses`, Explosions | IMPLEMENTED | Direct & splash damage, muzzle flash, craters, smoke, shockwaves |
| Stage 1 · Sim Bench | Live `20 / 30 / 60 Hz` Simulation Switch + Profiler HUD | IMPLEMENTED | Ready to benchmark in Godot 4.8 and on Android |
| Stage 1 · Tests | Automated Headless Suite (`tests/run_stage1_tests.gd`) | BLOCKED | Written & syntax-audited locally; awaiting Godot 4.8 runner |
| Stage 1 · APK | Android Debug APK (`arm64-v8a`, API 28+) | BLOCKED | CI workflow updated to `4.8-stable`; no APK compiled yet |
| Stage 2–8 | Full Units, Construction, Economy, AI, Campaign, Release | NOT STARTED | Locked until all Stage 1 acceptance tests pass |
