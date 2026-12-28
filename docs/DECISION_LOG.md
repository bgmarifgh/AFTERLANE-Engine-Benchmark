# AFTERLANE — Engine Decision Log

> **CURRENT DECISION STATUS: `UNRESOLVED` (Awaiting Physical Redmi Note 7 Pro Benchmark Evidence)**

No engine has been selected as the winner for AFTERLANE. This log exists strictly to record verified evidence, trade-offs, and final approval once testing completes.

---

## Decision Summary

| Field | Value |
|---|---|
| **Selected Engine** | **NONE — UNRESOLVED** |
| **Date Decided** | Pending real-device testing |
| **Candidates Under Test** | 1. Godot 4.4.1 (`gl_compatibility` / ES 3.0) · 2. Three.js (WebGL 2) · 3. Babylon.js (WebGL 2) |
| **Reference Device** | Redmi Note 7 Pro (Snapdragon 675, Adreno 612, Android 10, ~5.5 GiB RAM) |
| **Unity 6 LTS Note** | Excluded prior to benchmark due to legitimate phone-only/no-PC Personal license CI activation blockers (documented in the main AFTERLANE Master Design Foundation). |

---

## Mandatory Criteria Before Locking an Engine

- [ ] At least **3 repeat runs** recorded for Godot 4 APK on physical Redmi Note 7 Pro.
- [ ] At least **3 repeat runs** recorded for Three.js WebGL 2 on physical Redmi Note 7 Pro (browser AND Android WebView if WebView delivery is being considered).
- [ ] At least **3 repeat runs** recorded for Babylon.js WebGL 2 on physical Redmi Note 7 Pro (browser AND Android WebView if WebView delivery is being considered).
- [ ] At least one **20-minute continuous soak test** completed per candidate checking crashes, WebGL context loss, memory drift, and thermal throttling.
- [ ] Exported JSON summaries reviewed for Avg FPS, 1% Low FPS, P50/P95/P99 frame times, build size, cold-start time, and battery impact.
- [ ] Ecosystem evaluation completed: world streaming, LOD/occlusion, native physics, dedicated headless Linux server parity, downloadable `.pck`/asset patching, and phone-only GitHub Actions buildability.

---

## Chronological Log Entries

### Entry 001 — Benchmark Scaffold Created
- **Status:** Open / No Winner Selected.
- **Fact:** Initial equivalent benchmark scenes created for Godot 4, Three.js, and Babylon.js using procedural primitive geometry and deterministic seed `133742`.
- **Evidence Available:** Web prototype TypeScript compilation and Vite production builds only (see repository README / CI logs). **Zero Android physical-device metrics existed at scaffold time.**

### Entry 002 — Phase 3 Direction: Godot 4.4.1 Optimization & Survival Vertical Slice
- **Status:** Active implementation (Phase 3 physical-device validation **pending**).
- **Direction:** Proceed with **Godot `4.4.1-stable` (`gl_compatibility`)** for Phase 3 optimization and survival vertical slice, preserving the Three.js and Babylon.js benchmark projects untouched.
- **Previous Godot Physical Baseline (User-Reported, Redmi Note 7 Pro / Android 10 / Adreno 612):**
  - Average FPS: `~24 FPS`
  - 1% Low FPS: `~18.4 FPS`
  - P50 Frame Time: `~38.9 ms`
  - P95 Frame Time: `~50.0 ms`
  - P99 Frame Time: `~54.4 ms`
- **Phase 3 Target:** Stable **30 FPS** minimum (`33.3 ms`), stretch goal 40–60 FPS where achievable.
- **Phase 3 Evidence Available:** Static code/workflow checks only (`docs/GODOT_OPTIMIZATION_REPORT.md`). **Zero Phase 3 APK or physical-device FPS numbers exist yet.**

### Entry 003 — v0.2.0 Physical Baseline & v0.3 Character + Touch Fix
- **Status:** Active implementation (`v0.3.0` physical-device validation **pending**).
- **v0.2.0 Physical Baseline (User-Reported, Redmi Note 7 Pro / Android 10 / Adreno 612):**
  - Average FPS: `43.8 FPS`
  - 1% Low FPS: `41.2 FPS`
  - Memory: `29.6 MiB`
  - Draw Calls: `70`
  - Defect reported: Virtual joystick worked, **all HUD buttons ignored taps**.
- **v0.3.0 Changes Implemented:**
  - Replaced primitive block player with CC0 Grab3D *Hiker* rigged human (`14,999` tris, `24` bones, `1024×1024` albedo + `512×512` normal/ORM, `1.21 MB`) with `idle`/`walk`/`run`/`sprint`/`jump`/`land` animations, matching FP arms, subtle fill light, and skippable `3.2 s` spawn intro camera.
  - Fixed Android touch input by enabling `pointing/emulate_mouse_from_touch=true` in `project.godot` and adding raw multi-touch `InputEventScreenTouch` button dispatching with hold-safe debounce in `survival_hud.gd` so buttons work simultaneously with the joystick.
- **v0.3.0 Evidence Available:** Static source/GLB verification only. **NOT yet built in GitHub Actions or tested on physical Redmi Note 7 Pro.**

