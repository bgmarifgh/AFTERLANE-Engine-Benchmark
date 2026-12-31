# AFTERLANE — Open-World Multiplayer Racing Migration Plan (Rev 2)

> **Phase Status:** Documentation & Planning Only. **Do NOT start Phase 0 yet.**
> **Scope Guarantee:** Zero production GDScript, scenes, assets, `project.godot`, `export_presets.cfg`, or workflows were modified or deleted. No APK build was triggered.
> **Target Engine:** Godot `4.4.1-stable` (`gl_compatibility` / OpenGL ES 3.0)
> **Primary Mobile Target:** Redmi Note 7 Pro (Snapdragon 675 / Adreno 612 / Android 10 / ARM64 / `1280×720`)
> **Repository:** `bgmarifgh/AFTERLANE-Engine-Benchmark` (`main`)

---

## 0. Executive Summary & Approved Architectural Revisions

AFTERLANE is pivoting from a single-player post-apocalyptic survival vertical slice (`v0.13.0-pipeline`, `19,752` lines across `30` GDScript files) into a **green, modern, open-world multiplayer racing and driving game** featuring a **premium, contemporary, modular racing HUD**.

### Approved Architectural Revisions (Locked Into Rev 2)
1. **Strict 3-Way Vehicle Separation:** Separate **`VehicleController`** (input, physics, handling, drivetrain), **`VehiclePresentation`** (meshes, wheels/suspension visuals, lights, hood, audio, VFX, LOD), and **`NetworkManager`** (ENet transport, quantization, state sync, prediction/reconciliation, remote interpolation).
2. **No Cross-Device Deterministic Physics Assumption:** Different CPUs/SoCs/drivers/float paths produce drift over time. Never rely on lockstep input replay. Use **server-authoritative validation**, **state-snapshot interpolation**, **soft reconciliation**, and **keyframe-sampled ghosts** (pos/rot/vel/steer/lights).
3. **Incremental Multiplayer Scale:** Start real-device multiplayer testing with **`2–4` real Android clients** (Phase 5), expand to **`4–8`** for full online races (Phase 6), and treat `8–12` as a stretch goal.
4. **Non-Contact Default for Public Races:** Public/ranked races default to **non-contact (ghosted)** for fairness under mobile cellular jitter; private friend rooms can toggle contact mode.
5. **Walk-Around Meetups Deferred:** Keep `player_character.gd`, `survivor.glb`, `idle_controller.gd`, and `AnalogJoystickControl` dormant and preserved — **do not build walk-around car meets until after Phase 7**.
6. **Optional Lightweight Ambient Traffic:** Add pooled, spline-following, low-poly ambient city/highway traffic **after core driving and road splines work** (toggleable off during races and benchmarks).
7. **Vehicle & Car Lab Preservation:** Keep `drivable_car.gd`, `muscle_car_mesh.gd`, `car_detail_builder.gd`, touch driving controls, and the entire Car Lab intact.
8. **Legacy Sandbox Retention:** Keep `godot/scenes/main.tscn` intact and playable until the modern racing milestones pass parity checks.
9. **Honest Measurable Targets:** All FPS, draw-call, triangle, VRAM, bandwidth, and APK size figures are **measurable engineering targets**, *not* guarantees — every milestone must be measured on a physical Redmi Note 7 Pro.
10. **Advanced Modular Racing HUD:** Removing survival UI does *not* mean simplifying the HUD. AFTERLANE ships with a polished, customizable, 8-module modern racing interface (`RacingHUD`, `DrivingTelemetry`, `NavigationHUD`, `RaceHUD`, `DriftHUD`, `TouchControlHUD`, `MultiplayerStatusHUD`, `HUDSettings`).

### Known Pre-Existing Conflict Logged
- `godot/scripts/development/car_lab/charger_v2_drivable_car.gd:1` currently declares `class_name DrivableCar`, colliding globally with `godot/scripts/drivable_car.gd:1`. Resolve in Phase 0 by renaming/removing `class_name` in the Car Lab copy (do **not** overwrite production `drivable_car.gd`).

---

## 1. Updated New Game Architecture

Move away from the monolithic `main.gd` (`2,327` lines) into clean, decoupled Godot subsystems supporting multiple vehicles, stacked city roads/bridges/tunnels, race events, server-authoritative multiplayer, and the modular racing HUD:

