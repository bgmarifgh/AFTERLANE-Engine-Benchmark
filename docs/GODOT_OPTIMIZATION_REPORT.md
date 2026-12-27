# AFTERLANE — Phase 3 Godot 4.4.1 Optimization & Vertical Slice Report

> **Important Status Notice:** All optimizations below have been implemented and statically checked in code, **NOT** physically benchmarked on the Redmi Note 7 Pro yet. No FPS gain is claimed until real-device telemetry JSON runs are recorded.

---

## 1. Reference Device & Previous Physical-Device Baseline

- **Device:** Redmi Note 7 Pro (Snapdragon 675, Adreno 612, Android 10, ARM64, ~5.5 GiB RAM)
- **Renderer:** Godot `4.4.1-stable` Compatibility (`gl_compatibility` / OpenGL ES 3.0)
- **Target:** Stable **30 FPS** minimum (`33.3 ms` frame budget), stretch goal **40–60 FPS** where achievable

| Metric | Previous Physical Baseline (User-Reported) | Phase 3 Status |
|---|---|---|
| Average FPS | ~24 FPS | **Pending physical test** |
| 1% Low FPS | ~18.4 FPS | **Pending physical test** |
| P50 Frame Time | ~38.9 ms | **Pending physical test** |
| P95 Frame Time | ~50.0 ms | **Pending physical test** |
| P99 Frame Time | ~54.4 ms | **Pending physical test** |

---

## 2. Bottlenecks Identified in Previous `godot/` Benchmark

1. **Full FHD+ 3D Render Resolution (`scaling_3d/scale = 1.0`):** Rendering lit PBR, shadows, fog, and filmic tonemapping at native `2340×1080` (~2.53 M pixels/frame) saturates Adreno 612 tile fill-rate and memory bandwidth.
2. **No Frustum Culling Across Giant Single `MultiMeshInstance3D` Nodes:** All 500 tree trunks, 500 canopies, and 100 rocks lived in 3 world-spanning (`256 m × 256 m`) MultiMesh nodes. Each single giant AABB defeated frustum culling, forcing Adreno 612 to transform and shade off-screen trees/rocks in both main and shadow passes.
3. **50 Separate `MeshInstance3D` Target Nodes (+ Shadow Casters):** Every collectible target box issued its own main draw call and shadow draw call (up to ~100 draw calls) plus per-frame rotation over all 50 nodes.
4. **14 Separate Building `MeshInstance3D` Meshes & Unique Materials:** Every concrete wall, slab, roof, and crate instantiated its own `StandardMaterial3D` (~12 material binds + ~24 main/shadow draw calls).
5. **Oversized Shadow Pass & 5-Tap PCF Filtering:** `directional_shadow_max_distance = 140 m` at `1024×1024` with `soft_shadow_filter_quality = 1` (5-tap PCF) plus ground and rock shadow casting caused heavy fragment ALU and wasted shadow-pass vertex work.
6. **Expensive PBR BRDF & Per-Layer Tree Draw Calls:** Separate trunk + canopy `MultiMesh` layers doubled draw calls and vertex binds; default Burley diffuse + GGX specular ran on 100% matte bark/foliage/rocks/terrain.
7. **Per-Frame GDScript Allocation & Boxed Sorting:** `_frame_ring.slice()` + element-by-element copy into `Array[float]` every 0.25 s, plus unreserved `_recorded_frames.append()` calls created avoidable CPU/memory overhead.
8. **Slow Cold-Start Procedural Texture Loop:** `65,536` GDScript `img.set_pixel()` calls in `_make_grid_texture()` slowed startup.
9. **Linear O(600) Collision Scan Every Frame:** `world_layout.gd` checked every tree and rock against the player every tick.
10. **Unthrottled Day/Night Uniform Churn & Default 60 Hz Physics:** Environment and sun properties updated every frame; physics ticked at 60 Hz despite deterministic non-rigidbody collision.

---

## 3. Optimizations Applied (Expected Effect — Unverified Until Device Run)

