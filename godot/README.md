# Godot 4 Survival Vertical Slice — Major Visual & Gameplay Overhaul (v0.12.0-overhaul)

- **Target Engine:** Godot `4.4.1-stable`
- **Renderer:** Compatibility (`gl_compatibility` / OpenGL ES 3.0)
- **Language:** GDScript
- **World Scope:** `8 × 8` sector grid (`64` sectors × `256 m × 256 m` = `2,048 m × 2,048 m`, centered `2,000 m × 2,000 m` playable core, seed `133742`). Preserves all E1–E6 systems intact (`survivor.glb`, 21-state idle, town, industrial, farms, river/bridges, weather, `120 s` day/night, streaming, persistence).
- **Overhaul Update (`v0.12.0-overhaul`):**
  - Classic American fastback muscle car (`MuscleCarMesh` + `drivable_car.gd`): coke-bottle flanks, power-dome hood, twin silver racing stripes, chrome bumpers, quad headlamps, triple-bar taillights, staggered deep-dish 5-spoke wheels, detailed cabin & gauges, live rear axle, working lights/indicators, and handbrake drift response.
  - FK-solved seated driver pose (`player_character.gd`): drops `Hips` `-55 cm` with `reset_bone_poses()` first and clears idle head-gaze modifier while driving (`~9.6 cm` headroom under the inner headliner, hands gripping 10-and-2, feet inside footwell).
  - Redesigned mobile HUD (`hud_widgets.gd` + `survival_hud.gd`): custom vector-drawn 360° walking analog joystick & action buttons, lower-left analog steering wheel (with sensitivity cycle in `⚙`), bottom-center curved RPM digital speedometer, `REV`/`HB`/`BRK`/`GAS` pedals, no fake fuel/damage/crouch controls.
  - Void-free minimap (`minimap.gd`): pre-bakes the full `2048×2048 m` world relief/road/river atlas with muted undiscovered contrast and upgrades visited/loaded sectors to crisp 1:1 contrast; zero pitch-black voids anywhere.
  - Enriched world (`town_builder.gd`, `e4_world_builder.gd`, `sector_manager.gd`): added hardware store, motel row, post office/clinic, gas station w/ canopy, cottages D–F, chapel w/ steeple, water tower, bus stop, extra wrecks/props in Millbrook; gantry crane, annex shed, northern tank farm, hay barn, windmill, coop & second silo in Oakridge Farms & Westgate Depot; batched multi-part barns, houses, canopies & utility poles in outer streamed sectors.
- **Status:** `v0.12.0-overhaul` (`versionCode 14`) **statically verified — NOT yet built in GitHub Actions or physically tested on Redmi Note 7 Pro.**

## Controls (Phone & Desktop)
- **On Foot:** Lower-left 360° analog joystick (`WASD`/Arrows), drag screen to look, right-side `USE` (`E`), `JUMP` (`Space`), `RUN` (`Shift`), `TP/FP` (`V`/`C`), `-`/`+` zoom (TP only), `BAG` drawer.
- **Driving:** Lower-left analog steering wheel (`A`/`D`) + `◁`/`▷` turn indicators, bottom-center curved RPM digital speedometer (gear, speed, surface, lights/HB/indicators), lower-right `REV`/`HB`/`BRK`/`GAS` pedals (`S`/`Shift`/`Space`/`W`), `HL` (`L`), `CHS/CAB` (`V`/`C`), `Cam-`/`Cam+`, `REC` (`R`), `EXIT` (`E`).
- **Top-Right:** Upper-right circular minimap (`-`/`+` zoom, `N`/`H` orientation, `×`/`Map` collapse) + `⚙` drawer containing `Qual`, `FX:ON/OFF`, `Sky:ON/OFF`, `Wx`, steering sensitivity, `2m Run`, `JSON`, and `Perf`.

## Building on a Phone (GitHub Actions)
Run **Actions → Build Godot 4 Android Debug APK** (`.github/workflows/godot-build.yml`) to export `afterlane-godot-debug.apk` (ARM64, `versionCode 14`, `0.12.0-overhaul`).
