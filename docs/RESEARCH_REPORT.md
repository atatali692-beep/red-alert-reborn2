# Red Alert Reborn — Technical Research Report (Phase 0 & Phase 1–3)

**Date:** 2026-12-29
**Status:** RESEARCH PHASE ONLY — Game implementation has **NOT** started and awaits explicit Project Owner approval.
**Target Engine:** Godot 4 (GDScript, 2D Isometric)
**Target Platform:** Android smartphones (offline-first single-player)

## Epistemic Classification Legend

Every major claim in this report is classified into one of five categories:

- `[VERIFIED DOC]` — Verified fact from publicly accessible technical documentation, wikis (ModEnc, Shikadi ModdingWiki, PPM Forums, Godot Docs), or official announcements.
- `[OPEN-SOURCE REF]` — Concept or format detail documented in public open-source projects (OpenRA, Phobos, XCC Utilities, westwood-formats).
- `[INSPECTED FILE]` — Direct inspection of an actual file in this workspace (e.g., Phase 0 container audit). **Zero original Red Alert 2 / Yuri's Revenge retail archives were inspected.**
- `[ENG RECOMMENDATION]` — Engineering conclusion or architectural design decision recommended by the studio for the Godot 4 project.
- `[UNKNOWN / NEEDS INSPECTION]` — Information unavailable publicly or requiring licensed retail files / device testing before finalizing.

---

## 0. Phase 0 — Environment Capability & Access Audit

Directly inspected via shell audit in the AI Studio container (`/app/applet`) on 2026-12-29 `[INSPECTED FILE]`:

| Capability / Tool | Measured State | Impact |
| :--- | :--- | :--- |
| Operating System | Linux x86_64 (`4.19.0-gvisor`) | Sandboxed container; no nested virtualization or USB device access |
| CPU / Memory / Disk | 2 vCPU, 4.0 GiB RAM (3.5 GiB avail), 378 GB filesystem | Sufficient for code/doc editing; insufficient for local Android Gradle + emulator builds |
| Multi-file Inspection & Editing | Available | Full project creation and documentation maintenance supported |
| Web Technical Research | Available | Verified external documentation and format specs retrieved |
| Godot 4 Binary (`godot` / `godot4`) | **NOT INSTALLED** | Cannot import projects, run scenes, or execute GDScript headless checks locally |
| GDScript Linter (`gdlint` / `gdformat`) | **NOT INSTALLED** | Static GDScript validation must run via CI or local workstation |
| Python / Node / npm | `python3` 3.11.2, `node` v22.24.0, `npm` 10.9.9 | Tooling scripts and web research dossier build run locally |
| Git / GitHub CLI (`gh`) | `git` 2.34.1 installed; `/app/applet` is **not** a git repo; `gh` **NOT INSTALLED** | Cannot create/push remote GitHub repositories directly without user sync/export |
| Java / JDK / Gradle | **NOT INSTALLED** | Cannot compile Android builds locally |
| Android SDK / `sdkmanager` / `adb` | **NOT INSTALLED** | Cannot generate APKs or deploy/test on Android devices locally |
| Retail RA2 / YR Game Files | **NOT PRESENT** | Original `.mix`, `.shp`, `.vxl`, `.hva`, `.tmp`, `.ini`, `.bag/.idx`, `.csf` were NOT inspected |

**Conclusion `[ENG RECOMMENDATION]`:** Godot 4 headless validation, automated GDScript testing, and Android APK compilation **must** execute in an external workstation or GitHub Actions CI pipeline (blueprint drafted in `.github/workflows/godot-android-ci.yml`).

---

## 1. Red Alert 2 Technical Overview

