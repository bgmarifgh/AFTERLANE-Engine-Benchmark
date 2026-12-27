# Babylon.js WebGL 2 Benchmark Prototype

- **Stack:** TypeScript (`5.9.3`), `@babylonjs/core` (`9.40.0`), Vite (`7.3.8`) — **no React**.
- **Renderer:** WebGL 2 (explicit check; WebGPU disabled for fair WebGL 2 comparison).
- **Instancing:** Thin Instances (`thinInstanceSetBuffer` — 500 tree trunks, 500 canopies, 100 rocks).
- **Status:** Prototype benchmark. **Do NOT claim Android WebView or Redmi Note 7 Pro performance until physically tested on the device.**

## Phone-Friendly Commands (Termux / Linux)
```bash
cd babylonjs
npm ci
npm run typecheck
npm run build
npm run preview -- --host 0.0.0.0 --port 4174
```

## Notes on Parity
- Sets `scene.useRightHandedSystem = true` so positions and camera orbit match Godot 4 and Three.js directly.
- Applies `engine.setHardwareScalingLevel(1 / Math.min(devicePixelRatio, 1.5))` to match Three.js pixel ratio cap (`1.5×`).
- Memory readout uses non-standard Chromium `performance.memory` (JS heap only, NOT GPU VRAM or process RSS) and displays `N/A` where unsupported.
