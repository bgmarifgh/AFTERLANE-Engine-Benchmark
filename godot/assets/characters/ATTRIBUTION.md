# Character Asset Attribution

## `survivor.glb` (v0.4)

- **Original Asset:** *Hiker* (Rigged GLB — uncompressed)
- **Source:** [Grab3D — Hiker](https://grab3d.com/models/characters/hiker/)
- **Direct Original URL:** `https://grab3d.com/dl/hiker-rigged/hiker-rigged.glb`
- **License:** [CC0 1.0 Universal (Public Domain Dedication)](https://grab3d.com/license/)
  - Commercial use, modification, remeshing, retexturing, animation, and redistribution permitted with no attribution required.
- **v0.4 Upgrades & Mobile Optimizations Applied (Redmi Note 7 Pro / Adreno 612 / GL Compatibility):**
  - Rebuilt directly from the `300,000`-triangle (`14.52 MB`) source using `@gltf-transform/cli@4.1.1` + `meshoptimizer@0.22.0` (`--ratio 0.08 --error 0.005 --lock-border`) → **`23,999` triangles / `22,872` vertices (`u16` indices, `2.44 MB` GLB)**, preserving `+54%` more head/face/hair triangles (`6,034`), `+59%` more hands/outer arms (`2,540`), `+55%` more torso/jacket/backpack (`10,022`), and `+77%` more legs/boots (`5,403`) vs v0.3 (`14,999` tris).
  - Uncompressed glTF 2.0 (zero `KHR_draco_mesh_compression` extension) for native Godot `4.4.1` import.
  - **100% outward-wound single-sided geometry:** flipped `304` inconsistent triangles (`0 / 23,999` backwards remaining) and set `doubleSided: false` (`CULL_BACK`), eliminating ~50% unnecessary fragment/shadow overdraw on Adreno 612.
  - **Baked orthogonal per-vertex `TANGENT` (`VEC4`)** (`0` NaN/Inf, unit length) so ES 3.0 skips per-pixel `dFdx`/`dFdy` cotangent frame math during normal mapping.
  - **Skin weight normalization:** normalized `775` `WEIGHTS_0` rows to exact sum `1.000000` (max residual `1.1e-7`).
  - **Upgraded PBR Textures (compressed to ETC2/ASTC on Android import):**
    - `rig_basecolor`: **`2048×2048`** (`603.4 KB` JPEG, subtly weathered `-modulate 96,90,100` & lightly sharpened `-unsharp 0x0.65+0.35+0.02` for crisp eyes, skin pores, beard, hair, stitching, zipper & backpack straps).
    - `rig_normal`: **`1024×1024`** (`140.3 KB` JPEG, `4×` sharper than v0.3's `512×512`) with `normalTexture.scale = 1.35` to restore subtle fabric weave, folds & skin micro-relief.
    - `rig_metallic-rig_roughness`: **`512×512`** (`43.2 KB` JPEG; preserves measured PBR range `roughness 0.33..1.00`, `metallic 0.00..0.21`).
- **Known Rig Limitation:** The Grab3D Meshy auto-rig has **24 humanoid body bones** (pelvis, 3 spine segments, neck, head, clavicles, arms, forearms, hands, thighs, calves, feet, toes) and embedded `walk` (`1.000 s`, natural speed `1.52 m/s`) & `run` (`0.625 s`, natural speed `2.75 m/s`) clips. Fingers are sculpted individually in the mesh geometry, **without separate phalanx/finger bones**. Additional `idle`, `stopping`, `jump`, and `land` states are built procedurally on the skeleton at runtime in `res://scripts/player_character.gd`.
