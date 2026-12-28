extends Node3D
## Lightweight Indian LEFT-hand moving traffic manager for Marudham.
## Builds a directed road graph directly from MarudhamMapData.get_roads(),
## spawns up to 8 vehicles (4 cars + 4 bikes) ONLY near the player,
## despawns far agents, keeps to the LEFT lane, turns at junctions, and stops for player & each other.

@export var max_cars: int = 4
@export var max_bikes: int = 4
@export var spawn_min_dist: float = 24.0
@export var spawn_max_dist: float = 112.0
@export var despawn_dist: float = 145.0

var _nodes: Array[Vector2] = []
var _edges: Array[Array] = [] # _edges[u] = Array[{to:int, width:float, is_main:bool}]
var _agents: Array[Dictionary] = []
var _focus_getter: Callable = Callable()
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _spawn_timer: float = 0.0

var _car_colors: Array[Color] = [
	Color(0.88, 0.86, 0.80, 1.0), # white hatchback
	Color(0.92, 0.72, 0.14, 1.0), # yellow taxi/auto tone
	Color(0.22, 0.48, 0.74, 1.0), # sedan blue
	Color(0.20, 0.56, 0.34, 1.0), # TN green
	Color(0.68, 0.68, 0.72, 1.0), # silver
]
var _bike_colors: Array[Color] = [
	Color(0.14, 0.16, 0.20, 1.0),
	Color(0.76, 0.18, 0.16, 1.0),
	Color(0.16, 0.42, 0.78, 1.0),
]
var _mat_dark: StandardMaterial3D
var _mat_glass: StandardMaterial3D
var _mat_skin: StandardMaterial3D
var _mat_shirt: StandardMaterial3D
var _mat_headlight: StandardMaterial3D


func _ready() -> void:
	_rng.seed = 404991
	_init_shared_materials()
	_build_road_graph()


func bind_focus_target(getter: Callable) -> void:
	_focus_getter = getter
	# Seed initial nearby traffic right away so roads look alive from Frame 1
	for i: int in range(max_cars + max_bikes):
		_try_spawn_agent(i < max_cars)


func get_active_count() -> int:
	return _agents.size()


func get_nearest_agent(pos: Vector3, max_radius: float) -> Dictionary:
	var best_idx: int = -1
	var best_d: float = max_radius
	for i: int in range(_agents.size()):
		var ag: Dictionary = _agents[i]
		var node: Node3D = ag.get("node") as Node3D
		if node == null or not is_instance_valid(node):
			continue
		var d: float = pos.distance_to(node.global_position)
		if d <= best_d:
			best_d = d
			best_idx = i
	if best_idx == -1:
		return {}
	var chosen: Dictionary = _agents[best_idx]
	var cn: Node3D = chosen["node"] as Node3D
	return {
		"node": cn,
		"kind": str(chosen["kind"]),
		"pos": cn.global_position,
		"yaw": cn.rotation.y,
		"color": chosen.get("color", Color.WHITE) as Color,
		"dist": best_d,
	}


func claim_agent(target_node: Node3D) -> Dictionary:
	for i: int in range(_agents.size()):
		var ag: Dictionary = _agents[i]
		var node: Node3D = ag.get("node") as Node3D
		if node == target_node and node != null and is_instance_valid(node):
			var info: Dictionary = {
				"kind": str(ag["kind"]),
				"pos": node.global_position,
				"yaw": node.rotation.y,
				"color": ag.get("color", Color.WHITE) as Color,
			}
			_agents.remove_at(i)
			node.queue_free()
			return info
	return {}


func get_graph_stats() -> Dictionary:
	var e_cnt: int = 0
	for lst: Array in _edges:
		e_cnt += lst.size()
	return {"nodes": _nodes.size(), "directed_edges": e_cnt}


func get_agent_states() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for ag: Dictionary in _agents:
		var node: Node3D = ag["node"] as Node3D
		out.append({
			"kind": str(ag["kind"]),
			"pos": node.global_position,
			"speed": float(ag["speed"]),
			"stopped": bool(ag["stopped"]),
			"lane_side_ok": _check_left_lane_ok(ag),
		})
	return out


func _check_left_lane_ok(ag: Dictionary) -> bool:
	var u: int = int(ag["from"])
	var v: int = int(ag["to"])
	var a: Vector2 = _nodes[u]
	var b: Vector2 = _nodes[v]
	var dir: Vector2 = (b - a).normalized()
	var left2: Vector2 = Vector2(dir.y, -dir.x)
	var pos: Vector3 = (ag["node"] as Node3D).global_position
	var rel: Vector2 = Vector2(pos.x, pos.z) - a
	var signed_left: float = rel.dot(left2)
	return signed_left > 0.35