```text
godot/
├── scripts/
│   ├── core/
│   │   ├── app_bootstrap.gd           # Switches: Free Roam, Racing, Drift, Garage/Car Lab, Legacy Sandbox
│   │   ├── world_profile.gd           # Active world definition (Legacy Sandbox vs Modern City)
│   │   ├── game_mode_state.gd         # Free Roam | Racing | Drift | Time Trial | Lobby
│   │   └── feature_flags.gd           # Graphics tier, online/offline toggle, ambient traffic toggle
│   ├── vehicles/
│   │   ├── vehicle_definition.gd      # Resource: ID, class, specs, curves, paint/wheel options, script/scene
│   │   ├── vehicle_registry.gd        # Registers charger_rt_classic, charger_v2, future cars
│   │   ├── vehicle_input_state.gd     # Unified struct: steer, throttle, brake, rev, hb, gear_shift, lights
│   │   ├── vehicle_visual_state.gd    # Unified snapshot: speed, rpm, gear, steer, wheel_spin, slip, lights
│   │   ├── vehicle_controller.gd      # Physics, GroundQuery (legacy OR 3D raycast), drivetrain, drift metrics
│   │   ├── vehicle_presentation.gd    # Meshes, suspension/wheel visuals, lights, hood, audio, VFX, LODs
│   │   └── (existing drivable_car.gd, muscle_car_mesh.gd, car_detail_builder.gd preserved)
│   ├── world/
│   │   ├── road_network.gd            # Spline/Curve3D graph (names, lanes, width, surface, speed limit, layer)
│   │   ├── city_sector_builder.gd     # Modern skyscrapers, commercial blocks, residential streets, parks
│   │   ├── highway_builder.gd         # Elevated viaducts, interchanges, bridges, tunnels, guardrails
│   │   ├── terrain_layer.gd           # Lush green hills, mountain touge roads, riverbanks, meadows
│   │   ├── traffic_manager.gd         # Optional lightweight pooled spline traffic (post core driving)
│   │   └── (existing sector_manager.gd, world_streamer.gd, weather_controller.gd reused)
│   ├── racing/
│   │   ├── race_manager.gd            # Lobby -> Countdown -> Active -> Finish -> Results
│   │   ├── race_definition.gd         # Resource: mode, route, checkpoints, laps, class rules, contact flag
│   │   ├── checkpoint_system.gd       # Ordered gates, split delta, wrong-way detection, track reset
│   │   ├── drift_scorer.gd            # Slip angle × speed × combo chain multiplier, banking & cancel rules
│   │   ├── ghost_recorder.gd          # Keyframe-sampled ghost replay (NO lockstep determinism required)
│   │   └── garage_service.gd          # Vehicle selection, paint/rim presets, photo/inspect camera
│   ├── networking/
│   │   ├── network_manager.gd         # ENetMultiplayerPeer lifecycle, server/client session, ping/loss stats
│   │   ├── net_vehicle_state.gd       # Quantized state packet encode/decode (~28–40 B/car @ 20 Hz)
│   │   ├── remote_vehicle_view.gd     # Snapshot interpolation buffer + drives VehiclePresentation
│   │   └── interest_manager.gd        # Server-side sector + race-lobby replication cap
│   ├── hud/                           # Advanced Modular Racing HUD (NO monolithic script)
│   │   ├── racing_hud.gd              # Orchestrator, mode layout switching, safe-area & scale root
│   │   ├── driving_telemetry.gd       # Speedo, RPM/redline, gear, km/h|mph, drive mode, TCS/drivetrain
│   │   ├── navigation_hud.gd          # Minimap, GPS route, turn prompts, road name, MP markers, compass
│   │   ├── race_hud.gd                # Position, laps, timers, best lap, split delta, countdown, finish
│   │   ├── drift_hud.gd               # Drift angle, live score, combo multiplier, speed bonus, feedback
│   │   ├── touch_control_hud.gd       # Analog wheel, gas/brk/rev/hb, gear +/-, lights/ind/cam, layouts
│   │   ├── multiplayer_status_hud.gd  # Weather, surface, time of day, connection, ping/loss, player list
│   │   ├── hud_settings.gd            # Presets, scale, opacity, custom pos, handedness, toggles, JSON save
│   │   └── (reuses widgets from hud_widgets.gd, minimap.gd, world_map_screen.gd)
│   └── development/car_lab/           # Preserved intact
```

### Key Decoupling Contracts
- **`VehicleController` ↛ Rendering/Networking:** Computes speed, RPM, gear, drift slip angle, traction/ABS state, surface type, and outputs a lightweight `VehicleVisualState`. Can run headlessly on the dedicated server for sanity validation without loading meshes or audio.
- **`VehiclePresentation` ↛ Physics/Transport:** Consumes `VehicleVisualState` identically whether the car is the local player, a sampled ghost replay, or an interpolated remote multiplayer vehicle.
- **`NetworkManager` ↛ UI/Meshes:** Publishes typed signals (`connection_changed`, `ping_updated`, `remote_snapshot_received`, `race_state_synced`, `player_list_updated`) consumed by `MultiplayerStatusHUD`, `NavigationHUD`, `RaceHUD`, and `remote_vehicle_view.gd`.

---

## 2. Advanced Modular Racing HUD Design

### Visual Direction
- **Contemporary Motorsport Aesthetic:** Sleek dark obsidian translucent panels (`~65–84%` adjustable opacity), crisp hairline borders, high-contrast ice-white tabular typography, subtle functional accents (cool cyan/teal navigation & info, emerald optimal/gain, amber caution/drift build, crimson redline/braking/loss).
- **Zero Survival Feel:** No rusted, scratched, military, worn, or post-apocalyptic framing.
- **Driving-First Sightlines:** Keep the center windshield/horizon cone unobstructed; peripheral edge clustering with crisp micro-animations (smooth RPM sweep, redline shift-flash, animated split-delta slide-in, drift score pop/bank pulse, soft fade when idle).
- **Mobile Readability (`1280×720` Redmi Note 7 Pro & Multi-Aspect Scaling):** Respect display cutouts/safe areas (`DisplayServer.get_display_safe_area()`), maintain `≥ 48 dp` minimum touch targets on interactive controls, crisp vector drawing (`_draw()`) instead of blurry stretched bitmaps, and responsive anchor-based scaling across `16:9`, `19.5:9`, `20:9`, and tablets.

### Detailed Module Breakdown (8 Separate Reusable Modules)