- *Command & Conquer: Red Alert 2* (2000) and *Yuri's Revenge* (2001) run on an evolved version of Westwood Studios' *Tiberian Sun* 2D isometric engine (`game.exe` / `gamemd.exe`). `[VERIFIED DOC]`
- **Official Source Code Status:** In early 2025, Electronic Arts released GPLv3 source code for *Tiberian Dawn*, *Red Alert 1*, *Renegade*, and *Generals / Zero Hour*. **Neither Tiberian Sun nor Red Alert 2 was included**, as their official source archives were not released. `[VERIFIED DOC]`
- **Rendering Paradigm:** Hybrid 2D software-rendered isometric world using palette-indexed terrain tiles (`.tmp`), 2D RLE-compressed sprites (`.shp`) for infantry, buildings, and effects, and runtime-rendered/cached 3D voxel meshes (`.vxl` + `.hva`) for vehicles and aircraft. `[VERIFIED DOC]`
- **Simulation Model:** Deterministic fixed-tick lockstep simulation whose internal logic speed scales with the player's Game Speed setting (~15 FPS equivalent base pacing at slower speeds, scaling upward toward 30–60 FPS equivalent ticks for faster settings; exact frame counts per speed notch require retail binary inspection). `[VERIFIED DOC]` / `[UNKNOWN / NEEDS INSPECTION]`

---

## 2. Original Game File Format Analysis

> **Important Disclosure:** None of the original copyrighted EA/Westwood files were accessed or inspected. Every structure below is derived from publicly documented community reverse-engineering references (`ModEnc`, `Shikadi ModdingWiki`, `PPM Forums`, `XCC Utilities`).

### 2.1 MIX Archives (`.mix`) `[VERIFIED DOC]`
- **Purpose:** Virtual filesystem container bundling game assets (`.ini`, `.shp`, `.vxl`, `.tmp`, audio pairs, maps) for fast lookup and patching hierarchy (e.g., expansion/language overlays).
- **Internal Structure:** Optional 4-byte flags field (bit 0: SHA-1 checksum trailer present; bit 1: encrypted header). Encrypted headers store an 80-byte RSA-encrypted Blowfish key (56-byte key) protecting the archive header and index table. Index entries map 32-bit filename hashes (CRC32 in TS/RA2) to byte offsets and payload sizes, followed by raw file bodies.
- **Technical Properties:** No plaintext filenames stored inside archives; tools rely on external hash databases (`global mix database.dat`). Some community "MIX protectors" intentionally corrupt declared body size fields to break strict parsers while remaining readable by the game.
- **Relevant Tools:** XCC Mixer / XCC Mix Editor (Olaf van der Spek).
- **Godot 4 Representation:** Do **not** use `.mix`. Use Godot native `.pck` export archives and standard `res://` directory hierarchy (optional modded override directory under `user://mods/`).
- **IP / Replacement Status:** Proprietary container not needed. Create original assets directly in PNG/WebP, OGG/WAV, and JSON/Godot `.tres` formats.

### 2.2 SHP Graphics (`.shp` — TS/RA2 Variant) `[VERIFIED DOC]`
- **Purpose:** Stores multi-frame 2D sprites for infantry animations, building idle/active/damage/construction states, overlays, turrets (when sprite-based), and visual effects.
- **Internal Structure:** Header with `Reserved` (word), `Width` (uint16), `Height` (uint16), `NumImages` (uint16), followed by frame descriptor headers (per-frame coordinates/dimensions, offsets, and compression flags such as bit `0x02` for RLE-Zero transparent-run compression). Pixel values are 8-bit palette indices.
- **Technical Properties:** Supports independent bounding rectangles per frame (trimming empty space), directional facings packed linearly, damage states, and separate shadow layers in many animations. Palette index 0 is transparent; designated remap indices drive faction/team colors.
- **Relevant Tools:** XCC Mixer, OS SHP Builder, OpenRA SHP decoders.
- **Godot 4 Representation:** Pre-baked **RGBA sprite atlases** (PNG/WebP with ASTC/ETC2 VRAM compression) paired with a lightweight **team-color mask shader** (`canvas_item`) replacing faction remap channels at runtime.
- **IP / Replacement Status:** Proprietary assets prohibited. Author original isometric sprite sheets and atlases.

