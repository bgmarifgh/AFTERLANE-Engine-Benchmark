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

---

## 11. v0.6.0-e2 — Environment Phase E2 (Wilderness Expansion)

### Scope & Preserved Systems
- Extends active sector `(0, 0)` (`256 m × 256 m`, deterministic seed `133742`) without recreating E1 or modifying `survivor.glb` (`2,558,268` bytes), v0.4.1 idle animations, touch controls, `Bag` drawer, campfire/pickups, terrain shader, dirt-and-gravel road, or the `120 s` day/night cycle.
- **Strict E2 scope:** No chopping/harvesting actions, crafting, inventory changes, weather, multiplayer, or town buildings. Tree harvesting **metadata only** is stored (`id`, `species_name`, `maturity`, `harvestable`, `wood_yield`, `chop_hp`, `stump_variant`, `state`) plus spatial lookup helper `WorldLayout.find_nearest_tree_meta(pos, max_dist)`.

### Deterministic Forest Distribution & Mesh Variants (`world_layout.gd` + `mesh_factory.gd`)
Trees are rejection-sampled around `6` dense `GROVE_CENTERS` (`woodland_density(x, z)`) with `3` carved sunlit `GLADE_CLEARINGS`, slight natural trunk lean (`tilt_x`/`tilt_z` ±`0.045 rad`), soft minimum spacing (`2.6 m` dense / `3.6 m` open), and `0` shelter/road/trail violations (`0` placement fallbacks).

| Tree Variant | Count (Seed `133742`) | Share | LOD0 Tris (Bark+Leaf) | LOD1 Tris (Bark+Leaf) | LOD2 Tris (Bark+Leaf) | Notes |
|---|---:|---:|---:|---:|---:|---|
| `[0]` Mature spruce | `212` | `27.9%` | `56 + 36 = 92` | `16 + 16 = 32` | `12 + 8 = 20` | 4 root flares (`LOD0`), drooping whorls |
| `[1]` Mature Scots pine | `185` | `24.3%` | `64 + 24 = 88` | `16 + 8 = 24` | `12 + 8 = 20` | 3 root flares (`LOD0`), bare lower trunk |
| `[2]` Mature broadleaf | `115` | `15.1%` | `60 + 20 = 80` | `16 + 8 = 24` | `12 + 8 = 20` | 4 root flares (`LOD0`), forked limbs |
| `[3]` Young conifer sapling | `113` | `14.9%` | `12 + 20 = 32` | `8 + 8 = 16` | `6 + 8 = 14` | Smaller scale (`0.72–1.18×`) |
| `[4]` Young broadleaf sapling | `56` | `7.4%` | `24 + 12 = 36` | `14 + 8 = 22` | `12 + 8 = 20` | Slim forked stem, airy crown |
| `[5]` Dead standing snag | `79` | `10.4%` | `70 + 0 = 70` | `28 + 0 = 28` | `12 + 0 = 12` | Bleached bark only — **0 leaf overdraw** |
| **Total** | **`760`** | **`100%`** | — | — | — | `4×4` chunk counts: `32–60` trees/chunk |

Additional E2 environment layers:

| Layer | Count | Variants / Asset | Chunking | Collision | Tris / Instance |
|---|---:|---|---|---|---|
| Boulders / rocks | `145` | `boulder_01.glb` / `lod1` | `4×4` (`64 m`) | Yes (`max(sx,sz)*0.72`) | `760` / `194` |
| Fallen logs | `34` | `dead_tree_trunk.glb` (slope-pitched) | `4×4` (`64 m`) | Yes (3-circle proxy) | `1,116` |
| Forest stumps | `44` | `tree_stump_01.glb` | `4×4` (`64 m`) | Yes (`0.56*s`) | `985` |
| Woodland bushes | `185` | `2` (`broadleaf shrub` / `dry bramble`) | `4×4` (`64 m`) | Yes (`0.44*s`) | `28` / `16` |
| Woodland ferns | `260` | New `foliage_fern.png` (5-frond rosette) | `8×8` (`32 m`) | **None** | `20` |
| Grass tufts | `460` | `foliage_grass.png` (3 crossed cards) | `8×8` (`32 m`) | **None** | `6` |
| Fallen branches | `180` | Bark PBR reuse (`0` extra VRAM) | `8×8` (`32 m`) | **None** | `20` |
| Stone patches | `140` | `rock_albedo.jpg` reuse (`0` extra VRAM) | `8×8` (`32 m`) | **None** | `36` |
| Leaf/litter debris | `240` | `foliage_broadleaf.png` reuse (`0` extra VRAM) | `8×8` (`32 m`) | **None** | `6` |

### 3-Tier LOD & Visibility Distance Strategy (`main.gd`)
All chunk radii include exact half-diagonal safety margins (`+46 m` for `64 m` chunks; `+23 m` for `32 m` micro-chunks) so edge instances never pop out under the player's feet. Only nearby `LOD0` tree chunks cast directional shadows.

| Category | `Low` (`70%` res, Shd OFF) | `Bal` default (`80%` res, `512px` @ `52 m`) | `High` (`100%` res, `1024px` @ `85 m`) |
|---|---|---|---|
| Trees `LOD0` / `LOD1` / `LOD2` | `26 m` / `62 m` / `145 m` | `40 m` / `92 m` / `190 m` | `54 m` / `122 m` / `230 m` |
| Rocks `LOD0` / Max | `24 m` / `52 m` | `32 m` / `74 m` | `44 m` / `106 m` |
| Fallen logs & stumps | `48 m` | `76 m` | `108 m` |
| Bushes (`2` variants) | `38 m` | `58 m` | `82 m` |
| Ferns (`32 m` micro-chunks) | `20 m` | `34 m` | `48 m` |
| Grass (`32 m` micro-chunks) | **OFF (`0 m`)** | `36 m` | `52 m` |
| Ground details (branches/stones/debris) | **OFF (`0 m`)** | `26 m` | `40 m` |
| Exponential fog density | `0.0056` | `0.0046` | `0.0040` |

