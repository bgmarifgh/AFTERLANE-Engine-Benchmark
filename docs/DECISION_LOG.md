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
- **Evidence Available:** Web prototype TypeScript compilation and Vite production builds only (see repository README / CI logs). **Zero Android physical-device metrics exist yet.**