| Optimization | File(s) | Expected Effect |
|---|---|---|
| **3D resolution scaling (`0.70` / `0.80` default / `1.00`)** with bilinear filter, keeping 2D HUD crisp native resolution | `project.godot`, `main.gd` | **High** — `0.80` cuts 3D pixel fill count by **36%**; `0.70` cuts by **51%** on Adreno 612 |
| **`4×4` spatially chunked `MultiMeshInstance3D` (64 m chunks)** with chunk-local transforms & tight AABBs | `world_layout.gd`, `main.gd` | **High** — enables real frustum culling of off-screen forest/rocks in both main and shadow passes |
| **2-level procedural LOD (`LOD0` / `LOD1`) + distance culling**, toggled at 4 Hz (zero alpha dither fade) | `mesh_factory.gd`, `main.gd` | **Medium–High** — far trees drop from 2-tier 6-sided pine to 4-sided silhouette; far chunks hidden completely |
| **Merged single-mesh trees (trunk + canopy)** with vertex colors | `mesh_factory.gd` | **Medium** — halves tree `MultiMesh` layers (2 → 1 per chunk) and material binds |
| **Merged abandoned shelter mesh** (1 draw call main + 1 shadow) | `mesh_factory.gd` | **Medium** — cuts ~24 building draw calls and ~12 materials down to **2 draw calls** |
| **Single `MultiMeshInstance3D` for all 50 pickups** (`use_colors = true`, `cast_shadow = OFF`) + 1 floating beacon | `main.gd`, `mesh_factory.gd` | **High** — cuts ~50–100 draw calls down to **1 draw call** (O(1) hide on pickup) |
| **Shared matte vertex-color `StandardMaterial3D`** (`DIFFUSE_LAMBERT`, `SPECULAR_DISABLED`) | `mesh_factory.gd` | **Medium** — eliminates GGX specular math & minimizes shader/uniform state switches on ES 3.0 |
| **Shadow pass tuning**: hard 1-tap shadows (`soft_shadow_filter_quality = 0`), `512 px` @ `52 m` default (`Bal`), `OFF` in `Low`, `1024 px` @ `85 m` in `High`; ground, rocks & pickups never cast shadows; shadow casting enabled only on nearby tree chunks | `project.godot`, `main.gd` | **High** — cuts shadow-pass vertices & fragment PCF fetches drastically while keeping sharper nearby shadows |
| **Camera `far = 165 m` (`Bal`)**, `135 m` (`Low`), `200 m` (`High`), matched to fog | `main.gd` | **Low–Medium** — reduces distant overdraw & tightens depth precision |
| **Removed 65k-pixel `set_pixel()` boot texture loop** in favor of vertex-colored terrain `ArrayMesh` | `mesh_factory.gd` | **Medium (load time)** — eliminates startup stall and ground texture fetches |
| **Allocation-free `TelemetryRecorder`** (`PackedFloat32Array` native `.sort()`, pre-sized 72k recording buffer) | `telemetry.gd` | **Low–Medium (P95/P99)** — removes periodic GDScript `Array[float]` copy/sort spikes |
| **`8×8` spatial hash collision grid** (`32 m` cells) | `world_layout.gd` | **Low (CPU)** — player checks only nearby cells instead of all 600 props |
| **Throttled `10 Hz` day/night updates**, `physics_ticks_per_second = 30`, `anisotropic_filtering_level = 0`, `msaa_3d = 0` | `project.godot`, `main.gd` | **Low** — reduces CPU wakeups & redundant uniform updates |
| **Delta clamping (`<= 0.1 s`)** for movement/survival while recording raw frame ms for telemetry | `main.gd` | **Stability** — prevents teleport/death after Android background pause |

### Live Quality Presets (Cycle with `Qual` button or `Q` key)

| Preset | 3D Scale | Shadows | Tree LOD0 / LOD1 | Rock LOD0 / Max | Cam Far | Tonemapper |
|---|---:|---|---|---|---|---|
| **Low** | `70%` | `OFF` | `30 m` / `78 m` | `28 m` / `54 m` | `135 m` | Linear |
| **Bal** *(default)* | `80%` | `512 px` @ `52 m` (hard) | `42 m` / `108 m` | `34 m` / `72 m` | `165 m` | Filmic |
| **High** | `100%` | `1024 px` @ `85 m` (hard) | `56 m` / `145 m` | `48 m` / `105 m` | `200 m` | Filmic |