### Asset Payload & Honest E1 vs E2 Comparison
- **7 `.glb` props:** `1,039.0 KB` (`1.01 MB`, unchanged from E1).
- **20 textures:** `2.845 MiB` on disk (`+75.4 KB` vs E1 for `foliage_fern.png`, Poly Haven CC0 `fern_02`).
- **Character:** `survivor.glb` (`2,558,268` bytes, unchanged).

| Metric | E1 (`v0.5.0-e1`) | E2 (`v0.6.0-e2`) | Delta |
|---|---:|---:|---|
| Trees (variants) | `500` (`3` species, 2 LODs) | **`760`** (`6` variants, 3 LODs) | `+260` trees, `+1` far LOD tier, root flares & snags |
| Rocks | `100` | **`145`** | `+45` |
| Fallen logs / stumps | `1` / `1` (hero only) | **`34` / `44`** (+ hero props) | `+33` / `+43` instanced |
| Bushes | `110` (`1` variant) | **`185`** (`2` variants) | `+75` |
| Ferns / branches / stones / debris | `0` | **`260` / `180` / `140` / `240`** | Micro-chunked `8×8`, zero collision |
| Grass tufts | `320` (`4×4` chunks) | **`460`** (`8×8` micro-chunks) | `+140`, tighter culling radius |
| Forest walking trails | `1` short NW trail | **`3` full woodland trails** + NW link | Connected glades & ridge loop |
| Env textures on disk | `19` (`2.77 MiB`) | **`20`** (`2.845 MiB`) | `+75.4 KB` (`foliage_fern.png`) |
| Avg FPS / 1% Low / VRAM (Redmi Note 7 Pro) | **Not tested** | **Not tested** | **No fabricated numbers — run CI APK on device** |

### Known Limitations
- Godot `4.4.1` is **not installed locally** — no local engine render, screenshot, desktop FPS, or APK export exists.
- **`v0.6.0-e2` has NOT been built in GitHub Actions or physically tested on the Redmi Note 7 Pro.** Adreno 612 alpha-scissor overdraw in `dense_forest` (6 tree variants + bushes + ferns + grass + debris) MUST be measured using the new `open_vs_dense_forest` telemetry fields.
- Fallen logs, stumps, branches, stone patches, and debris are currently visual/collision static props; no harvesting/chopping loop or sound/wind sway is active yet.
- Tree `MultiMesh` batches draw per species per chunk (up to 6 variants × visible chunks); if draw-call count exceeds target on Adreno 612, E3 can tighten `tree_lod0_end` or merge dead/young bark material draws.
- `terrain_e1.gdshader` remains `7` samplers (`diffuse_lambert`, `specular_disabled`).

> **Verification Status:** Static checks passed (`0` errors, `0` warnings across all 10 GDScript files, `terrain_e1.gdshader`, 7 GLBs, 20 textures, `project.godot`, `export_presets.cfg`, `godot-build.yml`, and Python deterministic layout simulation). **v0.6.0-e2 has NOT been built in GitHub Actions or physically tested on a Redmi Note 7 Pro yet.**

---

## 12. v0.7.0-e3 — Environment Phase E3 (Abandoned Town + Drivable Car)

### Scope & Preserved Systems
- Extends active sector `(0, 0)` (`256 m × 256 m`, deterministic seed `133742`) without recreating E1/E2 or modifying `survivor.glb` (`2,558,268` bytes), v0.4.1 21-state idle animations, on-foot joystick/camera/touch controls, `Bag` drawer, campfire/pickups, E1 dirt-and-gravel road, E2 wilderness (`760` trees, `6` variants, trails, props), or the `120 s` day/night cycle.
- **Strict E3 scope:** No E4 systems (no inventory expansion, crafting, multiplayer, weapons, or combat).

### Abandoned Town — Millbrook Crossing (`godot/scripts/town_builder.gd`)
Connected seamlessly to the eastern road (`x=34..114`) on a smoothly graded `1.25 m` elevation plateau (`18 m` ramp). All town geometry is batched into **`9` static meshes** (`TownRoadsAsphalt`, `TownConcrete`, `TownSiding`, `TownBrick`, `TownTimberProps`, `TownRoofsMetal`, `TownWindowsGlass`, `TownOverheadCables`, `TownWreckedVehicles`) plus **`5` weathered sign boards** (`14` nodes total) to minimize GL Compatibility draw calls on Adreno 612. Tangent generation is skipped for normal-less meshes (glass, cables, wreck paint).

| Structure | Type | Location `(x, z)` | Footprint / Doorway | Notes |
|---|---|---|---|---|
| `House_A` | **Enterable** (residential) | `(53.0, 2.5)` | `10.0 × 8.0 m` / `2.0 m` door | Porch, room divider, table, chair, counter, bed, crate |
| `House_B` | **Enterable** (residential) | `(89.0, 30.5)` | `11.0 × 8.5 m` / `2.2 m` door | Boarded front window, porch, shelf, table, cot, crate |
| `Shop_Main` | **Enterable** (commercial) | `(89.0, 2.8)` | `12.0 × 8.5 m` / `2.6 m` door | *MILLBROOK GROCERY*, checkout counter, 2 shelving aisles, crates |
| `Community_Hall` | Exterior (public) | `(53.0, 31.5)` | `14.0 × 10.0 m` (2-story) | *COMMUNITY HALL*, brick facade, concrete steps, solid collider |
| `Garage_Workshop` | Exterior (service) | `(60.5, -5.0)` | `10.0 × 8.5 m` | Roll-up bay door, asphalt apron, solid collider |
| `House_C` | Exterior (residential) | `(105.0, 28.0)` | `8.4 × 7.4 m` | Gable roof cottage, solid collider |
| `Shed_Store` | Exterior (storage) | `(42.5, 4.2)` | `5.4 × 4.4 m` | Timber shed, solid collider |