func _init_shared_materials() -> void:
	_mat_dark = StandardMaterial3D.new()
	_mat_dark.albedo_color = Color(0.11, 0.11, 0.12, 1.0)
	_mat_dark.roughness = 0.88
	_mat_glass = StandardMaterial3D.new()
	_mat_glass.albedo_color = Color(0.14, 0.22, 0.28, 1.0)
	_mat_glass.roughness = 0.18
	_mat_glass.metallic = 0.45
	_mat_skin = StandardMaterial3D.new()
	_mat_skin.albedo_color = Color(0.56, 0.37, 0.24, 1.0)
	_mat_shirt = StandardMaterial3D.new()
	_mat_shirt.albedo_color = Color(0.84, 0.62, 0.24, 1.0)
	_mat_headlight = StandardMaterial3D.new()
	_mat_headlight.albedo_color = Color(1.0, 0.95, 0.78, 1.0)
	_mat_headlight.emission_enabled = true
	_mat_headlight.emission = Color(1.0, 0.94, 0.72, 1.0)


func _get_or_add_node(p: Vector2) -> int:
	for i: int in range(_nodes.size()):
		if _nodes[i].distance_to(p) <= 1.8:
			return i
	var idx: int = _nodes.size()
	_nodes.append(p)
	_edges.append([])
	return idx


func _seg_intersect_pt(a1: Vector2, a2: Vector2, b1: Vector2, b2: Vector2) -> Variant:
	var r: Vector2 = a2 - a1
	var s: Vector2 = b2 - b1
	var rxs: float = r.x * s.y - r.y * s.x
	if absf(rxs) < 0.0001:
		return null
	var qp: Vector2 = b1 - a1
	var t: float = (qp.x * s.y - qp.y * s.x) / rxs
	var u: float = (qp.x * r.y - qp.y * r.x) / rxs
	if t >= -0.01 and t <= 1.01 and u >= -0.01 and u <= 1.01:
		return a1 + r * clampf(t, 0.0, 1.0)
	return null


func _build_road_graph() -> void:
	var roads: Array[Dictionary] = MarudhamMapData.get_roads()
	# Collect drivable town segments (skip tiny temple interior dead-end lane x<0, z=-14)
	var segs: Array[Dictionary] = []
	for r_idx: int in range(roads.size()):
		if r_idx == 3:
			continue # keep Temple Lane peaceful & pedestrian-friendly
		var rd: Dictionary = roads[r_idx]
		var pts: PackedVector2Array = rd["pts"] as PackedVector2Array
		for i: int in range(pts.size() - 1):
			var a: Vector2 = pts[i]
			var b: Vector2 = pts[i + 1]
			# Clip cleanly within playable bounds
			if absf(a.x) > 350.0 and absf(b.x) > 350.0:
				continue
			if absf(a.y) > 390.0 and absf(b.y) > 390.0:
				continue
			segs.append({"a": a, "b": b, "w": float(rd["width"]), "main": bool(rd["is_main"])})

	# Find all split points along each segment (segment endpoints + pairwise intersections)
	var splits: Array[Array] = []
	for i: int in range(segs.size()):
		splits.append([segs[i]["a"], segs[i]["b"]])
	for i: int in range(segs.size()):
		for j: int in range(i + 1, segs.size()):
			var hit: Variant = _seg_intersect_pt(segs[i]["a"], segs[i]["b"], segs[j]["a"], segs[j]["b"])
			if hit != null:
				var hp: Vector2 = hit as Vector2
				if absf(hp.x) <= 325.0 and absf(hp.y) <= 360.0:
					splits[i].append(hp)
					splits[j].append(hp)

	# Build directed adjacency edges in both directions
	for i: int in range(segs.size()):
		var a: Vector2 = segs[i]["a"]
		var b: Vector2 = segs[i]["b"]
		var ab: Vector2 = b - a
		var len_sq: float = ab.length_squared()
		if len_sq < 4.0:
			continue
		var pts_list: Array = splits[i]
		pts_list.sort_custom(func(p1: Vector2, p2: Vector2) -> bool:
			return (p1 - a).dot(ab) < (p2 - a).dot(ab)
		)
		var prev_id: int = -1
		for p: Vector2 in pts_list:
			var cp: Vector2 = Vector2(clampf(p.x, -310.0, 310.0), clampf(p.y, -340.0, 340.0))
			var nid: int = _get_or_add_node(cp)
			if prev_id != -1 and prev_id != nid:
				_add_edge_unique(prev_id, nid, float(segs[i]["w"]), bool(segs[i]["main"]))
				_add_edge_unique(nid, prev_id, float(segs[i]["w"]), bool(segs[i]["main"]))
			prev_id = nid


