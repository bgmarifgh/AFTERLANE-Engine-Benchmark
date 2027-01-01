class_name VehicleModelLoader
extends RefCounted

## AFTERLANE Phase 7 — GLB/GLTF/TSCN Vehicle Visual Model Pipeline
## Loads real external 3D vehicle models (.glb, .gltf, .tscn) via ResourceLoader or
## Godot 4.4 GLTFDocument, validates mesh structure, binds semantic automotive parts
## (body, glass, wheels, steering wheel, lights, plates, interior, mirrors, grille,
## rims, tires, hood pivot, accessories), drives wheel/suspension/steering animation,
## and applies mobile-safe visibility_range_end LOD levels for Adreno 612 / gl_compatibility.
##
## NOTE: Does NOT invent fake model paths or generate placeholder cars. When a
## VehicleDefinition leaves visual_model_path empty, callers keep its verified
## procedural visual hierarchy (e.g. charger_rt_classic).

class ModelRig extends RefCounted:
	var root: Node3D = null
	var source_path: String = ""
	var is_external_asset: bool = false
	var body_meshes: Array[MeshInstance3D] = []
	var glass_meshes: Array[MeshInstance3D] = []
	var headlight_meshes: Array[MeshInstance3D] = []
	var taillight_meshes: Array[MeshInstance3D] = []
	var reverse_meshes: Array[MeshInstance3D] = []
	var indicator_left_meshes: Array[MeshInstance3D] = []
	var indicator_right_meshes: Array[MeshInstance3D] = []
	var plate_meshes: Array[MeshInstance3D] = []
	var interior_meshes: Array[MeshInstance3D] = []
	var mirror_meshes: Array[MeshInstance3D] = []
	var grille_meshes: Array[MeshInstance3D] = []
	var rim_meshes: Array[MeshInstance3D] = []
	var tire_meshes: Array[MeshInstance3D] = []
	var accessory_nodes: Dictionary = {} # accessory_id -> Array[Node3D]
	var wheel_pivots: Array[Node3D] = [null, null, null, null] # FL, FR, RL, RR
	var wheel_spin_nodes: Array[Node3D] = [null, null, null, null] # FL, FR, RL, RR
	var wheel_base_y: Array[float] = [0.0, 0.0, 0.0, 0.0]
	var steering_wheel: Node3D = null
	var steering_wheel_base_rot: Vector3 = Vector3.ZERO
	var hood_pivot: Node3D = null
	var mesh_count: int = 0
	var tri_count: int = 0
	var unique_material_count: int = 0
	var bounds_size: Vector3 = Vector3.ZERO
	var warnings: Array[String] = []
	var errors: Array[String] = []

	func is_valid() -> bool:
		return root != null and errors.is_empty() and mesh_count > 0

	func get_wheel_bound_count() -> int:
		var count: int = 0
		for w in wheel_pivots:
			if w != null:
				count += 1
		return count

	func get_summary_dict() -> Dictionary:
		return {
			"source_path": source_path,
			"is_external_asset": is_external_asset,
			"mesh_count": mesh_count,
			"tri_count": tri_count,
			"material_count": unique_material_count,
			"body_meshes": body_meshes.size(),
			"glass_meshes": glass_meshes.size(),
			"wheel_bound_count": get_wheel_bound_count(),
			"has_steering_wheel": steering_wheel != null,
			"has_hood_pivot": hood_pivot != null,
			"headlight_meshes": headlight_meshes.size(),
			"taillight_meshes": taillight_meshes.size(),
			"plate_meshes": plate_meshes.size(),
			"interior_meshes": interior_meshes.size(),
			"rim_meshes": rim_meshes.size(),
			"tire_meshes": tire_meshes.size(),
			"bounds_m": bounds_size,
			"warnings": warnings,
			"errors": errors
		}

static func load_model_for_definition(defn: VehicleDefinition) -> ModelRig:
	var rig := ModelRig.new()
	if defn == null:
		rig.errors.append("VehicleDefinition is null.")
		return rig
	var clean_path: String = defn.visual_model_path.strip_edges()
	if clean_path.is_empty():
		rig.warnings.append("No external visual_model_path configured; using procedural/script vehicle visuals.")
		return rig
	rig = load_external_model(clean_path, defn.model_scale, defn.model_yaw_offset_deg, defn.model_y_offset_m)
	return rig