Additional town elements:
- Paved main road (`x=34..114`) with damaged patches, dashed centerline, curbs/sidewalks, and north-south cross-street (`x=71`).
- Split-rail yard fences & low concrete courtyard wall with open gates aligned to building entrances.
- `12` utility poles (all verified clear of asphalt lanes at `5.03–6.36 m` from centerline) with streetlight hoods and drooping catenary cables.
- `3` abandoned parked wrecks (olive sedan, navy hatchback tucked to south curb, oxidized maroon pickup) with 2-circle colliders.
- `5` crisp weathered signs (`SignMillbrook` placed north of west road entrance at `(34.5, 10.0)`, `SignGrocery`, `SignCommunity`, `StopSign_NW`, `StopSign_SE`).

### Drivable Passenger Car (`godot/scripts/drivable_car.gd`)
- **Controller choice:** Custom 4-wheel analytical-ground suspension controller sampling `WorldLayout.sample_height(...)` at each wheel contact (`FL/FR/RL/RR`), resolving **6-circle chassis collision** via `WorldLayout.resolve_vehicle_collision(...)`, preventing rollovers with clamped pitch/roll (`±15°`/`±11°`), and avoiding `VehicleBody3D` jitter at `30 Hz` physics.
- **Handling:** Surface-dependent traction/top speed (`asphalt`: `19.2 m/s`, `gravel`: `15.0 m/s`, `grass`: `12.2 m/s`, `reverse`: `6.2 m/s`), speed-dependent steering (`±32°` low → `±11°` high), slope gravity contribution, park-brake hold when unoccupied, manual `Recover` to nearest road, and **Chase / Cabin** camera toggle.
- **Visuals & Audio:** Weathered slate-blue hatchback/sedan (`4.38 × 1.82 × 1.44 m`) with rotating/steering wheels, suspension travel, visible interior & rotating steering wheel, exact FK-solved seated driver pose (`player_character.gd`), toggleable unshadowed `SpotLight3D` headlights (disabled on `Low` preset), brake/reverse taillights, and original procedural `2.0 s` WAV engine & tire loops (`86.2 KB` total, `22,050` frames matching `loop_end`).

### Asset Payload & Honest E2 vs E3 Comparison
| Metric | E2 (`v0.6.0-e2`) | E3 (`v0.7.0-e3`) | Delta |
|---|---:|---:|---|
| Environment GLBs / textures | `7` (`1.01 MB`) / `20` (`2.845 MiB`) | `7` (`1.01 MB`) / `20` (`2.845 MiB`) | Unchanged |
| Town textures & signs | `0` | **`7` (`289.4 KB`)** | Asphalt, siding, brick + 4 signs |
| Vehicle WAV audio loops | `0` | **`2` (`86.2 KB`)** | Original procedural engine + tire loops |
| Town static draw nodes | `0` | **`9` batched meshes + `5` signs** | Millbrook Crossing (`3` enterable interiors) |
| Drivable vehicle | None | **`1` custom 4-wheel car** | Drives across E1/E2/E3 world |
| Character (`survivor.glb`) | `2,558,268` B | `2,558,268` B | Unchanged (+ seated driver pose) |
| Avg FPS / 1% Low / VRAM (Redmi Note 7 Pro) | **Not tested** | **Not tested** | **No fabricated numbers — run CI APK on device** |

### Known Limitations
- Godot `4.4.1` is **not installed locally** — no local engine render, screenshot, desktop FPS, or APK export exists.
- **`v0.7.0-e3` has NOT been built in GitHub Actions or physically tested on the Redmi Note 7 Pro.** Measure open clearing vs dense forest vs town vs driving using the new `town_vs_forest_driving` telemetry JSON fields.
- Enterable buildings currently use static interior furniture boxes and do not have animated doors or interior lighting probes.
- Car headlights disable their dynamic `SpotLight3D` beams on the `Low` quality preset (emissive lenses remain visible).
- Parked car physics pauses when speed drops below `0.02 m/s` to avoid idle CPU cost.

### Redmi Note 7 Pro Physical-Device Test Checklist (E3)
1. Run **Actions → Build Godot 4 Android Debug APK** (`.github/workflows/godot-build.yml`) and install `afterlane-godot-debug.apk` (`v0.7.0-e3`, `versionCode 8`).
2. Confirm on-foot controls, joystick, `Bag`, campfire, and pickups still work at the E1 shelter/clearing.
3. Follow the eastern road into **Millbrook Crossing** (`x=34..114`), verify terrain continuity, sign readability, and walk inside all 3 enterable buildings (`House_A`, `House_B`, `Shop_Main`) to check doorways and interior collisions.
4. Walk up to the slate-blue sedan (`x=61.5, z=18.0`), tap `Interact` to enter, and verify simultaneous multi-touch steering (`◀`/`▶`) + `GAS`/`BRK`/`REV`, speedometer, audio pitch/volume, `Chase`/`Cabin` camera switch, `Lights`, `Recover`, and `Exit` restoring on-foot controls cleanly.
5. Drive back west along the E1 dirt-and-gravel road, off-road on grass, and onto gentle hills; test `Qual: Low / Bal / High` presets and tap `JSON` after a short drive/walk to export `afterlane_slice_<unix>.json` for honest E3 profiling (`town_vs_forest_driving`).

> **Verification Status:** Static checks passed (`0` errors across all 12 GDScript files, cross-script signatures/signals, `289.4 KB` town textures, `86.2 KB` WAV loops, `project.godot` / `export_presets.cfg` version sync, and exact `WorldLayout.road_center_z(x)` clearance checks). **v0.7.0-e3 has NOT been built in GitHub Actions or physically tested on a Redmi Note 7 Pro yet.**

---

