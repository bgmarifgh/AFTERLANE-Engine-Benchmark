# Godot 4 Survival Vertical Slice — Environment Phase E4 (v0.8.0-e4)

- **Target Engine:** Godot `4.4.1-stable`
- **Renderer:** Compatibility (`gl_compatibility` / OpenGL ES 3.0)
- **Language:** GDScript
- **World Scope (E4):** Active sector `(0, 0)` (`256 m × 256 m`, seed `133742`) of the documented `2 km × 2 km` target (`8 × 8` sectors of `256 m` inside a `2,048 m` grid). Extends E1 terrain, dirt-and-gravel road, shelter, horizon ridge skirt, `120 s` day/night cycle, E2 wilderness (`760` trees / `6` variants / `3` LODs, `3` trails, props), and E3 *Millbrook Crossing* (`7` buildings, car at `(14.8, 14.1)`) with **Westgate Depot industrial zone** (`3` buildings incl. enterable `Factory_Hall`, `3` silos/tanks, `6` containers, `2` static freight trucks, drums/pallets, fences, paved spur), **Oakridge Farms** (`3` buildings incl. enterable `Barn_Main`, grain silo, `4` distinct fields, `8` hay bales, `2` static tractors, wild grass patches, split-rail fences with wall-box colliders, drainage ditch + piped culvert), **roadside transition details** (`2` wrecks, `4` damaged asphalt patches, `8` utility poles + drooping cables, `4` signs), **Millbrook Creek river** (`0`-sampler procedural GLES3 shader) with **3 bridges** (drivable concrete `Main Bridge`, bollard-protected timber `Ped Bridge`, drivable timber `Farm Bridge`), unified `sample_support_height` physics/camera clamping, and an **updated circular survival minimap** (`minimap.gd`). See [`assets/environment/ATTRIBUTION.md`](assets/environment/ATTRIBUTION.md) and [`assets/town/ATTRIBUTION.md`](assets/town/ATTRIBUTION.md).
- **Character:** Rigged CC0 human survivor (`assets/characters/survivor.glb`, `23,999` tris, `CULL_BACK`, baked `TANGENT`s, `24` bones, `2.44 MB`) + **seated driving pose** — see [`assets/characters/ATTRIBUTION.md`](assets/characters/ATTRIBUTION.md)
- **Idle System (v0.4.1):** 21 precomputed, IK-verified idle animations (`idle_poses.gd` + `idle_controller.gd`) + `SkeletonModifier3D` head/neck micro-gaze layer (auto-disabled during movement/driving).
- **Architecture:** `4×4` (`64 m`) chunks for trees (**3-tier LOD0/LOD1/LOD2** + shadow chunking), rocks, logs, stumps, and bushes (`+46 m` margin); **`8×8` (`32 m`) micro-chunks** for zero-collision ferns, grass, branches, stones, and leaf litter (`+23 m` margin); `8×8` spatial-hash collision + 6-circle vehicle collision; batched 50-pickup `MultiMeshInstance3D`; allocation-free `TelemetryRecorder` with `idle_vs_moving`, `open_vs_dense_forest`, `town_vs_forest_driving`, **`e4_districts`**, and **`debug_diagnostics`** profiling.
- **Status:**
  - `v0.2.0` user-reported baseline on Redmi Note 7 Pro: **43.8 FPS avg · 41.2 FPS 1% low · 29.6 MiB · 70 draw calls** (dead HUD buttons).
  - `v0.3.0` user screenshots reported FPS varying **`17.5–29.3 FPS`** depending on scene (and moving vs standing still).
  - `v0.8.0-e4`: **E4 (Industrial Zone + Farmland + River & 3 Bridges + Updated Minimap) statically verified — NOT yet built in GitHub Actions or physically tested on Redmi Note 7 Pro.**

See [`../docs/GODOT_OPTIMIZATION_REPORT.md`](../docs/GODOT_OPTIMIZATION_REPORT.md) (Section 14) for E4 district layout, bridge clearance checks, static fixes, honest comparison, and device test checklist.

## Vertical Slice Controls (Phone & Desktop)

### On Foot
- **Move:** Bottom-left multi-touch joystick (`WASD` / Arrow keys) — calibrated to measured `1.52 m/s` walk / `2.75 m/s` run strides
- **Look:** Drag right side of screen (left-mouse drag)
- **Switch Camera:** `TP Cam` / `FP Cam` button (`V` or `C`)
- **Zoom (TP):** `-` / `+` buttons (mouse wheel)
- **Jump / Sprint:** `Jump` (`Space`) / `Sprint` toggle (`Shift`)
- **Interact:** `Interact` (`E`) — enter car, scavenge 50 supplies, or light/extinguish campfire
- **Inventory:** `Bag` drawer (preserved from Phase 3) — view Wood/Scrap & use Ration, Water, or Medkit

### Driving (Multi-Touch Hold HUD)
- **Steer:** Bottom-left `◀` / `▶` hold buttons (`A`/`D` or `Left`/`Right`)
- **Pedals:** Bottom-right `REV`, `BRK`, `GAS` hold buttons (`S`/`Down`, `Space`, `W`/`Up`)
- **Speedometer:** Bottom-center compact display (`KM/H`, gear `N/R/1-4`, surface badge, RPM bar)
- **Actions:** `Exit` (`E`), `Chase`/`Cabin` camera (`V`/`C`), `Lights:ON/OFF` (`L`), `Recover` to nearest road (`R`)
- **Look (Chase):** Drag screen to orbit camera around car (auto-recenters when moving)

### Minimap (Top-Right)
- **Zoom:** `-` / `+` buttons (`34 / 56 / 88 / 128 m` world radius)
- **Orientation:** `N` / `H` toggle (North-up vs player/car Heading-up) with rotating `N` badge
- **Collapse:** `×` minimizes to compact `Map` chip; tap `Map` to expand
- **Markers:** White player arrow, cyan vehicle icon (clamped to rim), campfire dot, shelter, town/industrial/farm building footprints, river, irrigation ditch, 4 crop fields, 3 bridges, discovered POI dots

### Shared
- **Quality Presets:** `Qual:Low / Bal / High` button (`Q`) — default is `Bal` (`80%` 3D scale, `512 px` hard shadows @ `52 m`; car `SpotLight3D` beams and `E4ReedsAndWeeds` disable on `Low`)
- **Day/Night Toggle:** `Sky:ON / OFF` (`P`) — `120 s` full cycle
- **Telemetry & Diagnostics:** `Perf` toggles full metrics & live diagnostics (`Scene`, `Town`, `Car`, `E4`, `Plr`, `Map`) vs compact FPS chip; `2m Run` starts 2m warm-up → 5m record; `JSON` exports `user://afterlane_slice_<unix>.json`

## Building on a Phone (GitHub Actions)
Run **Actions → Build Godot 4 Android Debug APK** (`.github/workflows/godot-build.yml`). It imports all assets, validates all 14 GDScript files via `--check-only`, exports `afterlane-godot-debug.apk` (ARM64, `versionCode 10`, `0.8.0-e4`), verifies the signature and metadata with `apksigner` / `aapt2`, and uploads **`godot-android-debug-apk`** with `export.log` and `apk-build-info.txt`.
