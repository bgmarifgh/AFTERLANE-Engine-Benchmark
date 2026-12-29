class_name Minimap
extends Control

## AFTERLANE E3 — Lightweight Circular Survival Minimap (GL Compatibility / ES 3.0)
## Baked ONCE from actual WorldLayout terrain, roads, dirt trails & woodland density
## into a 256x256 RGBA8 ImageTexture (~256 KB VRAM — zero second Camera3D!).
## Renders crisp rotating circular map via 1 canvas shader quad + Control._draw() markers.

signal map_tapped

const MAP_TEX_SIZE: int = 256
const ATLAS_TILE_PX: int = 64
const ATLAS_SIZE_PX: int = ATLAS_TILE_PX * WorldLayout.TARGET_SECTOR_GRID # 512x512 = 1.0 MiB RGBA8
const ZOOM_RADII: Array[float] = [34.0, 56.0, 88.0, 148.0, 256.0, 420.0] # Supports sector-scale zoom in E6
const DEFAULT_ZOOM_IDX: int = 2
const DISCOVERY_RADIUS: float = 18.0

var is_initialized: bool = false
var zoom_idx: int = DEFAULT_ZOOM_IDX
var heading_up: bool = false # false = North-up, true = player/car heading-up
var last_draw_usec: int = 0
var marker_count: int = 0
var discovered_count: int = 0
var revealed_sector_count: int = 1

var _layout: WorldLayout
var _base_tex: ImageTexture
var _atlas_img: Image
var _atlas_tex: ImageTexture
var _revealed_sectors: Dictionary = {} # "sec_x_z" -> bool
var _map_rect: ColorRect
var _map_mat: ShaderMaterial

var _player_pos: Vector2 = WorldLayout.SPAWN_POS
var _player_yaw: float = 0.0
var _car_pos: Vector2 = Vector2(WorldLayout.CAR_SPAWN_X, WorldLayout.CAR_SPAWN_Z)
var _car_yaw: float = WorldLayout.CAR_SPAWN_YAW
var _in_vehicle: bool = false
var _campfire_lit: bool = false

var _locations: Array[Dictionary] = [] # {id, name, pos, kind, discovered}
var _buildings: Array[Dictionary] = []
var _outer_buildings: Array[Dictionary] = []

const CIRCLE_MAP_SHADER: String = """
shader_type canvas_item;
uniform sampler2D map_tex : filter_linear, repeat_disable;
uniform sampler2D atlas_tex : filter_linear, repeat_disable;
uniform vec2 center_world = vec2(0.0, 0.0);
uniform float radius_m = 56.0;
uniform float rot_rad = 0.0;

void fragment() {
	vec2 d = UV - vec2(0.5, 0.5);
	float r = length(d);
	if (r > 0.495) {
		discard;
	}
	float cs = cos(rot_rad);
	float sn = sin(rot_rad);
	vec2 rot_d = vec2(d.x * cs - d.y * sn, d.x * sn + d.y * cs);
	vec2 wxz = center_world + rot_d * (radius_m * 2.0);
	vec4 col = vec4(0.18, 0.21, 0.19, 1.0);
	if (abs(wxz.x) <= 128.0 && abs(wxz.y) <= 128.0) {
		vec2 ouv = (wxz + vec2(128.0)) / 256.0;
		col = texture(map_tex, ouv);
	} else if (abs(wxz.x) <= 1024.0 && abs(wxz.y) <= 1024.0) {
		vec2 auv = (wxz + vec2(1024.0)) / 2048.0;
		col = texture(atlas_tex, auv);
	} else {
		// Distinct muted hatched boundary for out-of-bounds area beyond 2 km core (never black void!)
		float stripe = step(0.5, fract((wxz.x + wxz.y) * 0.035));
		col = vec4(mix(vec3(0.15, 0.17, 0.17), vec3(0.22, 0.20, 0.16), stripe), 1.0);
	}
	// Subtle tactical radial vignette inside bezel
	float vig = smoothstep(0.38, 0.495, r);
	col.rgb = mix(col.rgb, col.rgb * 0.72, vig);
	float rim_aa = 1.0 - smoothstep(0.482, 0.495, r);
	COLOR = vec4(col.rgb, rim_aa * 0.96);
}
"""

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func setup(world_layout: WorldLayout, size_px: float = 156.0) -> void:
	_layout = world_layout
	custom_minimum_size = Vector2(size_px, size_px)
	size = Vector2(size_px, size_px)
	_buildings = _layout.buildings_meta.duplicate(true)
	_outer_buildings.clear()
	for sz in range(WorldLayout.SECTOR_GRID_MIN, WorldLayout.SECTOR_GRID_MAX + 1):
		for sx in range(WorldLayout.SECTOR_GRID_MIN, WorldLayout.SECTOR_GRID_MAX + 1):
			if sx == 0 and sz == 0:
				continue
			for b in WorldLayout.get_sector_buildings(sx, sz):
				if str(b.get("kind", "")) != "pole":
					_outer_buildings.append(b)
	_build_base_texture()
	_init_world_atlas()
	_build_map_quad()
	_init_locations()
	is_initialized = _base_tex != null and _atlas_tex != null
	_update_shader_params()
	queue_redraw()