---

## 4. Phase 3 Survival Vertical Slice Features

Strictly local single-session prototype (no multiplayer, auth, backend, or fake persistence):

- **Outdoor environment (`256 m × 256 m`, seed `133742`):** Rolling terrain heightfield with a flat clearing, cracked abandoned roadside lane, 500 chunked trees (deterministic scale & foliage tint), 100 chunked rocks, 1 abandoned concrete shelter with doorway/window/workbench, and 1 interactive campfire pad outside the doorway.
- **Switchable First-Person & Third-Person camera (`TP Cam / FP Cam` or `V`/`C`):**
  - TP: smooth orbit spring-arm clamped above terrain and pulled inside walls.
  - FP: eye-level camera with subtle head-bob, center crosshair, player mesh set to `SHADOWS_ONLY` so shadow remains grounded without clipping.
- **Movement & survival controls (`>=48×48` touch targets):** Multi-touch virtual joystick, right-side camera drag, **Sprint** (uses Stamina), **Jump** (`Space`), **Interact** (`E`), **Bag** drawer (`Wood`, `Scrap`, usable `Ration +28 FD`, `Water +32 WT`, `Medkit +30 HP`).
- **50 scavengable pickups:** Wood Scrap, Salvage Metal, Ration Pack, Water Canteen, Medkit (batched in 1 `MultiMeshInstance3D`), plus campfire lighting (`-1 Wood`) with gentle unshadowed `OmniLight3D` & warmth HP recovery.
- **Preserved automatic `120 s` day/night cycle** with `Day N · HH:MM · Phase` indicator and `Sky:ON/OFF` toggle.
- **Telemetry overlay & JSON export (`Perf` toggle, `2m Run`, `JSON`):** Live Avg FPS, 1% Low FPS (mean of slowest 1% frames), current ms, `33.3 ms` budget bar, P50/P95/P99, Static/Peak RAM, Draw calls, Primitives, Visible trees, LOD0/LOD1/Shadow chunk counts, active preset/scale/shadow/camera mode, GPU adapter (`Adreno (TM) 612`), and JSON export to `user://afterlane_slice_<unix>.json`.

---

## 5. Known Limitations

- Procedural primitive geometry only (no PBR textures, animations, sound, or foliage wind yet).
- No save/load persistence, multiplayer, networking, vehicles, shelter building, or NPCs (by design for Phase 3).
- Godot `4.4.1` is **not** installed in this authoring container, so full GDScript compilation and APK export run in GitHub Actions (`.github/workflows/godot-build.yml`).
- Terrain collision uses fast analytical `sample_height(x, z)` + `8×8` spatial-hash circle/AABB checks rather than Godot Jolt/PhysicsServer3D colliders (great for slice performance; real physics bodies can be evaluated when adding vehicles/loose objects in later phases).

---

## 6. Exact Next Physical-Device Testing Instructions (Redmi Note 7 Pro)

1. Push the updated repository to `main` on `bgmarifgh/AFTERLANE-Engine-Benchmark`.
2. On your phone browser, open **Actions → Build Godot 4 Android Debug APK** and wait for the job to complete (or trigger **Run workflow**).
3. Open the completed run summary to verify:
   - All `scripts/*.gd` checks passed.
   - `apksigner verify` succeeded.
   - Exact APK size, SHA-256, and `arm64-v8a` ABI in `apk-build-info.txt`.
4. Download the **`godot-android-debug-apk`** artifact zip, extract `afterlane-godot-debug.apk`, and install on your Redmi Note 7 Pro (Android 10).
5. Close background apps, fix brightness at `50%`, keep landscape orientation, and cool the device between runs.
6. Test **all three presets** (`Bal` first, then `Low`, then `High`):
   - Test both **Third-Person (`TP`)** and **First-Person (`FP`)** cameras.
   - Walk inside the shelter, collect pickups, open **Bag** and consume a Ration/Water, light the **Campfire** outside the doorway, watch the **Day/Night cycle**.
   - Tap **`2m Run`** to execute the 2-minute warm-up (`W 1:59`) followed by the 5-minute recorded pass (`R 4:59`).
   - Tap **`JSON`** at the end to save `user://afterlane_slice_<unix>.json` (or screenshot the full `Perf` telemetry panel!).
