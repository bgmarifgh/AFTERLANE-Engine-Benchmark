# Character Asset Attribution

## `survivor.glb`

- **Original Asset:** *Hiker* (Rigged GLB)
- **Source:** [Grab3D — Hiker](https://grab3d.com/models/characters/hiker/)
- **Direct Original URL:** `https://grab3d.com/dl/hiker-rigged/hiker-rigged.glb`
- **License:** [CC0 1.0 Universal (Public Domain Dedication)](https://grab3d.com/license/)
  - Commercial use, modification, remeshing, retexturing, animation, and redistribution permitted with no attribution required.
- **Mobile Optimizations Applied (for Redmi Note 7 Pro / Adreno 612 / GL Compatibility):**
  - Mesh decimated from `300,000` triangles (`14.52 MB`) → `14,999` triangles (`1.21 MB`, `u16` indices) using `@gltf-transform/cli` + `meshoptimizer` (`--ratio 0.05 --error 0.02`), preserving full 24-bone skinning (`JOINTS_0`, `WEIGHTS_0`), UVs, normals, and embedded `walk` & `run` animation tracks (72 channels each).
  - Uncompressed glTF 2.0 (zero `KHR_draco_mesh_compression` extension) for native Godot 4.4.1 import.
  - Embedded JPEG PBR textures resized from `2048×2048` → `1024×1024` (`rig_basecolor`), `512×512` (`rig_normal`), and `512×512` (`rig_metallic-rig_roughness`) to cut GPU VRAM bandwidth on mobile.
  - Additional `idle`, `jump`, and `land` animation states are generated procedurally on the skeleton at runtime in `res://scripts/player_character.gd`.
