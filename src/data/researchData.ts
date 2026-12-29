export type EvidenceType =
  | 'VERIFIED_DOC'
  | 'OPEN_SOURCE_REF'
  | 'INSPECTED_FILE'
  | 'ENG_RECOMMENDATION'
  | 'NEEDS_INSPECTION';

export const EVIDENCE_LABELS: Record<EvidenceType, string> = {
  VERIFIED_DOC: 'Verified Documentation',
  OPEN_SOURCE_REF: 'Open-Source Reference',
  INSPECTED_FILE: 'Inspected Environment',
  ENG_RECOMMENDATION: 'Engineering Recommendation',
  NEEDS_INSPECTION: 'Needs Further Inspection',
};

export interface AuditRow {
  capability: string;
  measuredState: string;
  impact: string;
  ready: boolean;
}

export const PHASE_ZERO_AUDIT: AuditRow[] = [
  {
    capability: 'Operating System & Runtime',
    measuredState: 'Linux x86_64 (4.19.0-gvisor) · 2 vCPU · 4.0 GiB RAM · 378 GB disk',
    impact: 'Sufficient for documentation, research, and code edits; unsuitable for local Android Gradle emulation.',
    ready: true,
  },
  {
    capability: 'Multi-file Editing & Web Research',
    measuredState: 'Available (python3 3.11.2, node v22.24.0, npm 10.9.9)',
    impact: 'Full markdown dossier authoring, data schemas, and live format research supported.',
    ready: true,
  },
  {
    capability: 'Godot 4 Engine Binary',
    measuredState: 'NOT INSTALLED (godot / godot4 missing)',
    impact: 'Cannot import Godot projects, run scenes, or perform headless validation locally.',
    ready: false,
  },
  {
    capability: 'GDScript Lint & Formatters',
    measuredState: 'NOT INSTALLED (gdlint / gdformat missing)',
    impact: 'Static GDScript analysis must execute via GitHub Actions CI or a local workstation.',
    ready: false,
  },
  {
    capability: 'Git & GitHub CLI',
    measuredState: 'git 2.34.1 installed · No .git repo · gh NOT INSTALLED',
    impact: 'Cannot create or push remote GitHub repositories directly without user export or sync.',
    ready: false,
  },
  {
    capability: 'Java / Gradle / Android SDK / adb',
    measuredState: 'NOT INSTALLED',
    impact: 'Android APK compilation and device deployment must run in external CI or local dev machine.',
    ready: false,
  },
  {
    capability: 'Retail RA2 / YR Game Files',
    measuredState: 'NOT PRESENT',
    impact: 'No copyrighted .mix, .shp, .vxl, .hva, .tmp, .ini, .bag, .idx, or .csf files were inspected.',
    ready: false,
  },
];

export interface FormatSpec {
  id: string;
  name: string;
  extensions: string;
  group: string;
  evidence: EvidenceType;
  purpose: string;
  internalStructure: string;
  technicalProperties: string;
  tools: string;
  godotRepresentation: string;
  ipStatus: string;
  sourceNote: string;
}