7. Share the numbers (Avg FPS, 1% Low, P50/P95/P99, Draw calls, Prims, Mem, Temp) for `Bal`, `Low`, and `High` so we can record verified evidence in `docs/DECISION_LOG.md` before moving to Phase 4.

---

## 7. v0.3 Update — Human Character Overhaul & Android Touch Fix

### User-Reported v0.2.0 Physical Baseline (Redmi Note 7 Pro, Android 10)
- **Average FPS:** `43.8 FPS`
- **1% Low FPS:** `41.2 FPS`
- **Static Memory:** `29.6 MiB`
- **Draw Calls:** `70`
- **Reported Bug:** Joystick worked; **all HUD buttons did nothing on Android touch**.

### Android Touch Root Cause & Fix
1. **Root cause 1 (all taps dead):** `godot/project.godot` explicitly set `pointing/emulate_mouse_from_touch=false`. Godot 4 `Button` controls rely on emulated `InputEventMouseButton` events; only the joystick worked because `survival_hud.gd._unhandled_input()` read raw `InputEventScreenTouch`/`InputEventScreenDrag` directly.
2. **Root cause 2 (simultaneous multi-touch):** Godot's mouse emulation only tracks one pointer at a time, so holding the joystick (finger 0) while tapping action buttons (finger 1) still fails with mouse emulation alone.
3. **Fix applied:**
   - Set `pointing/emulate_mouse_from_touch=true` in `godot/project.godot`.
   - Registered all 15 HUD buttons in `survival_hud.gd` with raw `InputEventScreenTouch` hit-testing in `_input()` (using `get_global_transform_with_canvas().affine_inverse()`, `+6 px` comfort padding, `is_visible_in_tree()` checks, and `get_viewport().set_input_as_handled()`).
   - Set `BaseButton.ACTION_MODE_BUTTON_PRESS` and separate touch/mouse suppression (`650 ms` touch emulation guard + `120 ms` debounce) so holding a toggle button never double-fires on release.
   - Set `mouse_filter = Control.MOUSE_FILTER_IGNORE` explicitly on container rows (`top_bar`, `bag_col`, `use_row`, `row_top`, `row_bot`).

### Human Character Asset & Optimization (`godot/assets/characters/survivor.glb`)
- **Source & License:** Grab3D *Hiker* (`CC0 1.0 Universal` — public domain, verified; see `godot/assets/characters/ATTRIBUTION.md`).
- **Optimization (`@gltf-transform/cli` + `meshoptimizer`, uncompressed glTF 2.0, zero Draco):**
  - Mesh: `300,000` tris (`14.52 MB`) → **`14,999` tris** (`15,601` verts, `u16` indices, 1 mesh, 1 material).
  - Textures: `2048×2048` → **`1024×1024` albedo** (`183.7 KB`), **`512×512` normal** (`28.2 KB`), **`512×512` metallic-roughness** (`45.8 KB`). Total GLB: **`1.21 MB`**.
  - Rig & animations: `24` bones; embedded `walk` (`1.0 s`) and `run` (`0.625 s`) plus runtime-synthesized `idle` (`3.2 s` breathing), `jump` (`0.55 s`), and `land` (`0.28 s`) in `scripts/player_character.gd`.
- **Expected Performance Impact (Unverified Until Device Run):**
  - Adds **1 skinned mesh draw call** (+1 shadow draw in `Bal`/`High`), ~15k extra triangles, and `~8.4 MiB` estimated uncompressed VRAM for textures (smaller once ETC2/ASTC imported).
  - Adds **1 small unshadowed `OmniLight3D`** (`omni_range = 3.8 m`, disabled on `Low`) for subtle face/clothing fill.
  - Expected to stay comfortably above the **30 FPS** minimum target on Adreno 612 from the `43.8 FPS` v0.2.0 baseline, **pending physical-device confirmation**.