func get_base_tex() -> ImageTexture:
	return _base_tex

func get_atlas_tex() -> ImageTexture:
	return _atlas_tex

func get_origin_buildings() -> Array[Dictionary]:
	return _buildings

func get_outer_buildings() -> Array[Dictionary]:
	return _outer_buildings

func get_locations() -> Array[Dictionary]:
	return _locations

func get_revealed_sectors() -> Dictionary:
	return _revealed_sectors

func get_map_state() -> Dictionary:
	return {
		"player_pos": _player_pos,
		"player_yaw": _player_yaw,
		"car_pos": _car_pos,
		"car_yaw": _car_yaw,
		"in_vehicle": _in_vehicle,
		"campfire_lit": _campfire_lit
	}

func _build_base_texture() -> void:
	var img := Image.create(MAP_TEX_SIZE, MAP_TEX_SIZE, false, Image.FORMAT_RGBA8)
	var world_size: float = WorldLayout.GROUND_SIZE
	var half: float = WorldLayout.HALF_WORLD
	var step: float = world_size / float(MAP_TEX_SIZE)

	for py in range(MAP_TEX_SIZE):
		var wz: float = -half + (float(py) + 0.5) * step
		for px in range(MAP_TEX_SIZE):
			var wx: float = -half + (float(px) + 0.5) * step

			var h: float = WorldLayout.sample_height(wx, wz)
			var hx: float = WorldLayout.sample_height(wx + 2.0, wz) - h
			var hz: float = WorldLayout.sample_height(wx, wz + 2.0) - h
			var shade: float = clampf(1.0 + (-hx * 0.55 - hz * 0.45) * 0.65, 0.72, 1.22)

			var forest_d: float = WorldLayout.woodland_density(wx, wz)
			var rock_w: float = WorldLayout.rock_slope_factor(wx, wz)
			var trail_w: float = WorldLayout.dirt_path_factor(wx, wz)
			var road_w: float = WorldLayout.road_factor(wx, wz)
			var paved: bool = WorldLayout.is_on_paved_road(wx, wz)
			var in_town: bool = WorldLayout.is_in_town(wx, wz, 1.0)
			var in_ind: bool = WorldLayout.is_in_industrial(wx, wz, 0.5)
			var in_farm: bool = WorldLayout.is_in_farm(wx, wz, 0.5)
			var in_river: bool = WorldLayout.is_in_river(wx, wz, 0.0)
			var near_bank: bool = (not in_river) and WorldLayout.is_in_river(wx, wz, 2.2)
			var in_ditch: bool = WorldLayout.is_in_ditch(wx, wz, 0.25)
			var on_bridge: bool = WorldLayout.is_on_bridge(wx, wz)

			# Base muted countryside olive-meadow tone
			var col := Color(0.18, 0.24, 0.16)
			# Subtle elevation relief tint on ridges
			col = col.lerp(Color(0.24, 0.26, 0.20), clampf(h / 9.0, 0.0, 0.55))
			# Woodland & dense forest canopy tone
			col = col.lerp(Color(0.09, 0.15, 0.10), clampf(forest_d * 0.92, 0.0, 0.90))
			# Steep rocky outcrops
			col = col.lerp(Color(0.28, 0.27, 0.25), clampf(rock_w * 0.65, 0.0, 0.65))
			# Town cleared gravel/lot tone
			if in_town:
				col = col.lerp(Color(0.24, 0.25, 0.22), 0.55)
			# E4 Industrial concrete yard plateau
			if in_ind:
				col = col.lerp(Color(0.28, 0.30, 0.31), 0.78)
			# E4 Farmland open fields with distinct tones matching the 4 crop zones
			if in_farm:
				col = col.lerp(Color(0.28, 0.30, 0.18), 0.62)
				if wx >= -99.0 and wx <= -85.0 and wz >= 29.0 and wz <= 42.0:
					col = Color(0.30, 0.24, 0.17) # Field A: plowed EW furrows
				elif wx >= -61.0 and wx <= -45.0 and wz >= 43.0 and wz <= 52.0:
					col = Color(0.42, 0.37, 0.20) # Field B: golden wheat rows
				elif wx >= -98.0 and wx <= -74.0 and wz >= 62.0 and wz <= 85.0:
					col = Color(0.27, 0.22, 0.16) # Field C: vegetable beds
				elif wx >= -61.0 and wx <= -44.0 and wz >= 62.0 and wz <= 84.0:
					col = Color(0.36, 0.33, 0.21) # Field D: stubble & hay bales
			# E4 Riverbank pebbles/mud & water channels
			if near_bank:
				col = col.lerp(Color(0.32, 0.29, 0.23), 0.55)
			if in_ditch:
				col = Color(0.18, 0.34, 0.42)
			if in_river:
				col = Color(0.15, 0.33, 0.44)
			# Dirt forest trails
			if trail_w > 0.12 and (not in_river or on_bridge):
				col = col.lerp(Color(0.41, 0.34, 0.24), clampf(trail_w * 0.85, 0.0, 0.85))
			# Unpaved dirt/gravel road
			if road_w > 0.08 and (not in_river or on_bridge):
				col = col.lerp(Color(0.50, 0.43, 0.33), clampf(road_w * 0.95, 0.0, 0.95))
			# Paved town asphalt streets & depot spur
			if paved:
				col = Color(0.32, 0.33, 0.35)
			# E4 Bridge decks (bright readable crossing bars)
			if on_bridge:
				col = Color(0.68, 0.65, 0.58) if paved else Color(0.64, 0.52, 0.36)

			col = Color(col.r * shade, col.g * shade, col.b * shade, 1.0)

			# Subtle origin sector frame (+/-128 m)
			if absf(absf(wx) - WorldLayout.SECTOR_HALF) < 1.2 or absf(absf(wz) - WorldLayout.SECTOR_HALF) < 1.2:
				if ((px + py) / 4) % 2 == 0:
					col = Color(0.68, 0.54, 0.28, 1.0)

			img.set_pixel(px, py, col)

	_base_tex = ImageTexture.create_from_image(img)