export const FILE_FORMATS: FormatSpec[] = [
  {
    id: 'mix',
    name: 'MIX Archives',
    extensions: '.mix',
    group: 'Archive Container',
    evidence: 'VERIFIED_DOC',
    purpose: 'Virtual filesystem container bundling game assets (INI, SHP, VXL, TMP, audio, maps) with layered patch/expansion override precedence.',
    internalStructure: 'Optional 4-byte flags prefix (bit 0: SHA-1 checksum trailer; bit 1: encrypted header). Encrypted headers store an 80-byte RSA-wrapped Blowfish key (56 bytes). Index maps 32-bit CRC32 filename hashes to byte offsets and payload sizes, followed by raw file bodies.',
    technicalProperties: 'No plaintext filenames stored in the archive; tools depend on external hash lookup tables (global mix database.dat). Community MIX protectors intentionally corrupt declared body sizes to block strict parsers while remaining readable by the game.',
    tools: 'XCC Mixer, XCC Mix Editor (Olaf van der Spek)',
    godotRepresentation: 'Do not use .mix. Package assets in native Godot .pck archives with res:// directories and optional user://mods/ override loading.',
    ipStatus: 'Proprietary container unnecessary. Author all assets natively in PNG/WebP, OGG/WAV, JSON, and Godot .tres formats.',
    sourceNote: 'ModEnc, Shikadi ModdingWiki, PPM Forums',
  },
  {
    id: 'shp',
    name: 'SHP Graphics (TS / RA2)',
    extensions: '.shp',
    group: '2D Sprites',
    evidence: 'VERIFIED_DOC',
    purpose: 'Multi-frame 2D sprite sheets for infantry animations, buildings (idle, active, damaged, construction), overlays, and VFX.',
    internalStructure: 'Header with Reserved (word), Width (uint16), Height (uint16), and NumImages (uint16). Per-frame descriptors specify bounding rects, data offsets, and compression flags (e.g., bit 0x02 signals RLE-Zero transparent run encoding).',
    technicalProperties: '8-bit palette-indexed pixels; index 0 is transparent. Individual frames are cropped to tight bounds. Specific palette ranges serve as faction team-color remaps. Shadow frames are commonly packed separately.',
    tools: 'XCC Mixer, OS SHP Builder, OpenRA SHP decoders',
    godotRepresentation: 'Pre-baked RGBA sprite atlases (PNG/WebP with ASTC/ETC2 VRAM compression) paired with a lightweight canvas_item team-color mask shader.',
    ipStatus: 'Original artwork required. Do not extract or ship EA sprite sheets.',
    sourceNote: 'Shikadi ModdingWiki, PPM Forums, OpenRA',
  },
  {
    id: 'vxl-hva',
    name: 'VXL & HVA Voxel Models',
    extensions: '.vxl, .hva',
    group: '3D Vehicle Meshes',
    evidence: 'VERIFIED_DOC',
    purpose: 'Volume-pixel 3D models (.vxl) paired with hierarchical skeletal limb animation and transform matrices (.hva) for tanks, aircraft, artillery, and ships.',
    internalStructure: '.vxl stores a main header, limb/section sub-headers (bounds, offsets, normal/palette mapping), and run-length encoded column span data. .hva encodes limb names and per-frame rotation/translation matrices linking turrets to hulls and barrels to turrets.',
    technicalProperties: 'Standard vehicles frequently split into hull.vxl, tur.vxl, and barl.vxl. Supports smooth 32-facing rotation, independent turret tracking, and pre-baked surface normal lighting mapped into the game palette.',
    tools: 'Voxel Section Editor, HVA Builder, westwood-formats specs',
    godotRepresentation: 'Recommended: Author original low-poly or voxel models in Blender/MagicaVoxel and bake crisp 16- or 32-facing sprite atlases (separate hull and turret layers) for peak Android battery and draw-call efficiency.',
    ipStatus: 'Original 3D models required. Zero proprietary voxel files reused.',
    sourceNote: 'PPM Forums, CnC Guild, westwood-formats',
  },
  {
    id: 'tmp-map',
    name: 'Terrain & Map Files',
    extensions: '.tmp, .map, .mpr, .yrm',
    group: 'Isometric World',
    evidence: 'VERIFIED_DOC',
    purpose: '.tmp provides isometric terrain tile graphics and slope/height metadata; .map/.mpr/.yrm store complete skirmish and campaign map layouts.',
    internalStructure: '.tmp defines BlockWidth, BlockHeight, TileWidth (60 px), TileHeight (30 px in RA2; 48x24 in TS), offset tables, and ExtraData/ZData for cliffs/ramps. Map files are INI documents where [IsoMapPack5] holds Base64-wrapped, LCW-compressed 11-byte records (X, Y, TileNum, SubTile, Level, IceGrowth/UData).',
    technicalProperties: '2:1 diamond isometric cell geometry with integer elevation tiers raising visual Y placement. Separate terrain theater definitions (e.g., temperate, snow, urban) govern passability and visual tilesets.',
    tools: 'FinalAlert 2, TMP Builder, westwood-formats',
    godotRepresentation: 'Stacked Godot 4 TileMapLayer nodes (Base, Cliffs, Water, Overlays, Resources) using an original 128x64 px TileSet for smartphone DPI clarity, plus compact JSON/binary passability and spawn metadata.',
    ipStatus: 'Original terrain tilesets and original skirmish/campaign maps required.',
    sourceNote: 'ModEnc, PPM Forums, Shikadi ModdingWiki',
  },
  {
    id: 'ini',
    name: 'INI Rules & Balance',
    extensions: 'Rules.ini, Art.ini, AI.ini',
    group: 'Configuration Data',
    evidence: 'VERIFIED_DOC',
    purpose: 'Data-driven separation of gameplay logic (Rules.ini), visual asset bindings (Art.ini), and AI squad scripting (AI.ini).',
    internalStructure: 'Plain-text key-value sections ([General], [Sides], [InfantryTypes], [VehicleTypes], [BuildingTypes], [Weapons], [Projectiles], [Warheads]). Warheads define Verses= percentage damage multipliers per armor class.',
    technicalProperties: 'Supports map-level partial overrides for mission scripting and balance tuning without recompiling engine binaries.',
    tools: 'Text editors, ModEnc Wiki tag reference, Python schema validators',
    godotRepresentation: 'Typed Godot Resource (.tres) or schema-validated JSON catalogs under res://data/ (factions, units, weapons, warheads, buildings, missions).',
    ipStatus: 'Data-driven architecture concepts are uncopyrightable; write original unit names, stats, and balance tables.',
    sourceNote: 'ModEnc, CnC Wiki, Phobos Docs',
  },
  {
    id: 'bag-idx',
    name: 'BAG & IDX Audio Archives',
    extensions: '.bag, .idx',
    group: 'Audio',
    evidence: 'VERIFIED_DOC',
    purpose: 'Dual-file archive storing sound effects and voice responses for streaming and fast index lookup.',
    internalStructure: 'audio.idx opens with a header (magic GABA / 0x47414241, flags, FileCount) followed by AudioIDXEntry structs (Name[16], Offset, Size, SampleRate, Flags, ChunkSize). audio.bag concatenates headerless raw audio chunks.',
    technicalProperties: 'Majority of retail SFX and voice lines are documented as 22,050 Hz mono IMA ADPCM or uncompressed PCM waveforms.',
    tools: 'XCC Mixer, custom IDX/BAG parsers',
    godotRepresentation: 'Original OGG Vorbis (music/ambience) and WAV/OGG (pooled SFX and unit voices) routed through Godot AudioServer buses with voice-throttling.',
    ipStatus: 'Original audio synthesis, SFX, and voice acting required.',
    sourceNote: 'PPM Forums AudioIDX Specification',
  },
  {
    id: 'pal',
    name: 'PAL Color Palettes',
    extensions: '.pal',
    group: 'Color Mapping',
    evidence: 'VERIFIED_DOC',
    purpose: '256-entry RGB lookup tables supplying color values for palette-indexed .shp sprites, .tmp tiles, and .vxl models.',
    internalStructure: '768 bytes raw (256 × 3 channels). Uses classic 6-bit VGA color depth (0–63 per channel).',
    technicalProperties: 'Converting to modern 8-bit sRGB requires scaling each channel via round(value * 255 / 63). Multiple theater and lighting palettes exist.',
    tools: 'XCC Mixer, PAL editors',
    godotRepresentation: 'Not required at runtime. Standard 32-bit RGBA PNG/WebP textures plus a lightweight GPU shader remap for faction team colors.',
    ipStatus: 'Author original modern color palettes suited for high-contrast mobile screens.',
    sourceNote: 'Shikadi ModdingWiki VGA Palette Spec',
  },
  {
    id: 'csf',
    name: 'CSF String Tables',
    extensions: '.csf',
    group: 'Localization',
    evidence: 'VERIFIED_DOC',
    purpose: 'Stores all localized UI text, unit names, mission briefings, and tooltips across languages.',
    internalStructure: 'File header magic "CSF " (0x43534620), followed by "LBL " label entries and "STR "/"STRW" string blocks. Text payloads are encoded in UTF-16LE obfuscated with bitwise NOT (0xFF ^ byte).',
    technicalProperties: 'Supports key-based lookup decoupled from gameplay logic; originally built before modern UTF-8 gettext workflows.',
    tools: 'XCC String Table Editor, CSF editors',
    godotRepresentation: 'Native UTF-8 CSV/PO catalogs loaded via Godot TranslationServer, enabling clean English (LTR) and Arabic (RTL) switching.',
    ipStatus: 'Write 100% original UI strings, lore, and dialogue.',
    sourceNote: 'ModEnc, Shikadi, westwood-formats',
  },
  {
    id: 'bik',
    name: 'BIK Cinematics',
    extensions: '.bik',
    group: 'Video',
    evidence: 'VERIFIED_DOC',
    purpose: 'Campaign cutscenes, mission briefings, and menu background loops encoded via RAD Game Tools Bink Video.',
    internalStructure: 'Proprietary RAD Bink container combining compressed intra/inter video frames and audio tracks.',
    technicalProperties: 'Heavy footprint and proprietary licensing make Bink unsuitable for lean offline Android APKs.',
    tools: 'RAD Video Tools',
    godotRepresentation: 'Avoid large bundled videos in v1. Use lightweight animated in-engine briefing panels (portraits, animated tactical maps, voiceover) or optional OGV clips later.',
    ipStatus: 'Original briefings required; no proprietary video files reused.',
    sourceNote: 'RAD Game Tools / ModEnc',
  },
];

