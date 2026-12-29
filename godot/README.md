# Godot 4 Survival Vertical Slice — Graphics Pipeline & HUD Overhaul (v0.13.0-pipeline)

- **Target Engine:** Godot `4.4.1-stable`
- **Renderer:** Compatibility (`gl_compatibility` / OpenGL ES 3.0)
- **Language:** GDScript
- **World Scope:** `8 × 8` sector grid (`64` sectors × `256 m × 256 m` = `2,048 m × 2,048 m`, centered `2,000 m × 2,000 m` playable core, seed `133742`). Preserves all E1–E6 systems intact (`survivor.glb`, 21-state idle, town, industrial, farms, river/bridges, weather, `120 s` day/night, streaming, persistence).
- **Pipeline Update (`v0.13.0-pipeline`):**
  - **PBR & Weather Shader:** Wired `asphalt_town_normal.jpg` and `asphalt_town_orm.png` across Millbrook & Westgate Depot (`needs_tangents=true`), and pushed `cloud_cover` + `wind_strength` to `terrain_e1.gdshader` (7 samplers total, ES 3.0 safe).
  - **Lighting, Atmosphere & Reflections:** Single static `ReflectionProbe` (`UPDATE_ONCE`), restrained toggleable soft-light Bloom/Glow, dynamic grounded color grading, emissive streetlights with additive night light cones, blinking Westgate hazard beacons, and 2 distance-gated shadowless warm interior fill lights (`shop_main` & `factory_hall`). Static-only `LightmapGI` requires an editor bake pass and is not shipped pre-baked in this repo.
  - **Optimization & Audio:** Enabled `occlusion_culling/use_occlusion_culling=true` with selective static `BoxOccluder3D` on major opaque buildings/walls, upgraded far-sector trees to 3-plane crossed silhouette impostors (`CULL_DISABLED`), and wired `ObjectPool` (`16` dust FX / `6` 3D audio emitters) + centralized `AudioManager` (`MAX_ACTIVE_VOICES = 14`, indoor/outdoor LPF, procedural supercharger whine/V8 rumble, footsteps, birds, creaks).
  - **1970 Charger R/T Upgrade (`drivable_car.gd`):** Jet-black metallic clearcoat paint, exposed chrome Roots supercharger blower with snout/pulleys/belt and crimson butterfly bug-catcher scoop, blackout hideaway grille, full-width R/T horizontal taillights, `R/T` fender badges, chrome beltline molding, and wider `0.33 m` rear drag tires (preserving cabin headroom).
  - **HUD, Minimap & Profiler:** Added top-center `CompassStrip`, `Bloom:ON/OFF`, `Refl:ON/OFF`, and `HUD:85%/100%/115%` toggles inside `⚙`, district boundary outlines/labels (`MILLBROOK`, `WESTGATE`, `OAKRIDGE`) on the minimap, and 8 benchmark scenario accumulators + audio/MultiMesh/triangle metrics in `telemetry.gd`.
- **Status:** `v0.13.0-pipeline` (`versionCode 15`) **statically verified — NOT yet built in GitHub Actions or physically tested on Redmi Note 7 Pro.**

## Controls (Phone & Desktop)
- **On Foot:** Lower-left 360° analog joystick (`WASD`/Arrows), drag screen to look, right-side `USE` (`E`), `JUMP` (`Space`), `RUN` (`Shift`), `TP/FP` (`V`/`C`), `-`/`+` zoom (TP only), `BAG` drawer.
- **Driving:** Lower-left analog steering wheel (`A`/`D`) + `◁`/`▷` turn indicators, bottom-center curved RPM digital speedometer (gear, speed, surface, lights/HB/indicators), lower-right `REV`/`HB`/`BRK`/`GAS` pedals (`S`/`Shift`/`Space`/`W`), `HL` (`L`), `CHS/CAB` (`V`/`C`), `Cam-`/`Cam+`, `REC` (`R`), `EXIT` (`E`).
- **Top-Center / Top-Right:** Minimal location/time/weather pill + scrolling `CompassStrip`; upper-right circular minimap (`-`/`+` zoom, `N`/`H` orientation, `×`/`Map` collapse) + `⚙` drawer containing `Qual`, `FX:ON/OFF`, `Sky:ON/OFF`, `Wx`, steering sensitivity, `2m Run`, `JSON`, `Perf`, `Bloom:ON/OFF`, `Refl:ON/OFF`, and `HUD:85%/100%/115%`.

## Building on a Phone (GitHub Actions)
Run **Actions → Build Godot 4 Android Debug APK** (`.github/workflows/godot-build.yml`) to export `afterlane-godot-debug.apk` (ARM64, `versionCode 15`, `0.13.0-pipeline`).