func _add_edge_unique(u: int, v: int, w: float, is_main: bool) -> void:
	for e: Dictionary in _edges[u]:
		if int(e["to"]) == v:
			return
	_edges[u].append({"to": v, "width": w, "is_main": is_main})


func _physics_process(delta: float) -> void:
	if not _focus_getter.is_valid():
		return
	var focus_pos: Vector3 = _focus_getter.call() as Vector3
	var focus_2d: Vector2 = Vector2(focus_pos.x, focus_pos.z)

	# 1. Despawn agents outside despawn_dist
	var keep: Array[Dictionary] = []
	for ag: Dictionary in _agents:
		var node: Node3D = ag["node"] as Node3D
		var d: float = Vector2(node.global_position.x, node.global_position.z).distance_to(focus_2d)
		if d > despawn_dist:
			node.queue_free()
		else:
			keep.append(ag)
	_agents = keep

	# 2. Spawn missing agents near the player
	_spawn_timer += delta
	if _spawn_timer >= 0.7:
		_spawn_timer = 0.0
		var cars: int = 0
		var bikes: int = 0
		for ag: Dictionary in _agents:
			if str(ag["kind"]) == "car":
				cars += 1
			else:
				bikes += 1
		if cars < max_cars:
			_try_spawn_agent(true)
		elif bikes < max_bikes:
			_try_spawn_agent(false)

	# 3. Update movement, LEFT-hand lane tracking, junction turning & collision stops
	for i: int in range(_agents.size()):
		_update_agent(_agents[i], i, focus_pos, delta)


func _lane_point(u: int, v: int, road_w: float, t: float) -> Vector2:
	var a: Vector2 = _nodes[u]
	var b: Vector2 = _nodes[v]
	var dir: Vector2 = (b - a).normalized()
	# Indian LEFT-hand rule in Godot XZ (-Z North, +X East): left = (dir.y, -dir.x)
	var left2: Vector2 = Vector2(dir.y, -dir.x)
	var offset: float = clampf(road_w * 0.24, 1.35, 2.2)
	return a.lerp(b, t) + left2 * offset


func _try_spawn_agent(is_car: bool) -> void:
	if not _focus_getter.is_valid() or _nodes.is_empty():
		return
	var focus_pos: Vector3 = _focus_getter.call() as Vector3
	var focus_2d: Vector2 = Vector2(focus_pos.x, focus_pos.z)

	var candidates: Array[Dictionary] = []
	for u: int in range(_nodes.size()):
		for e: Dictionary in _edges[u]:
			var v: int = int(e["to"])
			var mid: Vector2 = (_nodes[u] + _nodes[v]) * 0.5
			var dist: float = mid.distance_to(focus_2d)
			if dist >= spawn_min_dist and dist <= spawn_max_dist and _nodes[u].distance_to(_nodes[v]) >= 14.0:
				candidates.append({"u": u, "v": v, "w": float(e["width"])})
	if candidates.is_empty():
		return

	var picked_spawn: bool = false
	var u_id: int = 0
	var v_id: int = 0
	var rw: float = 0.0
	var spawn_2d: Vector2 = Vector2.ZERO
	for _attempt: int in range(8):
		var pick: Dictionary = candidates[_rng.randi_range(0, candidates.size() - 1)]
		u_id = int(pick["u"])
		v_id = int(pick["v"])
		rw = float(pick["w"])
		spawn_2d = _lane_point(u_id, v_id, rw, _rng.randf_range(0.2, 0.7))
		if spawn_2d.distance_to(focus_2d) < spawn_min_dist - 4.0:
			continue
		var too_close: bool = false
		for other: Dictionary in _agents:
			var opos: Vector3 = (other["node"] as Node3D).global_position
			if Vector2(opos.x, opos.z).distance_to(spawn_2d) < 9.5:
				too_close = true
				break
		if not too_close:
			picked_spawn = true
			break
	if not picked_spawn:
		return

	var chosen_col: Color = _car_colors[_rng.randi_range(0, _car_colors.size() - 1)] if is_car else _bike_colors[_rng.randi_range(0, _bike_colors.size() - 1)]
	var node: Node3D = _make_car_visual(chosen_col) if is_car else _make_bike_visual(chosen_col)
	var dir: Vector2 = (_nodes[v_id] - _nodes[u_id]).normalized()
	node.position = Vector3(spawn_2d.x, 0.065, spawn_2d.y)
	node.rotation.y = atan2(-dir.x, -dir.y)
	add_child(node)

	_agents.append({
		"node": node,
		"kind": "car" if is_car else "bike",
		"color": chosen_col,
		"from": u_id,
		"to": v_id,
		"width": rw,
		"speed": 0.0,
		"cruise": _rng.randf_range(7.0, 9.2) if is_car else _rng.randf_range(8.4, 11.2),
		"stopped": false,
	})