## 13. v0.7.1-e3 — Environment Phase E3 Correction (Town + Car Visibility + Minimap)

### Root Cause Diagnosis (Why Car & Town Were Not Visible in v0.7.0-e3)
Inspection of `main.gd`, `world_layout.gd`, `town_builder.gd`, `drivable_car.gd`, `project.godot`, and `export_presets.cfg` proved that **all town buildings, textures, signs, and the drivable car were instantiated and exported correctly** (`export_filter="all_resources"`, zero `FileAccess.file_exists` calls, valid textures & WAVs). The real failure was **camera framing & placement**:
- Spawn was `(-2.2, 10.6)` with default `_yaw = -0.34` and `HFOV = 96°` (`±48°`).
- **Every single building** (`x = 36..111`, `45–93 m` away) and the **drivable car** (`61.5, 18.0`, `64.1 m` away at `77.1°` off-axis) sat **`62°–91°` outside the initial spawn view** (`103°–132°` off the intro camera!).
- Trees along `x = 12..36` obstructed the eastern road sightline, and there was no minimap or runtime diagnostic overlay to direct the player.

### Fixes & Hardening Applied (`versionCode 9`)
1. **Relocated Millbrook Crossing West (`world_layout.gd` + `town_builder.gd`):**
   - `TOWN_CENTER = (50.0, 16.0)`, `TOWN_MIN_X/MAX_X = 22.0..84.0`, `TOWN_MIN_Z/MAX_Z = -10.0..39.0`, `TOWN_TARGET_ELEV = 0.85 m`, `CROSS_STREET_X = 50.0`, `PAVED_ROAD_START_X..END_X = 16.0..86.0`.
   - All **7 distinct buildings** (`0` overlaps verified, registered via `WorldLayout.register_building_meta`): `Shed_Store (28.0, 5.0)`, `House_A (38.5, 3.2)` *[enterable]*, `Shop_Main (63.0, 3.5)` *[enterable]*, `Garage_Workshop (77.5, 4.2)` *(relocated onto dedicated apron)*, `Community_Hall (36.0, 30.5)`, `House_B (63.0, 30.0)` *[enterable]*, `House_C (78.0, 28.0)`.
   - Moved `Wreck_Pickup` to `(77.5, 11.45)` (clear of `Garage_Workshop` wall) and `StopSign_NW` to `(45.8, 12.0)` (clear of asphalt edge onto curb sidewalk); `10` utility poles with drooping cables, `5` signs, `3` wrecks.
   - Removed `visibility_range_end` caps (`0.0`) on all 9 static town meshes so origin-distance culling can never hide town geometry; added `push_warning` on empty mesh.
2. **Car & Spawn Sightline (`world_layout.gd` + `drivable_car.gd` + `main.gd`):**
   - Moved car to `CAR_SPAWN = (14.8, 14.1)` (`~17.4 m` east of spawn, right on the road facing Millbrook Crossing).
   - Added `WorldLayout.is_in_spawn_sightline(x, z)` (`x: 5..24, z: 4..25`) excluding trees, rocks, and bushes from the view corridor.
   - Framed spawn/intro cameras east-southeast (`_yaw = -1.35`, `INTRO_START_YAW = -1.62`): **all 7 buildings, `SignMillbrook`, campfire, and the car now sit inside the initial `96°` HFOV** (`1.8°–35.4°` off-axis for main cam; `4.0°–22.4°` for intro cam).
   - Added `_mesh_count`, `is_visual_ready()`, `get_mesh_count()`, and defensive null-guards in `DrivableCar`.
3. **Functional Circular Survival Minimap (`godot/scripts/minimap.gd`):**
   - Zero second `Camera3D`: bakes a single `256×256` RGBA8 `ImageTexture` (`~256 KB` VRAM) once from actual `WorldLayout` height hillshade, `woodland_density`, `rock_slope_factor`, trails, roads, and `±122 m` sector border.
   - Inline GLES3 `canvas_item` circular shader (`CIRCLE_MAP_SHADER`) handles clipping, vignette, zoom (`34 / 56 / 88 / 128 m`), and North-up / Heading-up rotation in 1 GPU draw call.
   - Overlay draws shelter & real town building footprints (`buildings_meta`), campfire state, discovery POIs, clamped live cyan vehicle marker, centered player arrow, rotating `N` badge, and zoom readout.
   - Top-right HUD (`survival_hud.gd`, `148×148 px`) with 4 multi-touch `48×48` buttons (`-`, `+`, `N`/`H`, `×`) and minimized `Map` chip (`60×48`); updated at `20 Hz`.
4. **Live Debug Diagnostics (`main.gd` + `telemetry.gd`):**
   - Compact `Perf` overlay & JSON export (`debug_diagnostics`) report active world scene, `Town:YES/NO(7b/9m)`, `Car:YES/NO (x,y,z)`, `Plr:(x,y,z)`, and `Map:YES/NO(markers/ms)`.

### Honest v0.7.0-e3 vs v0.7.1-e3 Comparison
| Metric | v0.7.0-e3 | v0.7.1-e3 | Notes |
|---|---|---|---|
| Town visible from spawn (`96°` HFOV) | **0 / 7 buildings** (`62°–91°` off-axis) | **7 / 7 buildings** (`1.8°–35.4°` off-axis) | Verified mathematically |
| Car visible from spawn (`96°` HFOV) | **NO** (`64.1 m`, `77.1°` off-axis) | **YES** (`17.4 m` from spawn, `18.0°` main / `7.0°` intro) | Sightline cleared of trees/rocks/bushes |
| Town `visibility_range_end` | Set on meshes | **`0.0` (never culled)** | Prevents distance hide bugs |
| Minimap | None | **Circular `256×256` baked shader + vector markers** | ~`256 KB` VRAM, zero 2nd `Camera3D` |
| Diagnostics overlay & JSON | Basic perf/zone | **+ Scene/Town/Car/Player/Minimap status** | Built into `Perf` card & JSON |
| Avg FPS / 1% Low / VRAM (Redmi Note 7 Pro) | **Not tested** | **Not tested** | **No fabricated numbers — run CI APK on device** |