| Module | File | Responsibility & Features | Signals / Inputs |
| --- | --- | --- | --- |
| **`RacingHUD`** | `scripts/hud/racing_hud.gd` | Root `CanvasLayer` orchestrator. Switches active layout cleanly for **Free Roam**, **Racing**, and **Drift** modes; manages safe-area margins, modal overlays, toast queue, and pause/settings menu entry; wires touch controls to `VehicleController` without coupling to survival state. | `mode_changed`, `settings_opened`, `pause_pressed`, `open_full_map` |
| **`DrivingTelemetry`** | `scripts/hud/driving_telemetry.gd` | Prominent animated **digital speedometer** with smooth damped readout; **RPM tachometer** (curved arc/bar) with glowing **redline zone + shift flash**; **current gear + transmission mode** (`AUTO`/`MAN`, `P/R/N/1–6`); **`km/h` ↔ `mph` toggle**; **driving mode badge** (`Comfort`/`Sport`/`Drift`/`Track`); optional **drivetrain (`RWD`/`AWD`/`FWD`) & traction/ESP/ABS activity pips** + surface badge (`ASPHALT`/`WET`/`GRAVEL`/`GRASS`). | Reads `VehicleVisualState` + `HUDSettings` |
| **`NavigationHUD`** | `scripts/hud/navigation_hud.gd` | Detailed **circular or rounded-rect minimap** (extends `minimap.gd`); **GPS route polyline** on road graph; **upcoming turn icon + distance** (`Left 120 m`, `Hairpin`, `U-Turn`); **current road/district name** & **destination distance**; **race checkpoints & start/finish markers**; **nearby real multiplayer player dots** (distinct icon/color + optional friend tint); toggleable **`CompassStrip`** with waypoint bearing. | Reads `RoadNetwork`, `RaceDefinition`, `NetworkManager` nearby players, `WorldMapScreen` |
| **`RaceHUD`** | `scripts/hud/race_hud.gd` | **Race position & participant count** (`2 / 6`); **current lap & total laps** (`Lap 2 / 3`); **race timer** & **best lap**; live **split-time delta** (`-0.42 s` emerald / `+0.18 s` coral); **checkpoint progress bar** (`CP 5 / 12`); **wrong-way alert**; animated **3-2-1-GO countdown** and **clean finish / podium results overlay** (times, gaps, rematch/exit). | Reads `RaceManager` & `CheckpointSystem` |
| **`DriftHUD`** | `scripts/hud/drift_hud.gd` | Live **drift angle** readout (degrees + subtle slip arc); **unbanked drift score**; **combo multiplier** (`×1`..`×10`); **speed contribution bonus**; **combo chain timer bar**; animated **score-banked / wall-tap-cancelled feedback** (pulses cleanly in Drift mode or dynamically appears on drift zones in Free Roam). | Reads `DriftScorer` & `VehicleVisualState.slip_angle` |
| **`TouchControlHUD`** | `scripts/hud/touch_control_hud.gd` | Preserves & enhances multi-touch input: **analog 3-spoke steering wheel** (spring self-centering, adjustable sensitivity + optional arrow/button mode in future); tactile **accelerator (`GAS`)**, **brake (`BRK`)**, **reverse (`REV`)**, and **handbrake (`HB`)** pedals; **manual gear up/down (`+` / `-`)** shown when transmission is Manual; **headlights**, **left/right turn indicators**, **camera switch** (`Chase`/`Close`/`Hood`/`Cabin`), **camera zoom & drag-look**, **quick track reset (`REC`)**, **adjustable touch zones & per-control positioning** + **left-handed/right-handed mirroring**. | Emits `VehicleInputState` & action signals |
| **`MultiplayerStatusHUD`** | `scripts/hud/multiplayer_status_hud.gd` | Compact top-edge strip: **weather icon/label** (`Clear`/`Cloudy`/`Rain`/`Fog`), **road surface grip indicator** (`Dry`/`Wet`/`Gravel`), **time of day** (`HH:MM`), **network status pill** (`ONLINE` / `OFFLINE` / `RECONNECTING` / `SOLO`), **live ping (ms) + packet-loss % bar**, and **online player count** + expandable compact **session player roster** (names, cars, ping, race state — strictly real players, zero bots disguised as players). | Reads `WeatherController`, Day/Night clock, `NetworkManager` |
| **`HUDSettings`** | `scripts/hud/hud_settings.gd` | Persistent JSON config (`user://afterlane_hud_settings.json`): **layout presets** (`Clean`, `Standard`, `Pro Telemetry`, `Minimal`); **global scale (`0.75–1.30`)**; **panel opacity (`0.30–1.00`)**; **drag-to-reposition editor** for steering wheel, pedals, gear buttons, speedo & minimap; **left-handed / right-handed mirror toggle**; **unit toggle (`km/h` / `mph`)**; **transmission toggle (`AUTO`/`MAN`)**; **per-element visibility toggles** (compass, road names, turn hints, drivetrain/TCS, ping/loss, drift popups, FPS badge); **separate saved layouts for Free Roam, Racing, and Drift modes**; one-tap Reset to Defaults. | Saved/loaded via `HUDSettings`, live preview updates |

### Detailed Reuse Audit of `hud_widgets.gd` & `survival_hud.gd`