export interface GameplaySystem {
  title: string;
  evidence: EvidenceType;
  ra2Behavior: string;
  godotApproach: string;
}

export const GAMEPLAY_SYSTEMS: GameplaySystem[] = [
  {
    title: 'Simulation Loop & Game Speed',
    evidence: 'VERIFIED_DOC',
    ra2Behavior: 'Fixed-step deterministic simulation where player speed settings change logic frames per second (roughly 15 FPS equivalent base pacing upward toward 30–60 FPS equivalent ticks). Exact per-notch counts require retail verification.',
    godotApproach: 'Decouple 20 Hz fixed simulation ticks (speed multiplier scales tick rate cleanly) from 60 Hz visual interpolation. Zero gameplay math in per-node _process().',
  },
  {
    title: 'Isometric World & Occlusion',
    evidence: 'VERIFIED_DOC',
    ra2Behavior: '2:1 diamond coordinate projection (60×30 px tiles) with integer elevation offsets subtracting from screen Y. Y-sorting layers ground shadows, buildings, units, projectiles, and aircraft.',
    godotApproach: 'Single source of truth inside WorldManager using math transforms matching a 128×64 px TileMapLayer stack. Deterministic sort keys and separate shadow/overlay passes.',
  },
  {
    title: 'Units & Taxonomy',
    evidence: 'ENG_RECOMMENDATION',
    ra2Behavior: 'Infantry, tanks, artillery, anti-air, harvesters, engineers, aircraft, naval units, and special units driven by cost, build time, HP, armor, speed, sight, weapon, and prerequisites.',
    godotApproach: 'Struct-of-arrays / typed Dictionary pools inside UnitManager paired with lightweight visual proxies. Only active visible units animate sprites each frame.',
  },
  {
    title: 'Combat & Damage Pipeline',
    evidence: 'VERIFIED_DOC',
    ra2Behavior: 'Weapon fires Projectile carrying a Warhead. Damage = BaseDamage × Warhead.Verses[TargetArmor] × SplashFalloff. Turret tracking, ROF cooldowns, and auto-acquire scans govern engagement.',
    godotApproach: 'Staggered target acquisition scans via a 2D spatial hash grid (never O(N²) every tick). Pooled projectiles and VFX prevent garbage/allocation spikes.',
  },
  {
    title: 'Base Construction & Power Grid',
    evidence: 'VERIFIED_DOC',
    ra2Behavior: 'Construction Yard projects valid build footprint radius. Power Plants supply net power; deficit triggers Low Power state (slower build queues, radar offline, powered defenses disabled).',
    godotApproach: 'BuildingManager tracks footprint occupancy grid, prerequisite bitmasks, repair ticks, and net power ledger. Changes trigger immediate HUD updates without polling.',
  },
  {
    title: 'Economy & Harvesting',
    evidence: 'VERIFIED_DOC',
    ra2Behavior: 'Ore fields (baseline ~25 credits/unit) and richer Gems (~50 credits/unit) are harvested by dedicated miners returning to Refineries to fund production queues continuously.',
    godotApproach: 'ResourceManager tracks field density cells, assigns closest safe refinery, and handles continuous per-tick credit drain during construction with pause-on-zero-credits behavior.',
  },
  {
    title: 'Strategic Enemy AI',
    evidence: 'ENG_RECOMMENDATION',
    ra2Behavior: 'Uses INI-defined taskforces, base-building scripts, and trigger teams. Often predictable without threat evaluation.',
    godotApproach: 'Multi-layer planner: Economy Keeper, Tech/Power Builder, Low-Frequency Threat Assessor (1–2s cadence), Counter-Unit Producer, and Coordinated Taskforce Controller.',
  },
];