> **Verification Status:** Static checks passed across all **13** GDScript files (`0` errors, `0` format mismatches, `0` building overlaps, `0` HUD overlaps at `1280×720`, shader & `res://` asset checks OK, `Wreck_Pickup` and `StopSign_NW` clearances tightened). **Godot `4.4.1` is NOT installed locally — no screenshots or local APK exist. `v0.7.1-e3` has NOT been built in GitHub Actions or physically tested on a Redmi Note 7 Pro yet.**

---

## 14. v0.8.0-e4 — Environment Phase E4 (Industrial Zone, Farms, River & Bridges)

### Scope & Preserved Systems
- Extends active sector `(0, 0)` (`256 m × 256 m`, deterministic seed `133742`) without creating a separate map or starting E5 (no new vehicle types, inventory expansion, crafting, weapons, combat, multiplayer, or weather).
- Preserves E1 (`shelter`, campfire, dirt/gravel road, terrain, `120 s` day/night cycle), E2 (`760` trees / `6` variants, trails, props), E3 (*Millbrook Crossing* `7` buildings, car at `(14.8, 14.1)`, minimap), `survivor.glb`, v0.4.1 21-state idle system, `Bag` drawer, touch controls, and telemetry/JSON export.

### New Districts, Water & Connectivity (`godot/scripts/e4_world_builder.gd` + `godot/shaders/water_e4.gdshader`)
- **Batching & Zero-New-Texture Budget:** All E4 geometry batches into **`10` static `SurfaceTool` meshes** (`E4Concrete`, `E4Asphalt`, `E4IndustrialMetal`, `E4TimberStructures`, `E4FarmSiding`, `E4BrickWork`, `E4PaintedProps`, `E4CropFields`, `E4GlassWindows`, `E4UtilityCables`; glass & cables capped at `visibility_range_end = 115.0 m`, major structures `0.0`) + **`1` water mesh** (`E4WaterSurface`, **0 samplers**) + **`2` `MultiMeshInstance3D` nodes** (`E4RiverBankRocks` `42` max, `E4ReedsAndWeeds` `180` max incl. river/ditch reeds, industrial edge weeds, and `40` farm wild grass patches; weeds hidden on `Low` preset and distance-capped on `Bal`/`High`) + `4` procedural `5×7` bitmap `ImageTexture` signs. Reuses existing CC0 PBR textures (`0` extra texture files on disk).
- **Industrial Zone (`Westgate Depot`, `x = -104..-44, z = -42..6`, elev `0.90 m`):**
  - Enterable `Factory_Hall` (`(-82, -24)`, `20×12 m`, open `5.6 m` south loading bay + `2.2 m` east door, steel trusses, brick office wall, machinery, rack, crate)
  - `Warehouse_North` (`(-56, -28)`, `14×9 m`), `Gatehouse` (`(-60.5, 2.0)`, `4.2×3.8 m`)
  - `3` silos/tanks with overhead connecting pipes, `6` shipping containers, `2` static freight trucks (`Truck_0` parked parallel to loading dock at `(-82.5, -14.2)`), perimeter fence with open south drive gate (`x = -72..-64`) and east ped gate (`z = -20..-16`), light poles, bollards, `4` rusted oil drums (with colliders), `3` wooden pallets, drainage grate at `(-63.6, 6.8)`, and paved access spur (`x = -68, z = -12..14`).
- **Farmland (`Oakridge Farms`, `x = -102..-42, z = 26..90`, elev `0.65 m`):**
  - Enterable red timber `Barn_Main` (`(-80, 48)`, `14×10 m`, open `4.0 m` east door, stall divider, hay stack)
  - `Grain_Silo` (`(-91.5, 48)`), `Farm_Shed` (`(-80, 35)`, `6×4.6 m`), `Farmhouse` (`(-56, 36)`, `7.6×9.6 m` world footprint)
  - `4` varied fields: plowed EW furrows (`Field A`), golden NS wheat rows (`Field B`), raised vegetable beds with stakes (`Field C`), harvested stubble with `8` hay bales (`Field D`), `2` static tractors, `40` wild grass patches along fence corners/margins, and split-rail fences with `add_wall_box(...)` colliders and wide open gates on `x = -68`, `z = 54`, and the ditch exit.
- **Roadside Transition & Polish (`_build_e4_roadside_details`):**
  - `2` abandoned roadside wrecks (sedan at `(-42.0, road_center_z(-42)+5.8)` and pickup at `(-62.6, 75.0)`) with wall-box colliders.
  - `4` damaged asphalt patches & cracked slabs on the west bridge approach and depot spur.
  - `8` utility poles with drooping 3-segment catenary cables connecting Main Bridge west approach → `(-62.0, 5.8)` → Westgate Depot and branching south to Oakridge Farms.
  - `4` procedural `5×7` bitmap signs verified `4.09–9.03 m` clear of `road_center_z(x)` (`SignWestgate`, `SignOakridge`, `SignBridge`, `SignDepotDir`).
- **River & Irrigation Ditch (`Millbrook Creek`):**
  - Carved riverbed (`0.85–0.92 m` below `WATER_LEVEL = -0.35 m`) + east-west farm ditch (`z = 57.5, x = -100..-24.2`) with concrete culvert headwalls and corrugated pipe at `(-68.0, 57.5)`.
  - `water_e4.gdshader`: GLES3 `blend_mix` procedural ripples with view-space normal shimmer, `COLOR.r` flow switch (river `+Z` vs ditch `+X`), soft shoreline foam/fade, **0 texture samplers**.