### 2.3 VXL & HVA Voxel Models (`.vxl`, `.hva`) `[VERIFIED DOC]`
- **Purpose:** Represents 3D vehicles, tanks, artillery, aircraft, and naval vessels using volume pixels (`.vxl`) plus hierarchical skeletal limb positioning/animation (`.hva`).
- **Internal Structure:** `.vxl` contains a main container header, section/limb headers (dimensions, offsets, normal/palette mapping), and run-length encoded column span data. `.hva` (Hierarchical Voxel Animation) stores section/limb names and per-frame transformation matrices (rotation + translation) anchoring child limbs (e.g., turret -> hull, barrel -> turret). Standard vehicles commonly split into `hull.vxl`, `tur.vxl`, and `barl.vxl`.
- **Technical Properties:** Allows crisp 32-facing rotation and independent turret/barrel orientation with dynamic normal-mapped lighting against a single palette.
- **Relevant Tools:** Voxel Section Editor, HVA Builder, `westwood-formats` specs.
- **Godot 4 Representation:** **Option A (Recommended for Android):** Pre-render original low-poly/voxel Blender models into crisp **16- or 32-facing directional sprite atlases** (separate hull + turret layers, unified normal/shadow pass) to minimize draw calls and CPU/GPU load on phones. **Option B:** Small runtime voxel-baked meshes only if profiling proves viable.
- **IP / Replacement Status:** Original Blender/MagicaVoxel models required; zero EA voxels reused.

### 2.4 Map & Terrain (`TMP`, `MAP`, `MPR`, `YRM`) `[VERIFIED DOC]`
- **Purpose:** Stores isometric terrain tile graphics (`.tmp`) and scenario/skirmish layouts (`.map`, `.mpr`, `.yrm`) including terrain elevation, cliffs, bridges, water, ore fields, waypoints, triggers, and player spawns.
- **Internal Structure:**
  - `TMP`: Template header (`BlockWidth`, `BlockHeight`, `TileWidth` = **60**, `TileHeight` = **30** in RA2 vs 48x24 in TS), tile offset table, and per-subtile records including pixel data, height/level byte, terrain type, and optional `ExtraData`/`ZData` offsets for sloped/cliff overlays.
  - `MAP`/`MPR`: Standard INI text files containing sections like `[Header]`, `[Map]`, `[Waypoints]`, `[Structures]`, `[Units]`, `[Triggers]`, and `[IsoMapPack5]`. `[IsoMapPack5]` encodes Base64-wrapped, LCW-compressed **11-byte cell records** (`X`, `Y`, `TileNum`, `SubTile`, `Level`, `IceGrowth`/UData).
- **Technical Properties:** 2:1 diamond isometric projection (`60x30` px base tile). Multi-tile cliffs and ramps elevate cells by discrete height tiers. Map grid coordinates are diamond-rotated relative to screen axes.
- **Relevant Tools:** FinalAlert 2 (map editor), TMP Builder, `westwood-formats`.
- **Godot 4 Representation:** Native `TileMapLayer` stack (Ground, Elevation/Cliffs, Water, Road/Overlay) using a custom original `TileSet` (recommended **128x64 px** base isometric cell for crisp smartphone DPI, scaled cleanly via camera zoom) + compact JSON/binary map metadata layer for passability, resource nodes, elevation tiers, and spawn points.
- **IP / Replacement Status:** Original tilesets and original skirmish/campaign maps required.

### 2.5 INI Configuration (`Rules.ini`, `Art.ini`, `AI.ini`) `[VERIFIED DOC]`
- **Purpose:** Separates gameplay rules (`Rules.ini` / `Rulesmd.ini`), visual bindings (`Art.ini` / `Artmd.ini`), and AI taskforce/team scripts (`AI.ini` / `AImd.ini`).
- **Internal Structure:** Plain-text key-value sections defining `[General]`, `[Sides]`, `[InfantryTypes]`, `[VehicleTypes]`, `[AircraftTypes]`, `[BuildingTypes]`, `[Weapons]`, `[Projectiles]`, `[Warheads]` (with `Verses=` percentage multipliers per armor type), costs, build times, power drain/output, speeds, sights, and ranges.
- **Technical Properties:** Inheritance/override friendly; map files can embed partial INI overrides for mission-specific balancing.
- **Relevant Tools:** Text editors, ModEnc wiki reference, INI validation scripts.
- **Godot 4 Representation:** Typed **Godot `Resource` (`.tres`)** files or validated **JSON data catalogs** under `res://data/` (`factions/`, `units/`, `weapons/`, `buildings/`, `missions/`). Keeps balance 100% decoupled from GDScript simulation code.
- **IP / Replacement Status:** Schema concepts are uncopyrightable; author original unit rosters, stats, names, and balance sheets.