> **Verification Status:** Godot `4.4.1` is not installed locally in this authoring container, and **v0.3.0 has NOT been tested on a physical Redmi Note 7 Pro yet.** Build via GitHub Actions and re-record FPS/memory/draw-calls plus touch-button verification across both TP and FP views.

---

## 8. v0.4 Update — Human Character Realism Overhaul & FPS Variance Diagnostics

### Reported v0.3 Physical-Device Symptoms (Redmi Note 7 Pro)
- Latest screenshots showed FPS varying between **`~17.5` and `29.3 FPS`** depending on scene, sometimes **higher while moving** and **lower while standing still**.

### Code-Level Causes Identified (To Be Measured on Device — Not Assumed)
1. **Unnecessary `doubleSided: true` (`CULL_DISABLED`):** v0.3 disabled backface culling on the skinned `15k`-tri mesh even though it is `98.3%` outward-wound, doubling fragment & shadow overdraw on Adreno 612.
2. **Extra `_char_fill_light` (`OmniLight3D`) on `_player`:** Added a dynamic multi-light ES 3.0 pass affecting the player, terrain, and shelter whenever nearby.
3. **Missing vertex `TANGENT` attribute:** Forced GLES 3.0 fragment shaders to compute per-pixel `dFdx`/`dFdy` cotangent frames on every pixel of the character.
4. **Why FPS can increase while moving vs standing still (3 testable hypotheses):**
   - *H1 — Scene framing / visible objects / overdraw:* Standing at spawn faces the shelter + dense LOD0 forest + large character screen coverage; moving changes azimuth and frustum-culled object count.
   - *H2 — Android/Snapdragon 675 DVFS boost:* Active touch drag/movement can trigger higher GPU/CPU clocks that down-clock when idle.
   - *H3 — Light/shadow frustum overlap:* Moving out of shelter/`OmniLight3D` overlap changes per-pixel ALU load.
   - **Added measurement:** `TelemetryRecorder` and the `Perf` HUD now split **`Idle` vs `Move` FPS**, average **`Objs`** (`RENDER_TOTAL_OBJECTS_IN_FRAME`), average draws, **`VRAM`**, **`Char` anim state**, and speed, and export them inside JSON (`idle_vs_moving`, `player_pos`, `dist_to_shelter_m`, `camera_yaw_deg`).

### v0.4 Character Realism & Performance Upgrades
| Area | v0.3 | v0.4 |
|---|---|---|
| Triangles (`u16` indices) | `14,999` (`--error 0.02`) | **`23,999`** (`--error 0.005 --lock-border`: head `+54%`, hands `+59%`, torso+pack `+55%`, legs `+77%`) |
| Backface culling | `CULL_DISABLED` (`2×` fill) | **`CULL_BACK`** (`304` flipped tris, **`0` backwards remaining**) |
| Vertex `TANGENT` | Missing (`dFdx`/`dFdy` ALU) | **Baked orthogonal `VEC4` (`0` NaN/Inf)** |
| Skin weights (`WEIGHTS_0`) | Minor drift (`1.00018`) | **`775` rows re-normalized** (max err `1.1e-7`) |
| Albedo texture | `1024×1024` | **`2048×2048`** subtly weathered & sharpened (`603 KB` JPEG) |
| Normal texture | `512×512`, `scale 0.88` | **`1024×1024`, `scale 1.35`** (4× sharper weave/stitching/pores) |
| Metallic-Roughness | `512×512` clamped `0.62..1.0` | **`512×512`, full PBR range** (`roughness 0.33..1.00`, `metallic 0..0.21`) |
| Character fill lighting | Extra `OmniLight3D` pass | **Removed**; zero-extra-light **`rim_enabled` + `DIFFUSE_LAMBERT_WRAP`** synced to day/night |
| Animation calibration | `walk / 2.25`, `run / 4.8` | **Measured FK strides:** `walk / 1.52 m/s`, `run / 2.75 m/s`, `-3.2 cm` locomotion foot-grounding, `STOP` settle state |
| Third-person camera | `7.8 m`, wall/terrain clamp | **`6.2 m` framing**, look-ahead, sprint FOV (`64° → 68°`), prop collision guard, skippable `2.6 s` intro |