- **Bridges & Unified Support Height:**
  - `WorldLayout.sample_support_height(x, z) = maxf(sample_height(x, z), bridge_deck_height(x, z))` prevents recursive calls and is used by `main.gd` (player), `WorldLayout.clamp_camera_pos` (camera stays above bridge decks), and `drivable_car.gd` (4 wheels, slope, spawn, exit, recover).

| Bridge | Type | Center `(x, z)` | River Error | Water Clearance | Ramp Pitch (W / E) | Max `0.25 m` Step |
|---|---|---|---:|---:|---:|---:|
| `Main Bridge` | Drivable concrete/steel | `(-24.27, 13.58)` | `+0.00 m` | `1.20 m` | `10.9° / 10.9°` | `0.048 m` |
| `Ped Bridge` | Timber footbridge (bollards) | `(-32.71, -18.0)` | `-0.00 m` | `1.07 m` | `1.5° / 0.5°` | `0.048 m` |
| `Farm Bridge` | Drivable timber | `(-23.76, 54.0)` | `-0.00 m` | `1.25 m` | `0.0° / 0.0°` | `0.000 m` |
| `Ditch Culvert` | Timber deck + pipe/headwalls | `(-68.0, 57.5)` | N/A | `1.06 m` | Flat deck | N/A |

### Static Verification Bugs Caught & Fixed
1. **`Farm Bridge` steep approach (`29.6° / 28.4°` → `0.0°`):** Added smooth grading for the east-west farm connector corridor (`z = 54, x = -48..2`) before carving the creek and raised `BRIDGE_FARM_Y` from `0.70` to `0.90 m`.
2. **`Main Bridge` brisk ramp (`14.0°` → `10.9°`):** Extended `BRIDGE_MAIN_HALF_L` from `10.8` to `11.8 m`.
3. **`Factory_Hall` / `Truck_0` overlap (`0.10 m` → `0` overlaps):** Repositioned `Truck_0` to `(-82.5, y, -14.2)` rotated `90°` parallel to the loading bay.
4. **`Farmhouse` minimap orientation:** Swapped `register_building_meta` footprint from `(9.6, 7.6)` to `(7.6, 9.6)` to match `-90°` Y rotation.
5. **Cylinder/cone winding & shader normal space:** Switched `_add_cyl`/`_add_cone_roof` to explicit CW vertex ordering and transformed `water_e4.gdshader` ripple normal offset into view space (`VIEW_MATRIX`).
6. **Junction utility pole & signs inside curving road:** At `x = -63.0`, `road_center_z(-63.0) = 10.56` (asphalt edge `7.36..13.76`). Simulated car routing flagged a pole at `(-63, 9.8)`; relocated junction pole to `(-62.0, 5.8)`, `SignWestgate` to `(-60.8, 6.5)`, `SignDepotDir` to `(-62.0, 15.6)`, and depot grate to `(-63.6, 6.8)`.
7. **Simulated Python route & collision suite (NOT Godot runtime):** All 4 drivable routes passed with `blocked=0` (`Main Rd + Main Bridge 14.8→-68.0`: `min_support_y=0.00m`; `Depot spur -68, 14→-14`: `0.09m`; `Farm lane + culvert -68, 14→78`: `0.03m`; `Farm East Link + Farm Bridge -68→12, z=54`: `0.67m`), `Ped Bridge` bollard blocks car / passes player, farm fence rail wall boxes block car, and `Factory_Hall`/`Barn_Main` doorways pass player.

### Honest E3.1 vs E4 Comparison
| Metric | v0.7.1-e3 | v0.8.0-e4 | Notes |
|---|---|---|---|
| Districts | Town (`Millbrook Crossing`) + E1/E2 | **+ Industrial (`Westgate Depot`) + Farm (`Oakridge Farms`) + River (`Millbrook Creek`)** | All connected by paved/dirt roads |
| Registered buildings | `7` town (`3` enterable) | **`13` (`+3` ind, `+3` farm; `5` enterable total)** | `0` overlaps across buildings & large props |
| Bridges & water | None | **`3` bridges + ditch culvert/pipe + `0`-sampler shader** | Unified `sample_support_height` (incl. camera) |
| Roadside details | Town only | **+ `2` wrecks, `4` damaged asphalt patches, `8` poles/cables, drums/pallets, `40` wild grass patches** | Farm fence rail colliders added |
| Extra texture files on disk | Baseline | **`0` added** | Reuses CC0 PBR textures + bitmap signs |
| Minimap | Town/roads/car/POIs | **+ River, ditch, ind yard, 4 crop fields, bridges, 5 POIs** | Still baked `256×256` (no 2nd `Camera3D`) |
| Telemetry | `town_vs_forest_driving` | **+ `e4_districts` (`industrial`, `farm`, `river`) & `E4:` HUD line** | `Perf` panel `283 px` clear of vitals |
| Avg FPS / 1% Low / VRAM (Redmi Note 7 Pro) | **Not tested** | **Not tested** | **No fabricated numbers — run CI APK on device** |

