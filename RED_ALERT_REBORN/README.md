# Red Alert Reborn — Godot 4.8 Stable (Stage 1 Prototype)

Modern HD 2D Isometric RTS inspired by classic real-time strategy gameplay, built with **original IP** (**Aegis Alliance** vs **Iron Pact**), **Godot Engine 4.8 Stable**, **GDScript**, and the **Compatibility Renderer (OpenGL ES 3.0)** targeting Android 9+ (ARM64).

## Run Locally (Godot 4.8 Stable)
1. Open Godot Engine **4.8 Stable**.
2. Import `RED_ALERT_REBORN/project.godot`.
3. Press **Run** (F5) to launch `res://scenes/main/main.tscn`.

## Run Automated Headless Tests
```bash
godot --headless --path RED_ALERT_REBORN -s res://tests/run_stage1_tests.gd
```

## Export Android Debug APK
Requires Godot 4.8 Stable export templates, JDK 17, and Android SDK (API 28 min / API 35 target):
```bash
mkdir -p build/android
godot --headless --verbose --path RED_ALERT_REBORN --export-debug "Android" "$PWD/build/android/red-alert-reborn-debug.apk"
```

Or trigger `.github/workflows/godot-android-ci.yml` on GitHub Actions.