#### `godot/scripts/hud_widgets.gd` (`470` lines — Vector-Drawn, Zero PNG Bloat, ES 3.0 Safe)
| Existing Class | Lines | Audit Verdict | Reuse Plan in Advanced Racing HUD |
| --- | --- | --- | --- |
| `SteeringWheelControl` | `18–132` | **REUSE & EXTEND** | Core analog wheel preserved (`touch_id`, spring centering, `sensitivity`, visual steering arc). Add configurable scale/opacity, modern racing palette, and drag-reposition support for `TouchControlHUD`. |
| `VectorIconOverlay` | `213–326` | **REUSE & EXTEND** | Preserve crisp vector icons (`ind_l/r`, `zoom_in/out`, `recover`, `headlights`, `cam_tp`, `reverse`, `handbrake`, `brake`, `gas`). Add `gear_up`, `gear_down`, `gps_turn_*`, `net_bars`, `drift_flame`, `layout_edit`. |
| `SpeedometerCluster` | `327–414` | **REUSE & EVOLVE** | Base 18-segment curved RPM arc (green→amber→redline), digital readout, gear badge, blinkers, `HL`/`HB`/surface strip. Evolve into `DrivingTelemetry` with smooth needle/bar lerping, shift flash, `km/h`/`mph`, driving mode, and optional drivetrain/TCS indicators. |
| `CompassStrip` | `415–470` | **REUSE & EXTEND** | Keep vector-only scrolling cardinal strip inside `NavigationHUD` (toggleable in `HUDSettings`); add waypoint/checkpoint bearing pip. |
| `AnalogJoystickControl` | `133–212` | **KEEP DORMANT** | Preserved untouched for deferred post-Phase 7 walk-around meetups. |

#### `godot/scripts/survival_hud.gd` (`1,277` lines — Decompose, Do Not Rewrite as One Giant File)
| Section / Feature | Audit Verdict | Migration Target |
| --- | --- | --- |
| Multi-touch dispatch (`_input`, `_hit_test_button`, `_hit_test_drive_hold`, `_register_drive_hold`, `_recompute_drive_holds`) | **REUSE** | Extract into `TouchControlHUD` (preserves simultaneous steer + gas + brake/handbrake + indicator multi-touch on Android!). |
| Driving controls (`_build_driving_ui`: wheel, blinkers, `REV`/`HB`/`BRK`/`GAS`, `HL`, `CHS`/`CAB`, `Cam-`/`Cam+`, `REC`) | **REUSE & EXTEND** | Move to `TouchControlHUD` + add `Gear +/-`, handedness mirror, drag-layout editor. |
| Speedometer (`_speedo`, `update_speedometer`) | **EVOLVE** | Move to `DrivingTelemetry`. |
| Minimap & full-map bridge (`setup_minimap`, `open_full_map`, `update_minimap`, `reveal_minimap_sector`) | **REUSE & EXTEND** | Move to `NavigationHUD` + add GPS route, turn guidance, road names, checkpoints, multiplayer dots. |
| Settings drawer (`steer_sensitivity`, `hud_scale_changed`, `quality`, `FX`, `Bloom`, `Refl`, `Wx`, perf panel) | **REUSE & EXPAND** | Split HUD layout controls into `HUDSettings`; keep graphics/perf toggles inside a clean racing Settings panel. |
| `show_toast`, `set_clock`, `set_weather_label`, `update_metrics` | **REUSE** | `MultiplayerStatusHUD` + `RacingHUD`. |
| `_make_stat_bar`, `update_survival(SurvivalState)`, `use_ration` / `use_water` / `use_medkit` signals, `BAG` drawer, wood/scrap/ration/medkit counters, campfire prompt | **REMOVE (Phase 2/3)** | Survival-specific only. Zero equivalent needed in racing. |
| On-foot buttons (`RUN`, `JUMP`, `USE`, `EXIT`) | **KEEP DORMANT** | Hide/exclude from racing HUD until post-Phase 7 walk-around meetups. |

---

## 3. New Green Modern City & World Design

Keep the proven **`256 m × 256 m` sector grid** (`8 × 8` = `2,048 m × 2,048 m` initial core, expandable cleanly via `SectorManager`/`WorldStreamer`).

| Zone | Approx. Footprint | Visual & Driving Identity |
| --- | --- | --- |
| **Modern City Centre** | ~4 sectors (`512×512 m`) | Glass-and-steel skyscrapers, clean concrete plazas, wide 4-lane avenues, LED streetlights, street trees & planters |
| **Commercial District** | ~4 sectors | Mid-rise storefronts, dealerships/showroom landmarks (garage/meetup anchors), parking decks, crosswalks, clean signage |
| **Residential Districts** | ~6 sectors | Contemporary apartments/homes, tree-lined boulevards, flowing suburban curves, pocket parks |
| **Central Parks & Waterfront** | ~4 sectors | Lush green meadows, manicured lawns, park loop drives, reflective lakes/river promenade, dense layered canopy |
| **Ring Highway & Interchanges** | Continuous loop (`~5.5–6.5 km`) | Multi-lane asphalt loop, banked sweepers, on/off ramps, concrete medians, overhead gantries, elevated viaducts |
| **Bridges & Tunnels** | 2–3 signature spans | Modern cable-stayed/arch bridges over green river gorge; lit concrete mountain tunnels with portal transitions & interior strips |
| **Mountain Roads (Touge)** | ~10–12 outer sectors | Winding paved switchbacks climbing lush forested ridges, guardrails, scenic overlooks (drift zones & sprints) |
| **Lush Countryside** | Remaining sectors | Rolling green hills, clean orchards/meadows, lakeside two-lane sweepers, dense hedges & deciduous/pine stands |
| **Optional Ambient Traffic** | Dynamic spline pool | Lightweight low-poly civilian vehicles along highway/city splines (added **after** core driving works; toggleable off in races/benchmarks) |