### Known Limitations & Redmi Note 7 Pro Test Checklist
- Godot `4.4.1` is **not installed locally** — no local engine render, screenshots, or APK export exist. **`v0.8.0-e4` has NOT been built in GitHub Actions or physically tested on a Redmi Note 7 Pro yet.**
- Static freight trucks, tractors, roadside wrecks, silos, oil drums, pallets, and crop rows are non-interactive environmental props.
- River water shader uses procedural ripples without planar reflections or screen-space refraction (intentional Adreno 612 performance choice).
- **Device test checklist:**
  1. Run **Actions → Build Godot 4 Android Debug APK** (`versionCode 10`, `0.8.0-e4`) and install `afterlane-godot-debug.apk`.
  2. Verify spawn view still shows campfire, car at `(14.8, 14.1)`, and *Millbrook Crossing* cleanly.
  3. Drive west over **Main Bridge** (`x = -24.27`), confirm smooth ramp entry/exit, camera stays above deck, no sinking or snagging, then turn north onto the paved **Westgate Depot** spur (`x = -68`), enter `Factory_Hall`, and check yard clearances around trucks/containers/drums.
  4. Drive south along **Oakridge Farms** lane across the ditch culvert, inspect `Barn_Main` (walk inside), `Farmhouse`, 4 distinct fields, hay bales, wild grass patches, tractors, and solid fence rails; drive east across **Farm Bridge** (`z = 54`) back toward town.
  5. Walk across **Ped Bridge** (`z = -18`) and confirm car stays blocked by bollards; test wading off-bridge into shallow river (`water` drag slows car cleanly) and `Recover` onto nearest road.
  6. Verify minimap shows river, ditch, 3 bridges, depot, 4 crop field tones, and building footprints during zoom (`-`/`+`), `N`/`H` rotation, and `×`/`Map` collapse.
  7. Check `Qual: Low / Bal / High` presets (`E4ReedsAndWeeds` hides on `Low`), toggle `Perf`, and export `JSON` to record real Adreno 612 metrics across `town`, `industrial`, `farm`, and `river`.

---

## 15. v0.9.0-e5 — Environment Phase E5 (Dynamic Weather & Environmental Atmosphere)

### Scope & Preserved Systems
- Extends active sector `(0, 0)` (`256 m × 256 m`, seed `133742`) without starting E6 or modifying `survivor.glb`, v0.4.1 21-state idle, touch controls, `Bag`, campfire, minimap (no fake weather markers), E1 terrain/shelter, E2 wilderness (`760` trees), E3 *Millbrook Crossing* + car, E4 *Westgate Depot* / *Oakridge Farms* / *Millbrook Creek* / `3` bridges, or the `120 s` day/night cycle.

### Weather Architecture & 4 States (`godot/scripts/weather_controller.gd`)
| State | Cloud Cover | Wind | Sun Dim | Ambient Mul | Fog (`Low / Bal / High`) | Rain Streaks (`Low / Bal / High`) |
|---|---:|---:|---:|---:|---|---|
| `CLEAR` | `0.14` | `0.22` | `1.00` | `1.00` | `0.0056 / 0.0046 / 0.0040` (`~179–250 m`) | `0` (hidden) |
| `CLOUDY` | `0.80` | `0.56` | `0.56` | `0.92` | `0.0109 / 0.0104 / 0.0100` (`~92–100 m`) | `0` (hidden) |
| `RAIN` | `0.92` | `0.78` | `0.46` | `0.88` | `0.0148 / 0.0147 / 0.0145` (`~67–69 m`) | `140 / 260 / 380` (1 draw call) |
| `FOG` | `0.58` | `0.18` | `0.52` | `0.96` | `0.0276 / 0.0286 / 0.0290` (`~34–36 m`) | `0` (hidden) |

- **Transitions & Controls:** Smoothstep blending (`14.0 s` auto-cycle, `4.5 s` manual test cycle via top-right `Wx:` button or key `T`; auto-cycle toggle via key `Y`). Wetness ramps `0→90%` in `~16.3 s` during rain and dries `100→10%` in `~33.4 s` during daylight. Uniforms pushed at `~12 Hz`; audio updated at `10 Hz`.
- **Day/Night Compatibility:** Weather outputs multiplicative/desaturation modifiers applied cleanly inside `_apply_day_night()` so dawn/day/dusk/night remain intact and night rain never turns pitch black (`ambient_light_energy >= 0.24`). Lighting refreshes even while `Sky:OFF` during weather transitions or thunder flashes.
- **Shaders (0 extra texture samplers):** `clouds_e5.gdshader` (0 samplers), `rain_e5.gdshader` (0 samplers, GPU-wrapped `MultiMesh`), `foliage_wind_e5.gdshader` (1 reused sampler) & `bark_wind_e5.gdshader` (2 reused samplers, matched phase/bend so canopies stay attached to trunks; wind distance-faded `55/82/105 m`), `terrain_e1.gdshader` (7 samplers unchanged; wetness-masked `SPECULAR` so dry terrain stays matte Lambert; rut/dirt puddles + raindrop rings), `water_e4.gdshader` (0 samplers; wind chop + raindrop rings).
- **Adreno 612 GLES3 Safety Fixes:** Fixed inverted `smoothstep` edge orders and `pow(0, 0.65)` in `rain_e5.gdshader`, and replaced `pow((dz - 1.05) / 0.42, 2.0)` with `rut_d * rut_d` in `terrain_e1.gdshader`.
- **Vehicle & Shelter Integration:** `drivable_car.gd` darkens/glosses exterior (`roughness 0.62→0.16`) with subtle physically justified wet grip (`×0.86` asphalt / `×0.88` off-road, braking `×0.90`). Shelter detection covers E1 shelter, all enterable `buildings_meta` interiors, and `in_vehicle` (dimming rain streaks and crossfading outdoor rain ↔ roof rain).
- **Audio Assets (`godot/assets/audio/`, CC0 / original procedural Python synthesis):** 7 new `22,050 Hz` 16-bit mono WAVs (`990.8 KB` total; `1,077.0 KB` across all 9 WAVs incl. E3 car loops: `ambience_wind_light`, `ambience_wind_strong`, `ambience_rain`, `ambience_rain_roof`, `ambience_forest`, `ambience_town_ind`, and `thunder_distant` one-shot). Documented in `godot/assets/audio/ATTRIBUTION.md`.

