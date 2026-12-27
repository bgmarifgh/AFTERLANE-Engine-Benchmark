# Godot 4 Survival Vertical Slice (Phase 3)

- **Target Engine:** Godot `4.4.1-stable`
- **Renderer:** Compatibility (`gl_compatibility` / OpenGL ES 3.0)
- **Language:** GDScript
- **Architecture:** `4×4` spatially chunked `MultiMeshInstance3D` (LOD0/LOD1 + shadow chunking), merged vertex-colored building & terrain meshes, batched 50-pickup `MultiMeshInstance3D`, `8×8` spatial-hash collision, allocation-free `TelemetryRecorder`
- **Status:** **Code & CI workflow updated — NOT yet built in GitHub Actions or physically tested on Redmi Note 7 Pro (Adreno 612, Android 10) for Phase 3.**

See [`../docs/GODOT_OPTIMIZATION_REPORT.md`](../docs/GODOT_OPTIMIZATION_REPORT.md) for the complete bottleneck analysis, optimizations, presets, and test instructions.

## Vertical Slice Controls (Phone & Desktop)
- **Move:** Bottom-left touch joystick (`WASD` / Arrow keys)
- **Look:** Drag right side of screen (left-mouse drag)
- **Switch Camera:** `TP Cam` / `FP Cam` button (`V` or `C`)
- **Jump:** `Jump` button (`Space`)
- **Sprint:** `Sprint` toggle (`Shift`)
- **Interact:** `Interact` button (`E`) — scavenge 50 supplies or light/extinguish campfire
- **Inventory:** `Bag` drawer — view Wood/Scrap & use Ration, Water, or Medkit
- **Quality Presets:** `Qual:Low / Bal / High` button (`Q`) — default is `Bal` (`80%` 3D scale, `512 px` hard shadows @ `52 m`)
- **Day/Night Toggle:** `Sky:ON / OFF` (`P`) — `120 s` full cycle
- **Telemetry:** `Perf` toggles full metrics panel vs compact FPS chip; `2m Run` starts 2m warm-up → 5m record; `JSON` exports `user://afterlane_slice_<unix>.json`

## Building on a Phone (GitHub Actions)
Run **Actions → Build Godot 4 Android Debug APK** (`.github/workflows/godot-build.yml`). It validates all GDScript files via `--check-only`, exports `afterlane-godot-debug.apk` (ARM64), verifies the signature and metadata with `apksigner` / `aapt2`, and uploads **`godot-android-debug-apk`** with `export.log` and `apk-build-info.txt`.