### Visual & Physics Upgrade Notes
- **Palette:** Emerald/olive greens, fresh charcoal asphalt with crisp markings, sky-tinted architectural glass, warm concrete/stone, bright daylight lighting. Zero rust, debris, derelict props, or abandoned aesthetics.
- **Multi-Level Road Support:** Replace single-height `WorldLayout.sample_support_height(x, z)` for the modern world with true 3D `RoadNetwork` spline deck colliders (4-wheel raycasts in `VehicleController`) so cars drive both *over and under* bridges and *through* tunnels, while retaining a legacy `WorldLayout` adapter for the preserved sandbox.

---

## 4. Reusable Existing Systems vs Systems to Redesign/Retire

| File / Asset | Lines | Dependencies | Verdict | Notes |
| --- | ---: | --- | --- | --- |
| `drivable_car.gd` | `941` | `MuscleCarMesh`, `CarDetailBuilder`, `MicroGeometrySystem`, `WorldLayout`, `SectorManager` | **PRESERVE** | First vehicle (`charger_rt_classic`); split cleanly into `VehicleController` + `VehiclePresentation` adapters without breaking legacy calls. |
| `muscle_car_mesh.gd` | `505` | `MicroGeometrySystem` | **PRESERVE** | Sculpted 27-station body, hinged hood + stripes, 3D-tread tires, glass, wells. |
| `car_detail_builder.gd` | `337` | `MicroGeometrySystem` | **PRESERVE** | 426 Hemi V8 engine bay, grille slats, louvers, lug nuts, interior gauges/pedals. |
| `development/car_lab/*` + `car-lab-web/` | `2,310` | `GLTFDocument`, Three.js `0.188.0` | **PRESERVE** | Vehicle intake/QA pipeline. *(Fix duplicate `class_name DrivableCar` in `charger_v2_drivable_car.gd` in Phase 0.)* |
| `micro_geometry_system.gd` | `302` | None | **REUSE** | Procedural detail builder for cars, bridges, street furniture, hero trees. |
| `extreme_tree_builder.gd` | `575` | `MicroGeometrySystem` | **REUSE** | `TIER_HIGH` hero trees for parks/boulevards/overlooks (`ULTRA_SOURCE` never spammed across sectors). |
| `sector_manager.gd` | `973` | `WorldLayout`, `MeshFactory`, `TownBuilder`, `E4WorldBuilder`, `WorldStateStore` | **REUSE** | Time-sliced 1-stage/frame loader + LOD rings; make sector builders pluggable. |
| `world_streamer.gd` | `173` | `SectorManager`, `WorldStateStore`, `WorldLayout` | **REUSE** | Extend look-ahead clamp (`18..68 m` → `~120–160 m`) for highway speeds. |
| `weather_controller.gd` | `529` | `AudioManager`, shaders | **REUSE** | CLEAR/CLOUDY/RAIN/FOG, wet sheen, wind, thunder; expose grip multiplier to `VehicleController` and status to `MultiplayerStatusHUD`. |
| `audio_manager.gd` | `243` | `ObjectPool`, `assets/audio/*.wav` | **REUSE** | Voice-capped mixer, engine/tire loops, LPF muffling (ideal for tunnels!). |
| `object_pool.gd` | `149` | None | **REUSE** | Tire smoke, sparks, skids, pooled 3D audio emitters, optional ambient traffic pool. |
| `hud_widgets.gd` | `470` | None | **REUSE & EXTEND** | Core vector controls for `TouchControlHUD`, `DrivingTelemetry`, and `NavigationHUD` (see Section 2). |
| `minimap.gd` / `world_map_screen.gd` | `1,285` | `WorldLayout` | **REUSE & EXTEND** | Add `RoadNetwork` splines, GPS route, turn cues, checkpoints, and real multiplayer player markers. |
| `telemetry.gd` | `484` | None | **REUSE** | Rename scenario buckets to racing scenes (`city_center`, `highway`, `tunnel`, `mountain_drift`, `mp_4cars`). |
| `seeded_rng.gd` | `40` | None | **REUSE** | Deterministic world placement. |
| Shaders (`6` `.gdshader` files) | `6` | GL Compatibility | **REUSE** | Retune `terrain_e1.gdshader` to lush green grass and `water_e4.gdshader` to clean blue-green water. |
| Clean PBR Textures & Audio | ~31 | `assets/environment/`, `assets/town/`, `assets/audio/` | **REUSE** | Asphalt normal+ORM, concrete, bark, grass, foliage cards, engine/tire/rain/wind audio. |
| `player_character.gd`, `idle_*`, `character_detail_builder.gd`, `survivor.glb` | `1,618` | `survivor.glb` | **DEFER (DORMANT)** | Preserved for post-Phase 7 walk-around car meets; zero survival stats attached. |
| `survival_state.gd` | `113` | `WorldLayout.CAMPFIRE_POS`, `main.gd`, `survival_hud.gd` | **RETIRE (Phase 3)** | Survival-only (hunger/thirst/stamina/crafting/campfire). |
| `survival_hud.gd` | `1,277` | `main.gd`, `HudWidgets`, `SurvivalState` | **DECOMPOSE → RETIRE** | Extract driving/touch/minimap/settings into modular `scripts/hud/*`, remove survival bars & bag. |
| `main.gd` | `2,327` | All scripts | **REPLACE (Keep Legacy)** | Keep `main.tscn` untouched until parity; build modular `racing_main.tscn`. |
| `world_layout.gd` | `1,637` | 9 scripts | **REDESIGN (Adapter)** | Add `RoadNetwork` + modern districts; keep adapter for legacy sandbox & `drivable_car.gd`. |
| `town_builder.gd`, `e4_world_builder.gd` | `2,500` | `WorldLayout`, `SectorManager` | **ARCHIVE (Phase 3)** | Abandoned town/depot/scrap farm builders replaced by modern city/highway builders. |
| `world_state_store.gd` | `179` | `WorldLayout`, `WorldStreamer` | **REDESIGN** | Pivot schema from felled trees/campfires to garage, cars, paints, best laps/drift scores, `HUDSettings`. |
| `mesh_factory.gd` | `787` | `WorldLayout`, `MicroGeometrySystem` | **SPLIT** | Keep vegetation LODs; exclude scrap/stump/campfire props from modern city sectors. |
| Survival/Abandoned Assets (`barrel_02`, `wooden_crate_02`, `stone_fire_pit`, `rust_roof_*`, legacy town signs) | ~14 | Legacy builders | **ARCHIVE (Exclude from export)** | Do not delete until legacy sandbox is retired. |
| `godot/export_presets.cfg` | `54` | Android export | **UPDATE (Phase 5)** | Enable `permissions/internet=true` & `permissions/access_network_state=true` when networking begins. |

