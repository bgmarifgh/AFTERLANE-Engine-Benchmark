# Shared Scene Parity Specification & Assets

No external or copyrighted 3D assets, textures, or audio files are stored in this repository. All geometry and textures in the benchmark are **procedurally generated primitive geometry** so that engine comparisons stay lightweight, reproducible, license-clean, and strictly equivalent.

---

## Canonical World Spec (Seed: `133742`)

All three engines use the **exact same Mulberry32 PRNG algorithm** (seeded with `133742`) and identical generation order:

| Element | Exact Specification | Placement / Rule |
|---|---|---|
| **Ground** | `256 m × 256 m` flat plane (`X, Z ∈ [-128, +128]`, `Y = 0`) | Subtle procedural grid texture (`512×512` tiled) + matte earth tone `#4d5247` |
| **Abandoned Building** | `10 m × 8 m × 3.6 m` walls (`0.35 m` thick), centered at `(0, 0, 0)` | Open doorway on `+Z` (`2.2 m` wide, `2.3 m` high), 2 window cutouts, flat rusted roof overhang (`11 m × 9 m`), concrete floor, 1 interior wooden crate |
| **Trees (`500`)** | 2 primitive meshes: trunk cylinder (`h=4.0 m, r=0.25 m`, `#5c4330`) + canopy cone (`h=5.5 m, r=2.1 m`, `#2e4a34`) | `r > 16 m` from origin, `X, Z ∈ [-122, +122]`, uniform scale `0.75–1.35`, random Y rotation |
| **Rocks (`100`)** | Low-poly faceted sphere/icosahedron (`#6a6d70`) | `r > 10 m` from origin, `X, Z ∈ [-122, +122]`, non-uniform scale `0.6–2.0`, random Y rotation |
| **Interaction Targets (`50`)** | Amber supply box (`0.75 m` cube, `#e39a2b`) on dark base | 2 inside building + 48 distributed across reachable terrain outside walls (`X, Z ∈ [-100, +100]`). Turns muted teal `#2f8d88` when interacted with |
| **Player Character** | Composite capsule body (`r=0.38 m, h=1.75 m`) + head sphere + visor strip showing facing | Spawns at `(0, 0, 12)` facing `-Z` (toward building doorway). Walk `6.0 m/s`, sprint `10.0 m/s` |
| **Camera** | Third-person orbit camera | Distance `8.5 m` (clamped `4–16 m`), pitch `18°` default (clamped `-5°` to `+65°`), floor clamp `y ≥ 0.6 m`, smooth follow |
| **Collision** | World bounds `[-126, +126]`, building AABB walls (open doorway), circle push-out vs rocks/tree trunks | Lightweight equivalent custom 2D resolver in all 3 engines (avoids heavyweight physics engine overhead skewing draw/render tests) |
| **Lighting / Cycle** | 1 directional sun/moon (`1024×1024` shadow map) + 1 ambient/hemisphere fill + matching exponential/linear fog | Full cycle `120 s`, starting at `0.30` (morning sun) |

---

## Documented Unavoidable Engine Differences

1. **Pixel Ratio / Resolution Scaling:**
   - Godot Android export renders at native viewport resolution unless dynamic scaling is turned on.
   - Three.js and Babylon.js cap WebGL canvas pixel ratio at `Math.min(window.devicePixelRatio || 1, 1.5)` by default to avoid melting mobile WebGL fill-rate on high-DPI phones; record exact viewport width × height in exported JSON!
2. **Coordinate / Winding Conventions:**
   - All three engines use `Y-up`. Godot and Three.js are right-handed (`+Z` out of screen); Babylon.js defaults to left-handed, so `babylonjs` sets `scene.useRightHandedSystem = true` to match Godot and Three.js positions and camera orbit directly!
3. **Instancing Implementation:**
   - Godot 4: `MultiMeshInstance3D` (1 trunk MultiMesh, 1 canopy MultiMesh, 1 rock MultiMesh).
   - Three.js: `InstancedMesh` (1 trunk, 1 canopy, 1 rock).
   - Babylon.js: `thinInstanceSetBuffer` (1 trunk, 1 canopy, 1 rock).
4. **Shadow Filtering & Tonemapping:**
   - Each engine uses its standard default mobile-friendly PCF shadow filtering on the single `1024×1024` directional shadow map. Exact visual shading/roughness response varies slightly between Godot ES 3.0 shaders, Three.js `MeshStandardMaterial`, and Babylon.js `PBRMaterial`/`StandardMaterial`.
   - Note: Three.js uses `MeshStandardMaterial` (or `MeshLambertMaterial`), Babylon.js uses `StandardMaterial`, and Godot uses `StandardMaterial3D` with vertex/simple lighting tuning — documented explicitly so comparisons remain transparent.
5. **Memory Telemetry:**
   - Godot exposes `Performance.MEMORY_STATIC` / `MEMORY_STATIC_MAX`.
   - Chromium-based browsers optionally expose `performance.memory` (non-standard JS heap estimate, **not** GPU VRAM or full process RSS). Where unsupported, the HUD displays `N/A`.
6. **Draw Call Reporting:**
   - Godot: `Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME`.
   - Three.js: `renderer.info.render.calls` and `triangles`.
   - Babylon.js: `SceneInstrumentation.drawCallsCounter` (note: enabled cleanly for benchmark reporting with minimal overhead).