export interface OpenSourceRef {
  project: string;
  license: string;
  scope: string;
  legalNote: string;
}

export const OPEN_SOURCE_REFS: OpenSourceRef[] = [
  {
    project: 'OpenRA (OpenRA/OpenRA)',
    license: 'GPLv3',
    scope: 'Data-driven Actor + Trait architecture, YAML configs, deterministic order queue, pathfinding, modular AI.',
    legalNote: 'Architectural reference only. Do not copy source code into a non-GPLv3 repository.',
  },
  {
    project: 'Phobos (Phobos-developers/Phobos)',
    license: 'GPLv3',
    scope: 'Open-source community DLL extension documenting RA2/YR mechanics edge cases and bug fixes.',
    legalNote: 'Reference only; relies on injecting into closed gamemd.exe.',
  },
  {
    project: 'Ares Extension',
    license: 'Mixed / Closed',
    scope: 'Historical YR modding framework showing desired feature scope and data extensibility.',
    legalNote: 'No code reuse permitted.',
  },
  {
    project: 'EA 2025 GPLv3 Releases',
    license: 'GPLv3',
    scope: 'Official source for TD, RA1, Renegade, Generals/Zero Hour. Red Alert 2 & Tiberian Sun were NOT released.',
    legalNote: 'Reference only for classic Westwood idioms; copyleft applies to copied code.',
  },
  {
    project: 'Chrono Divide',
    license: 'Proprietary',
    scope: 'Browser-based RA2-inspired clean-room implementation illustrating client-side simulation feasibility.',
    legalNote: 'Conceptual observation only; no code inspection/copying.',
  },
  {
    project: 'Godot Engine 4.5.1+',
    license: 'MIT',
    scope: 'Actual target execution engine (2D Isometric rendering, GDScript, Android export templates).',
    legalNote: 'Commercial-friendly; preserve MIT copyright attribution in LICENSES.md.',
  },
];

