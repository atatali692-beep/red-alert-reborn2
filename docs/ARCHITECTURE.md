# Red Alert Reborn — Godot 4 Architecture & Android-First Design

**Status:** PROPOSED ARCHITECTURE — Awaiting Project Owner Approval  
**Engine:** Godot 4.x (GDScript, strictly typed where performance-critical)  
**Rendering:** Optimized 2D Isometric (`Mobile` Vulkan primary vs `Compatibility` GLES3 fallback — see ADR-002)

---

## 1. Core Manager Topology

Use a lean, single-responsibility Autoload / World-owned manager hierarchy rather than scattering `_process()` loops across hundreds of unit nodes:

- `GameManager` — High-level game state machine (Menu, Loading, Briefing, Active, Paused, Victory, Defeat), settings, and scene transitions.
- `WorldManager` — Isometric coordinate transforms (`world <-> grid <-> screen`), map loading, elevation queries, fog-of-war grid, buildability mask.
- `SimulationManager` — Central fixed-tick loop (20 Hz simulation tick, speed scaling `0.5x / 1x / 1.5x / 2x`), deterministic command/order queue, spatial hash grid for fast proximity queries.
- `UnitManager` — Data-driven unit arrays/structs (minimal scene-tree node overhead), pooling, selection membership, animation state synchronization.
- `BuildingManager` — Placement footprint validation, construction yard anchor radius, power ledger (`output / drain`), build queues, repair ticks, destruction/rubble swaps.
- `ResourceManager` — Ore/gem field regeneration & depletion, credit ledgers per faction, harvester route assignment, income rate telemetry.
- `CombatManager` — Rate-limited target scanning (staggered buckets across ticks), weapon cooldowns, damage/armor multiplier matrix, splash damage resolution.
- `ProjectileManager` — Pooled projectiles (ballistic arcs, guided missiles, instant hitscan lasers, flak bursts) rendered via lightweight batched nodes / `MultiMeshInstance2D`.
- `SelectionManager` — Single tap, drag-box marquee, double-tap same-type in viewport, control groups, attack-move / move / stop / guard orders.
- `CameraManager` — Two-finger pan, pinch-to-zoom with damping, clamped map bounds, minimap jump & screen-shake impulse.
- `AudioManager` — Pooled voice/SFX channels with throttling (prevents audio clipping during large battles), music crossfading, priority rules.
- `SaveManager` — Compact local JSON/binary save slots in `user://saves/` capturing tick count, orders, entities, fog, economy, and camera.
- `MissionManager` — Objectives, triggers, scripted reinforcements, win/loss evaluation, campaign progression.
- `AIManager` — Strategic planner (economy, base building, threat assessment, counter-unit queues, tactical attack groups).

---

## 2. Scene Tree & Rendering Strategy (Zero-Waste)

- **Terrain:** Stacked `TileMapLayer` nodes (`TerrainBase`, `CliffsRamps`, `Water`, `RoadsOverlays`, `OreLayer`) backed by a single atlas `TileSet` (recommended **128x64 px** isometric diamonds, ASTC/ETC2 compressed).
- **Dynamic Entities:** Avoid deep physics trees (`CharacterBody2D` / `Area2D` per unit kills mobile FPS). Maintain simulation coordinates and collision radii inside `UnitManager` + a 2D uniform spatial hash grid; sync sprite transforms in batches each visual frame.
- **Shadows & Selection Rings:** Batched `MultiMeshInstance2D` or custom `_draw()` pass on a dedicated `OverlayLayer` to avoid hundreds of extra `Sprite2D` draw calls.
- **Effects (Smoke, Fire, Explosions, Trails):** Fixed-size object pools recycled on completion; zero runtime `instantiate()` spikes during combat.
- **Fog of War:** Low-resolution tile grid texture (`R8` image updated only when units cross cell boundaries) blended via a lightweight `canvas_item` shader over the world viewport.

---

## 3. Movement & Pathfinding Architecture

Evaluate hybrid approach for large Android battles:

1. **Coarse Grid (`AStarGrid2D`):** `CELL_SHAPE_ISOMETRIC_DOWN` with static terrain obstacles + dynamic building footprints marked solid/walkable via region updates. Used for single units and small squads (`<= 6` units).
2. **Flow Fields (Phase 2 Upgrade):** When a player orders a large group (`> 6` units) to a single destination, compute one BFS/Dijkstra flow field for that destination cell and share it across all moving units in the order—dramatically cutting CPU spikes vs running N separate A* searches.
3. **Steering & Separation:** Soft local repulsion from the spatial hash grid + arrival deceleration + staggered tick budgets (never recalculate full paths every frame).

---

## 4. Data-Driven Configuration Layout

```text
res://data/
  factions/      # Faction traits, palette remap keys, tech trees
  units/         # Infantry, vehicles, aircraft, naval specs
  weapons/       # Fire rates, ranges, projectile IDs, warhead IDs
  warheads/      # Armor effectiveness matrix (Verses %) & splash radius
  buildings/     # Footprints, power, prerequisites, build times
  missions/      # Objectives, trigger scripts, map references
```

All game balance changes happen inside data files—zero hardcoded unit stats in GDScript.

---

## 5. Android-First Touch UX & Localization

- **Touch Gestures:**
  - Single tap on unit/building -> Select
  - Drag across empty ground -> Box marquee selection (configurable toggle between Pan vs Box mode for one-handed play)
  - Tap ground with selection -> Move order (with tactical arrow feedback)
  - Tap enemy with selection -> Attack order (with red crosshair feedback)
  - Double tap friendly unit -> Select all matching visible units
  - Two-finger drag -> Camera pan
  - Pinch gesture -> Smooth zoom
- **HUD Layout (Landscape Mobile):**
  - Safe-area aware (`DisplayServer.get_display_safe_area()`), minimum **44x44 dp** touch targets.
  - Compact top strip: Credits, Power gauge, Pause / Speed (`1x`/`1.5x`/`2x`), Menu.
  - Bottom-left: Interactive Minimap + quick action toggles (`Move`, `Attack-Move`, `Guard`, `Stop`, `Sell/Repair`).
  - Bottom-right / right rail: Collapsible Production Drawer (`Buildings | Defense | Infantry | Vehicles | Support`) with clear progress overlays.
- **Arabic RTL & Multilingual Architecture:**
  - All UI text routed through Godot `TranslationServer` (`tr("KEY")`).
  - Root `Control` layout direction toggles via `layout_direction = Control.LAYOUT_DIRECTION_RTL` for Arabic (`ar`) while keeping world canvas coordinates strictly LTR.
  - Initial default configurable between English (`en`) and Arabic (`ar`).

---

## 6. Mobile Performance Budgets (Targets — Unverified Until Device Testing)

| Metric | Target (Mid-Range Phone) | Graceful Fallback (Low-End) |
| :--- | :--- | :--- |
| Frame Rate | 60 FPS | 30 FPS cap option |
| Active Units (simultaneous) | 120–200 units | 80–120 units |
| Simulation Tick Budget | <= 4 ms per 20 Hz tick | <= 8 ms per tick |
| Draw Calls (world + HUD) | <= 120 per frame | <= 80 per frame |
| RAM Footprint | <= 500 MB | <= 350 MB |
| APK Size (initial offline build) | <= 150 MB | <= 150 MB |
| Runtime Network Requests | 0 (100% offline) | 0 (100% offline) |
