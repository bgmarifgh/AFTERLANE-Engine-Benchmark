# AFTERLANE E1 / E2 — Environment Asset Attribution

All external environment models and PBR textures in `godot/assets/environment/` are sourced from **Poly Haven** under the **Creative Commons Zero v1.0 Universal (CC0 1.0)** public domain dedication.

License URL: https://creativecommons.org/publicdomain/zero/1.0/

## 3D Photogrammetry Props (Optimized Mobile `.glb`)

All raw 1K glTF downloads were decimated and converted to single-file unquantized `Float32` / `UInt16` `.glb` binaries with embedded `512×512` JPEG diffuse/normal maps, `256×256` JPEG ORM (`arm`) maps, `CULL_BACK` (`doubleSided: false`), baked `TANGENT` frames, and **zero Draco compression** for direct compatibility with Godot 4.4.1 GL Compatibility (OpenGL ES 3.0).

| Local File | Poly Haven Asset | Source URL | Tris | Size | Textures |
|---|---|---|---:|---:|---|
| `boulder_01.glb` | `boulder_01` | https://polyhaven.com/a/boulder_01 | 760 | 203.4 KB | 512 diff/nor, 256 arm |
| `boulder_01_lod1.glb` | `boulder_01` (LOD1) | https://polyhaven.com/a/boulder_01 | 194 | 66.8 KB | 256 diff only |
| `tree_stump_01.glb` | `tree_stump_01` | https://polyhaven.com/a/tree_stump_01 | 985 | 219.8 KB | 512 diff/nor, 256 arm (reused in E2 for 44 instanced stumps) |
| `dead_tree_trunk.glb` | `dead_tree_trunk` | https://polyhaven.com/a/dead_tree_trunk | 1,116 | 161.6 KB | 512 diff/nor, 256 arm (reused in E2 for 34 slope-pitched logs) |
| `stone_fire_pit.glb` | `stone_fire_pit` | https://polyhaven.com/a/stone_fire_pit | 967 | 157.2 KB | 512 diff/nor, 256 arm |
| `barrel_02.glb` | `Barrel_02` | https://polyhaven.com/a/Barrel_02 | 752 | 96.9 KB | 512 diff/nor, 256 arm |
| `wooden_crate_02.glb` | `wooden_crate_02` | https://polyhaven.com/a/wooden_crate_02 | 722 | 133.4 KB | 512 diff/nor, 256 arm |

Total `.glb` payload: **1,039.0 KB (1.01 MB)**.

## Ground, Shelter & Bark PBR Textures (`512×512` Desaturated JPEGs)

| Local Files | Source | Usage |
|---|---|---|
| `grass_albedo.jpg`, `grass_normal.jpg` | Poly Haven (CC0 1.0) | Terrain meadow grass base & detail normal |
| `forest_albedo.jpg` | Poly Haven (CC0 1.0) | Woodland floor leaf litter & loam |
| `dirt_albedo.jpg` | Poly Haven (CC0 1.0) | Dirt trails, clearing pad, shelter verge |
| `road_albedo.jpg`, `road_normal.jpg` | Poly Haven `asphalt_02` (CC0 1.0) | Blended with `dirt_albedo` & `rock_albedo` as rural dirt-and-gravel road aggregate & normal |
| `rock_albedo.jpg` | Poly Haven (CC0 1.0) | Steep slope, outer ridge rock exposure & E2 stone patches |
| `bark_albedo.jpg`, `bark_normal.jpg` | Poly Haven (CC0 1.0) | Curved tree trunks (all 6 variants, bleached tint for dead snags) & E2 fallen branches |
| `concrete_albedo.jpg`, `concrete_normal.jpg` | Poly Haven (CC0 1.0) | Weathered roadside shelter concrete walls/slab |
| `wood_albedo.jpg`, `wood_normal.jpg` | Poly Haven (CC0 1.0) | Shelter interior workbench, boards, timber posts |
| `rust_roof_albedo.jpg`, `rust_roof_normal.jpg` | Poly Haven (CC0 1.0) | Sloped rusted corrugated shelter roof overhang |

## Photographed Alpha-Cutout Foliage Cards (`RGBA PNG`)

Real photogrammetry diffuse + alpha mask pairs composited into grounded, desaturated mobile cutout cards for alpha-scissor tree boughs, understory ferns, shrubs, fallen leaf litter, and clearing grass tufts:

| Local File | Poly Haven Source | Resolution | Notes |
|---|---|---|---|
| `foliage_spruce.png` | `fir_tree_01` (`twig_diff` + `twig_alpha`) | 512×512 RGBA | Layered spruce/fir needle bough fan (mature spruce & young conifer saplings) |
| `foliage_pine.png` | `pine_tree_01` (`twig_diff` + `twig_alpha`) | 512×512 RGBA | Scots pine needle spray with dry brown needles |
| `foliage_broadleaf.png` | `shrub_03` (`Diffuse` + `Alpha`) | 512×512 RGBA | Muted olive-autumn veined broadleaf cluster (broadleaf trees, saplings, 185 shrubs/dry brambles & 240 leaf-litter debris clusters) |
| `foliage_fern.png` | `fern_02` (`Diffuse` + `Alpha`, CC0 1.0) | 384×384 RGBA (75.4 KB) | Cleaned, desaturated 3-frond woodland fern spray (**new in E2**, 260 5-frond rosettes) |
| `foliage_grass.png` | `grass_medium_01` + `grass_bermuda_01` | 256×256 RGBA | Dry golden-brown & muted olive clearing & verge grass tufts (460 micro-chunked tufts) |

Total texture payload (E2): **`20` textures (`2.845 MiB` on disk)**.

## Character Asset (Unchanged from v0.4.0 / v0.4.1)

See `godot/assets/characters/ATTRIBUTION.md` for `survivor.glb` (CC0 Grab3D *Hiker*).