static func load_external_model(
	path: String,
	scale_factor: float = 1.0,
	yaw_offset_deg: float = 0.0,
	y_offset_m: float = 0.0
) -> ModelRig:
	var rig := ModelRig.new()
	rig.source_path = path.strip_edges()
	rig.is_external_asset = true

	if rig.source_path.is_empty():
		rig.errors.append("Model path is empty.")
		return rig

	var ext: String = rig.source_path.get_extension().to_lower()
	if ext != "glb" and ext != "gltf" and ext != "tscn":
		rig.errors.append("Unsupported vehicle model extension '.%s' (expected .glb, .gltf, or .tscn)." % ext)
		return rig

	if not ResourceLoader.exists(rig.source_path) and not FileAccess.file_exists(rig.source_path):
		rig.errors.append("Vehicle model file not found: %s" % rig.source_path)
		return rig

	var loaded_root: Node3D = null
	if ResourceLoader.exists(rig.source_path):
		var res: Resource = ResourceLoader.load(rig.source_path)
		if res is PackedScene:
			var inst: Node = (res as PackedScene).instantiate()
			if inst is Node3D:
				loaded_root = inst as Node3D
			elif inst != null:
				inst.free()
				rig.errors.append("Loaded PackedScene root is not Node3D: %s" % rig.source_path)
				return rig

	# Runtime GLTFDocument fallback for unimported .glb/.gltf files on disk
	if loaded_root == null and (ext == "glb" or ext == "gltf"):
		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		var abs_path: String = ProjectSettings.globalize_path(rig.source_path) if (rig.source_path.begins_with("res://") or rig.source_path.begins_with("user://")) else rig.source_path
		var err: int = doc.append_from_file(abs_path, state)
		if err != OK:
			rig.errors.append("GLTFDocument.append_from_file failed (err=%d) for: %s" % [err, rig.source_path])
			return rig
		var gen: Node = doc.generate_scene(state)
		if gen is Node3D:
			loaded_root = gen as Node3D
		elif gen != null:
			gen.free()
			rig.errors.append("GLTF generated root is not Node3D: %s" % rig.source_path)
			return rig

	if loaded_root == null:
		rig.errors.append("Failed to instantiate vehicle model: %s" % rig.source_path)
		return rig

	var safe_scale: float = maxf(scale_factor, 0.01)
	loaded_root.scale = Vector3.ONE * safe_scale
	loaded_root.rotation_degrees.y = yaw_offset_deg
	loaded_root.position.y = y_offset_m
	loaded_root.name = "ExternalVehicleModel"

	rig.root = loaded_root
	bind_hierarchy(rig, loaded_root)
	apply_mobile_lod(rig)
	return rig

static func bind_hierarchy(rig: ModelRig, root: Node3D) -> void:
	if rig == null or root == null:
		return
	var unique_mats: Dictionary = {}
	var has_aabb: bool = false
	var combined := AABB()
	var root_inv: Transform3D = root.transform.affine_inverse()
	_walk_and_bind(rig, root, Transform3D.IDENTITY, root_inv, unique_mats, has_aabb, combined)
	rig.unique_material_count = unique_mats.size()

	# If pivot and spin nodes were not separated in the GLB, allow the wheel pivot to spin directly
	for i in range(4):
		if rig.wheel_pivots[i] != null:
			rig.wheel_base_y[i] = rig.wheel_pivots[i].position.y
			if rig.wheel_spin_nodes[i] == null:
				rig.wheel_spin_nodes[i] = rig.wheel_pivots[i]

	if rig.get_wheel_bound_count() < 4:
		rig.warnings.append("Detected %d/4 named wheel nodes (expected Wheel_FL, Wheel_FR, Wheel_RL, Wheel_RR)." % rig.get_wheel_bound_count())
	if rig.body_meshes.is_empty():
		rig.warnings.append("No dedicated body/chassis mesh names detected; paint tinting may be limited.")
	if rig.steering_wheel == null:
		rig.warnings.append("No SteeringWheel node detected.")
	else:
		rig.steering_wheel_base_rot = rig.steering_wheel.rotation