export interface CoreManagerSpec {
  name: string;
  domain: string;
  responsibility: string;
}

export const CORE_MANAGERS: CoreManagerSpec[] = [
  { name: 'GameManager', domain: 'Lifecycle', responsibility: 'State machine (Menu, Loading, Active, Paused, Win/Loss), settings, scene transitions.' },
  { name: 'WorldManager', domain: 'World', responsibility: 'Isometric transforms, map loading, elevation queries, Fog of War, buildability mask.' },
  { name: 'SimulationManager', domain: 'Core Loop', responsibility: '20 Hz fixed-tick loop, speed scaling, order queue, 2D spatial hash grid.' },
  { name: 'UnitManager', domain: 'Entities', responsibility: 'Typed unit data arrays, pooling, selection sets, batched visual proxy sync.' },
  { name: 'BuildingManager', domain: 'Base', responsibility: 'Footprint validation, yard radius, build queues, power ledger, repair ticks.' },
  { name: 'ResourceManager', domain: 'Economy', responsibility: 'Ore/gem cell depletion, harvester routing, credit storage & drain.' },
  { name: 'CombatManager', domain: 'Combat', responsibility: 'Staggered target scans, cooldowns, Verses armor multipliers, splash damage.' },
  { name: 'ProjectileManager', domain: 'VFX', responsibility: 'Pooled ballistic arcs, missiles, hitscan beams, impact bursts.' },
  { name: 'SelectionManager', domain: 'Input', responsibility: 'Tap, drag marquee, double-tap same type, move/attack/guard/stop orders.' },
  { name: 'CameraManager', domain: 'Viewport', responsibility: 'Two-finger pan, pinch zoom, clamped bounds, minimap jump, shake.' },
  { name: 'AudioManager', domain: 'Audio', responsibility: 'Throttled SFX/voice pools, music crossfade, priority channels.' },
  { name: 'SaveManager', domain: 'Storage', responsibility: 'Offline JSON/binary save slots in user://saves/.' },
  { name: 'MissionManager', domain: 'Campaign', responsibility: 'Objectives, scripted triggers, reinforcements, win/loss rules.' },
  { name: 'AIManager', domain: 'AI', responsibility: 'Economy upkeep, power-safe building, threat assessment, counter-unit squads.' },
];