---

## 5. Authoritative Multiplayer Architecture (Real Networking — No Fake Players)

- **Dedicated Authoritative Server:** Headless Godot `4.4.1` Linux binary hosted on an external always-on VPS/container (GitHub Actions and AI Studio cannot run persistent game servers).
- **Transport:** **`ENetMultiplayerPeer`** (UDP):
  - *Reliable ordered:* lobby, room codes, countdown, race start, checkpoint validation, finish results, meetup/horn events.
  - *Unreliable sequenced (`20 Hz`):* quantized vehicle transform, velocity, steer, wheel spin, RPM/gear, slip angle, light/indicator bitmask (~`28–40 B/car`).
- **No Lockstep / Non-Deterministic Safety:** Local device runs responsive `VehicleController` prediction (`30 Hz` physics). Server does **not** assume identical cross-device floating-point simulation; instead it enforces speed/acceleration/displacement bounds, owns official race clocks & checkpoint order, and issues soft reconciliation when client divergence exceeds threshold.
- **Remote Interpolation:** `NetworkManager` feeds a `100–120 ms` ring buffer inside `remote_vehicle_view.gd`, smoothly interpolating position/rotation/wheels/lights via `VehiclePresentation` (short dead-reckoning up to `250 ms` on packet drops).
- **Progressive Scale & Interest Management:**
  - Phase 5 target: **`2–4` real Android clients** driving simultaneously.
  - Phase 6 target: **`4–8` racers** per race lobby (`8–12` stretch), interest-culled by sector (~`350–450 m`) in Free Roam.
- **Collision Policy:** **Public races default to non-contact (ghosted)** to prevent mobile-latency collisions and griefing; private rooms can toggle contact mode.
- **Backend Services (Separate from 20 Hz Loop):** HTTPS API/database for auth, owned cars/paints, leaderboards, and server directory. Never route 20 Hz driving sync through HTTP/Firestore.
- **Honest Offline Fallback:** When offline or unreachable, label status clearly as **`OFFLINE` / `SOLO`** in `MultiplayerStatusHUD` — never disguise bots as real players.

---

## 6. Vehicle & Racing Systems

- **Unified Multi-Vehicle Support:** `VehicleDefinition` (`.tres`) + `VehicleRegistry` wrap preserved **`charger_rt_classic`** Day 1 and support future Muscle, Tuner, Sports, GT, and SUV/Offroad classes with tunable top speeds (`~160–240 km/h` highway presets plus optional classic `88 km/h` preset), `AUTO`/`MAN` transmission, `RWD`/`FWD`/`AWD` drivetrain, grip curves, and wet-weather friction hooks from `WeatherController`.
- **Modes:** Free Roam & Meetups (in-car), Circuit Racing, Point-to-Point Sprint, Time Trial (keyframe-sampled ghosts — clearly labeled **Ghost**), Drift Zones, and Party/Lobby Rooms.
- **Ambient Traffic (Optional, Post-Core Driving):** Lightweight pooled spline vehicles following `RoadNetwork` lanes with simple spacing/lane-yield logic, disabled automatically during active races or benchmark runs.

---

## 7. Measurable Mobile Performance Targets (Redmi Note 7 Pro — Snapdragon 675 / Adreno 612)

> **Important:** Every number below is a **measurable engineering target**, *not* a guarantee. Validate each milestone on a physical Redmi Note 7 Pro (`1280×720`, `0.75–0.85` 3D scale, ETC2/ASTC, GL Compatibility / ES 3.0).