static func _walk_and_bind(
	rig: ModelRig,
	node: Node,
	parent_xf: Transform3D,
	_root_inv: Transform3D,
	unique_mats: Dictionary,
	has_aabb: bool,
	combined: AABB
) -> Dictionary:
	var cur_xf: Transform3D = parent_xf
	if node is Node3D:
		cur_xf = parent_xf * (node as Node3D).transform

	var nlow: String = str(node.name).to_lower()

	if node is Node3D:
		var n3 := node as Node3D
		# Semantic wheel slot binding (FL=0, FR=1, RL=2, RR=3)
		var slot: int = _detect_wheel_slot(nlow)
		if slot >= 0:
			if nlow.contains("spin") or nlow.contains("roll"):
				rig.wheel_spin_nodes[slot] = n3
			elif rig.wheel_pivots[slot] == null:
				rig.wheel_pivots[slot] = n3
		elif nlow.contains("steering") and nlow.contains("wheel") and rig.steering_wheel == null:
			rig.steering_wheel = n3
		elif nlow.contains("hood") and (nlow.contains("pivot") or nlow.contains("hinge")) and rig.hood_pivot == null:
			rig.hood_pivot = n3

		# Accessory toggles
		for acc_key in ["rear_louvers", "louver", "hood_pins", "hood_pin", "front_splitter", "splitter", "spoiler", "wing", "racing_stripes", "stripe"]:
			if nlow.contains(acc_key):
				var norm_key: String = _normalize_accessory_key(acc_key)
				if not rig.accessory_nodes.has(norm_key):
					rig.accessory_nodes[norm_key] = []
				(rig.accessory_nodes[norm_key] as Array).append(n3)
				break

	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			rig.mesh_count += 1
			rig.tri_count += count_mesh_triangles(mi.mesh)
			_collect_unique_materials(mi, unique_mats)

			if nlow.contains("glass") or nlow.contains("window") or nlow.contains("windshield") or nlow.contains("backlight"):
				rig.glass_meshes.append(mi)
			elif nlow.contains("headlight") or nlow.contains("headlamp") or nlow.contains("hl_"):
				rig.headlight_meshes.append(mi)
			elif nlow.contains("taillight") or nlow.contains("taillamp") or nlow.contains("brake") or nlow.contains("tl_"):
				rig.taillight_meshes.append(mi)
			elif nlow.contains("reverse") or nlow.contains("rev_lamp"):
				rig.reverse_meshes.append(mi)
			elif (nlow.contains("ind") or nlow.contains("turn") or nlow.contains("blinker")) and (nlow.contains("_l") or nlow.contains("left")):
				rig.indicator_left_meshes.append(mi)
			elif (nlow.contains("ind") or nlow.contains("turn") or nlow.contains("blinker")) and (nlow.contains("_r") or nlow.contains("right")):
				rig.indicator_right_meshes.append(mi)
			elif nlow.contains("plate") or nlow.contains("license"):
				rig.plate_meshes.append(mi)
			elif nlow.contains("interior") or nlow.contains("cabin") or nlow.contains("dash") or nlow.contains("seat") or nlow.contains("console"):
				rig.interior_meshes.append(mi)
			elif nlow.contains("mirror"):
				rig.mirror_meshes.append(mi)
			elif nlow.contains("grille") or nlow.contains("grill"):
				rig.grille_meshes.append(mi)
			elif nlow.contains("rim") or nlow.contains("spoke") or nlow.contains("hub"):
				rig.rim_meshes.append(mi)
			elif nlow.contains("tire") or nlow.contains("tyre"):
				rig.tire_meshes.append(mi)
			elif nlow.contains("body") or nlow.contains("chassis") or nlow.contains("shell") or nlow.contains("hood") or nlow.contains("door") or nlow.contains("fender") or nlow.contains("roof") or nlow.contains("trunk"):
				rig.body_meshes.append(mi)

			var taabb: AABB = _transform_aabb(mi.mesh.get_aabb(), cur_xf)
			if not has_aabb:
				combined = taabb
				has_aabb = true
			else:
				combined = combined.merge(taabb)
			rig.bounds_size = combined.size

	for child in node.get_children():
		var res: Dictionary = _walk_and_bind(rig, child, cur_xf, _root_inv, unique_mats, has_aabb, combined)
		has_aabb = bool(res["has_aabb"])
		combined = res["combined"] as AABB

	return {"has_aabb": has_aabb, "combined": combined}

static func _detect_wheel_slot(nlow: String) -> int:
	if nlow.contains("steering"):
		return -1
	var is_w: bool = nlow.contains("wheel") or nlow.contains("whl")
	if not is_w:
		return -1
	if nlow.contains("fl") or nlow.contains("front_l") or nlow.contains("frontleft"):
		return 0
	if nlow.contains("fr") or nlow.contains("front_r") or nlow.contains("frontright"):
		return 1
	if nlow.contains("rl") or nlow.contains("rear_l") or nlow.contains("rearleft"):
		return 2
	if nlow.contains("rr") or nlow.contains("rear_r") or nlow.contains("rearright"):
		return 3
	return -1