func _update_agent(ag: Dictionary, self_idx: int, player_pos: Vector3, delta: float) -> void:
	var node: Node3D = ag["node"] as Node3D
	var u: int = int(ag["from"])
	var v: int = int(ag["to"])
	var rw: float = float(ag["width"])
	var is_car: bool = str(ag["kind"]) == "car"

	var target2: Vector2 = _lane_point(u, v, rw, 1.0)
	var cur2: Vector2 = Vector2(node.global_position.x, node.global_position.z)
	var to_target: Vector2 = target2 - cur2
	var dist_to_end: float = to_target.length()

	if dist_to_end < 3.0:
		var outgoing: Array = _edges[v]
		if outgoing.size() > 0:
			var prev_dir: Vector2 = (_nodes[v] - _nodes[u]).normalized()
			var choices: Array[Dictionary] = []
			for e: Dictionary in outgoing:
				if int(e["to"]) != u:
					choices.append(e)
			if choices.is_empty():
				choices.append(outgoing[0] as Dictionary) # U-turn only at true dead end
			# Slight preference for straight-ahead continuation
			var picked: Dictionary = choices[_rng.randi_range(0, choices.size() - 1)]
			for ch: Dictionary in choices:
				var ndir: Vector2 = (_nodes[int(ch["to"])] - _nodes[v]).normalized()
				if ndir.dot(prev_dir) > 0.72 and _rng.randf() < 0.6:
					picked = ch
					break
			ag["from"] = v
			ag["to"] = int(picked["to"])
			ag["width"] = float(picked["width"])
			u = int(ag["from"])
			v = int(ag["to"])
			rw = float(ag["width"])
			target2 = _lane_point(u, v, rw, 1.0)
			to_target = target2 - cur2

	var desired_dir: Vector2 = to_target.normalized() if to_target.length_squared() > 0.01 else Vector2(0, -1)
	var fwd3: Vector3 = -node.global_transform.basis.z
	var fwd2: Vector2 = Vector2(fwd3.x, fwd3.z).normalized()
	var right2: Vector2 = Vector2(-fwd2.y, fwd2.x)

	# Forward obstacle stop check: player (foot or vehicle) + other active traffic agents
	var stop_dist: float = 8.0 if is_car else 6.0
	var lateral_limit: float = 2.0
	var should_stop: bool = false

	# Check player/occupied vehicle
	var rel_p: Vector2 = Vector2(player_pos.x, player_pos.z) - cur2
	var ahead_p: float = rel_p.dot(fwd2)
	var lat_p: float = absf(rel_p.dot(right2))
	if ahead_p > 0.6 and ahead_p < stop_dist and lat_p < lateral_limit:
		should_stop = true

	# Check other agents in front
	if not should_stop:
		for j: int in range(_agents.size()):
			if j == self_idx:
				continue
			var o_node: Node3D = _agents[j]["node"] as Node3D
			var rel_o: Vector2 = Vector2(o_node.global_position.x, o_node.global_position.z) - cur2
			var ahead_o: float = rel_o.dot(fwd2)
			var lat_o: float = absf(rel_o.dot(right2))
			if ahead_o > 0.6 and ahead_o < stop_dist and lat_o < lateral_limit:
				should_stop = true
				break

	var cur_spd: float = float(ag["speed"])
	var target_spd: float = 0.0 if should_stop else float(ag["cruise"])
	cur_spd = move_toward(cur_spd, target_spd, (14.0 if should_stop else 5.5) * delta)
	ag["speed"] = cur_spd
	ag["stopped"] = should_stop

	var target_yaw: float = atan2(-desired_dir.x, -desired_dir.y)
	node.rotation.y = lerp_angle(node.rotation.y, target_yaw, (5.2 if is_car else 6.4) * delta)
	var step_dir: Vector3 = -node.global_transform.basis.z
	node.position += Vector3(step_dir.x, 0.0, step_dir.z) * cur_spd * delta
	node.position.y = 0.065