### Honest Asset Limitation
- Grab3D *Hiker* (`CC0 1.0`, red jacket + backpack identity preserved) has sculpted individual fingers & thumbs, but its 24-bone Meshy auto-rig does **not** include separate phalanx/finger bones.

> **Verification Status:** Godot `4.4.1` is not installed locally in this container. **v0.4.0 has NOT been built in GitHub Actions or physically tested on a Redmi Note 7 Pro yet.**

---

## 9. v0.4.1 — Advanced Natural Human Idle Behaviour

### Why the v0.4 Idle Felt Stiff
- `v0.4` synthesized `idle` by averaging `walk` keyframes (`0.24 s` and `0.74 s`), leaving elbows stiffly flared in an A-pose (`LeftHand` / `RightHand` ~`±0.50 m` out from hips) and rotating bones around raw local axes rather than world anatomical axes.

### Natural Resting Stance & 21-State Idle Library (`idle_poses.gd` + `idle_controller.gd`)
1. **Anatomical resting pose:** Precomputed via 2-bone analytical IK against the `22,872`-vertex `survivor.glb` mesh: relaxed lowered shoulders, gentle elbow bend, wrists hanging naturally ~`6.4–6.8 cm` outside the thighs (`0.00 cm` planted-foot error), subtle contrapposto hip shift onto the right leg, and gentle breathing wave across `Spine02 → Spine01 → Spine → neck → Head`.
2. **21 weighted, cooldown-gated idle animations (`IdleController.IDLE_DEFS`):**
   - *Resting & Stance:* `idle_rest` (breathing & calm horizon micro-scan), `idle_weight_shift_l`, `idle_weight_shift_r`.
   - *Head & Torso Observation:* `idle_look_around`, `idle_look_distance`, `idle_look_shoulder_l`, `idle_look_shoulder_r`, `idle_look_behind`, `idle_look_down`.
   - *Exterior Pocket & Gear Rests (zero clipping):* `idle_pocket_jacket_l`, `idle_pocket_jacket_r`, `idle_pocket_both`, `idle_pocket_trouser_l`, `idle_pocket_trouser_r`, `idle_adjust_jacket`, `idle_adjust_strap_l`, `idle_adjust_strap_r`.
   - *Hand & Body Actions:* `idle_scratch_head`, `idle_adjust_hair`, `idle_rub_hands`, `idle_stretch`.
   - Raised-arm gestures route through outward lateral waypoints (`mid_l` / `mid_r`) so hands never pass through the hips, jacket, or backpack.
   - `62%` chance after any gesture to settle cleanly back into `idle_rest`; per-variant (`11–32 s`) and per-category (`6–18 s`) cooldowns prevent repetition and incompatible overlaps.
3. **Independent head/neck micro-gaze (`HeadGazeModifier`):** Lightweight `SkeletonModifier3D` adding smooth randomized neck/head turns and head tilts during calm/pocket/strap states; **automatically disabled (`active = false`) while moving, jumping, or landing** (`0 µs` overhead during locomotion).
4. **Immediate locomotion interruption & settle:** `IdleController.interrupt_for_locomotion()` zeroes gaze and switches immediately to `WALK` / `RUN` / `SPRINT` / `JUMP` (`0.10–0.16 s` blend); `stopping` and `land` settle cleanly into the new natural resting pose.

### Pocket, Finger & Eye Rig Limitations (Honest Assessment)
- **Pockets:** Mesh topology audit of the pocket zone (`528` vertices) measured only `0.6%` inward-facing normals — the jacket and trouser pockets are closed solid outer shell geometry with no recessed interior cavities. Pocket animations therefore place hands naturally **at the exterior pocket openings/seams** (`+4.0 to +8.3 cm` exterior clearance) instead of clipping inside the torso/thighs.
- **Fingers & Eyes:** The 24-bone Grab3D/Meshy skeleton has sculpted finger/thumb silhouettes and detailed eyes in geometry/textures, but **no separate finger/phalanx bones, no eye/eyelid bones, and zero morph targets**. Finger curvature remains natural in the sculpted rest shape, and gaze shifts are driven smoothly through `neck` and `Head` rotations.