### Performance Status & Known Limitations
- **Per-weather FPS / VRAM (Redmi Note 7 Pro):** **NOT tested** — Godot `4.4.1` is NOT installed locally, no screenshots or local APK exist, and **`v0.9.0-e5` has NOT been built in GitHub Actions or physically tested on a Redmi Note 7 Pro yet.** Use the new `weather_states` (`clear`, `cloudy`, `rain`, `fog`) fields in exported JSON telemetry to measure real Adreno 612 deltas.
- **Known Limitations:** Rain streaks are GPU-wrapped around focus position without screen-space drop collision or planar puddle reflections (intentional mobile budget choice); thunder flashes are soft global ambient/sun pulses without directional lightning bolts; audio loops are procedural synth textures rather than field recordings.
- **Device Test Checklist:** Build `Actions → Build Godot 4 Android Debug APK` (`versionCode 11`, `0.9.0-e5`), test `Wx:` button cycling through `CLEAR → CLOUDY → RAIN → FOG` in both Day and Night (`Sky:ON`/`OFF`), confirm wet ground/puddles/car sheen/subtle wet braking & steering, walk inside shelter/`House A`/`Factory_Hall`/`Barn_Main` and enter car to verify rain attenuation & roof-rain crossfade, listen for distant thunder & zone ambience shifts (forest vs town/industrial), switch `Qual: Low / Bal / High`, verify minimap has zero fake weather markers, and export `JSON` for per-weather profiling.

---

## 16. v0.10.0-e6 — Environment Phase E6 (World Streaming, Sector Management & LOD)

### Scope & Preserved Systems
- Introduces an `8 × 8` sector grid (`64` sectors total, `256 m × 256 m` each = `2,048 m × 2,048 m` outer grid, centered `2,000 m × 2,000 m` playable boundary `[-996, +996]`).
- **Origin sector `(0, 0)` (`[-128, +128]`)** preserves all E1–E5 systems untouched: terrain (**`0.00000000 m` diff vs E5**), shelter, campfire, `760` trees, *Millbrook Crossing*, drivable car, *Westgate Depot*, *Oakridge Farms*, *Millbrook Creek*, `3` bridges, `WeatherController`, `120 s` day/night cycle, `survivor.glb`, v0.4.1 idle, touch controls, and `Bag`.

### Architecture & Streaming Design
| Component | Script | Responsibility |
|---|---|---|
| Sector Math & Continuity | `world_layout.gd` + `seeded_rng.gd` | `sx, sz ∈ [-4, 3]` (`sec_%d_%d`), `hash_sector_seed()`, smooth `128..196 m` rim fade-out, macro outer hills, `920..1024 m` border hills, full `2 km` E–W road recovery, extra-collider collision API |
| Persistent State Store | `world_state_store.gd` | Sector-keyed dictionary + `user://afterlane_world_state.json` persistence: visited flags, tree states, objects, interactions, vehicle state, empty `structures` schema |
| Sector Manager (3 LODs) | `sector_manager.gd` | Origin `(0, 0)` locked active; outer sectors share `MeshFactory` materials (`0` duplicated textures). `NEAR` (`32×32`, full trees/rocks/colliders), `MIDDLE` (`16×16`, 50% trees, rocks/colliders), `FAR` (`8×8` vertex-color matte, 10-tri tree impostors, no collision) |
| Dynamic World Streamer | `world_streamer.gd` | Directional vehicle look-ahead (`clampf(speed * 2.4, 18, 68 m)`), caps (`Low`: `9`+origin, `Bal`: `16`+origin, `High`: `25`+origin), max `1` prep stage/frame and `1` unload/tick |
| Horizon Ring Relocation | `mesh_factory.gd` | Moved `DistantHorizonHills` radii from `124..445 m` to `1018..1620 m` so outer traversal never hits a skyline wall |
| Multi-Sector Minimap | `minimap.gd` | Retains `256×256` origin map (`1 m/px`) + adds single `512×512` RGBA8 fog-of-war world atlas (`1.0 MiB` VRAM, `2` samplers total); lazy `reveal_sector()`, `256 m` zoom tier, active sector badge |
| Vehicle Safety Guard | `drivable_car.gd` | Queries nearby outer-sector colliders; applies smooth braking hold (`preload_hold = true`) if approaching an unready sector |

### Honest E5 vs E6 Status & Verification
- **Static & Deterministic Verification (Python, NOT Godot runtime):** `18` GDScript files + `6` shaders + `9` WAVs (`0` syntax/delimiter/`res://`/shader errors), `47/47` `Perf` overlay format specs (`280 px` clear of bottom-left vitals at `1280×720`), `0.00000000 m` origin diff vs E5, max edge step across `±0.01 m` = `0.00640 m` terrain / `0.001459 m` road / `0.005067 m` river, `64/64` unique deterministic sector seeds, streaming caps verified (`Low: 10`, `Bal: 16`, `High: 25` peak of `64`).
- **Performance / Memory (Redmi Note 7 Pro):** **NOT tested** — Godot `4.4.1` is NOT installed locally, no screenshots or local APK exist, and **`v0.10.0-e6` has NOT been built in GitHub Actions or physically tested on a Redmi Note 7 Pro yet.** Do NOT claim streaming FPS stability, VRAM headroom, or production-readiness until physical-device JSON exports are collected.
- **Known Limitations:** Outer sectors use procedural woodland/countryside/highway-corridor/river-valley biomes with occasional concrete ruin shells (no full secondary towns yet); player-built `structures` persistence is schema-only (no construction mechanic in E6); minimap atlas stores `64×64` px per outer sector (`4 m/px`) rather than `256×256`.
- **Device Test Checklist:** Build `Actions → Build Godot 4 Android Debug APK` (`versionCode 12`, `0.10.0-e6`), install on Redmi Note 7 Pro, drive east past `x = +128 m` along the main highway and north/south across sector edges, verify smooth terrain/road transitions (no cliffs or horizon wall blocking `(0,0)`), check `Sec:` HUD readout stays bounded (`<= 16–17` on `Bal`), confirm minimap reveals newly visited sectors out of fog-of-war without marker jumps, test `Low/Bal/High` presets, return to `(0,0)` to confirm deterministic layout & E1–E5 preservation, and export `JSON` for real Adreno 612 streaming/memory metrics.