static func _normalize_accessory_key(raw: String) -> String:
	match raw:
		"louver", "rear_louvers": return "rear_louvers"
		"hood_pin", "hood_pins": return "hood_pins"
		"splitter", "front_splitter": return "front_splitter"
		"wing", "spoiler": return "spoiler"
		"stripe", "racing_stripes": return "racing_stripes"
		_: return raw

static func apply_wheel_state(rig: ModelRig, steer_rad: float, spin_rad: float, susp_offsets: Array[float]) -> void:
	if rig == null:
		return
	for i in range(4):
		var pivot: Node3D = rig.wheel_pivots[i]
		var spin: Node3D = rig.wheel_spin_nodes[i]
		if pivot != null:
			var sy: float = susp_offsets[i] if i < susp_offsets.size() else 0.0
			pivot.position.y = rig.wheel_base_y[i] + sy
			pivot.rotation.y = steer_rad if i < 2 else 0.0
		if spin != null:
			spin.rotation.x = -spin_rad

static func apply_steering_wheel(rig: ModelRig, steer_rad: float, lock_ratio: float = 4.2) -> void:
	if rig == null or rig.steering_wheel == null:
		return
	rig.steering_wheel.rotation = rig.steering_wheel_base_rot + Vector3(0.0, 0.0, steer_rad * lock_ratio)

static func apply_mobile_lod(rig: ModelRig, interior_dist_m: float = 32.0, detail_dist_m: float = 44.0) -> void:
	if rig == null:
		return
	for mi in rig.interior_meshes:
		mi.visibility_range_end = interior_dist_m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for mi in rig.plate_meshes:
		mi.visibility_range_end = detail_dist_m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for mi in rig.mirror_meshes:
		mi.visibility_range_end = detail_dist_m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for mi in rig.glass_meshes:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for mi in rig.headlight_meshes:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for mi in rig.taillight_meshes:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for mi in rig.reverse_meshes:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for mi in rig.indicator_left_meshes:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for mi in rig.indicator_right_meshes:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for mi in rig.rim_meshes:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for mi in rig.tire_meshes:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

static func _collect_unique_materials(mi: MeshInstance3D, out: Dictionary) -> void:
	if mi.material_override != null:
		out[mi.material_override] = true
		return
	if mi.mesh is ArrayMesh:
		var am := mi.mesh as ArrayMesh
		for s in range(am.get_surface_count()):
			var sm: Material = mi.get_surface_override_material(s)
			if sm == null:
				sm = am.surface_get_material(s)
			if sm != null:
				out[sm] = true
	elif mi.mesh is PrimitiveMesh:
		var pm := mi.mesh as PrimitiveMesh
		if pm.material != null:
			out[pm.material] = true

static func count_mesh_triangles(mesh: Mesh) -> int:
	var tris: int = 0
	if mesh is ArrayMesh:
		var am := mesh as ArrayMesh
		for s in range(am.get_surface_count()):
			var arr: Array = am.surface_get_arrays(s)
			if arr.size() <= Mesh.ARRAY_VERTEX:
				continue
			var verts = arr[Mesh.ARRAY_VERTEX]
			if arr.size() > Mesh.ARRAY_INDEX and arr[Mesh.ARRAY_INDEX] is PackedInt32Array and (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() > 0:
				tris += (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
			elif verts is PackedVector3Array:
				tris += (verts as PackedVector3Array).size() / 3
	else:
		var faces: PackedVector3Array = mesh.get_faces()
		tris += faces.size() / 3
	return tris

static func _transform_aabb(aabb: AABB, xf: Transform3D) -> AABB:
	var p: Vector3 = aabb.position
	var s: Vector3 = aabb.size
	var corners: Array[Vector3] = [
		p,
		p + Vector3(s.x, 0.0, 0.0),
		p + Vector3(0.0, s.y, 0.0),
		p + Vector3(0.0, 0.0, s.z),
		p + Vector3(s.x, s.y, 0.0),
		p + Vector3(s.x, 0.0, s.z),
		p + Vector3(0.0, s.y, s.z),
		p + s
	]
	var out := AABB(xf * corners[0], Vector3.ZERO)
	for i in range(1, corners.size()):
		out = out.expand(xf * corners[i])
	return out
