# Millbrook Crossing (E3) — Asset Attribution & Licensing

All assets added in **Environment Phase E3 (`v0.7.0-e3`)** are either original procedurally generated assets created specifically for AFTERLANE or derivatives of existing CC0 Poly Haven textures already bundled in `godot/assets/environment/textures/`.

## Town Textures & Signage (`godot/assets/town/textures/`)

| File | Size | Resolution | Origin & License |
| --- | --- | --- | --- |
| `asphalt_town_albedo.jpg` | ~69 KB | 512×512 | Derived from CC0 Poly Haven `road_albedo.jpg` with procedural cracks and weathering (`CC0 1.0`) |
| `siding_albedo.jpg` | ~7.8 KB | 256×256 | Original procedural faded olive-cream clapboard siding (`Original / CC0`) |
| `brick_albedo.jpg` | ~8.9 KB | 256×256 | Original procedural weathered red-brown brick masonry (`Original / CC0`) |
| `sign_grocery.png` | ~59 KB | 512×128 | Original generated weathered commercial sign using DejaVu Sans (`Bitstream Vera / Public Domain`) |
| `sign_community.png` | ~42 KB | 512×128 | Original generated weathered township sign using DejaVu Sans (`Bitstream Vera / Public Domain`) |
| `sign_millbrook.png` | ~102 KB | 512×256 | Original generated highway welcome sign using DejaVu Sans (`Bitstream Vera / Public Domain`) |
| `sign_stop.png` | ~16 KB | 128×128 | Original generated rusted octagonal STOP sign using DejaVu Sans (`Bitstream Vera / Public Domain`) |

Shared reused textures from `godot/assets/environment/textures/` (`CC0 1.0`): `concrete_albedo.jpg`, `concrete_normal.jpg`, `wood_albedo.jpg`, `wood_normal.jpg`, `rust_roof_albedo.jpg`, `rust_roof_normal.jpg`, `road_normal.jpg`.

## Original Vehicle Audio (`godot/assets/audio/`)

| File | Size | Format | Origin & License |
| --- | --- | --- | --- |
| `car_engine_loop.wav` | 44,144 B | Mono 11,025 Hz, 16-bit PCM, 2.0 s (`22,050` frames) | Original procedurally synthesized 4-cylinder harmonic engine loop (`Original / CC0`) |
| `car_tire_loop.wav` | 44,144 B | Mono 11,025 Hz, 16-bit PCM, 2.0 s (`22,050` frames) | Original procedurally synthesized filtered road/gravel tire roll loop (`Original / CC0`) |

## 3D Geometry

- **Millbrook Crossing Town (`godot/scripts/town_builder.gd`):** 100% procedural GDScript `SurfaceTool` geometry batched into 9 static meshes + 5 sign boards.
- **Drivable Passenger Car (`godot/scripts/drivable_car.gd`):** 100% procedural GDScript meshes with articulated wheels, visible interior, steering wheel, and lights.