func _sample_outer_color(wx: float, wz: float, discovered: bool) -> Color:
	var h: float = WorldLayout.sample_height(wx, wz)
	var hx: float = WorldLayout.sample_height(wx + 6.0, wz) - h
	var hz: float = WorldLayout.sample_height(wx, wz + 6.0) - h
	var shade: float = clampf(1.0 + (-hx * 0.58 - hz * 0.52) * 0.14, 0.72, 1.24)

	var fd: float = WorldLayout.woodland_density(wx, wz)
	var rock_w: float = WorldLayout.rock_slope_factor(wx, wz)
	var trail_w: float = WorldLayout.dirt_path_factor(wx, wz)
	var rw: float = WorldLayout.road_factor(wx, wz)
	var paved: bool = WorldLayout.is_on_paved_road(wx, wz)
	var in_river: bool = WorldLayout.is_in_river(wx, wz, 0.0)
	var on_bridge: bool = WorldLayout.is_on_bridge(wx, wz)

	# Rich topographic palette: lush meadow -> deep pine forest -> rocky mountains -> sunlit peaks
	var col := Color(0.28, 0.36, 0.22)
	col = col.lerp(Color(0.14, 0.26, 0.14), clampf(fd * 0.90, 0.0, 0.90))
	col = col.lerp(Color(0.42, 0.40, 0.35), clampf(rock_w * 0.72, 0.0, 0.72))
	col = col.lerp(Color(0.56, 0.54, 0.50), clampf((h - 46.0) / 52.0, 0.0, 0.80))
	# Crisp subtle contour lines every 20 m elevation for readable mountain terrain
	var elev_band: float = fmod(maxf(0.0, h), 20.0)
	if h > 14.0 and (elev_band < 1.3 or elev_band > 18.7):
		col = col.lerp(Color(0.18, 0.20, 0.18), 0.26)
	if in_river:
		col = Color(0.16, 0.42, 0.56)
	if trail_w > 0.12 and (not in_river or on_bridge):
		col = col.lerp(Color(0.52, 0.43, 0.30), clampf(trail_w * 0.85, 0.0, 0.85))
	if rw > 0.08 and (not in_river or on_bridge):
		col = col.lerp(Color(0.68, 0.56, 0.38), clampf(rw * 0.96, 0.0, 0.96))
	if paved:
		col = Color(0.42, 0.43, 0.45)
	if on_bridge:
		col = Color(0.80, 0.74, 0.62)

	# Tint outer settlement yards subtly warm so towns jump out cleanly even from orbit
	for st_info in WorldLayout.OUTER_SETTLEMENTS:
		var sd: float = Vector2(wx, wz).distance_to(Vector2(float(st_info["x"]), float(st_info["z"])))
		var sr: float = float(st_info["radius"]) * 0.68
		if sd < sr:
			var sc := Color(0.44, 0.48, 0.52) if str(st_info["style"]) == "industrial" else Color(0.46, 0.41, 0.32)
			col = col.lerp(sc, (1.0 - sd / sr) * 0.45)

	col = Color(clampf(col.r * shade, 0.0, 1.0), clampf(col.g * shade, 0.0, 1.0), clampf(col.b * shade, 0.0, 1.0), 1.0)
	if not discovered:
		# Soft readable parchment-sage "uncharted topo" style (NEVER pitch-black void!)
		var lum: float = col.r * 0.30 + col.g * 0.55 + col.b * 0.15
		col = col.lerp(Color(lum * 0.90 + 0.11, lum * 0.94 + 0.12, lum * 0.88 + 0.11, 1.0), 0.42)
		col.a = 1.0
	if absf(absf(wx) - WorldLayout.PLAYABLE_HALF) < 4.0 or absf(absf(wz) - WorldLayout.PLAYABLE_HALF) < 4.0:
		col = Color(0.86, 0.62, 0.24, 1.0)
	return col