export type RoadmapStatus =
  | 'VERIFIED'
  | 'IMPLEMENTED'
  | 'NOT STARTED'
  | 'BLOCKED';

export interface RoadmapRow {
  phase: string;
  deliverable: string;
  status: RoadmapStatus;
  gateNote: string;
}

export const ROADMAP_ROWS: RoadmapRow[] = [
  { phase: 'Phase 0', deliverable: 'Environment Capability & Access Audit', status: 'VERIFIED', gateNote: 'Godot 4.8, gdlint, JDK, Android SDK & gh absent locally' },
  { phase: 'Phase 1–3', deliverable: 'RA2 Format, Systems & Open-Source Research', status: 'IMPLEMENTED', gateNote: 'Approved by Project Owner' },
  { phase: 'Phase 4–6', deliverable: 'Godot 4.8, Compatibility GLES3 & Android 9+ Plan', status: 'IMPLEMENTED', gateNote: 'Approved: 20/30/60 Hz benchmark required' },
  { phase: 'Phase 7', deliverable: 'Godot 4.8 Project Tree (RED_ALERT_REBORN/)', status: 'IMPLEMENTED', gateNote: '5 JSON catalogs & 19 GDScript files passed static checks' },
  { phase: 'Stage 1', deliverable: 'Isometric Battlefield, Touch Camera, Base, Tanks, Infantry, Combat & VFX', status: 'IMPLEMENTED', gateNote: 'Unverified in Godot 4.8 runtime' },
  { phase: 'Stage 1 Tests', deliverable: 'Automated Suite (tests/run_stage1_tests.gd)', status: 'BLOCKED', gateNote: 'Awaiting Godot 4.8 Stable runner or GitHub Actions CI' },
  { phase: 'Stage 1 APK', deliverable: 'Android Debug APK (arm64-v8a, API 28+)', status: 'BLOCKED', gateNote: 'CI workflow pinned to 4.8-stable; no APK built yet' },
  { phase: 'Stage 2–8', deliverable: 'Full Units, Base Construction, Economy, AI, Campaign & Release', status: 'NOT STARTED', gateNote: 'Locked until Stage 1 acceptance tests pass' },
];

