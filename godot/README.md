# Godot 4 Survival Vertical Slice — Environment Phase E1 (v0.5.0-e1)

- **Target Engine:** Godot `4.4.1-stable`
- **Renderer:** Compatibility (`gl_compatibility` / OpenGL ES 3.0)
- **Language:** GDScript
- **World Scope (E1):** Active sector `(0, 0)` (`256 m × 256 m`) of the documented `2 km × 2 km` target (`8 × 8` sectors of `256 m` inside a `2,048 m` grid). Varied elevation terrain (`0.00–17.77 m`) with `7`-sampler ES 3.0 splat shader (`grass`, `forest`, `dirt`, gravel aggregate `road`, `rock`), curving rural **dirt-and-gravel road** (worn tire ruts, center crown, gravel shoulders), dirt trails, distant horizon hills (`124–445 m`, `0` shadows), weathered 3-surface PBR shelter with foundation skirt, mixed-species alpha-cutout trees (`spruce`, `pine`, `broadleaf`), `110` chunked woodland bushes, `320` chunked grass tufts (strict preset draw-distance caps), `ProceduralSkyMaterial` day/night cycle (`120 s`), and `7` CC0 Poly Haven photogrammetry `.glb` props (`1.01 MB`) — see [`assets/environment/ATTRIBUTION.md`](assets/environment/ATTRIBUTION.md).
- **Character:** Rigged CC0 human survivor (`assets/characters/survivor.glb`, `23,999` tris, `CULL_BACK`, baked `TANGENT`s, `24` bones, `2.44 MB`) — see [`assets/characters/ATTRIBUTION.md`](assets/characters/ATTRIBUTION.md)
- **Idle System (v0.4.1):** 21 precomputed, IK-verified idle animations (`idle_poses.gd` + `idle_controller.gd`) + `SkeletonModifier3D` head/neck micro-gaze layer (auto-disabled during movement).
- **Architecture:** `4×4` spatially chunked `MultiMeshInstance3D` (trees LOD0/LOD1 + shadow chunking, rocks LOD0/LOD1, bushes & grass with `visibility_range_end` caps + `+46 m` half-diagonal safety margin), `8×8` spatial-hash collision (shelter walls + trees + boulders + bushes + hero clearing props + fire pit), batched 50-pickup `MultiMeshInstance3D`, allocation-free `TelemetryRecorder` with idle-vs-moving FPS/object diagnostics.
- **Status:**
  - `v0.2.0` user-reported baseline on Redmi Note 7 Pro: **43.8 FPS avg · 41.2 FPS 1% low · 29.6 MiB · 70 draw calls** (dead HUD buttons).
  - `v0.3.0` user screenshots reported FPS varying **`17.5–29.3 FPS`** depending on scene (and moving vs standing still).
  - `v0.5.0-e1`: **E1 environment foundation & CC0 assets complete — NOT yet built in GitHub Actions or physically tested on Redmi Note 7 Pro.**

See [`../docs/GODOT_OPTIMIZATION_REPORT.md`](../docs/GODOT_OPTIMIZATION_REPORT.md) for E1 architecture, shader budget, CC0 asset stats, known limits, and test instructions.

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