### Entry 004 — v0.3 Reported FPS Variance & v0.4 Human Character Realism Overhaul
- **Status:** Active implementation (`v0.4.0` physical-device validation **pending**).
- **v0.3.0 User-Reported Observation (Redmi Note 7 Pro screenshots):** FPS ranged **`~17.5 to 29.3 FPS`** depending on scene, sometimes higher while moving than standing still.
- **v0.4.0 Root-Cause Fixes & Realism Upgrades:**
  - Rebuilt `survivor.glb` from uncompressed CC0 Grab3D *Hiker* (`300k` tris) → **`23,999` tris (`u16`, `2.44 MB`)** with `--error 0.005 --lock-border`, preserving `+54%..77%` more head/face/hand/torso/leg geometry, **100% outward-wound `CULL_BACK`** (`doubleSided: false`, 304 flipped tris, 0 backwards remaining), **baked orthogonal `TANGENT` (`VEC4`)**, normalized `WEIGHTS_0` (`775` rows fixed), **`2048×2048` subtly weathered albedo**, **`1024×1024` normal map** (`scale 1.35`), and **`512×512` metallic-roughness**.
  - Removed the expensive `_char_fill_light` `OmniLight3D` light pass on `_player`, replacing it with zero-extra-light directional rim lighting (`rim_enabled`, `DIFFUSE_LAMBERT_WRAP`) synced to the day/night cycle.
  - Added explicit animation state machine (`IDLE`, `WALK`, `RUN`, `SPRINT`, `STOP`, `JUMP`, `LAND`) calibrated to measured FK stride speeds (`1.52 m/s` walk, `2.75 m/s` run) with foot-grounding offset (`-3.2 cm` during locomotion), refined TP camera framing + sprint FOV kick (`64° → 68°`) + prop collision guard, and idle-vs-moving FPS / visible objects / VRAM diagnostics.
- **v0.4.0 Evidence Available:** Static GLB/texture/GDScript verification only. **NOT yet built in GitHub Actions or tested on physical Redmi Note 7 Pro.**

### Entry 005 — v0.4.1 Advanced Natural Human Idle Behaviour
- **Status:** Active implementation (`v0.4.1` physical-device validation **pending**).
- **Root Cause Found in v0.4 Idle:** The prior `idle` clip blended `walk` frames (`0.24` / `0.74`), leaving arms flared in a mannequin A-pose (`LeftHand` at `±0.50 m`) and rotating bones around raw local axes rather than world anatomical axes.
- **v0.4.1 Upgrades Implemented:**
  - Added `/godot/scripts/idle_poses.gd` with precomputed, 2-bone analytical IK stances and arm poses verified against all `22,872` mesh vertices (`0.00 cm` planted-foot error, `+1.3 cm` to `+23.6 cm` exterior wrist/palm/elbow clearance, shortest-arc quaternion continuity, zero runtime IK cost).
  - Added `/godot/scripts/idle_controller.gd` providing **21 weighted, cooldown-gated idle animations** (natural asymmetric resting stance, L/R weight shifts, look-around, horizon scan, over-shoulder L/R, look-behind, look-down, exterior jacket/trouser pocket rests, head scratch, hair adjust, jacket adjust, L/R backpack strap adjust, rub hands, shoulder stretch) plus a lightweight `SkeletonModifier3D` (`HeadGazeModifier`) for independent `neck`/`Head` micro-glances (disabled immediately while moving -> `0 µs` locomotion overhead).
  - Updated `player_character.gd` to interrupt idle gestures immediately on locomotion/jump/land, settle `stopping`/`land` cleanly into the new resting pose, and expose live `IDLE:<VARIANT>` in HUD/JSON telemetry.
- **Honest Rig & Geometry Limitations:** Jacket/trouser pockets are closed solid outer shell geometry (`528` verts, `0.6%` inward normals — no recessed pocket cavity), so pocket gestures are exterior pocket-flap/seam rest poses to prevent clipping. The 24-bone Meshy rig has no separate finger/phalanx bones, no eye/eyelid bones, and zero morph targets (gaze is achieved via independent `neck`/`Head` motion).
- **v0.4.1 Evidence Available:** Static FK/IK clearance and GDScript verification only. **NOT yet built in GitHub Actions or tested on physical Redmi Note 7 Pro.**

