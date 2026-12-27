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


