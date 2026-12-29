# Known Issues, Risks & Limitations

| ID | Category | Issue / Limitation | Severity | Mitigation / Next Step |
| :--- | :--- | :--- | :--- | :--- |
| KI-001 | Environment | Godot 4 binary is not installed in this AI Studio container | High | Execute project import, GDScript tests, and exports via GitHub Actions CI or local workstation |
| KI-002 | Environment | Android SDK, JDK, Gradle, and `adb` are unavailable here | High | Use `.github/workflows/godot-android-ci.yml` for APK builds; test on real physical Android devices |
| KI-003 | Environment | Workspace is not connected to a GitHub remote and `gh` CLI is absent | Medium | Export/sync repository to GitHub manually or via workspace integration |
| KI-004 | Research | No original retail RA2 / Yuri's Revenge archives inspected | Medium | All format details rely on public modding specs (ModEnc, Shikadi, PPM); no asset extraction attempted |
| KI-005 | Legal / Scope | Official Red Alert 2 source code remains closed-source (omitted from EA's 2025 GPLv3 releases) | Info | Clean-room Godot 4 architecture built from public documentation and original code |
| KI-006 | Performance | 60 FPS target with 120–200 units is currently unverified | High | Profile early in Stage 1 & Stage 2 on mid-range and budget Android hardware using Godot Profiler |
| KI-007 | Mobile UX | Multi-unit box selection conflicts with single-finger camera drag | Medium | Standardize two-finger pan / pinch zoom + explicit one-hand mode toggle (`Select | Pan`) |
| KI-008 | CI Compliance | Debug keystore & signing secrets are not yet configured | Medium | Add release keystore as GitHub Repository Secrets before Stage 8 production builds |
| KI-009 | Documentation | `RED_ALERT_REBORN/README.md` line 16 still references `API 35 target` (stale vs Godot 4.8 SDK 36 requirement) | Low | Tracked per directive; do not edit until approved |
| KI-010 | Verification | Live in-engine Godot screenshots & Android hardware profiling cannot execute inside this container | High | Validate via Godot 4.8 desktop / GitHub Actions CI before approving Stage 2 |
| KI-011 | Art Fidelity | Vehicles currently use 8 baked painted compass directions (unified hull+turret) rather than 32-facing split hull/turret layers; infantry use 2 states (idle/fire) | Medium | Evaluate expanding to 16/32 split hull+turret + dedicated walk-cycle frames during Stage 2–7 after VRAM/APK profiling |
| KI-012 | CI Workflow | `.github/workflows/godot-android-ci.yml` does not yet invoke `python3 RED_ALERT_REBORN/tools/validate_assets.py` | Low | Add step in next approved CI update |

