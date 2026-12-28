# Godot 4 Survival Vertical Slice — Vehicle, HUD & Visual Polish (v0.11.0-polish)

- **Target Engine:** Godot `4.4.1-stable`
- **Renderer:** Compatibility (`gl_compatibility` / OpenGL ES 3.0)
- **Language:** GDScript
- **World Scope:** `8 × 8` sector grid (`64` sectors × `256 m × 256 m` = `2,048 m × 2,048 m`, centered `2,000 m × 2,000 m` playable core, seed `133742`). Preserves all E1–E6 systems intact (`survivor.glb`, 21-state idle, town, industrial, farms, river/bridges, weather, `120 s` day/night, streaming, persistence).
- **Polish Update (`v0.11.0-polish`):**
  - Upgraded drivable sedan (wheel arches, door handles/seams, mirrors, wipers, roof rack, 5-spoke rims + brake rotors + suspension struts, detailed interior, weathered dirt/scratch trim, working headlights/brake/3rd brake/reverse/blinking turn indicators, night-boosted beams, engine tremor, smooth steering/pedal ramps, and toggleable tire dust + brake smoke `CPUParticles3D`).
  - Redesigned mobile landscape survival HUD (compact top-left vitals, minimal top-center location pill, upper-right `136 px` circular minimap + `⚙` Settings/Benchmark drawer with `Perf` hidden by default, rounded circular joystick, ergonomic on-foot & driving layouts with turn indicators & chase-camera zoom).
  - Enhanced campfire (inner/outer flicker cones + rising embers & smoke puffs, distance-limited and gated by `FX:ON/OFF`).
- **Status:** `v0.11.0-polish` (`versionCode 13`) **statically verified — NOT yet built in GitHub Actions or physically tested on Redmi Note 7 Pro.**

## Controls (Phone & Desktop)
- **On Foot:** Lower-left circular joystick (`WASD`/Arrows), drag screen to look, right-side `Interact` (`E`), `Jump` (`Space`), `Sprint` (`Shift`), `TP/FP Cam` (`V`/`C`), `-`/`+` zoom, `Bag` drawer.
- **Driving:** Lower-left `◁`/`▷` turn indicators & `◀`/`▶` steering (`A`/`D`), center speedometer (gear, RPM, surface, lights/indicators), lower-right `REV`/`BRK`/`GAS` pedals (`S`/`Space`/`W`), `Lights` (`L`), `Chase/Cabin` (`V`/`C`), `Cam-`/`Cam+` distance zoom, `Rec` (`R`), `Exit` (`E`).
- **Top-Right:** Upper-right circular minimap (`-`/`+` zoom, `N`/`H` orientation, `×`/`Map` collapse) + `⚙` drawer containing `Qual`, `FX:ON/OFF`, `Sky:ON/OFF`, `Wx`, `2m Run`, `JSON`, and `Perf`.

## Building on a Phone (GitHub Actions)
Run **Actions → Build Godot 4 Android Debug APK** (`.github/workflows/godot-build.yml`) to export `afterlane-godot-debug.apk` (ARM64, `versionCode 13`, `0.11.0-polish`).