export const CI_WORKFLOW_SNIPPET = `name: Godot 4.8 Validate, Test & Android Debug APK
env:
  GODOT_VERSION: "4.8-stable"
  PROJECT_DIR: "RED_ALERT_REBORN"
  EXPORT_PRESET: "Android"
  APK_OUTPUT: "build/android/red-alert-reborn-debug.apk"
jobs:
  validate-test-build-android:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - uses: actions/setup-python@v5
        with: { python-version: "3.11" }
      - name: Run gdlint static validation
        run: |
          pip install --quiet "gdtoolkit==4.*"
          gdlint "$PROJECT_DIR/scripts" "$PROJECT_DIR/tests"
      - uses: actions/setup-java@v4
        with: { distribution: "temurin", java-version: "17" }
      - name: Set up Android SDK
        uses: android-actions/setup-android@v4
      - name: Install required Android SDK packages
        run: |
          SDK_DIR="\${ANDROID_SDK_ROOT:-\$ANDROID_HOME}"
          sdkmanager --sdk_root="\$SDK_DIR" "platform-tools" "platforms;android-35" "build-tools;35.0.0"
      - name: Install Godot 4.8 Stable & Export Templates
        run: |
          # Downloads Godot_v4.8-stable_linux.x86_64.zip + export_templates.tpz
      - name: Validate Project Import
        run: godot --headless --editor --quit --path "$PROJECT_DIR"
      - name: Run Stage 1 Automated Tests & 20/30/60 Hz Benchmarks
        run: godot --headless --path "$PROJECT_DIR" -s res://tests/run_stage1_tests.gd
      - name: Export ARM64 Debug APK (API 28+)
        run: godot --headless --verbose --path "$PROJECT_DIR" --export-debug "$EXPORT_PRESET" "$GITHUB_WORKSPACE/$APK_OUTPUT"
      - uses: actions/upload-artifact@v4
        with:
          name: red-alert-reborn-stage1-debug-apk
          path: \${{ env.APK_OUTPUT }}`;

export const FULL_REPORT_MARKDOWN = `# Red Alert Reborn — Technical Dossier & Stage 1 Status

Date: 2026-12-29
Engine: Godot Engine 4.8 Stable (Compatibility Renderer / OpenGL ES 3.0)
Target: Android 9+ (API 28+), ARM64, 3 GB RAM min / 4 GB preferred
Factions: Aegis Alliance vs Iron Pact
Status: Stage 1 implemented in RED_ALERT_REBORN/ — BLOCKED from VERIFIED pending Godot 4.8 CI execution & Android device testing.

## 0. Phase 0 Environment Audit (Directly Inspected)
${PHASE_ZERO_AUDIT.map((r) => `- ${r.capability}: ${r.measuredState} (${r.impact})`).join('\n')}

## 1. File Formats Researched (Public Documentation Only — Zero Retail Files Inspected)
${FILE_FORMATS.map(
  (f) => `### ${f.name} (${f.extensions}) [${EVIDENCE_LABELS[f.evidence]}]
- Purpose: ${f.purpose}
- Structure: ${f.internalStructure}
- Properties: ${f.technicalProperties}
- Tools: ${f.tools}
- Godot 4 Representation: ${f.godotRepresentation}
- IP Status: ${f.ipStatus}
- Sources: ${f.sourceNote}`
).join('\n\n')}

## 2. Gameplay Systems
${GAMEPLAY_SYSTEMS.map((s) => `### ${s.title} [${EVIDENCE_LABELS[s.evidence]}]\n- RA2 Analysis: ${s.ra2Behavior}\n- Godot 4 Approach: ${s.godotApproach}`).join('\n\n')}

## 3. Open-Source References & Licenses
${OPEN_SOURCE_REFS.map((r) => `- ${r.project} (${r.license}): ${r.scope} — ${r.legalNote}`).join('\n')}

## 4. Godot 4 Core Managers
${CORE_MANAGERS.map((m) => `- ${m.name} (${m.domain}): ${m.responsibility}`).join('\n')}

## 5. Roadmap Status
${ROADMAP_ROWS.map((r) => `- ${r.phase}: ${r.deliverable} [${r.status}] — ${r.gateNote}`).join('\n')}
`;