func _init_world_atlas() -> void:
	## Allocates ONE 512x512 RGBA8 world atlas covering the 8x8 (2,048 m x 2,048 m) grid.
	## Pre-bakes a fast coarse muted topographic relief (2x2 px cells = 65k samples) so traversable
	## terrain never renders as pitch-black void. reveal_sector() upgrades visited tiles to crisp 1:1.
	_atlas_img = Image.create(ATLAS_SIZE_PX, ATLAS_SIZE_PX, false, Image.FORMAT_RGBA8)
	var step_px: float = WorldLayout.TARGET_WORLD_SIZE / float(ATLAS_SIZE_PX) # 4.0 m/px
	var half_w: float = WorldLayout.TARGET_WORLD_SIZE * 0.5 # 1024 m
	for py in range(0, ATLAS_SIZE_PX, 2):
		var wz: float = -half_w + (float(py) + 1.0) * step_px
		for px in range(0, ATLAS_SIZE_PX, 2):
			var wx: float = -half_w + (float(px) + 1.0) * step_px
			var c: Color = _sample_outer_color(wx, wz, false)
			_atlas_img.set_pixel(px, py, c)
			_atlas_img.set_pixel(px + 1, py, c)
			_atlas_img.set_pixel(px, py + 1, c)
			_atlas_img.set_pixel(px + 1, py + 1, c)

	# Subtle dashed sector grid lines (256m grid)
	for gx in range(ATLAS_SIZE_PX):
		if gx % ATLAS_TILE_PX == 0:
			for gy in range(0, ATLAS_SIZE_PX, 3):
				var bc: Color = _atlas_img.get_pixel(gx, gy)
				_atlas_img.set_pixel(gx, gy, bc.lerp(Color(0.46, 0.52, 0.46, 1.0), 0.32))
	for gy in range(ATLAS_SIZE_PX):
		if gy % ATLAS_TILE_PX == 0:
			for gx in range(0, ATLAS_SIZE_PX, 3):
				var bc: Color = _atlas_img.get_pixel(gx, gy)
				_atlas_img.set_pixel(gx, gy, bc.lerp(Color(0.46, 0.52, 0.46, 1.0), 0.32))

	_revealed_sectors.clear()
	_revealed_sectors[WorldLayout.sector_id(Vector2i(0, 0))] = true
	revealed_sector_count = 1
	_atlas_tex = ImageTexture.create_from_image(_atlas_img)

func reveal_sector(coord: Vector2i) -> void:
	## Upgrades a 64x64 pixel tile for a newly loaded/visited sector to crisp full-contrast detail.
	if _atlas_img == null or _atlas_tex == null or not WorldLayout.is_valid_sector(coord):
		return
	var sid: String = WorldLayout.sector_id(coord)
	if _revealed_sectors.has(sid) or coord == Vector2i(0, 0):
		return
	var col_idx: int = coord.x - WorldLayout.SECTOR_GRID_MIN # 0..7
	var row_idx: int = coord.y - WorldLayout.SECTOR_GRID_MIN # 0..7
	var ox: int = col_idx * ATLAS_TILE_PX
	var oy: int = row_idx * ATLAS_TILE_PX
	var ctr: Vector2 = WorldLayout.sector_center(coord)
	var half: float = WorldLayout.SECTOR_HALF
	var step: float = WorldLayout.SECTOR_SIZE / float(ATLAS_TILE_PX) # 4.0 m/px

	for py in range(ATLAS_TILE_PX):
		var wz: float = ctr.y - half + (float(py) + 0.5) * step
		for px in range(ATLAS_TILE_PX):
			var wx: float = ctr.x - half + (float(px) + 0.5) * step
			_atlas_img.set_pixel(ox + px, oy + py, _sample_outer_color(wx, wz, true))

	_atlas_tex.update(_atlas_img)
	_revealed_sectors[sid] = true
	revealed_sector_count = _revealed_sectors.size()
	_redraw_all()

func _build_map_quad() -> void:
	if _map_rect != null:
		_map_rect.queue_free()
	var sh := Shader.new()
	sh.code = CIRCLE_MAP_SHADER
	_map_mat = ShaderMaterial.new()
	_map_mat.shader = sh
	_map_mat.set_shader_parameter("map_tex", _base_tex)
	_map_mat.set_shader_parameter("atlas_tex", _atlas_tex)

	_map_rect = ColorRect.new()
	_map_rect.color = Color.WHITE
	_map_rect.material = _map_mat
	_map_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_map_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_map_rect)
	# Ensure _draw() overlays sit above the shader quad via a dedicated child Control
	move_child(_map_rect, 0)

	var overlay := _MinimapOverlay.new()
	overlay.name = "MinimapOverlay"
	overlay.owner_map = self
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(overlay)