### 2.6 Audio, Palettes, Localization & Video (`BAG/IDX`, `WAV`, `PAL`, `CSF`, `BIK`) `[VERIFIED DOC]`
- **`BAG` & `IDX`:** Audio index/data archive pair. `audio.idx` starts with a header (`GABA` / `0x47414241` magic, flags/unknown, `FileCount`) followed by `AudioIDXEntry` structs (`Name[16]`, `Offset`, `Size`, `SampleRate`, `Flags`, `ChunkSize`). Payloads inside `audio.bag` are headerless **22,050 Hz mono IMA ADPCM or PCM** streams. -> *Godot 4:* Replace with original **OGG Vorbis** (music/ambience) and **WAV/OGG** (pooled SFX/voice lines) via `AudioStreamPlayer` buses.
- **`PAL`:** 256-entry RGB lookup tables stored as **6-bit VGA channels (0–63)** per component; must be scaled (`val * 255 / 63`) to 8-bit RGB (0–255). -> *Godot 4:* Not needed for runtime sprites; pre-converted RGBA textures + shader team-color remap handle faction hues cleanly.
- **`CSF`:** Localized string table with header magic `"CSF "` (`0x43534620`), `LBL ` label chunks, and `STR `/`STRW` string blocks. String bytes are **UTF-16LE obfuscated with bitwise NOT (`0xFF ^ byte`)**. -> *Godot 4:* Standard UTF-8 **PO/CSV translation files** via Godot `TranslationServer`, supporting **English (LTR)** and **Arabic (RTL)** natively.
- **`BIK`:** RAD Game Tools Bink Video for campaign cinematics and briefings. -> *Godot 4:* Avoid large video files in base APK for mobile size/licensing; use lightweight **animated in-engine comic/briefing panels** or optional OGV/Theora clips.

---

## 3. Gameplay Architecture Reconstruction (Phase 2)

### 3.1 Core Real-Time Strategy Loop `[VERIFIED DOC]` + `[ENG RECOMMENDATION]`
- Original engine decouples simulation ticks from rendering interpolation only partially; game speed alters logic tick frequency.
- **Godot 4 Design:** Strictly decouple **fixed-rate SimulationManager tick** (e.g., **20 Hz logic tick** with `0.05s` fixed step, speed multiplier scales ticks-per-second for `0.5x / 1x / 1.5x / 2x` speed) from **60 Hz visual interpolation** (`Node2D` positions smoothed toward simulation coordinates). Zero gameplay logic inside `_process()`.

### 3.2 Isometric World Engine
- Classic RA2 uses a 2:1 diamond grid (`60x30` px) with integer elevation levels affecting Y-screen offset. `[VERIFIED DOC]`
- Coordinate transform (`tile -> screen`):
  - `screen_x = (cell_x - cell_y) * (tile_w * 0.5)`
  - `screen_y = (cell_x + cell_y) * (tile_h * 0.5) - elevation * elevation_step_px`
- Inverse transform (`screen -> tile`) requires accounting for camera zoom/offset and checking height layers top-down when selecting elevated tiles.
- Y-sorting and occlusion handled via deterministic sort keys (`cell_x + cell_y` + layer bias for ground shadows, units, projectiles, air units, fog of war).

### 3.3 Unit, Combat, Base Building & Economy Systems `[VERIFIED DOC]`
- **Unit Taxonomy:** Infantry, Light/Main Battle Tanks, Heavy Armor, Artillery, Anti-Air, Harvesters, Engineers, Aircraft, Naval units, and Special Support units. Each defined by data fields: `hp`, `armor_type`, `move_class`, `speed`, `sight_range`, `weapon_id`, `cost`, `build_time`, `faction`, `prerequisites`, `animation_set`, `crushable/crusher`.
- **Combat Engine:** Weapon -> Projectile -> Warhead pipeline. Damage = `base_damage * warhead_verses[target_armor] * falloff(distance_to_epicenter)`. Includes reload/ROF cooldown, turret turn rate, target acquisition priority scan (rate-limited, never per-frame for every unit!), and splash/area damage via spatial grid lookup.
- **Base Building:** Construction Yard anchor expands build radius; Buildings consume/generate Power (`power_output - power_drain`). **Low Power Penalty:** when net power `< 0`, production queues slow down, active radar shuts offline, and powered defense structures deactivate. `[VERIFIED DOC]`
- **Economy:** Renewable ore fields (classic default baseline ~25 credits per nugget/load) and higher-value gems (~50 credits) harvested by dedicated armored/unarmed harvester units delivering to Refineries, feeding credit storage and real-time production tick drainage.

