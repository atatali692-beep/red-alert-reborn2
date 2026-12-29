# Test & Validation Report

**Date:** 2026-12-29  
**Engine Target:** Godot Engine **4.8 Stable** (`gl_compatibility` / OpenGL ES 3.0)

## 1. Executed Locally Inside Container

| Check | Method | Result |
| :--- | :--- | :--- |
| JSON Data Catalog Integrity | `python3` JSON parse & cross-ref check (`factions`, `weapons`, `warheads`, `units`, `buildings`, `stage1_skirmish`) | **PASS** (5 JSON files, 0 broken references) |
| GDScript Basic Static Sanity | `python3` bracket balance, `res://` existence, & Godot-3 syntax scan across `RED_ALERT_REBORN/` | **PASS** (19 `.gd` files, 0 errors) |
| Web Dossier Build & Type Check | `compile_applet` + `lint_applet` | Verified before turn completion |
| CI Workflow & `gdlint` Mirror Check | `python3` check on `.github/workflows/godot-android-ci.yml` + 19 `.gd` files | **PASS** (0 lines > 100 chars, canonical member order, no `tools` pkg, no `\|\| true`) |

## 2. CI Run History & Fixes

- **Commit `88d838fad0fc4b03a83e456a1a67fbf45e436058`:** Failed at `Set up Android SDK` (`Failed to find package 'tools'`). Fixed by moving to `android-actions/setup-android@v4`, fixing all 44 GDScript line-length violations + member ordering, and removing `|| true` from `gdlint`.
- **Commit `fc0510818d346bd96fe773e64ffe3b92ecaf0604` (Run `52528779706`):**
  - `gdlint` static validation: **PASS** (verified from owner logs)
  - JDK 17 setup: **PASS** (verified from owner logs)
  - `Set up Android SDK`: **FAIL** — YAML multiline `packages:` block passed as a single package argument to `sdkmanager`.
- **Latest Verified CI Progress (Owner Logs):**
  - `gdlint` static validation: **PASS**
  - JDK 17 setup: **PASS**
  - Android SDK setup & package install (`platform-tools`, `platforms;android-35`, `build-tools;35.0.0`): **PASS**
  - Godot 4.8 Stable headless project import: **PASS**
  - Stage 1 tests (`-s res://tests/run_stage1_tests.gd`): **FAIL** — `Compile Error: Identifier not found: DataRegistry` at `res://scripts/units/unit_manager.gd:21` (autoload singletons are not in compile-time scope during `godot --headless -s`).
- **Root-Cause Fix Applied:**
  - Added `RED_ALERT_REBORN/scripts/core/services.gd` (`class_name Services`) for safe runtime autoload lookup via scene tree (`get_node_or_null("/root/...")`).
  - Eliminated **all** bare `DataRegistry` and `GameManager` identifiers across every script (verified `0` remaining via grep/Python AST-free check).
  - Added optional dependency injection (`set_dependencies`) on `UnitManager` and `BuildingManager`.
  - Updated `GameManager.GameState` references to use `preload("res://scripts/core/game_manager.gd").GameState`.
  - Expanded `run_stage1_tests.gd` to initialize dependencies first, verify buildings/footprints/power, selection, group movement, projectile Verses damage, lethal destruction, and `20 / 30 / 60 Hz` tick stepping; exits with code `1` if `_passes == 0` or `_failures > 0`.
- **Commit `d3cf13668a3dd27130d9f61baec4dd76dca081d3` (Run `52531942585`, job `162527374270`):**
  - Steps 1–14 **PASS** (verified via GitHub Actions API): `gdlint`, JDK 17, Android SDK setup, Godot 4.8 Stable install & cache, keystore/editor settings, headless project import, and **Stage 1 automated GDScript tests & tick benchmarks (`run_stage1_tests.gd`)**.
  - Step 15 `Export Android debug APK (ARM64, API 28+)` **FAIL** (exit code 1 in 2s); Step 16 artifact upload **SKIPPED**. Raw logs returned HTTP 403 without repo admin auth.
  - **Root causes verified directly against `godotengine/godot` tag `4.8-stable` source:**
    1. `editor/export/android_sdk_manager.cpp:60-67, 702-715` hard-requires `platform-tools`, `build-tools/36.1.0`, `platforms/android-36`, and `cmdline-tools/latest` (workflow previously installed API 35 / `35.0.0` only).
    2. `platform/android/export/export_plugin.cpp:2064-2102, 2148-2149, 2907-2916` marks `gradle_build/min_sdk` and `gradle_build/target_sdk` as `p_required = true`, rejecting non-empty values when `gradle_build/use_gradle_build=false`.
  - **Fixes applied:**
    - Updated `.github/workflows/godot-android-ci.yml` to install and verify `platform-tools`, `platforms;android-36`, `build-tools;36.1.0`, and `cmdline-tools;latest` (plus `adb` and `apksigner`).
    - Updated `RED_ALERT_REBORN/export_presets.cfg` to clear `gradle_build/min_sdk=""` and `gradle_build/target_sdk=""` (using official Godot 4.8 template defaults: `minSdk 24` supporting Android 9+ / API 28+, `targetSdk 36`, `arm64-v8a` only).
- **Pending External Action:** Push these two fixes to GitHub `main` to trigger the next Actions run.

## 3. Verification Status

- Stage 1 automated GDScript test & tick benchmark (`res://tests/run_stage1_tests.gd`) — **PASS** on GitHub Actions (`52531942585`)
- Android ARM64 debug APK export & artifact verification — **BLOCKED** (awaiting re-run after SDK 36 + preset fix; no APK produced yet)
- Live gameplay verification & `20 / 30 / 60 Hz` real-device profiling — **BLOCKED**