func _init_locations() -> void:
	_locations.clear()
	_locations.append({
		"id": "shelter",
		"name": "Shelter",
		"pos": Vector2(0.0, 0.0),
		"kind": "shelter",
		"discovered": true
	})
	_locations.append({
		"id": "campfire",
		"name": "Campfire",
		"pos": WorldLayout.CAMPFIRE_POS,
		"kind": "campfire",
		"discovered": true
	})
	_locations.append({
		"id": "town_center",
		"name": "Millbrook",
		"pos": WorldLayout.TOWN_CENTER,
		"kind": "town",
		"discovered": false
	})
	_locations.append({
		"id": "industrial_depot",
		"name": "Westgate Depot",
		"pos": WorldLayout.IND_CENTER,
		"kind": "industrial_hub",
		"discovered": false
	})
	_locations.append({
		"id": "oakridge_farms",
		"name": "Oakridge Farms",
		"pos": WorldLayout.FARM_CENTER,
		"kind": "farm_hub",
		"discovered": false
	})
	_locations.append({
		"id": "bridge_main",
		"name": "Main Bridge",
		"pos": Vector2(WorldLayout.BRIDGE_MAIN_X, WorldLayout.BRIDGE_MAIN_Z),
		"kind": "bridge",
		"discovered": false
	})
	_locations.append({
		"id": "bridge_ped",
		"name": "Ped Bridge",
		"pos": Vector2(WorldLayout.BRIDGE_PED_X, WorldLayout.BRIDGE_PED_Z),
		"kind": "bridge",
		"discovered": false
	})
	_locations.append({
		"id": "bridge_farm",
		"name": "Farm Bridge",
		"pos": Vector2(WorldLayout.BRIDGE_FARM_X, WorldLayout.BRIDGE_FARM_Z),
		"kind": "bridge",
		"discovered": false
	})
	for b in _buildings:
		_locations.append({
			"id": str(b["id"]),
			"name": str(b["name"]),
			"pos": Vector2(float(b["cx"]), float(b["cz"])),
			"kind": str(b["kind"]),
			"discovered": false
		})
	for st_info in WorldLayout.OUTER_SETTLEMENTS:
		var st_style: String = str(st_info["style"])
		var st_kind: String = "industrial_hub" if st_style == "industrial" else ("farm_hub" if st_style == "farm" else "town")
		_locations.append({
			"id": str(st_info["id"]),
			"name": str(st_info["name"]),
			"pos": Vector2(float(st_info["x"]), float(st_info["z"])),
			"kind": st_kind,
			"discovered": false
		})
	_recompute_discovery()

func get_zoom_radius_m() -> float:
	return ZOOM_RADII[clampi(zoom_idx, 0, ZOOM_RADII.size() - 1)]

func zoom_in() -> float:
	zoom_idx = maxi(0, zoom_idx - 1)
	_update_shader_params()
	_redraw_all()
	return get_zoom_radius_m()

func zoom_out() -> float:
	zoom_idx = mini(ZOOM_RADII.size() - 1, zoom_idx + 1)
	_update_shader_params()
	_redraw_all()
	return get_zoom_radius_m()

func toggle_orientation() -> bool:
	heading_up = not heading_up
	_update_shader_params()
	_redraw_all()
	return heading_up

func update_state(
	player_xz: Vector2,
	player_yaw: float,
	car_xz: Vector2,
	car_yaw: float,
	in_vehicle: bool,
	campfire_lit: bool
) -> void:
	_player_pos = player_xz
	_player_yaw = player_yaw
	_car_pos = car_xz
	_car_yaw = car_yaw
	_in_vehicle = in_vehicle
	_campfire_lit = campfire_lit
	_recompute_discovery()
	_update_shader_params()
	_redraw_all()

func _recompute_discovery() -> void:
	var focus: Vector2 = _car_pos if _in_vehicle else _player_pos
	var d_count: int = 0
	for loc in _locations:
		if not bool(loc["discovered"]):
			var lp: Vector2 = loc["pos"]
			var lk: String = str(loc["kind"])
			var rad: float = 28.0 if (lk == "town" or lk == "industrial_hub" or lk == "farm_hub") else DISCOVERY_RADIUS
			if focus.distance_to(lp) <= rad:
				loc["discovered"] = true
		if bool(loc["discovered"]):
			d_count += 1
	discovered_count = d_count
	marker_count = _locations.size() + 1 # +1 for dynamic vehicle marker

func _get_map_rotation() -> float:
	# Godot yaw=0 looks toward -Z (North = map up). Positive yaw turns CCW (left).
	# In heading-up mode, rotate world texture so player forward points UP (-Y on screen).
	if not heading_up:
		return 0.0
	return -_player_yaw

func _update_shader_params() -> void:
	if _map_mat == null:
		return
	var focus: Vector2 = _car_pos if _in_vehicle else _player_pos
	_map_mat.set_shader_parameter("center_world", focus)
	_map_mat.set_shader_parameter("radius_m", get_zoom_radius_m())
	_map_mat.set_shader_parameter("rot_rad", _get_map_rotation())

func _redraw_all() -> void:
	var ov := get_node_or_null("MinimapOverlay") as Control
	if ov != null:
		ov.queue_redraw()

func _world_to_map_px(world_xz: Vector2, center_px: Vector2, map_r_px: float) -> Dictionary:
	var focus: Vector2 = _car_pos if _in_vehicle else _player_pos
	var rel: Vector2 = world_xz - focus
	var rot: float = _get_map_rotation()
	# Inverse of shader sampling rotation so markers lock pixel-accurately onto terrain!
	var cs: float = cos(-rot)
	var sn: float = sin(-rot)
	var r_vec := Vector2(rel.x * cs - rel.y * sn, rel.x * sn + rel.y * cs)
	var px_per_m: float = map_r_px / get_zoom_radius_m()
	var offset: Vector2 = r_vec * px_per_m
	var max_edge: float = map_r_px - 7.0
	var clamped: bool = offset.length() > max_edge
	if clamped:
		offset = offset.normalized() * max_edge
	return {"pt": center_px + offset, "clamped": clamped, "raw_dist": offset.length()}