func _make_car_visual(col: Color) -> Node3D:
	var root_n: Node3D = Node3D.new()
	var body_mat: StandardMaterial3D = StandardMaterial3D.new()
	body_mat.albedo_color = col
	body_mat.roughness = 0.40
	var b_mesh: BoxMesh = BoxMesh.new(); b_mesh.size = Vector3(1.75, 0.68, 3.7); b_mesh.material = body_mat
	var c_mesh: BoxMesh = BoxMesh.new(); c_mesh.size = Vector3(1.5, 0.56, 1.9); c_mesh.material = body_mat
	var g_mesh: BoxMesh = BoxMesh.new(); g_mesh.size = Vector3(1.56, 0.40, 1.98); g_mesh.material = _mat_glass
	var w_mesh: CylinderMesh = CylinderMesh.new(); w_mesh.top_radius = 0.32; w_mesh.bottom_radius = 0.32; w_mesh.height = 0.24; w_mesh.radial_segments = 8; w_mesh.material = _mat_dark
	_add_mi(root_n, b_mesh, Vector3(0.0, 0.66, 0.0), Vector3.ZERO, true)
	_add_mi(root_n, c_mesh, Vector3(0.0, 1.24, 0.16), Vector3.ZERO, false)
	_add_mi(root_n, g_mesh, Vector3(0.0, 1.22, 0.16), Vector3.ZERO, false)
	for wp: Vector3 in [Vector3(-0.88, 0.32, -1.1), Vector3(0.88, 0.32, -1.1), Vector3(-0.88, 0.32, 1.1), Vector3(0.88, 0.32, 1.1)]:
		_add_mi(root_n, w_mesh, wp, Vector3(0.0, 0.0, 90.0), false)
	var lm: BoxMesh = BoxMesh.new(); lm.size = Vector3(0.26, 0.14, 0.08); lm.material = _mat_headlight
	_add_mi(root_n, lm, Vector3(-0.56, 0.72, -1.85), Vector3.ZERO, false)
	_add_mi(root_n, lm, Vector3(0.56, 0.72, -1.85), Vector3.ZERO, false)
	return root_n


func _make_bike_visual(col: Color) -> Node3D:
	var root_n: Node3D = Node3D.new()
	var t_mat: StandardMaterial3D = StandardMaterial3D.new()
	t_mat.albedo_color = col
	t_mat.roughness = 0.42
	var f_mesh: BoxMesh = BoxMesh.new(); f_mesh.size = Vector3(0.32, 0.38, 1.48); f_mesh.material = t_mat
	var w_mesh: CylinderMesh = CylinderMesh.new(); w_mesh.top_radius = 0.30; w_mesh.bottom_radius = 0.30; w_mesh.height = 0.14; w_mesh.radial_segments = 8; w_mesh.material = _mat_dark
	var torso_m: BoxMesh = BoxMesh.new(); torso_m.size = Vector3(0.34, 0.48, 0.22); torso_m.material = _mat_shirt
	var head_m: BoxMesh = BoxMesh.new(); head_m.size = Vector3(0.22, 0.22, 0.22); head_m.material = _mat_skin
	_add_mi(root_n, f_mesh, Vector3(0.0, 0.56, 0.0), Vector3.ZERO, true)
	_add_mi(root_n, w_mesh, Vector3(0.0, 0.30, -0.72), Vector3(0.0, 0.0, 90.0), false)
	_add_mi(root_n, w_mesh, Vector3(0.0, 0.30, 0.72), Vector3(0.0, 0.0, 90.0), false)
	_add_mi(root_n, torso_m, Vector3(0.0, 1.12, 0.16), Vector3(-12.0, 0.0, 0.0), false)
	_add_mi(root_n, head_m, Vector3(0.0, 1.50, 0.10), Vector3.ZERO, false)
	return root_n


func _add_mi(parent: Node3D, mesh: Mesh, pos: Vector3, rot_deg: Vector3, cast_sh: bool) -> void:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_sh else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
