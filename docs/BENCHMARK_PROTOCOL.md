# AFTERLANE Engine Benchmark Protocol

This document defines a repeatable, unbiased test protocol for comparing **Godot 4 (`gl_compatibility`)**, **Three.js (WebGL 2)**, and **Babylon.js (WebGL 2)** on the exact same physical Android phone.

> **Status:** Protocol defined. **Zero physical benchmark runs have been completed yet.** Do not fill in estimated or fabricated numbers.

---

## 1. Target Device & Software Recording Template

Record these details once per test session before Run 1:

- **Device Model:** Redmi Note 7 Pro (variant: `____ GB` RAM / `____ GB` storage)
- **Android Version / Security Patch / MIUI Build:** `________`
- **Available Storage Before Test:** `____ GB`
- **Battery Health / Charge Level at Start:** `____%` (recommended: start each engine at `≥ 80%`, **unplugged** during battery drain measurement)
- **Screen Brightness:** Fixed manual brightness (e.g., `50%`, auto-brightness OFF)
- **Power Mode / Game Turbo:** Record exact setting (keep identical across all 3 engines)
- **Ambient Room Temp:** `____ °C`
- **Browser / WebView Version (for Three.js & Babylon.js):** Chrome `________` / Android System WebView `________`
- **Godot APK Version / Commit SHA:** `________`
- **Web Build Commit SHA:** `________`
- **Background Apps:** Close all non-essential apps; enable Do Not Disturb.

---

## 2. Metrics to Record

| Metric | Unit | How to Measure | Notes |
|---|---|---|---|
| **Average FPS** | FPS | Built-in HUD / exported JSON | Over measurement window *after* 2-min warm-up |
| **1% Low FPS** | FPS | `1000 / P99_frame_ms` (from frame-time ring buffer / JSON) | Highlights stutter severity |
| **Median Frame Time (P50)** | ms | Exported JSON | Target `≤ 33.3 ms` for 30 FPS |
| **P95 & P99 Frame Time** | ms | Exported JSON | Key indicator of hitching/GC spikes |
| **Steady-State Memory** | MiB | Godot: `MEMORY_STATIC` + Android App Info / `adb shell dumpsys meminfo` (if PC later available); Web: `performance.memory` *only if exposed* + Chrome Task Manager / Android Memory info | Mark `N/A` if API unavailable — never guess |
| **Peak Memory** | MiB | Same source over 20-min soak | Record OOM kills / tab reloads |
| **Cold-Start Time** | ms / s | Stopwatch (app tap → first playable frame) + HUD `Load Time` metric | Force-stop app or hard-refresh cleared cache first |
| **Build Size** | MB | APK size (Godot) vs `dist/` total + gzipped transfer size (Three.js/Babylon.js) | Note runtime overhead vs scene payload |
| **Battery Consumption** | % / 20 min | Record exact battery % before & after 20-min run (unplugged, fixed brightness) | Compare across identical start % ranges |
| **Device Temp & Thermal Throttling** | °C / FPS drop | CPU/battery temp app (or phone diagnostics) at `0 min`, `5 min`, `10 min`, `15 min`, `20 min`; compare FPS at min 2 vs min 20 | Note noticeable frame drops or warm chassis |
| **Scene-Load Stutters** | count / max ms | Note visible freezes during first 15 s of movement & first 360° camera spin | Reflects shader compilation stalls |
| **Crashes / Context Loss** | count | Track crashes, ANRs, WebGL context lost, blank screens during 20-min continuous test | Any crash is a major reliability mark |

---

## 3. Target Threshold (Not a Guarantee)

- **Target Frame Rate:** **`30 FPS`** (`33.3 ms` frame budget) on Redmi Note 7 Pro.
- This is a **project evaluation target**, NOT a promised result. A candidate failing 30 FPS may still be analyzed alongside quality reductions, resolution scaling, or alternative candidates.

---

## 4. Standardized Run Procedure (3 Repeat Runs per Engine)

Perform **3 full repeat runs** for each engine on separate cool-down intervals:

1. **Cool-Down Gate:** Rest phone off-charger until cool/baseline temperature matches prior runs (wait ~10 min if warm).
2. **Cold Start:** Force-stop Godot APK or close browser tab completely; launch fresh and record **Cold-Start Time**.
3. **2-Minute Warm-Up (Excluded from Main Score):**
   - Walk toward the abandoned building, enter doorway, exit, collect 5 interaction targets, perform two full 360° camera pans, wait for initial shader compilation to settle.
4. **Measurement Window (Use Built-In Timer → `Start 2m Warm-up`):**
   - Run **at least 5 minutes** for quick pass runs, and **at least one full 20-minute continuous soak test** per engine (checking crashes, thermal throttling, GC stutters, and battery drain).
   - Keep gameplay route consistent: loop around perimeter road → pass through forest → weave past rocks → enter/exit abandoned building → sprint toggle → collect targets.
5. **Export Data:** Tap **Export JSON** on the HUD (or screenshot + copy summary) immediately at the end of the window. Save files locally as `<engine>_run<1|2|3>_<YYYY-MM-DD>.json`.
6. **Repeat** for Run 2 and Run 3 after cooling down.

---

## 5. Fair-Comparison Checklist

- [ ] Identical screen orientation (landscape recommended across all 3 engines).
- [ ] Identical `1024×1024` shadow setting (shadows ON baseline; optionally repeat with shadows OFF).
- [ ] Identical day/night cycle speed (`120 s`).
- [ ] Browser address bar / fullscreen mode documented for WebGL 2 tests.
- [ ] Any resolution scaling (`devicePixelRatio` cap) recorded truthfully (`1.0×` vs `min(dpr, 1.5)` etc.).
- [ ] WebView wrapper behavior NOT extrapolated from Chrome desktop/mobile unless tested in an actual WebView!

---

## 6. Empty Results Recording Table (Fill ONLY With Real Measurements)

| Engine | Run | Avg FPS | 1% Low | P50 ms | P95 ms | P99 ms | Cold Start | Steady / Peak RAM | Build Size | Bat. Δ (20m) | End Temp | Stutters | Crashes |
|---|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| Godot 4 (`gl_compatibility`) | 1 | — | — | — | — | — | — | — | — | — | — | — | — |
| Godot 4 (`gl_compatibility`) | 2 | — | — | — | — | — | — | — | — | — | — | — | — |
| Godot 4 (`gl_compatibility`) | 3 | — | — | — | — | — | — | — | — | — | — | — | — |
| Three.js (WebGL 2) | 1 | — | — | — | — | — | — | — | — | — | — | — | — |
| Three.js (WebGL 2) | 2 | — | — | — | — | — | — | — | — | — | — | — | — |
| Three.js (WebGL 2) | 3 | — | — | — | — | — | — | — | — | — | — | — | — |
| Babylon.js (WebGL 2) | 1 | — | — | — | — | — | — | — | — | — | — | — | — |
| Babylon.js (WebGL 2) | 2 | — | — | — | — | — | — | — | — | — | — | — | — |
| Babylon.js (WebGL 2) | 3 | — | — | — | — | — | — | — | — | — | — | — | — |
