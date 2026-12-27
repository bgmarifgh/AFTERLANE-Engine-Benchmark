# Godot 4 Survival Vertical Slice (v0.3)

- **Target Engine:** Godot `4.4.1-stable`
- **Renderer:** Compatibility (`gl_compatibility` / OpenGL ES 3.0)
- **Language:** GDScript
- **Character:** Rigged CC0 human survivor (`assets/characters/survivor.glb`, `14,999` tris, `24` bones, `1024×1024` albedo + `512×512` normal/ORM, `1.21 MB`) — see [`assets/characters/ATTRIBUTION.md`](assets/characters/ATTRIBUTION.md)
- **Architecture:** `4×4` spatially chunked `MultiMeshInstance3D` (LOD0/LOD1 + shadow chunking), merged vertex-colored building & terrain meshes, batched 50-pickup `MultiMeshInstance3D`, `8×8` spatial-hash collision, allocation-free `TelemetryRecorder`
- **Status:**
  - `v0.2.0` user-reported baseline on Redmi Note 7 Pro: **43.8 FPS avg · 41.2 FPS 1% low · 29.6 MiB · 70 draw calls** (known issue: HUD buttons ignored touch).
  - `v0.3.0`: **Code & CI workflow updated — NOT yet built in GitHub Actions or physically tested on Redmi Note 7 Pro.**

See [`../docs/GODOT_OPTIMIZATION_REPORT.md`](../docs/GODOT_OPTIMIZATION_REPORT.md) for optimization details, character specs, touch-fix root cause, presets, and test instructions.

## Vertical Slice Controls (Phone & Desktop)
- **Move:** Bottom-left multi-touch joystick (`WASD` / Arrow keys) — gentle tilt walks, full tilt jogs
- **Look:** Drag right side of screen (left-mouse drag)
- **Switch Camera:** `TP Cam` / `FP Cam` button (`V` or `C`) — TP features a skippable 3.2 s hero spawn intro; FP hides body (keeps shadow) with matching forearms/hands
- **Zoom (TP):** `-` / `+` buttons (mouse wheel)
- **Jump:** `Jump` button (`Space`)
- **Sprint:** `Sprint` toggle (`Shift`)
- **Interact:** `Interact` button (`E`) — scavenge 50 supplies or light/extinguish campfire
- **Inventory:** `Bag` drawer — view Wood/Scrap & use Ration, Water, or Medkit
- **Quality Presets:** `Qual:Low / Bal / High` button (`Q`) — default is `Bal` (`80%` 3D scale, `512 px` hard shadows @ `52 m`)
- **Day/Night Toggle:** `Sky:ON / OFF` (`P`) — `120 s` full cycle
- **Telemetry:** `Perf` toggles full metrics panel vs compact FPS chip; `2m Run` starts 2m warm-up → 5m record; `JSON` exports `user://afterlane_slice_<unix>.json`

## Building on a Phone (GitHub Actions)
Run **Actions → Build Godot 4 Android Debug APK** (`.github/workflows/godot-build.yml`). It imports `survivor.glb`, validates all GDScript files via `--check-only`, exports `afterlane-godot-debug.apk` (ARM64), verifies the signature and metadata with `apksigner` / `aapt2`, and uploads **`godot-android-debug-apk`** with `export.log` and `apk-build-info.txt`.