### 3.4 Strategic Enemy AI `[ENG RECOMMENDATION]`
Rather than random attack rushes, design a modular multi-layer AI inside `AIManager`:
1. **Economy Planner:** Maintains target harvester count, replaces lost harvesters, defends resource lines.
2. **Base Builder:** Follows faction tech tree with fallback rebuild logic when structures are destroyed; maintains positive power buffer.
3. **Threat Assessor:** Periodically evaluates player unit composition (`infantry / armor / air / defense ratio`) on a low-frequency timer (every 1–2s).
4. **Counter-Unit Producer:** Weights production queues to counter dominant player threats.
5. **Tactical Squad Controller:** Forms cohesive taskforces (staging rally -> escort/artillery mix -> target prioritization of power/refineries/production/weak flanks -> tactical retreat or regroup).
6. **Difficulty Scaling:** Adjusts decision cadence, build efficiency, and multi-prong coordination—minimal reliance on hidden resource cheating.

---

## 4. Open-Source RTS Architecture & Licensing (Phase 3)

| Project | License | Role & Legal Boundary |
| :--- | :--- | :--- |
| **OpenRA** (`OpenRA/OpenRA`) | **GPLv3** `[VERIFIED DOC]` | Clean-room Actor + Trait (ECS-like) architecture, YAML data definitions, fixed-tick deterministic lockstep order queue, modular AI. **Reference only** — do not copy GPLv3 code into a proprietary/closed Godot repo without complying with GPLv3 copyleft obligations. |
| **Phobos** (`Phobos-developers/Phobos`) | **GPLv3** `[VERIFIED DOC]` | Modern YR DLL extension documenting gameplay bugfixes, edge cases, and balance extensibility. Reference only. |
| **Ares** (YR Extension) | Mixed/Closed-source historical `[VERIFIED DOC]` | Documents modding expectations and feature scope. No code reuse. |
| **Chrono Divide** | Proprietary web recreation `[VERIFIED DOC]` | Demonstrates modern client-side web performance patterns for RA2-style RTS gameplay. Reference only. |
| **EA GPLv3 Releases (2025)** | **GPLv3** `[VERIFIED DOC]` | Includes TD, RA1, Renegade, Generals/Zero Hour (**not** RA2/TS). Useful only for studying classic Westwood design patterns; note GPLv3 copyleft rules. |
| **Godot Engine 4** | **MIT License** `[VERIFIED DOC]` | Commercial/closed-source friendly; keep Godot license attribution inside `LICENSES.md` and in-game Credits screen. |

---

## 5. Missing Information & Required Files / Decisions

To move from **Research** to **Stage 1 Implementation**, the following items are required or remain unverified:

1. **Project Owner Approval** of this report, the Godot 4 architecture (`docs/ARCHITECTURE.md`), and the original IP/visual direction (new faction names, unit silhouettes, original audio).
2. **Exact Godot 4 Minor Version Pin:** Recommend **Godot 4.5.1+ or latest stable (e.g., 4.6–4.8)** to guarantee native **Android 16 KB memory page size compliance** (NDK r28b+) required by Google Play for Android 15+. `[VERIFIED DOC]`
3. **Target Android Hardware Floor:** Confirm minimum API level (e.g., Android 9 / API 28), minimum RAM (e.g., 3 GB vs 4 GB), and whether to ship with **Compatibility (GLES3)** or **Mobile (Vulkan)** renderer.
4. **GitHub Repository Connection:** Remote repository URL where the Godot project and `.github/workflows/godot-android-ci.yml` will be pushed for automated CI validation and APK artifacts.
5. **Original Retail Files (Optional Reference Only):** Not required to build an original game. If the owner ever wants exact numeric frame-table verification of legacy RA2 speeds/curves, the owner would need to supply legally inspected summary tables (never copyrighted binary assets or audio).