| Metric | Target (Balanced) | Stretch / Ceiling | Key Lever |
| --- | ---: | ---: | --- |
| Frame Rate / Time | **`≥ 30 FPS` (`≤ 33.3 ms`)** | `45–60 FPS` (Low, open highway) | Thermal stability over short peaks |
| Draw Calls (Driving + HUD) | `≤ 140` | `≤ 200` | MultiMesh foliage, batched city facades, vector HUD |
| Visible Triangles | `≤ 160k` | `≤ 260k` | Building/car LODs; no `ULTRA_SOURCE` trees in sectors |
| Active Remote Cars | `4–8` (full/LOD mix) | `12` (stretch) | Interest management + distance LODs |
| Loaded Sectors | `9` Low / `16` Bal | `25` High | `WorldStreamer` + `120–160 m` velocity look-ahead |
| VRAM Usage | `≤ 350 MB` | `≤ 450 MB` | Shared `512–1024 px` ETC2/ASTC atlases |
| Shader Samplers | `≤ 7` per shader | `≤ 8` (ES 3.0 limit) | Vertex colors + ORM packing |
| HUD Frame Cost | `≤ 2.0 ms` | `≤ 3.5 ms` | Redraw dirty-checking (`queue_redraw()` only on value delta), zero PNG bloat |
| Network Bandwidth | `≤ 25–40 KB/s` down (`8` cars @ `20 Hz`) | `≤ 60 KB/s` | Quantized structs + sector culling |
| APK Size | `≤ 120 MB` target | `≤ 180 MB` | Exclude archived survival/abandoned assets |

---

## 8. Updated Phase Roadmap (Including Advanced HUD Deliverables & Exit Criteria)

| Phase | Milestone | Core & HUD Deliverables | Exit Criteria |
| --- | --- | --- | --- |
| **Phase 0** | **Preservation Lock & Cleanup** | Tag `v0.13.0-survival-archive`. Fix duplicate `class_name DrivableCar` in `charger_v2_drivable_car.gd`. Define `VehicleDefinition`, `VehicleRegistry`, `VehicleInputState`, `VehicleVisualState`. | Zero duplicate `class_name`s; legacy `main.tscn` unchanged; Car Lab GLB export succeeds cleanly. |
| **Phase 1** | **Vehicle Split & Core Modular HUD** | Separate `VehicleController` & `VehiclePresentation` wrapping `drivable_car.gd` untouched (backward compatible). Build **`RacingHUD`**, **`DrivingTelemetry`** (speedo, RPM/redline, gear, `km/h`/`mph`, mode, optional TCS/drivetrain), **`TouchControlHUD`** (wheel, pedals, `HB`, `Gear +/-`, lights/ind/cam, left/right-handed), and **`HUDSettings`** (presets, scale, opacity, toggles, drag-reposition, JSON persistence). | Zero survival UI in racing scene; all Charger controls/lights/hood/cameras work; HUD verified crisp & readable at `1280×720` + tall `20:9` ratios; HUD redraw overhead measured. |
| **Phase 2** | **Modern Green World Prototype + Navigation HUD** | Build `RoadNetwork` splines + 3D colliders, lush green terrain shader, first **4 modern sectors** (`512×512 m`: City block + Park + Highway overpass + Bridge). Extend `WorldStreamer` look-ahead. Build **`NavigationHUD`** (minimap, GPS route polyline, upcoming turn cues, road names, destination distance, toggleable compass). Add optional lightweight **ambient traffic** prototype after core driving passes. | Drive over & under bridge at `160+ km/h` cleanly; GPS route & turn prompts update accurately; green daytime aesthetic confirmed; Redmi telemetry baseline recorded against targets. |
| **Phase 3** | **Full 2 km × 2 km Open World & World Info HUD** | Add Commercial/Dealership district, Residential suburbs, Mountain Touge switchbacks, Tunnels (`AudioManager` LPF), Countryside loop. Build **`MultiplayerStatusHUD`** (weather, surface grip, time of day, offline/solo pill ready for Phase 5). Retire survival state/campfire/pickups/abandoned builders from the active racing scene (legacy sandbox stays archived). | Continuous `~6 km` ring highway + mountain & city loops; occlusion culling active on skyscrapers/tunnels; full-map GPS & fast travel work; ambient traffic toggleable off. |
| **Phase 4** | **Single-Player Racing & Drift HUD** | `RaceManager`, `CheckpointSystem`, `DriftScorer`, keyframe-sampled `ghost_recorder.gd` (no lockstep assumption), Garage paint/rim selector. Build **`RaceHUD`** (position, laps, timer, best lap, split delta, checkpoint bar, wrong-way, countdown, finish podium) and **`DriftHUD`** (drift angle, live score, multiplier, speed bonus, chain bar, bank/cancel feedback). Wire **separate saved HUD layouts for Free Roam, Racing & Drift modes** in `HUDSettings`. | Full Circuit, Sprint, Time Trial (with Ghost), and Drift Zone loops playable offline; layout switches smoothly per mode; personal bests & per-mode HUD configs persist. |
| **Phase 5** | **Authoritative Multiplayer Core (`2–4` Clients)** | Enable Android internet permissions in `export_presets.cfg`. Build headless Godot `4.4.1` server (`ENetMultiplayerPeer`), `NetworkManager`, quantized `20 Hz` sync, client prediction/soft reconciliation, `remote_vehicle_view.gd` interpolation, `InterestManager`. Activate live **`MultiplayerStatusHUD`** (online state, ping, packet loss, player roster) & nearby **player markers in `NavigationHUD`**. | **`2–4` real Android clients** drive together smoothly over LAN/VPS with live lights/indicators/brakes, accurate ping/loss display, and clean offline fallback. |
| **Phase 6** | **Online Racing, Lobbies & Backend (`4–8` Players)** | Room codes/lobbies, **non-contact default** for public races (optional contact in private rooms), server-validated starts/checkpoints/lap times, results table, HTTPS account/leaderboard API, reconnect handling. Full `RaceHUD` multiplayer standings & live gap sync. | Complete **`4–8` player** online race start-to-finish on real cellular/Wi-Fi networks with anti-cheat sanity validation and zero lockstep drift. |
| **Phase 7** | **Vehicle Fleet, Polish & Mobile Certification** | Intake refined Charger V2 (via Car Lab QA) + 2–3 additional car classes, engine audio variety, wet-grip tuning, APK asset slimming (exclude archived survival assets), full Redmi Note 7 Pro 8-scenario + HUD stress benchmark & thermal soak test. | Measured FPS, draw calls, VRAM, thermals, HUD legibility, and touch ergonomics reviewed against targets; ARM64 release candidate ready. |
| **Post-Phase 7** | **Deferred: Walk-Around Car Meets** | Re-enable dormant `player_character.gd` / `survivor.glb` / `AnalogJoystickControl` for optional out-of-car social meetups & photo mode. | Completely decoupled from core racing launch. |