### Entry 006 — v0.5.0-e1 Environment Phase E1 (World Foundation & First Playable Landscape)
- **Status:** Active implementation (`v0.5.0-e1` physical-device validation **pending**).
- **World Direction Documented (Metadata Only):** `2 km × 2 km` playable target inside an `8 × 8` grid of `256 m` sectors (`2,048 m` grid, centered `2,000 m` boundary). E1 implements **only active sector `(0, 0)`** (`256 m × 256 m`); no 64-sector generation or fake world streaming.
- **E1 Upgrades Implemented:**
  - **Terrain & Materials:** `72×72` heightfield with varied elevation (`0.00–17.77 m`: shelter/clearing pad, southern drainage hollow, north wooded ridge, banked curving road, foothills rim) driven by `godot/shaders/terrain_e1.gdshader` (`7` samplers: `5` CC0 Poly Haven albedos + `2` normals, macro anti-tiling variation, **rural dirt-and-gravel road** with dual worn tire ruts, dusty overgrown center crown, gravel shoulders, zero painted highway stripes, matte Lambert shading).
  - **CC0 Photogrammetry Props (`1,039.0 KB` / `1.01 MB` total):** `boulder_01.glb` (`760` tris) + `boulder_01_lod1.glb` (`194` tris), `tree_stump_01.glb` (`985` tris), `dead_tree_trunk.glb` (`1,116` tris), `stone_fire_pit.glb` (`967` tris), `barrel_02.glb` (`752` tris), `wooden_crate_02.glb` (`722` tris) — all `Float32`/`UInt16`, `CULL_BACK`, zero Draco.
  - **Mixed-Species Forest, Bushes & Ground Cover:** Replaced cone primitives with `3` real textured species (`spruce/fir`, `Scots pine`, `muted broadleaf`) built from curved bark trunks + real photographed Poly Haven alpha-scissor foliage cutout cards (`foliage_spruce.png`, `foliage_pine.png`, `foliage_broadleaf.png`). Added **`110` chunked woodland bushes** (7 arched cards sharing `foliage_broadleaf.png`, `0` extra VRAM, `0.44 * s` collision in `8×8` spatial hash) and expanded **`320` chunked grass tufts** (`foliage_grass.png`) with explicit preset draw-distance limits (`visibility_range_end` + chunk culling, `+46 m` half-diagonal safety margin so chunk corners never pop out under the player's feet; bushes `42/64/88 m`, grass `OFF/38/54 m`).
  - **Shelter & Skyline:** Upgraded shelter to a 3-surface weathered PBR concrete/timber/sloped-rusted-roof structure with a deepened concrete foundation skirt (`-0.48..+0.12 m`) so corners never float on slopes (preserving exact `10 m × 8 m` wall AABBs). Added a low-poly rolling horizon ridge ring (`124–445 m`, `0` shadows) and switched sky from flat `BG_COLOR` to `ProceduralSkyMaterial` (`RADIANCE_SIZE_32`, `PROCESS_MODE_INCREMENTAL`) synced to the `120 s` day/night cycle (`Night` / `Dawn` / `Day` / `Dusk`).
- **Preserved Systems:** `survivor.glb` (`2,558,268` bytes untouched), v0.4.1 21-state idle system, all multi-touch controls, `Bag` drawer, `Low`/`Bal`/`High` presets, `8×8` spatial-hash collision, and JSON telemetry export.
- **E1 Evidence Available:** Static GDScript/shader/GLB/texture verification only. **NOT yet built in GitHub Actions or tested on physical Redmi Note 7 Pro.**

### Entry 007 — v0.6.0-e2 Environment Phase E2 (Wilderness Expansion)
- **Status:** Active implementation (`v0.6.0-e2` physical-device validation **pending**).
- **Scope:** Extends active sector `(0, 0)` (`256 m × 256 m`) only. Preserves E1 terrain heightfield, dirt-and-gravel road, shelter, campfire, `survivor.glb` (`2,558,268` bytes), v0.4.1 idle system, multi-touch controls, `Bag` drawer, and `120 s` day/night cycle. No chopping gameplay, inventory expansion, crafting, multiplayer, weather, or town buildings added.
- **E2 Upgrades Implemented:**
  - **Clustered Natural Forest (`760` trees, `6` variants, `3` LOD tiers):** Rejection-sampled around `6` dense `GROVE_CENTERS` and carved by `3` sunlit `GLADE_CLEARINGS` (deterministic seed `133742`, `0` fallbacks, `0` road/trail/shelter violations). Variants: mature spruce (`212`), mature Scots pine (`185`), mature broadleaf (`115`), young conifer sapling (`113`), young broadleaf sapling (`56`), and bark-only dead standing snag (`79`, zero leaf overdraw). Mature trees feature `LOD0` buttress root flares and subtle lean (`±0.045 rad`).
  - **Forest Floor Props & Details:** `145` instanced boulders (`boulder_01`/`lod1`), `34` slope-pitched fallen logs (`dead_tree_trunk.glb`, 3-circle trunk collision), `44` forest stumps (`tree_stump_01.glb`), `185` shrubs (`2` variants: broadleaf shrub & sparser dry bramble), plus visual-only **`8×8` (`32 m`) micro-chunked** details with **zero collision**: `260` woodland ferns (new CC0 Poly Haven `fern_02` → `foliage_fern.png`, `384×384` RGBA, `75.4 KB`), `460` grass tufts, `180` fallen branches, `140` stone patches, and `240` fallen leaf/litter clusters (last three reuse existing textures — `0` extra VRAM).
  - **Walking Trails & Grounding:** Added 3 meandering woodland foot trails (North Ridge Loop, East Woodland Path, South Hollow Track) and tied `forest_floor_factor` directly to `woodland_density(x, z)`.
  - **Future Harvest Metadata (Metadata Only):** Every tree stores `id`, `species_name`, `maturity`, `harvestable`, `wood_yield`, `chop_hp`, `stump_variant`, `state` with spatial lookup `find_nearest_tree_meta(pos, max_dist)`.
  - **Telemetry Diagnostics:** Added `open_vs_dense_forest` profiling accumulators (`open_fps`, `open_avg_draws`, `open_avg_trees`, `dense_fps`, `dense_avg_draws`, `dense_avg_trees`) and live HUD zone/tree/LOD readout.
- **E2 Evidence Available:** Static GDScript/shader/GLB/texture checks and Python deterministic layout verification only (`0` errors, `0` warnings). **NOT yet built in GitHub Actions or tested on physical Redmi Note 7 Pro.**

### Entry 008 — v0.7.0-e3 Environment Phase E3 (Abandoned Town + Drivable Car)
- **Status:** Active implementation (`v0.7.0-e3` physical-device validation **pending**).
- **Scope:** Extends active sector `(0, 0)` (`256 m × 256 m`, seed `133742`) only — **no E4 systems** (no inventory expansion, crafting, multiplayer, weapons, or combat). Preserves E1 terrain/dirt road/shelter, E2 wilderness (`760` trees, `6` variants, trails, props), `survivor.glb` (`2,558,268` bytes), v0.4.1 21-state idle system, `Bag` drawer, and `120 s` day/night cycle.
- **E3 Upgrades Implemented:**
  - **Abandoned Rural Town ("Millbrook Crossing"):** Built via `godot/scripts/town_builder.gd` on a gently graded plateau (`1.25 m` elevation, `18 m` transition ramp) seamlessly connected to the eastern road (`x=34..114`). Includes **3 fully enterable buildings** (`House_A` residential, `House_B` residential, `Shop_Main` *MILLBROOK GROCERY*) with furniture & wall collision, **4 exterior-only buildings** (`Community_Hall`, `Garage_Workshop`, `House_C`, `Shed_Store`), paved main road & cross-street (`x=71`), concrete curbs/sidewalks, fences & courtyard walls with open gates, `12` utility poles with streetlight hoods & drooping overhead cables, `5` weathered signs (`SignMillbrook`, `SignGrocery`, `SignCommunity`, `StopSign_NW`, `StopSign_SE`), and `3` parked vehicle wrecks — batched into **`9` static meshes + `5` sign boards** to stay lightweight on Adreno 612.
  - **Drivable Passenger Car (`godot/scripts/drivable_car.gd`):** Custom stable 4-wheel analytical-ground suspension controller (avoids `VehicleBody3D` jitter/rollovers at 30 Hz physics), weathered slate-blue hatchback/sedan (`4.38 × 1.82 × 1.44 m`), rotating/steering wheels with suspension travel, visible interior & rotating steering wheel, toggleable headlights (`SpotLight3D`s disabled on `Low` preset), brake/reverse taillights, surface-dependent speed/grip (`asphalt` / `gravel` / `grass`), 6-circle `WorldLayout.resolve_vehicle_collision(...)`, clamped chassis pitch/roll (`±15°`/`±11°`), manual `Recover` to nearest road, seamless `2.0 s` original procedural engine & tire WAV loops (`86.2 KB` total), exact FK-solved seated driver pose in `player_character.gd`, and `Chase` + `Cabin` cameras.
  - **Separate Multi-Touch Driving HUD (`godot/scripts/survival_hud.gd`):** Swaps cleanly with on-foot controls (`set_driving_mode`), with per-finger `_held_drive_touches` tracking (`TOUCH_EMU_SUPPRESS_MS` guard prevents stuck pedals with `emulate_mouse_from_touch=true`), steering arrows (`◀`/`▶`), `REV`/`BRK`/`GAS` pedals, `Exit`/`Cam`/`Lights`/`Recover` buttons, and compact speedometer (`KM/H`, gear `N/R/1-4`, surface badge, RPM bar).
  - **Telemetry (`godot/scripts/telemetry.gd`):** Bumped to `0.7.0-e3` with `town_vs_forest_driving` accumulators (`town_fps`, `town_avg_draws`, `drive_fps`, `drive_avg_draws`, `drive_avg_speed_kmh`).
- **E3 Evidence Available:** Static GDScript syntax/signature/delimiter/indentation checks, WAV frame verification (`22,050` frames matching `loop_end`), asset budget checks (`289.4 KB` town textures + `86.2 KB` audio), and Python geometric clearance verification against exact `WorldLayout.road_center_z(x)`. **NOT yet built in GitHub Actions or tested on physical Redmi Note 7 Pro.**

### Entry 009 — v0.7.1-e3 E3 Correction (Town + Car Visibility + Minimap)
- **Status:** Active implementation (`v0.7.1-e3`, `versionCode 9`; physical-device validation **pending**).
- **Root Cause (Why Car & Buildings Were Not Visible in v0.7.0-e3):** All 7 buildings, textures, signs, and the car were instantiated and exported properly (`export_filter="all_resources"`, zero `FileAccess.file_exists`, valid assets). However, from `SPAWN (-2.2, 10.6)` with default `_yaw = -0.34` and `HFOV = 96°` (`±48°`), **every building (`x = 36..111`, `45–93 m` away) and the car (`61.5, 18.0`, `64.1 m` away at `77.1°` off-axis) were `62°–91°` outside the initial FOV** (`103°–132°` off the intro camera), with trees along `x = 12..36` blocking sightlines and no minimap/diagnostics.
- **Corrections Applied:**
  - Relocated *Millbrook Crossing* west (`TOWN_CENTER = (50, 16)`, `x = 22..84`, `TOWN_TARGET_ELEV = 0.85 m`, `CROSS_STREET_X = 50`, `PAVED_ROAD = 16..86`), relocated `Garage_Workshop` to `(77.5, 4.2)` with dedicated driveway apron (zero overlaps across all 7 buildings), nudged `Wreck_Pickup` to `(77.5, 11.45)` and `StopSign_NW` to `(45.8, 12.0)`, removed `visibility_range_end` caps (`0.0`) on all 9 static town meshes, and registered all 7 buildings in `WorldLayout.buildings_meta`.
  - Moved car spawn to `(14.8, 14.1)` (`~17.4 m` east of spawn), added `WorldLayout.is_in_spawn_sightline(x, z)` clearing trees/rocks/bushes from `x: 5..24, z: 4..25`, added `DrivableCar.is_visual_ready()` / `get_mesh_count()` + null-guards, and framed spawn/intro cameras east-southeast (`_yaw = -1.35`, `INTRO_START_YAW = -1.62`) so **all 7 buildings, `SignMillbrook`, campfire, and the car are inside the initial `96°` HFOV**.
  - Added lightweight circular survival minimap (`godot/scripts/minimap.gd`): baked `256×256` RGBA8 `ImageTexture` (`~256 KB` VRAM, zero second `Camera3D`) + GLES3 circular mask shader (`34/56/88/128 m` zoom, North-up / Heading-up toggle, rotating `N` badge, live player arrow, clamped cyan vehicle icon, campfire, real town building footprints, discovery POIs) with `4` multi-touch `48×48` HUD buttons + collapsible `Map` chip.
  - Added live `debug_diagnostics` (`Scene`, `Town`, `Car`, `Plr`, `Map`) to both the compact `Perf` overlay and exported telemetry JSON.
- **Evidence Available:** Static checks across all **13** GDScript files (`0` errors, `0` format mismatches, `0` building overlaps, `0` HUD overlaps at `1280×720`, GLES3 shader & `res://` asset checks OK, mathematical camera frustum check confirming 7/7 buildings + car visible). **Godot `4.4.1` is NOT installed locally — no screenshots or local APK. NOT yet built in GitHub Actions or tested on physical Redmi Note 7 Pro.**

### Entry 010 — v0.8.0-e4 Environment Phase E4 (Industrial Zone, Farms, River & Bridges)
- **Status:** Active implementation (`v0.8.0-e4`, `versionCode 10`; physical-device validation **pending**).
- **Scope:** Extends active sector `(0, 0)` (`256 m × 256 m`, seed `133742`) without starting E5 (no additional vehicles, inventory expansion, crafting, weapons, combat, multiplayer, or weather). Preserves E1 terrain/shelter/campfire, E2 wilderness (`760` trees, `6` variants, trails, props), E3 *Millbrook Crossing* (7 buildings + car at `(14.8, 14.1)`), `survivor.glb`, v0.4.1 21-state idle system, `Bag` drawer, touch controls, and `120 s` day/night cycle.
- **E4 Additions Implemented:**
  - **River & Bridges (`Millbrook Creek`):** Winding river carved below `WATER_LEVEL = -0.35 m` (`depth 0.85–0.92 m`) + east-west farm irrigation ditch (`z = 57.5`). Single-draw-call `godot/shaders/water_e4.gdshader` (**0 texture samplers**, dual-wave procedural ripples, view-space normal shimmer, `COLOR.r` flow switch, bank fade/foam). `3` bridges + ditch culvert (concrete headwalls + corrugated pipe at `(-68.0, 57.5)`): `Main Bridge` (concrete/steel drivable, `(-24.27, 13.58)`, `10.9°` ramps, `1.20 m` clearance, parapet colliders), `Ped Bridge` (timber footbridge, `(-32.71, -18.0)`, car-blocked via bollards, `1.5°/0.5°` ramps), `Farm Bridge` (timber drivable, `(-23.76, 54.0)`, graded connector, `0.0°` ramps, `1.25 m` clearance).
  - **Support-Height Separation:** `WorldLayout.sample_height()` remains raw carved terrain while `WorldLayout.sample_support_height() = maxf(sample_height(), bridge_deck_height())` is queried by `main.gd` (player grounding), `WorldLayout.clamp_camera_pos()` (prevents chase/TP camera dipping under bridges), and `drivable_car.gd` (4 wheels, slope, spawn, exit, recover). Added shallow-water `"water"` surface drag/grip/speed cap (`6.5 m/s`) when off-bridge.
  - **Industrial Zone (`Westgate Depot`, `godot/scripts/e4_world_builder.gd`):** Enterable `Factory_Hall` (`20×12 m`, open `5.6 m` loading bay + `2.2 m` side door, trusses, office wall, machinery, rack, crate), `Warehouse_North` (`14×9 m`), `Gatehouse` (`4.2×3.8 m`), `3` silos/tanks + overhead pipes, `6` containers, `2` static freight trucks (`Truck_0` rotated parallel to loading dock for clean clearance), perimeter fences with open gates, yard light poles, bollards, `4` rusted oil drums (with colliders), `3` wooden pallets, depot drainage grate, and paved access spur at `x = -68`.
  - **Farmland (`Oakridge Farms`):** Enterable red timber `Barn_Main` (`14×10 m`, open `4.0 m` east door, stall wall, hay), `Grain_Silo`, `Farm_Shed` (`6×4.6 m`), `Farmhouse` (`7.6×9.6 m` world footprint), `4` distinct fields (plowed EW furrows, golden NS wheat rows, raised vegetable mound beds w/ stakes, stubble w/ `8` hay bales), `2` static tractors, split-rail fences with `add_wall_box(...)` colliders and open gates along `x = -68`, `z = 54`, and the ditch exit, plus `40` wild grass patches along fence corners/margins (`E4ReedsAndWeeds` max `180`, hidden on `Low`).
  - **Roadside Transition & Polish (`_build_e4_roadside_details`):** `2` abandoned roadside wrecks (sedan + pickup with wall-box colliders), `4` damaged asphalt patches/cracked slabs on the west bridge approach and depot spur, `8` utility poles with drooping 3-segment catenary cables (`E4GlassWindows` and `E4UtilityCables` capped at `visibility_range_end = 115.0 m`), and `4` procedural `5×7` bitmap `ImageTexture` signs verified clear of `road_center_z(x)`.
  - **Minimap & Telemetry:** `minimap.gd` bakes river, ditch, industrial yard, 4 distinct crop fields, and bridge decks into the existing `256×256` base texture (still zero second `Camera3D`), registers 5 new discovery POIs, colors footprints by `kind`, and renders bridge outline bars. `telemetry.gd` tracks `industrial`, `farm`, and `river` zones (`e4_districts`) and `main.gd` exposes E4 status in `Perf` overlay & JSON `debug_diagnostics`.
  - **Asset Reuse:** Reuses existing CC0 PBR textures in `assets/environment/textures/` and `assets/town/textures/` (zero new texture files on disk); procedural `5×7` bitmap `ImageTexture` signs.
- **Fixes Applied During Static Verification:** Fixed `Farm Bridge` approach steepness (`29.6° → 0.0°` by grading the east-west farm connector and raising `BRIDGE_FARM_Y` to `0.90 m`), lengthened `Main Bridge` ramps (`14.0° → 10.9°`), repositioned `Truck_0` to clear `Factory_Hall` (`0.10 m` overlap → `0` overlaps across all 20 E4/shelter buildings & large props), swapped `Farmhouse` minimap footprint `(9.6, 7.6) → (7.6, 9.6)` to match `-90°` Y rotation, set explicit CW winding in `_add_cyl`/`_add_cone_roof`, transformed `water_e4.gdshader` ripple normal shimmer into view space, upgraded `clamp_camera_pos` to `sample_support_height`, added full farm fence rail colliders, and relocated the junction utility pole (`(-62.0, 5.8)`), `SignWestgate` (`(-60.8, 6.5)`), `SignDepotDir` (`(-62.0, 15.6)`), and depot grate (`(-63.6, 6.8)`) off the curving main road (`road_center_z(-63.0) = 10.56`).
- **Evidence Available:** Static checks across all **14** GDScript files + **2** shaders (`0` syntax/delimiter/asset/overlap errors, all 3 bridges aligned `±0.00 m` with river center, `max_0.25m_step ≤ 0.048 m`, CW winding verified, all 4 signs `4.09–9.03 m` clear of road center, HUD `Perf` panel `283 px` clear of bottom-left vitals at `1280×720`) plus **Python-simulated 6-circle car route checks** (`Main Rd + Main Bridge`, `Westgate Depot spur`, `Oakridge Farms lane + culvert`, `Farm East Link + Farm Bridge` — all `blocked=0`; bollards block car / pass player; farm fence rails block car; `Factory_Hall` & `Barn_Main` doorways pass player). **Godot `4.4.1` is NOT installed locally — no screenshots, FPS measurements, or local APK. NOT yet built in GitHub Actions or physically tested on Redmi Note 7 Pro.**

### Entry 011 — v0.9.0-e5 Environment Phase E5 (Dynamic Weather & Environmental Atmosphere)
- **Status:** Active implementation (`v0.9.0-e5`, `versionCode 11`; physical-device validation **pending**).
- **Scope:** Extends E1–E4 inside active sector `(0, 0)` (`256 m × 256 m`, seed `133742`) without starting E6 or rewriting world architecture, minimap (no fake weather markers), `survivor.glb`, v0.4.1 idle, touch controls, `Bag`, campfire, or the `120 s` day/night cycle.
- **E5 Additions Implemented:**
  - **Centralized `WeatherController` (`godot/scripts/weather_controller.gd`):** 4 weather states (`CLEAR`, `CLOUDY`, `RAIN`, `FOG`), smoothstep transitions (`14 s` auto-cycle, `4.5 s` manual test cycle via HUD `Wx:` button or key `T`, toggle auto-cycle via key `Y`), gradual wetness ramp (`0→90%` in `~16.3 s` rain, `100→10%` in `~33.4 s` daylight dry), distant thunder scheduling with soft sheet-lightning flash during rain, and shelter detection across E1 shelter, all enterable `buildings_meta` structures (`House A`, `House B`, `Grocery`, `Factory`, `Barn`), and `in_vehicle`.
  - **4 New + 2 Upgraded GLES3 Shaders (0 extra texture samplers):** `clouds_e5.gdshader` (0-sampler drifting 2-octave fBM dome), `rain_e5.gdshader` (0-sampler single-draw GPU-wrapped `MultiMesh` streaks, `140/260/380` per `Low/Bal/High` preset), `foliage_wind_e5.gdshader` & `bark_wind_e5.gdshader` (matched phase/bend so canopies stay locked to trunks, root-anchored, distance-faded `55/82/105 m`, wet darkening), `terrain_e1.gdshader` (wet darkening + wetness-masked `SPECULAR` so dry ground stays matte Lambert + procedural rut/dirt puddles with animated raindrop rings), `water_e4.gdshader` (wind-driven chop + raindrop ripple rings).
  - **Wet Vehicles & Town/E4 Surfaces:** `drivable_car.gd` adds `apply_weather(wetness, rain_intensity)` (glossy wet exterior darkening + `roughness 0.62→0.16`, subtle physically justified wet grip `×0.86` asphalt / `×0.88` off-road, braking `×0.90`). `town_builder.gd` and `e4_world_builder.gd` expose `wet_mats` modulated at `~12 Hz`.
  - **Original Procedural Environmental Audio (`godot/assets/audio/` + `ATTRIBUTION.md`):** 7 CC0/original Python-synthesized `22,050 Hz` 16-bit mono WAVs (6 equal-power crossfaded seamless loops: light wind, strong wind, outdoor rain, roof rain, forest ambience, town/industrial ambience; 1 distant thunder one-shot). Smoothly crossfaded by weather, zone, and shelter state at `10 Hz`.
  - **Day/Night Sync, HUD & Telemetry:** `main.gd` applies weather modifiers (`sun_dim`, `ambient_mul`, `sky_desat`, `thunder_flash`, preset-scaled fog density) cleanly on top of the `120 s` day/night cycle and refreshes lighting whenever `_cycle_enabled` or weather is transitioning/flashing. `survival_hud.gd` adds `Wx:Clr` (`72×48`) button (78 px clear of widened clock at `1280×720`). `telemetry.gd` tracks per-weather frame times & draw calls (`weather_states`) and exports `v0.9.0-e5` diagnostics.
- **GLES3 / Adreno 612 Safety Fixes Caught During Code Review:** Fixed inverted `smoothstep` edge orders and `pow(0, 0.65)` in `rain_e5.gdshader`, and replaced `pow((dz - 1.05) / 0.42, 2.0)` (undefined for negative bases on GLSL ES 3.00 / Adreno GPUs) with explicit `rut_d * rut_d` in `terrain_e1.gdshader`.
- **Evidence Available:** Python static checks across all **15** GDScript files, **6** `.gdshader` files, and **9** `.wav` files (exact frame counts matching `loop_end`, 0 syntax/delimiter errors, 0 missing `res://` paths, 40/40 `Perf` overlay format specs, per-shader uniform parity, ascending `smoothstep` edges, HUD clearance at `1280×720`, transition/wetness/fog simulation). **Godot `4.4.1` is NOT installed locally — no screenshots, FPS measurements, or local APK. NOT yet built in GitHub Actions or physically tested on Redmi Note 7 Pro.**

### Entry 012 — v0.10.0-e6 Environment Phase E6 (World Streaming, Sector Management & LOD)
- **Status:** Active implementation (`v0.10.0-e6`, `versionCode 12`; physical-device validation **pending**).
- **Scope:** Implements an `8 × 8` (`64` sectors total, `256 m × 256 m` each, `2,048 m × 2,048 m` outer grid, centered `2,000 m × 2,000 m` playable boundary `[-996, +996]` player clamp) sector streaming architecture while preserving origin sector `(0, 0)` (all E1–E5 systems, buildings, car, river, bridges, campfire, shelter, `WeatherController`, `120 s` day/night cycle, `survivor.glb`, v0.4.1 idle, touch controls) completely intact. No E7 features, construction mechanic (schema array only), inventory expansion, crafting, weapons, combat, or multiplayer added.
- **E6 Additions Implemented:**
  - **Deterministic Sector Math (`world_layout.gd` + `seeded_rng.gd`):** Sector coordinates `sx, sz ∈ [-4, 3]` (`sec_%d_%d`), centered `(0, 0)` = `[-128, +128]`. Added `SeededRng.hash_sector_seed(WORLD_SEED, sx, sz)` producing `64/64` unique deterministic seeds.
  - **Seamless Terrain, Road & River Continuity:** Smoothly tapers the legacy E1 perimeter rim back down over `128..196 m` (leaving `(0, 0)` **0.00000000 m identical** to E5!), adds broad outer macro hills and outer `920..1024 m` border foothills, extends `find_nearest_road_point()` across the full `2 km` E–W road corridor, and relocates `DistantHorizonHills` out to radii `1018..1620 m` so outer traversal never clips a fake wall.
  - **Persistent State Store (`world_state_store.gd`):** Dictionary + `user://afterlane_world_state.json` persistence keyed by sector ID preserving visited flags, tree states (`"intact"`/`"felled"`), environmental object states, interactions, vehicle global state, and an empty schema-ready `structures` array for future building systems.
  - **Sector Manager & 3-Tier LOD (`sector_manager.gd`):** Permanently registers origin `(0, 0)` without unloading/duplicating E1–E5. Outer sectors reuse shared `MeshFactory` materials (`terrain_e1.gdshader` world-space UVs/wetness/puddles, `water_e4.gdshader` continuation for `sx == 0`, shared `tree_lod1/lod2` & `boulder_01_lod1` meshes — **0 duplicated textures**). Supports `NEAR` (`32×32` terrain, full trees/rocks/colliders), `MIDDLE` (`16×16`, half trees, rocks/colliders), and `FAR` (`8×8` vertex-colored matte terrain, 10-tri impostor tree silhouettes, zero collision/shadows).
  - **Dynamic Streamer (`world_streamer.gd`):** Computes current + directional vehicle look-ahead sector (`clampf(speed * 2.4, 18, 68 m)`), enforces mobile caps (`Low`: max `9` outer + origin, `Bal`: `16` + origin, `High`: `25` + origin — never loads all `64`), advances at most **1 time-sliced preparation stage per frame** and **1 unload per tick**, and safely calls `queue_free()` after persisting state.
  - **Vehicle & Player Integration (`drivable_car.gd`, `main.gd`):** Queries nearby outer-sector colliders from `SectorManager`; smooth braking hold (`preload_hold = true`, HUD prompt `"Streaming sector..."`) prevents driving into unloaded ground.
  - **Multi-Sector Fog-of-War Minimap (`minimap.gd`):** Keeps crisp `256×256` origin map (`1 m/px`) and adds ONE `512×512` RGBA8 world atlas (`64×64` px per sector, `1.0 MiB` VRAM, **2 samplers total**). Outer sectors stay dark fog-of-war until lazily baked upon load/visit via `reveal_sector()`. Expands zoom radii up to `256 m` and shows active sector coordinates on the bottom rim with zero marker jumps across boundaries.
  - **Telemetry & HUD (`telemetry.gd`, `survival_hud.gd`, `main.gd`):** Bumps to `v0.10.0-e6`, adds `Sec:(x,z) Ld:N/64 N#/M#/F# X.Xms` line to `Perf` card (`47/47` format specs, `280 px` clear of bottom-left vitals at `1280×720`), and exports `world_streaming` & `world_persistence` metrics to JSON.
- **Evidence Available:** Python static & deterministic checks across all **18** GDScript files, **6** `.gdshader` files, and **9** `.wav` files (`0` delimiter/`res://`/shader errors, `47/47` format specs, `0.00000000 m` origin diff vs E5, `0.00640 m` max terrain step across `±0.01 m` at all sector edges, `0.001459 m` road step, `0.005067 m` river step, `64/64` unique deterministic seeds, streaming caps verified across `Low/Bal/High`). **Godot `4.4.1` is NOT installed locally — no screenshots, FPS/VRAM measurements, or local APK. NOT yet built in GitHub Actions or physically tested on Redmi Note 7 Pro.**






## Entry 013 — Vehicle, HUD & Visual Polish Update (`v0.11.0-polish`, `versionCode 13`)
- **Date:** 2026-12-28
- **Decision:** Upgrade the drivable sedan geometry/lights/particles, reorganize the mobile landscape HUD to feel like a clean survival game (diagnostics hidden by default inside a collapsible `⚙` drawer beside the upper-right minimap), enhance campfire effects, and add an `FX:ON/OFF` benchmark toggle for real before/after Redmi Note 7 Pro measurement.
- **Key choices:**
  - Zero new textures or expensive shaders; all car details, 5-spoke rims, rotors, struts, interior, dust/smoke/ember `CPUParticles3D` stay strictly `gl_compatibility` (OpenGL ES 3.0) safe with capped low particle counts.
  - Preserved all existing E1–E6 systems (`survivor.glb`, 21-state idle, districts, weather, day/night, world streaming, persistence, JSON export).
  - Fixed stuck button modulate tint on walking/driving mode switches and separated `_settings_panel` from the minimap/location pill.
  - Status: Static Python & layout overlap verification passed; GitHub Actions APK build and physical Redmi Note 7 Pro validation pending.

## Entry 014 — Major Visual & Gameplay-Quality Overhaul (`v0.12.0-overhaul`, `versionCode 14`)
- **Date:** 2026-12-28
- **Decision:** Replace the low-poly box car with a sculpted classic American fastback muscle car, fix the driver roof-clipping pose with FK-verified seating, redesign both driving and walking HUDs with custom vector controls, remove all pitch-black minimap regions outside origin `(0, 0)`, and substantially enrich Millbrook, Oakridge Farms, Westgate Depot, and outer streamed sectors.
- **Root Causes & Fixes:**
  - **Muscle Car (`muscle_car_mesh.gd`, `drivable_car.gd`):** Replaced primitive box chassis with procedural `SurfaceTool` lofted fastback shell, coke-bottle flanks, power-dome hood, twin silver racing stripes, chrome bumpers, quad headlamps, triple-bar taillights, staggered deep-dish 5-spoke wheels, detailed cabin/gauges, live rear axle, and handbrake drift response.
  - **Roof Clipping (`player_character.gd`, `drivable_car.gd`, `main.gd`):** Lowered `DRIVER_SEAT_LOCAL.y` from `0.46 m` to `0.04 m`, dropped `Hips` `-55 cm` (instead of `-36 cm`), called `reset_bone_poses()` before applying seated FK pose, and cleared `HeadGazeModifier` while driving (`~9.6 cm` headroom beneath `1.375 m` inner headliner).
  - **HUD Redesign (`hud_widgets.gd`, `survival_hud.gd`):** Custom `_draw()` analog steering wheel (with sensitivity cycle in `⚙`), 360° walking joystick, crisp vector glyphs, bottom-center curved RPM speedometer, `REV`/`HB`/`BRK`/`GAS` pedals, and strict mode isolation (no fake fuel/damage/crouch controls).
  - **Minimap Voids (`minimap.gd`, `main.gd`):** Pre-baked the full `2048×2048 m` terrain/road/river atlas with muted undiscovered contrast (zero pitch-black regions) and revealed sectors on load at every LOD.
  - **Empty World (`town_builder.gd`, `e4_world_builder.gd`, `sector_manager.gd`):** Added 8 Millbrook landmark buildings + water tower + bus stop + wrecks/props, expanded Westgate Depot (gantry crane, annex shed, tank farm, canopy, extra containers) and Oakridge Farms (second silo, windmill, hay barn, coop, truck), added highway guardrails/poles/mileposts, and batched multi-part landmarks + denser trees/rocks into outer streamed sectors (with vertex colors enabled on `_ruin_mat`).
- **Status:** Static Python verification only — NOT built in GitHub Actions or physically tested on Redmi Note 7 Pro.
