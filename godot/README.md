# Godot 4 Survival Vertical Slice (v0.4.1)

- **Target Engine:** Godot `4.4.1-stable`
- **Renderer:** Compatibility (`gl_compatibility` / OpenGL ES 3.0)
- **Language:** GDScript
- **Character:** Rigged CC0 human survivor (`assets/characters/survivor.glb`, `23,999` tris, `CULL_BACK`, baked `TANGENT`s, `24` bones, `2048×2048` albedo + `1024×1024` normal + `512×512` ORM, `2.44 MB`) — see [`assets/characters/ATTRIBUTION.md`](assets/characters/ATTRIBUTION.md)
- **Idle System (v0.4.1):** 21 precomputed, IK-verified idle animations (`idle_poses.gd` + `idle_controller.gd`) with weighted random selection, cooldowns, planted-foot contrapposto (`0.00 cm` foot drift), exterior pocket-flap rests (zero clipping), outward arm-lift waypoints, and a lightweight `SkeletonModifier3D` head/neck micro-gaze layer (auto-disabled during movement).
- **Architecture:** `4×4` spatially chunked `MultiMeshInstance3D` (LOD0/LOD1 + shadow chunking), merged vertex-colored building & terrain meshes, batched 50-pickup `MultiMeshInstance3D`, `8×8` spatial-hash collision, allocation-free `TelemetryRecorder` with idle-vs-moving FPS/object diagnostics
- **Status:**
  - `v0.2.0` user-reported baseline on Redmi Note 7 Pro: **43.8 FPS avg · 41.2 FPS 1% low · 29.6 MiB · 70 draw calls** (dead HUD buttons).
  - `v0.3.0` user screenshots reported FPS varying **`17.5–29.3 FPS`** depending on scene (and moving vs standing still).
  - `v0.4.1`: **Code & 21-state idle system updated — NOT yet built in GitHub Actions or physically tested on Redmi Note 7 Pro.**

See [`../docs/GODOT_OPTIMIZATION_REPORT.md`](../docs/GODOT_OPTIMIZATION_REPORT.md) for the v0.4 character realism overhaul, FPS variance investigation, diagnostics, and test instructions.

## Vertical Slice Controls (Phone & Desktop)
- **Move:** Bottom-left multi-touch joystick (`WASD` / Arrow keys) — calibrated to measured `1.52 m/s` walk / `2.75 m/s` run strides
- **Look:** Drag right side of screen (left-mouse drag)
- **Switch Camera:** `TP Cam` / `FP Cam` button (`V` or `C`) — TP features a skippable `2.6 s` spawn intro, velocity look-ahead, and sprint FOV kick (`64° → 68°`); FP hides body (keeps shadow) with matching forearms/hands + thumb silhouettes
- **Zoom (TP):** `-` / `+` buttons (mouse wheel)
- **Jump:** `Jump` button (`Space`)
- **Sprint:** `Sprint` toggle (`Shift`)
- **Interact:** `Interact` button (`E`) — scavenge 50 supplies or light/extinguish campfire
- **Inventory:** `Bag` drawer (preserved from Phase 3) — view Wood/Scrap & use Ration, Water, or Medkit
- **Quality Presets:** `Qual:Low / Bal / High` button (`Q`) — default is `Bal` (`80%` 3D scale, `512 px` hard shadows @ `52 m`)
- **Day/Night Toggle:** `Sky:ON / OFF` (`P`) — `120 s` full cycle
- **Telemetry:** `Perf` toggles full metrics panel (now incl. `Idle` vs `Move` FPS, `Objs`, `VRAM`, `Char` state/speed) vs compact FPS chip; `2m Run` starts 2m warm-up → 5m record; `JSON` exports `user://afterlane_slice_<unix>.json`

## Building on a Phone (GitHub Actions)
Run **Actions → Build Godot 4 Android Debug APK** (`.github/workflows/godot-build.yml`). It imports `survivor.glb`, validates all GDScript files via `--check-only`, exports `afterlane-godot-debug.apk` (ARM64), verifies the signature and metadata with `apksigner` / `aapt2`, and uploads **`godot-android-debug-apk`** with `export.log` and `apk-build-info.txt`.
