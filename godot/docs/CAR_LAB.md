# AFTERLANE — Car Lab (Development Vehicle Preview)

Isolated 3D development scene inside the existing `AFTERLANE` Godot `4.4.1` project for inspecting and refining the procedural Charger from `charger_procedural_v2.zip` **without modifying production gameplay**.

## Folder Structure

```text
godot/
├── scenes/
│   └── development/
│       └── car_lab/
│           └── car_preview.tscn
├── scripts/
│   └── development/
│       └── car_lab/
│           ├── car_preview.gd
│           ├── charger_v2_drivable_car.gd   # Copy from charger_procedural_v2.zip (not present yet)
│           └── README.txt                   # Optional: copy from charger_procedural_v2.zip
└── docs/
    └── CAR_LAB.md
```

## Installing the Source Car (`charger_procedural_v2.zip`)

> **Note:** `charger_procedural_v2.zip` was **not** present in the repository when this Car Lab was scaffolded. No fake replacement vehicle is created.

1. Extract `charger_procedural_v2.zip`.
2. Copy its `drivable_car.gd` to:
   `godot/scripts/development/car_lab/charger_v2_drivable_car.gd`
   (**Never** overwrite `godot/scripts/drivable_car.gd`.)
3. Copy its `README.txt` to:
   `godot/scripts/development/car_lab/README.txt`
4. **Prevent global `class_name` conflict:** If the copied `charger_v2_drivable_car.gd` starts with `class_name DrivableCar`, remove that line or rename it (e.g. `class_name ChargerV2Dev`). `car_preview.gd` also checks for this automatically and reports it in the Missing/Issues list.
5. Open the Car Lab scene and click **Load V2** (or relaunch the scene).

## Launching the Car Lab Safely

The production startup scene (`run/main_scene="res://scenes/main.tscn"` in `godot/project.godot`) is **unchanged**.

- **Godot Editor:** Open `res://scenes/development/car_lab/car_preview.tscn` and press **F6** (*Run Current Scene*).
- **Command Line:**
  ```bash
  godot --path godot res://scenes/development/car_lab/car_preview.tscn
  ```
- **Compare Reference Only:** Click **Prod Ref** inside the Car Lab to inspect the current production `res://scripts/drivable_car.gd` side-by-side without replacing or disguising the missing V2 source.

## Controls

| Action | Mouse / Touch | Keyboard |
| --- | --- | --- |
| Orbit 360° | Left-drag / 1-finger drag | — |
| Pan | Right-drag, Middle-drag, Shift+drag / 2-finger drag | — |
| Zoom | Mouse wheel / Pinch | `+` / `-` |
| Camera Views | Bottom bar buttons | `1` (3/4), `2` (Front), `3` (Rear), `4` (Left), `5` (Right), `6` (Top), `R` (Reset) |
| Hood Open/Close | `Hood` button (auto-detected) | `H` |
| Car Headlights | `Lights` button (auto-detected) | `L` |
| Studio Lighting Preset | `Light` button | `G` |
| Auto-Turntable Spin | `Spin` button | `T` |
| Toggle UI | `Hide UI` / `Show UI` button | `Tab` / `U` |

## Diagnostics Reported (Live from Scene Tree)

- Active source path and load status (`CHARGER V2 SOURCE` vs `PROD REFERENCE`)
- Exact `MeshInstance3D` count (non-null meshes)
- Exact triangle count summed across `ArrayMesh` surfaces / primitive faces
- Unique material count and class breakdown (`StandardMaterial3D`, `ShaderMaterial`, etc.)
- Detected wheel/tire/rim nodes (count + names, excluding steering wheel)
- Combined visual bounding box dimensions (`L × W × H` in meters) and raw Y min/max range (car is auto-grounded to `Y = 0.0`)
- Hood and headlight feature support detection
- Missing dependencies (missing source file, duplicate `class_name DrivableCar`, unresolved `res://` paths, or missing AFTERLANE helper classes)

## Isolation Guarantees

None of the following production files were modified:
- `godot/project.godot`
- `godot/scenes/main.tscn`
- `godot/scripts/main.gd`
- `godot/scripts/drivable_car.gd`
- `godot/scripts/muscle_car_mesh.gd`
- `godot/scripts/car_detail_builder.gd`
- `godot/scripts/player_character.gd`
- HUD, minimap, world streaming, weather, and asset files
