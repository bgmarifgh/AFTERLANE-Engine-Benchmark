# AFTERLANE — Engine Benchmark

Public benchmark repository for evaluating three candidate 3D technologies for the future **AFTERLANE** Android-first open-world survival game:

1. **Godot 4 (`4.4.1-stable` target)** — Native Android engine using GDScript and the **Compatibility (`gl_compatibility` / OpenGL ES 3.0)** renderer.
2. **Three.js** — WebGL 2 3D engine (TypeScript + Vite, no React).
3. **Babylon.js** — WebGL 2 3D engine (TypeScript + Vite, no React).

> **Important:** This is an **isolated engine benchmark**, NOT the AFTERLANE survival game. It contains no backend services, authentication, multiplayer server, monetization, or production systems. No engine has been selected as the winner.

---

## Target Hardware

| Property | Target Spec |
|---|---|
| Device | Redmi Note 7 Pro |
| SoC / CPU | Qualcomm Snapdragon 675 (ARM64) |
| GPU | Adreno 612 |
| OS | Android 10 (API 29) |
| Usable RAM | ~5.5 GiB OS-reported |
| Performance Target | **30 FPS (`33.3 ms` frame budget)** — *target, NOT a guaranteed result* |

---

## Equivalent Benchmark Scene

All three prototypes generate the **same deterministic world** using seed `133742` and primitive geometry only (no external/copyrighted assets):

- `256 m × 256 m` flat ground plane (`[-128, +128]` on X/Z, Y-up).
- `500` low-detail tree instances (trunk cylinder + canopy cone, batched via `MultiMesh` / `InstancedMesh` / Thin Instances).
- `100` low-poly rock instances (batched).
- `1` small abandoned building (`10 m × 8 m × 3.6 m`) with doorway opening and windows.
- `1` controllable third-person character (`WASD`/arrows + `Shift` sprint desktop; multi-touch joystick + buttons on mobile).
- `50` visible interaction targets (interact button / `E` or `Space` within `3.5 m`).
- Lightweight deterministic collision (world bounds + building walls w/ open doorway + rock/tree trunk circles).
- Dynamic day/night lighting cycle (`120 s` full cycle, toggleable pause, single `1024×1024` directional shadow map).
- Orbit third-person camera with mouse drag / touch drag + scroll/pinch-free zoom buttons.
- Live FPS & frame-time instrumentation overlay (FPS, frame ms, `33.3 ms` target bar, median/P95/P99, 1% low, draw calls/triangles where exposed, memory where exposed, cold-start time, 2-minute warm-up timer, JSON export).

See [`shared-assets/README.md`](shared-assets/README.md) for the exact parity specification and documented engine-specific differences.

---

## Current Development & Test Status

| Candidate | Scaffolded | Local Build Verified | Physical Redmi Note 7 Pro Test |
|---|---|---|---|
| **Godot 4 (`godot/`)** | Yes (**v0.7.0-e3**, E3 abandoned town *Millbrook Crossing* w/ 3 enterable interiors + custom 4-wheel drivable car, audio & multi-touch driving HUD) | **CI Ready** — Godot not installed in container; build via GitHub Actions | v0.2: `43.8 FPS`; v0.3: `17.5–29.3 FPS` (screenshots); **v0.7.0-e3 NOT TESTED** |
| **Three.js (`threejs/`)** | Yes | **PASS** (`tsc --noEmit` + `vite build`, `dist/` = `551 KB` / `~144 kB` gzip main JS) | **NOT TESTED** |
| **Babylon.js (`babylonjs/`)** | Yes | **PASS** (`tsc --noEmit` + `vite build`, `dist/` = `1.8 MB` total w/ shader chunks) | **NOT TESTED** |

> **Do not assume any engine wins** or claim Adreno 612 / Android WebView performance until physical repeat runs follow [`docs/BENCHMARK_PROTOCOL.md`](docs/BENCHMARK_PROTOCOL.md).

---

## Repository Structure

```text
AFTERLANE-Engine-Benchmark/
├── README.md
├── .gitignore
├── .github/workflows/
│   ├── web-prototypes.yml   # Builds Three.js + Babylon.js & uploads artifacts
│   ├── pages-deploy.yml     # Publishes Three.js (/threejs/) & Babylon.js (/babylonjs/) to Pages
│   └── godot-build.yml      # Headless Godot 4 Android debug APK build workflow
├── docs/
│   ├── BENCHMARK_PROTOCOL.md
│   ├── DECISION_LOG.md
│   ├── ANDROID_TEST_GUIDE.md
│   └── GODOT_OPTIMIZATION_REPORT.md
├── shared-assets/
│   └── README.md
├── godot/                   # Godot 4.x GDScript native Android benchmark
├── threejs/                 # Three.js + TypeScript + Vite WebGL 2 benchmark
└── babylonjs/               # Babylon.js + TypeScript + Vite WebGL 2 benchmark
```

---

## Phase 2 — Published Web Benchmarks (GitHub Pages, No PC or Termux Required)

Once pushed to `main` and GitHub Pages is configured, open directly in **mobile Chrome** on your Redmi Note 7 Pro:

- **Launcher:** `https://bgmarifgh.github.io/AFTERLANE-Engine-Benchmark/`
- **Three.js (WebGL 2):** `https://bgmarifgh.github.io/AFTERLANE-Engine-Benchmark/threejs/`
- **Babylon.js (WebGL 2):** `https://bgmarifgh.github.io/AFTERLANE-Engine-Benchmark/babylonjs/`

### One-Time GitHub Pages Setup (Phone Browser)
1. Open repository **Settings → Pages**.
2. Under **Build and deployment → Source**, choose **GitHub Actions**.
3. Push to `main` (or trigger **Actions → Deploy Web Benchmarks to GitHub Pages → Run workflow**).
4. Wait for `deploy-pages` to finish before opening the links above. *(No generated `dist/` folder is ever committed.)*

---

## Optional Local Commands (If Ever Using a Terminal)

### Three.js
```bash
cd threejs
npm ci
npm run typecheck
npm run build
npm run preview -- --host 0.0.0.0 --port 4173
```

### Babylon.js
```bash
cd babylonjs
npm ci
npm run typecheck
npm run build
npm run preview -- --host 0.0.0.0 --port 4174
```

### Godot 4
Godot 4 requires the official `4.4.1-stable` editor/headless binary, matching export templates, JDK 17, and Android SDK/NDK (`platforms;android-34`, `build-tools;34.0.0`, `ndk;23.2.8568313`). On a phone-only workflow, run **Actions → Build Godot 4 Android Benchmark** (`.github/workflows/godot-build.yml`). See [`godot/README.md`](godot/README.md) and [`docs/ANDROID_TEST_GUIDE.md`](docs/ANDROID_TEST_GUIDE.md).

> **Note:** GitHub Actions is used **solely for automated builds and Pages deployment** — never as a persistent multiplayer game server.
