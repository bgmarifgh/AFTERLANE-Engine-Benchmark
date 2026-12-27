# Three.js WebGL 2 Benchmark Prototype

- **Stack:** TypeScript (`5.9.3`), Three.js (`0.188.0`), Vite (`7.3.8`) — **no React**.
- **Renderer:** WebGL 2 (explicit check; shows error if unavailable).
- **Instancing:** `THREE.InstancedMesh` (500 tree trunks, 500 canopies, 100 rocks).
- **Status:** Prototype benchmark. **Do NOT claim Android WebView or Redmi Note 7 Pro performance until physically tested on the device.**

## Phone-Friendly Commands (Termux / Linux)
```bash
cd threejs
npm ci
npm run typecheck
npm run build
npm run preview -- --host 0.0.0.0 --port 4173
```

## Notes on Parity
- Pixel ratio capped at `min(devicePixelRatio, 1.5)` for mobile WebGL 2 fill-rate sanity (exact canvas resolution is exported in JSON).
- Memory readout uses non-standard Chromium `performance.memory` (JS heap only, NOT GPU VRAM or process RSS) and displays `N/A` where unsupported.