class _MinimapOverlay:
	extends Control
	var owner_map: Minimap

	func _draw() -> void:
		if owner_map == null or not owner_map.is_initialized:
			return
		var t0: int = Time.get_ticks_usec()
		var center := size * 0.5
		var map_r: float = minf(size.x, size.y) * 0.5 - 1.5
		var px_per_m: float = map_r / owner_map.get_zoom_radius_m()
		var rot: float = owner_map._get_map_rotation()

		# Subtle inner range ring (half radius)
		draw_arc(center, map_r * 0.5, 0.0, TAU, 36, Color(0.85, 0.88, 0.82, 0.14), 1.0, true)

		# Shelter footprint (10 m x 8 m at origin)
		_draw_building_rect(center, map_r, px_per_m, rot, Vector2(0.0, 0.0), Vector2(10.0, 8.0), Color(0.72, 0.68, 0.58, 0.90), true)

		# Actual town, industrial & farm building footprints from WorldLayout
		for b in owner_map._buildings:
			var bp := Vector2(float(b["cx"]), float(b["cz"]))
			var bs := Vector2(float(b["w"]), float(b["d"]))
			var bkind: String = str(b.get("kind", "town"))
			var is_ent: bool = bool(b.get("enterable", false))
			var col := Color(0.86, 0.58, 0.30, 0.92) if is_ent else Color(0.62, 0.65, 0.68, 0.85)
			if bkind == "industrial":
				col = Color(0.82, 0.68, 0.34, 0.94) if is_ent else Color(0.46, 0.56, 0.62, 0.90)
			elif bkind == "farm":
				col = Color(0.76, 0.30, 0.24, 0.94) if is_ent else Color(0.66, 0.44, 0.32, 0.88)
			_draw_building_rect(center, map_r, px_per_m, rot, bp, bs, col, is_ent)

		# Outer-sector settlement & rural building footprints (exact match with SectorManager!)
		for ob in owner_map._outer_buildings:
			var obp := Vector2(float(ob["x"]), float(ob["z"]))
			var focus_o: Vector2 = owner_map._car_pos if owner_map._in_vehicle else owner_map._player_pos
			if obp.distance_to(focus_o) > owner_map.get_zoom_radius_m() * 1.15:
				continue
			var obs := Vector2(float(ob["w"]), float(ob["d"]))
			var okind: String = str(ob.get("kind", "cottage"))
			var ocol := Color(0.84, 0.72, 0.50, 0.90)
			if okind == "warehouse":
				ocol = Color(0.50, 0.66, 0.74, 0.92)
			elif okind == "barn":
				ocol = Color(0.76, 0.34, 0.26, 0.92)
			elif okind == "ruin":
				ocol = Color(0.60, 0.54, 0.48, 0.85)
			elif okind == "watchtower":
				ocol = Color(0.96, 0.82, 0.36, 0.95)
			_draw_building_rect(center, map_r, px_per_m, rot, obp, obs, ocol, bool(ob.get("enterable", false)))

		# E4 bridge deck crisp outline bars for instant river-crossing navigation
		_draw_building_rect(center, map_r, px_per_m, rot, Vector2(WorldLayout.BRIDGE_MAIN_X, WorldLayout.BRIDGE_MAIN_Z), Vector2(WorldLayout.BRIDGE_MAIN_HALF_L * 2.0, WorldLayout.BRIDGE_MAIN_HALF_W * 1.9), Color(0.80, 0.78, 0.70, 0.92), true)
		_draw_building_rect(center, map_r, px_per_m, rot, Vector2(WorldLayout.BRIDGE_PED_X, WorldLayout.BRIDGE_PED_Z), Vector2(WorldLayout.BRIDGE_PED_HALF_L * 2.0, WorldLayout.BRIDGE_PED_HALF_W * 2.2), Color(0.76, 0.62, 0.42, 0.90), true)
		_draw_building_rect(center, map_r, px_per_m, rot, Vector2(WorldLayout.BRIDGE_FARM_X, WorldLayout.BRIDGE_FARM_Z), Vector2(WorldLayout.BRIDGE_FARM_HALF_L * 2.0, WorldLayout.BRIDGE_FARM_HALF_W * 1.9), Color(0.74, 0.60, 0.40, 0.92), true)

		# Subtle clipped district boundary outlines & compact uppercase labels
		var dfont: Font = ThemeDB.fallback_font
		var districts: Array = [
			{"label": "MILLBROOK", "ctr": WorldLayout.TOWN_CENTER, "sz": Vector2(82.0, 56.0), "col": Color(0.96, 0.82, 0.40, 0.56)},
			{"label": "WESTGATE",  "ctr": WorldLayout.IND_CENTER,  "sz": Vector2(68.0, 48.0), "col": Color(0.56, 0.78, 0.92, 0.58)},
			{"label": "OAKRIDGE",  "ctr": WorldLayout.FARM_CENTER, "sz": Vector2(72.0, 62.0), "col": Color(0.82, 0.64, 0.36, 0.58)}
		]
		for st_info in WorldLayout.OUTER_SETTLEMENTS:
			var sc := Color(0.56, 0.78, 0.92, 0.58) if str(st_info["style"]) == "industrial" else Color(0.96, 0.82, 0.44, 0.52)
			var sr: float = float(st_info["radius"]) * 1.35
			districts.append({"label": str(st_info["name"]).to_upper().split(" ")[0], "ctr": Vector2(float(st_info["x"]), float(st_info["z"])), "sz": Vector2(sr, sr), "col": sc})
		for dst in districts:
			_draw_zone_outline(center, map_r, px_per_m, rot, dst["ctr"] as Vector2, dst["sz"] as Vector2, dst["col"] as Color)
			if dfont != null:
				var di: Dictionary = owner_map._world_to_map_px(dst["ctr"] as Vector2, center, map_r)
				if not bool(di["clamped"]):
					var dlbl: String = str(dst["label"])
					var dpt: Vector2 = di["pt"]
					var dtw: float = dfont.get_string_size(dlbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 7).x
					draw_string(dfont, Vector2(dpt.x - dtw * 0.5, dpt.y - 6.0), dlbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 7, Color(0.96, 0.94, 0.88, 0.86))

		# Discovery rings / POI dots
		for loc in owner_map._locations:
			var kind: String = str(loc["kind"])
			var info: Dictionary = owner_map._world_to_map_px(loc["pos"], center, map_r)
			var pt: Vector2 = info["pt"]
			var clamped: bool = bool(info["clamped"])
			var disc: bool = bool(loc["discovered"])
			if kind == "campfire":
				var pulse: float = 0.85 + 0.25 * sin(float(Time.get_ticks_msec()) * 0.008)
				var fc := Color(1.0, 0.62, 0.16, 0.96) if owner_map._campfire_lit else Color(0.85, 0.42, 0.24, 0.72)
				if owner_map._campfire_lit and not clamped:
					draw_circle(pt, 5.4 * pulse, Color(1.0, 0.52, 0.12, 0.28))
				draw_circle(pt, 3.6 if not clamped else 2.8, fc)
			elif kind == "town":
				draw_arc(pt, 5.2 if not clamped else 3.8, 0.0, TAU, 16, Color(0.96, 0.82, 0.40, 0.90 if disc else 0.58), 1.4, true)
			elif kind == "industrial_hub":
				draw_arc(pt, 5.2 if not clamped else 3.8, 0.0, TAU, 16, Color(0.56, 0.78, 0.92, 0.92 if disc else 0.62), 1.4, true)
			elif kind == "farm_hub":
				draw_arc(pt, 5.2 if not clamped else 3.8, 0.0, TAU, 16, Color(0.82, 0.64, 0.36, 0.92 if disc else 0.62), 1.4, true)
			elif kind == "bridge" and not clamped:
				draw_circle(pt, 2.2, Color(0.92, 0.90, 0.80, 0.88 if disc else 0.65))
			elif kind == "shelter":
				draw_circle(pt, 2.8, Color(0.94, 0.90, 0.76, 0.92))
			elif not clamped and disc:
				draw_circle(pt, 2.2, Color(0.95, 0.80, 0.45, 0.75))

		# Drivable Vehicle Marker (always visible even at edge so player never loses car!)
		var car_info: Dictionary = owner_map._world_to_map_px(owner_map._car_pos, center, map_r)
		var cpt: Vector2 = car_info["pt"]
		var c_clamped: bool = bool(car_info["clamped"])
		var car_col := Color(0.32, 0.88, 0.96, 1.0) if not c_clamped else Color(0.32, 0.88, 0.96, 0.88)
		var c_dir_ang: float = -owner_map._car_yaw - rot
		var c_fwd := Vector2(-sin(-c_dir_ang), -cos(-c_dir_ang))
		var c_right := Vector2(c_fwd.y, -c_fwd.x)
		if owner_map._in_vehicle and not c_clamped:
			var cone := PackedVector2Array([
				cpt + c_fwd * 4.0,
				cpt + c_fwd * 15.0 + c_right * 5.8,
				cpt + c_fwd * 15.0 - c_right * 5.8
			])
			draw_colored_polygon(cone, Color(1.0, 0.92, 0.68, 0.16))
		var car_poly := PackedVector2Array([
			cpt + c_fwd * 5.4,
			cpt + c_right * 3.5 - c_fwd * 2.5,
			cpt - c_right * 3.5 - c_fwd * 2.5
		])
		draw_circle(cpt, 5.2, Color(0.04, 0.10, 0.14, 0.88))
		draw_colored_polygon(car_poly, car_col)

		# Player directional arrow at center (points straight UP in Heading-Up mode!)
		var p_ang: float = 0.0 if owner_map.heading_up else -owner_map._player_yaw
		var fwd := Vector2(sin(p_ang), -cos(p_ang))
		var right := Vector2(-fwd.y, fwd.x)
		var arrow := PackedVector2Array([
			center + fwd * 7.2,
			center + right * 4.8 - fwd * 4.8,
			center - fwd * 2.2,
			center - right * 4.8 - fwd * 4.8
		])
		draw_colored_polygon(arrow, Color(0.98, 0.96, 0.90, 1.0))
		draw_polyline(PackedVector2Array([arrow[0], arrow[1], arrow[2], arrow[3], arrow[0]]), Color(0.06, 0.08, 0.10, 0.92), 1.3, true)

		# Sleek dark-translucent circular bezel & muted amber cardinal ticks
		draw_arc(center, map_r, 0.0, TAU, 48, Color(0.84, 0.62, 0.24, 0.68), 2.0, true)
		draw_arc(center, map_r - 2.0, 0.0, TAU, 48, Color(0.05, 0.07, 0.09, 0.82), 1.4, true)
		for k in range(4):
			var ta: float = float(k) * PI * 0.5 - rot - PI * 0.5
			var p_in: Vector2 = center + Vector2(cos(ta), sin(ta)) * (map_r - 5.5)
			var p_out: Vector2 = center + Vector2(cos(ta), sin(ta)) * (map_r - 1.0)
			draw_line(p_in, p_out, Color(0.92, 0.78, 0.44, 0.78) if k == 0 else Color(0.74, 0.76, 0.72, 0.36), 1.6 if k == 0 else 1.0, true)

		# North "N" badge riding on the rotating bezel
		var n_ang: float = -PI * 0.5 - rot
		var n_pt: Vector2 = center + Vector2(cos(n_ang), sin(n_ang)) * (map_r - 11.5)
		draw_circle(n_pt, 7.2, Color(0.05, 0.07, 0.09, 0.90))
		draw_arc(n_pt, 7.2, 0.0, TAU, 16, Color(0.88, 0.34, 0.28, 0.84), 1.2, true)
		var font: Font = ThemeDB.fallback_font
		if font != null:
			draw_string(font, n_pt + Vector2(-4.0, 4.0), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(1.0, 0.88, 0.76, 1.0))
			# Compact zoom radius & active sector readout inside bottom rim
			var focus_s: Vector2 = owner_map._car_pos if owner_map._in_vehicle else owner_map._player_pos
			var sec: Vector2i = WorldLayout.world_to_sector(focus_s.x, focus_s.y)
			var ztxt: String = "%dm · %d,%d" % [int(round(owner_map.get_zoom_radius_m())), sec.x, sec.y]
			draw_string(font, Vector2(center.x - 28.0, size.y - 8.0), ztxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(0.88, 0.90, 0.84, 0.88))

		owner_map.last_draw_usec = Time.get_ticks_usec() - t0

	func _draw_building_rect(
		center: Vector2,
		map_r: float,
		px_per_m: float,
		rot: float,
		b_pos: Vector2,
		b_size: Vector2,
		col: Color,
		outline: bool
	) -> void:
		var focus: Vector2 = owner_map._car_pos if owner_map._in_vehicle else owner_map._player_pos
		var hw: float = b_size.x * 0.5
		var hd: float = b_size.y * 0.5
		var cs: float = cos(-rot)
		var sn: float = sin(-rot)
		var corners_w: Array[Vector2] = [
			b_pos + Vector2(-hw, -hd),
			b_pos + Vector2( hw, -hd),
			b_pos + Vector2( hw,  hd),
			b_pos + Vector2(-hw,  hd)
		]
		var poly := PackedVector2Array()
		var any_in: bool = false
		for cw in corners_w:
			var rel: Vector2 = cw - focus
			var rv := Vector2(rel.x * cs - rel.y * sn, rel.x * sn + rel.y * cs) * px_per_m
			if rv.length() <= map_r - 2.0:
				any_in = true
			poly.append(center + rv)
		if not any_in:
			return
		# Clamp corners softly so buildings near rim never spill outside bezel
		for i in range(poly.size()):
			var d: Vector2 = poly[i] - center
			if d.length() > map_r - 2.0:
				poly[i] = center + d.normalized() * (map_r - 2.0)
		draw_colored_polygon(poly, col)
		if outline:
			draw_polyline(PackedVector2Array([poly[0], poly[1], poly[2], poly[3], poly[0]]), Color(0.08, 0.09, 0.10, 0.90), 1.0, true)

	func _draw_zone_outline(
		center: Vector2,
		map_r: float,
		px_per_m: float,
		rot: float,
		z_pos: Vector2,
		z_size: Vector2,
		col: Color
	) -> void:
		var focus: Vector2 = owner_map._car_pos if owner_map._in_vehicle else owner_map._player_pos
		var hw: float = z_size.x * 0.5
		var hd: float = z_size.y * 0.5
		var cs: float = cos(-rot)
		var sn: float = sin(-rot)
		var corners_w: Array[Vector2] = [
			z_pos + Vector2(-hw, -hd),
			z_pos + Vector2( hw, -hd),
			z_pos + Vector2( hw,  hd),
			z_pos + Vector2(-hw,  hd)
		]
		var poly := PackedVector2Array()
		var any_in: bool = false
		for cw in corners_w:
			var rel: Vector2 = cw - focus
			var rv := Vector2(rel.x * cs - rel.y * sn, rel.x * sn + rel.y * cs) * px_per_m
			if rv.length() <= map_r - 2.0:
				any_in = true
			poly.append(center + rv)
		if not any_in:
			return
		for i in range(poly.size()):
			var d: Vector2 = poly[i] - center
			if d.length() > map_r - 2.0:
				poly[i] = center + d.normalized() * (map_r - 2.0)
		draw_polyline(PackedVector2Array([poly[0], poly[1], poly[2], poly[3], poly[0]]), col, 1.2, true)