---

## 9. Preservation Checklist

- [ ] `godot/scripts/drivable_car.gd` preserved (Charger R/T physics, suspension, lights, hood, enter/exit, audio)
- [ ] `godot/scripts/muscle_car_mesh.gd` & `car_detail_builder.gd` preserved
- [ ] `godot/scripts/development/car_lab/*`, `godot/scenes/development/car_lab/*`, `car-lab-web/`, `.github/workflows/car-lab-pages.yml` preserved
- [ ] `godot/scripts/hud_widgets.gd` preserved & extended (`SteeringWheelControl`, `VectorIconOverlay`, `SpeedometerCluster`, `CompassStrip`, dormant `AnalogJoystickControl`)
- [ ] Reusable driving/touch/minimap/settings logic extracted from `survival_hud.gd` before retiring survival bars/bag
- [ ] `sector_manager.gd`, `world_streamer.gd`, `weather_controller.gd`, `audio_manager.gd`, `object_pool.gd`, `minimap.gd`, `world_map_screen.gd`, `telemetry.gd`, `seeded_rng.gd`, `micro_geometry_system.gd`, `extreme_tree_builder.gd` preserved & reused
- [ ] `godot/scenes/main.tscn` (legacy survival sandbox) kept intact & tagged (`v0.13.0-survival-archive`) until Phase 3 parity passes
- [ ] `player_character.gd`, `idle_controller.gd`, `idle_poses.gd`, `character_detail_builder.gd`, `survivor.glb` preserved dormant for post-Phase 7 meetups
- [ ] Zero production files modified during this planning turn

---

## 10. Remaining Risks & Unresolved Decisions

### Risks
1. **Single-height 2.5D `WorldLayout` vs 3D Bridges/Tunnels:** Overpasses and tunnels require true 3D `RoadNetwork` colliders and 4-wheel raycast suspension in Phase 2.
2. **Adreno 612 Fill-Rate (Glass, Foliage, Rain + Rich HUD):** Mitigate via skyscraper/tunnel `BoxOccluder3D`s, zero planar reflections, strict `≤ 7` samplers, `queue_redraw()` dirty-checking on vector HUD widgets, and physical Redmi Note 7 Pro profiling.
3. **Cellular Latency & Non-Determinism:** Mitigate via server-authoritative checkpoints/bounds, `100–120 ms` interpolation buffers, non-contact public races by default, and keyframe-sampled ghosts.
4. **Dedicated Server Hosting Cost & Ops:** Requires an external Linux VPS/container (not AI Studio or GitHub Actions). Start small (1 region, `2–4` → `4–8` players) before scaling.
5. **HUD Clutter on `1280×720` Phones:** Eight rich modules could crowd a small screen if all are enabled simultaneously — enforce crisp per-mode defaults (`Free Roam` / `Racing` / `Drift`), edge clustering, adjustable opacity/scale, and `HUDSettings` toggles.
6. **Pre-Existing `class_name DrivableCar` Collision:** `charger_v2_drivable_car.gd:1` vs `drivable_car.gd:1` must be fixed in Phase 0.
7. **Local Container Tooling Limits:** No Godot `4.4.1` binary, Android emulator, or live game server runs here — builds/exports use GitHub Actions and real performance/visual checks require physical Redmi Note 7 Pro hardware.

### Unresolved Decisions (Confirm Before Starting Phase 0)
1. **Transmission Default:** Default new players to **`AUTO`** with one-tap `MAN` (`Gear +/-`) in `HUDSettings`?
2. **Default Speed Unit:** Auto-detect locale or default to **`km/h`** with toggle to **`mph`**?
3. **Highway Top Speed Tuning:** Expose a `VehicleDefinition` preset bringing `charger_rt_classic` to `~180–210 km/h` on highways while keeping the classic `~88 km/h` option?
4. **Ambient Traffic Density:** Target `0` (off) / `8` (Low) / `16` (Med) / `24` (High) active spline cars around the player for Redmi Note 7 Pro testing?
5. **Server Hosting Provider / Region:** Which region & host (e.g., local LAN first → single Linux VPS in South Asia / Singapore / EU) for the Phase 5 `2–4` Android client test?
6. **Legacy `main.tscn` Archive Timeline:** Switch `project.godot`'s `run/main_scene` to `racing_main.tscn` once Phase 2 passes or wait until Phase 4?
