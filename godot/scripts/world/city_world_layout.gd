class_name CityWorldLayout
extends WorldLayout

## AFTERLANE Phase 2 — City Collision Adapter for Unmodified DrivableCar
## Subclasses WorldLayout so DrivableCar receives ONLY real modern city building AABBs,
## bridge guardrails, roundabout island, and roadside prop colliders (ZERO legacy ghost walls).

var road_network: CityRoadNetwork
var city_streamer: CitySectorStreamer
var last_collision_hit: bool = false

func configure(net: CityRoadNetwork, streamer: CitySectorStreamer) -> void:
	road_network = net
	city_streamer = streamer

func is_point_blocked(pos: Vector2, radius: float = 0.45, extra_colliders: Array = []) -> bool:
	if city_streamer != null:
		var ref_y: float = road_network.get_reference_elevation() if road_network != null else 0.0
		var boxes: Array[Dictionary] = city_streamer.get_nearby_aabb_colliders(pos.x, pos.y, radius + 24.0)
		for box in boxes:
			if not _box_overlaps_elevation(box, ref_y):
				continue
			var cx: float = float(box["cx"])
			var cz: float = float(box["cz"])
			var hx: float = float(box["hx"])
			var hz: float = float(box["hz"])
			var clx: float = clampf(pos.x, cx - hx, cx + hx)
			var clz: float = clampf(pos.y, cz - hz, cz + hz)
			if pos.distance_squared_to(Vector2(clx, clz)) < radius * radius:
				return true
		var circles: Array[Dictionary] = city_streamer.get_nearby_circle_colliders(pos.x, pos.y, radius + 8.0)
		for item in circles:
			if not _box_overlaps_elevation(item, ref_y):
				continue
			var min_d: float = radius + float(item["r"])
			if pos.distance_squared_to(Vector2(float(item["x"]), float(item["z"]))) < min_d * min_d:
				return true
	for item in extra_colliders:
		if item is Dictionary and item.has("x") and item.has("z") and item.has("r"):
			var min_d2: float = radius + float(item["r"])
			if pos.distance_squared_to(Vector2(float(item["x"]), float(item["z"]))) < min_d2 * min_d2:
				return true
	return false

func resolve_vehicle_collision(pos: Vector2, yaw: float, vel_xz: Vector2, extra_colliders: Array = []) -> Dictionary:
	var p: Vector2 = pos
	var v: Vector2 = vel_xz
	var hit: bool = false

	# Full 2,048 m x 2,048 m world outer rim (well beyond Hwy 100 perimeter at 48..1968 m,
	# framed by natural forested mountain ridges — zero invisible walls across city roads).
	var min_b: float = CityRoadNetwork.ACTIVE_MIN_X + 10.0
	var max_b: float = CityRoadNetwork.ACTIVE_MAX_X - 10.0
	var min_bz: float = CityRoadNetwork.ACTIVE_MIN_Z + 10.0
	var max_bz: float = CityRoadNetwork.ACTIVE_MAX_Z - 10.0
	if p.x < min_b:
		p.x = min_b; v.x = maxf(v.x, 0.0) * 0.5; hit = true
	elif p.x > max_b:
		p.x = max_b; v.x = minf(v.x, 0.0) * 0.5; hit = true
	if p.y < min_bz:
		p.y = min_bz; v.y = maxf(v.y, 0.0) * 0.5; hit = true
	elif p.y > max_bz:
		p.y = max_bz; v.y = minf(v.y, 0.0) * 0.5; hit = true

	var fwd := Vector2(-sin(yaw), -cos(yaw))
	var probes: Array[float] = [-1.42, 0.0, 1.42]
	var probe_r: float = 0.94

	var ref_y: float = road_network.get_reference_elevation() if road_network != null else 0.0
	var boxes: Array[Dictionary] = city_streamer.get_nearby_aabb_colliders(p.x, p.y, 26.0) if city_streamer != null else []
	var circles: Array[Dictionary] = city_streamer.get_nearby_circle_colliders(p.x, p.y, 12.0) if city_streamer != null else []

	for _iter in range(2):
		for off in probes:
			var pt: Vector2 = p + fwd * off
			# Solid city building AABBs & elevation-scoped bridge/tunnel guardrails
			for box in boxes:
				if not _box_overlaps_elevation(box, ref_y):
					continue
				var cx: float = float(box["cx"])
				var cz: float = float(box["cz"])
				var hx: float = float(box["hx"])
				var hz: float = float(box["hz"])
				var clx: float = clampf(pt.x, cx - hx, cx + hx)
				var clz: float = clampf(pt.y, cz - hz, cz + hz)
				var dx: float = pt.x - clx
				var dz: float = pt.y - clz
				var d2: float = dx * dx + dz * dz
				if d2 < probe_r * probe_r:
					var n := Vector2.ZERO
					var push: float = 0.0
					if d2 < 0.000001:
						var px_pen: float = hx - absf(pt.x - cx)
						var pz_pen: float = hz - absf(pt.y - cz)
						if px_pen < pz_pen:
							n = Vector2(1.0 if pt.x >= cx else -1.0, 0.0)
							push = probe_r + px_pen
						else:
							n = Vector2(0.0, 1.0 if pt.y >= cz else -1.0)
							push = probe_r + pz_pen
					else:
						var d: float = sqrt(d2)
						n = Vector2(dx / d, dz / d)
						push = probe_r - d
					p += n * push
					var vn: float = v.dot(n)
					if vn < 0.0:
						v -= n * (vn * 1.24)
						v *= 0.85
					hit = true

			# Roundabout center island, fountains, streetlights, trunks, boulders (elevation-scoped)
			for item in circles:
				if not _box_overlaps_elevation(item, ref_y):
					continue
				var ir: float = float(item["r"])
				var min_d: float = probe_r + ir
				var ox: float = pt.x - float(item["x"])
				var oz: float = pt.y - float(item["z"])
				var d2: float = ox * ox + oz * oz
				if d2 < min_d * min_d and d2 > 0.000001:
					var d: float = sqrt(d2)
					var n := Vector2(ox / d, oz / d)
					p += n * (min_d - d)
					var vn: float = v.dot(n)
					if vn < 0.0:
						v -= n * (vn * 1.22)
						v *= 0.84
					hit = true

			for item in extra_colliders:
				if not (item is Dictionary) or not item.has("x"):
					continue
				var min_d2: float = probe_r + float(item["r"])
				var ox2: float = pt.x - float(item["x"])
				var oz2: float = pt.y - float(item["z"])
				var dd: float = ox2 * ox2 + oz2 * oz2
				if dd < min_d2 * min_d2 and dd > 0.000001:
					var d3: float = sqrt(dd)
					var n2 := Vector2(ox2 / d3, oz2 / d3)
					p += n2 * (min_d2 - d3)
					var vn2: float = v.dot(n2)
					if vn2 < 0.0:
						v -= n2 * (vn2 * 1.22)
						v *= 0.84
					hit = true

	last_collision_hit = hit
	return {"pos": p, "vel": v, "hit": hit}

func _box_overlaps_elevation(box: Dictionary, ref_y: float) -> bool:
	if not box.has("y_min") or not box.has("y_max"):
		return true
	var y_min: float = float(box["y_min"])
	var y_max: float = float(box["y_max"])
	# Vehicle envelope roughly [ref_y - 0.3, ref_y + 1.8]
	return (ref_y + 1.8) >= y_min and (ref_y - 0.3) <= y_max