> **Verification Status:** Verified statically (`0` script errors, `132` unit quaternions, `0.00 cm` foot drift, all wrist/palm/elbow clearances positive). **v0.4.1 has NOT been built in GitHub Actions or physically tested on a Redmi Note 7 Pro yet.**

---

## 10. v0.5.0-e1 — Environment Phase E1 (World Foundation & First Playable Landscape)

### Scope & Target World Architecture
- Final world target documented as metadata constants inside `world_layout.gd`: **`2,000 m × 2,000 m`** playable boundary inside an **`8 × 8` grid of `256 m` sectors** (`2,048 m` total grid).
- E1 implements **active sector `(0, 0)` only** (`256 m × 256 m`). No 64-sector prebuild or fake streaming is present.

### Landscape, Shader & Material Configuration
- **Terrain (`world_layout.gd` + `mesh_factory.gd`):** `72 × 72` subdivided heightfield (`10,368` tris, `0.00–17.77 m` elevation range) with cleared shelter/campfire pad, banked curving rural dirt-and-gravel road, southern drainage hollow, north wooded ridge, and perimeter foothills blending into an unshadowed low-poly horizon ridge skirt (`124–445 m`, `640` tris).
- **Terrain Splat Shader (`godot/shaders/terrain_e1.gdshader`):** GL Compatibility / ES 3.0 spatial shader using **`7` fragment texture samplers** (`grass_albedo`, `forest_albedo`, `dirt_albedo`, `road_albedo` [blended as gravel aggregate], `rock_albedo`, `grass_normal`, `road_normal`), vertex-color weights (`R=road`, `G=dirt`, `B=forest`, `A=rock_slope`), macro anti-tiling variation, **rural dirt-and-gravel road** (dual worn tire wheel-ruts at `±1.05 m`, sparse overgrown center crown, soft gravel shoulders, zero painted stripes), `diffuse_lambert`, `specular_disabled`.
- **Weathered Roadside Shelter:** 3-surface PBR `ArrayMesh` (weathered concrete walls/buttresses + deepened `-0.48..+0.12 m` foundation skirt so corners never float on slopes, timber framing/posts/workbench/boarded window slats, sloped rusted corrugated roof overhang) = **3 draw calls** with exact `10 m × 8 m` wall AABBs preserved.
- **Mixed-Species Forest, Bushes & Ground Cover:**
  - `500` trees split deterministically (`45%` spruce/fir, `35%` Scots pine, `20%` muted broadleaf) built with curved bark trunks + real photographed Poly Haven alpha-scissor foliage cutout cards (`foliage_spruce.png`, `foliage_pine.png`, `foliage_broadleaf.png`) instanced per chunk/species via `MultiMeshInstance3D` (LOD0/LOD1 + shadow chunking).
  - **`110` woodland bushes** (`build_bush_mesh()`, 7 arched alpha-scissor cards sharing `foliage_broadleaf.png` — `0` extra VRAM), chunked `4×4` with `0.44 * s` collision registered in the `8×8` spatial hash (`0` shadows).
  - **`320` grass tufts** (`foliage_grass.png`), chunked `4×4` across clearing edges, road verges, and understory (`0` shadows, disabled on `Low` preset).
  - **Draw-Distance Limits (`Low` / `Bal` / `High`):** Bushes **`42 m` / `64 m` / `88 m`**, Grass **`OFF` / `38 m` / `54 m`**, enforced via both chunk culling in `_update_chunk_lods()` and `MultiMeshInstance3D.visibility_range_end` (padded by `+46 m` to compensate the `64 m` chunk half-diagonal of `45.25 m` so corner instances never vanish under the player's feet).
- **Sky & Atmosphere:** `ProceduralSkyMaterial` + `Sky` (`RADIANCE_SIZE_32`, `PROCESS_MODE_INCREMENTAL`) with exponential atmospheric fog synced across `Night` / `Dawn` / `Day` / `Dusk` inside the existing `120 s` day/night cycle. Zero volumetric fog, zero SSR/SSAO/SDFGI.

### Asset Payload Summary (All Poly Haven CC0 1.0)
- **7 `.glb` props:** **`1,039.0 KB` (`1.01 MB`)** total (`barrel_02`, `boulder_01` + `lod1`, `dead_tree_trunk`, `stone_fire_pit`, `tree_stump_01`, `wooden_crate_02`). See `godot/assets/environment/ATTRIBUTION.md`.
- **19 textures (`15` 512×512 JPG + `4` RGBA cutout PNG):** **`2.77 MiB`** (`2,906,794` bytes) total on disk (imported/compressed to ETC2/ASTC on Android export).
- **Unchanged character:** `survivor.glb` (`2,558,268` bytes) + v0.4.1 21-state idle system preserved verbatim.

### Before-and-After Benchmark Comparison (Redmi Note 7 Pro — Honest Status)

| Build | Evidence Source | Avg FPS | 1% Low FPS | P50 / P95 / P99 | Memory | Draw Calls | Notes |
|---|---|---:|---:|---|---:|---:|---|
| Pre-Phase 3 (`v0.1`) | Physical phone (user report) | `~24.0` | `~18.4` | `38.9 / 50.0 / 54.4 ms` | — | — | Flat primitives, unchunked MultiMesh, scale `1.0` |
| `v0.2.0` | Physical phone (user report) | `43.8` | `41.2` | — | `29.6 MiB` | `70` | Chunked primitives, scale `0.80`, dead HUD buttons |
| `v0.3.0` | Physical phone (screenshots) | `17.5–29.3` | — | — | — | — | First human rig (`doubleSided`, extra `OmniLight3D`) |
| `v0.4.0` / `v0.4.1` | Static checks only | **Not tested** | **Not tested** | **Not tested** | **Not tested** | **Not tested** | `23,999`-tri `CULL_BACK` rig + 21-state idle; no CI/phone run yet |
| **`v0.5.0-e1` (E1)** | **Static checks only** | **Not tested** | **Not tested** | **Not tested** | **Not tested** | **Not tested** | E1 terrain/gravel road/props/mixed forest/bushes/grass/sky; **requires GitHub Actions APK + phone run** |

*Desktop/CI note:* Godot `4.4.1` is **not installed** in this authoring container, so no desktop FPS, local APK build, or local rendered screenshots exist for `v0.5.0-e1`. Do not substitute prior numbers for E1 performance.

### Known Limitations & Pending Device Tests
- Godot `4.4.1` is **not installed locally**, so **no local engine render, screenshot, or APK export** was performed.
- **E1 FPS / VRAM / draw-call impact on Adreno 612 (Redmi Note 7 Pro) has NOT been measured yet.** Key items to verify on device:
  1. Alpha-scissor overdraw cost of mixed-species foliage cards (`foliage_*.png`), `110` chunked bushes, and `320` chunked grass tufts in dense forest views on `Bal` vs `Low`.
  2. Terrain splat shader (`7` samplers) fragment throughput at `80%` 3D scale.
  3. `boulder_01.glb` visual smoothness (voxel-clustered from `66k → 760` tris; `94.1%` outward winding).
  4. `ProceduralSkyMaterial` incremental cubemap cost during active `Sky:ON` day/night cycling.
  5. Total APK size and load time with `survivor.glb` + `1.01 MB` props + `2.77 MiB` textures.
  6. Note that `visibility_range_end` uses a `+46 m` half-diagonal margin on `64 m` chunks so corner grass/bushes never pop out early; if fine-grained per-tuft fading is desired in E2, split small vegetation into `8×8` (`32 m`) chunks.

> **Verification Status:** Static checks passed (`0` errors across all 10 GDScript files, `terrain_e1.gdshader`, 7 GLBs, 19 textures, `project.godot`, `export_presets.cfg`, and `godot-build.yml`). **v0.5.0-e1 has NOT been built in GitHub Actions or physically tested on a Redmi Note 7 Pro yet.**
