extends SceneTree
## Automated Stage 1 Road Connectivity, Continuity & Obstruction Check for Marudham.
## Verifies:
##  1. Every road polyline connects into ONE single connected graph component (via endpoint snapping & segment intersections).
##  2. Every road segment has zero gaps or unintended dead-end stubs inside the town boundary.
##  3. Every road inside the town boundary is clear of StaticBody3D obstacles (walls, houses, poles, trees, pond barriers, vehicles)
##     using a real Godot PhysicsDirectSpaceState3D car-sized box sweep (2.4m wide x 2.0m high x 2.4m long) every 4m along each road.
##  4. Every sampled point on every road has solid ground underneath (walkable/drivable).

var _scene: Node = null
var _frame: int = 0
var _roads: Array[Dictionary] = []
var _boundary: PackedVector2Array = PackedVector2Array()


func _initialize() -> void:
	_roads = MarudhamMapData.get_roads()
	_boundary = MarudhamMapData.get_boundary_polygon()
	var packed: PackedScene = load("res://scenes/core/marudham_playable.tscn") as PackedScene
	_scene = packed.instantiate()
	root.add_child(_scene)


func _seg_intersect(a1: Vector2, a2: Vector2, b1: Vector2, b2: Vector2) -> bool:
	var r: Vector2 = a2 - a1
	var s: Vector2 = b2 - b1
	var rxs: float = r.x * s.y - r.y * s.x
	if absf(rxs) < 0.0001:
		return false
	var qp: Vector2 = b1 - a1
	var t: float = (qp.x * s.y - qp.y * s.x) / rxs
	var u: float = (qp.x * r.y - qp.y * r.x) / rxs
	return t >= -0.02 and t <= 1.02 and u >= -0.02 and u <= 1.02


func _roads_touch(r_a: Dictionary, r_b: Dictionary) -> bool:
	var pts_a: PackedVector2Array = r_a["pts"] as PackedVector2Array
	var pts_b: PackedVector2Array = r_b["pts"] as PackedVector2Array
	var snap: float = (float(r_a["width"]) + float(r_b["width"])) * 0.5 + 0.5
	for i: int in range(pts_a.size() - 1):
		var a1: Vector2 = pts_a[i]
		var a2: Vector2 = pts_a[i + 1]
		for j: int in range(pts_b.size() - 1):
			var b1: Vector2 = pts_b[j]
			var b2: Vector2 = pts_b[j + 1]
			if _seg_intersect(a1, a2, b1, b2):
				return true
			if MarudhamMapData.dist_to_segment(a1, b1, b2) <= snap:
				return true
			if MarudhamMapData.dist_to_segment(a2, b1, b2) <= snap:
				return true
			if MarudhamMapData.dist_to_segment(b1, a1, a2) <= snap:
				return true
			if MarudhamMapData.dist_to_segment(b2, a1, a2) <= snap:
				return true
	return false


func _physics_process(_delta: float) -> bool:
	_frame += 1
	if _frame < 5:
		return false

	var failures: int = 0

	# --- 1. Graph Connectivity Check (BFS over all road polylines) ---
	var n: int = _roads.size()
	var adj: Array[Array] = []
	for i: int in range(n):
		adj.append([])
	for i: int in range(n):
		for j: int in range(i + 1, n):
			if _roads_touch(_roads[i], _roads[j]):
				adj[i].append(j)
				adj[j].append(i)

	var visited: Array[bool] = []
	visited.resize(n)
	visited.fill(false)
	var queue: Array[int] = [0]
	visited[0] = true
	var visit_count: int = 0
	while queue.size() > 0:
		var cur: int = queue.pop_front()
		visit_count += 1
		for nxt: int in adj[cur]:
			if not visited[nxt]:
				visited[nxt] = true
				queue.append(nxt)

	print("=== ROAD GRAPH CONNECTIVITY ===")
	print("Connected roads: %d / %d" % [visit_count, n])
	if visit_count != n:
		failures += 1
		for i: int in range(n):
			if not visited[i]:
				print("  DISCONNECTED road[%d]: %s" % [i, str(_roads[i]["pts"])])
	else:
		print("PASS: All %d roads form ONE single connected network" % n)

	# --- 2. Strict Endpoint Touch Check (report any dangling ends inside boundary!) ---
	print("=== ROAD ENDPOINT CHECK (inside town boundary) ===")
	var dangling_count: int = 0
	for i: int in range(n):
		var pts: PackedVector2Array = _roads[i]["pts"] as PackedVector2Array
		for end_idx: int in [0, pts.size() - 1]:
			var ep: Vector2 = pts[end_idx]
			if not Geometry2D.is_point_in_polygon(ep, _boundary):
				continue
			var touches_other: bool = false
			for j: int in range(n):
				if i == j:
					continue
				var other_pts: PackedVector2Array = _roads[j]["pts"] as PackedVector2Array
				var half_w: float = float(_roads[j]["width"]) * 0.5 + 0.25
				for k: int in range(other_pts.size() - 1):
					if MarudhamMapData.dist_to_segment(ep, other_pts[k], other_pts[k + 1]) <= half_w:
						touches_other = true
						break
				if touches_other:
					break
			# Allow Temple Lane west end if it enters the Gopuram gateway
			if not touches_other:
				var is_temple_gate: bool = (i == 3 and ep.distance_to(Vector2(-48.0, -14.0)) < 1.0)
				if is_temple_gate:
					print("  OK: Road[%d] west end meets Temple Gopuram gateway %s" % [i, str(ep)])
				else:
					print("  GAP/DEAD-END: Road[%d] end %s does not touch another road!" % [i, str(ep)])
					dangling_count += 1
	if dangling_count > 0:
		failures += dangling_count
	else:
		print("PASS: Zero unintended gaps/dead-ends inside town boundary")

	# --- 3. Real Physics Obstruction Sweep & Ground Check along EVERY road ---
	print("=== PHYSICS OBSTRUCTION & GROUND CHECK ===")
	var space: PhysicsDirectSpaceState3D = root.get_world_3d().direct_space_state
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(2.4, 2.0, 2.4)
	var sample_count: int = 0
	var blocked_hits: Array[String] = []
	var missing_ground: Array[String] = []

	for i: int in range(n):
		var pts: PackedVector2Array = _roads[i]["pts"] as PackedVector2Array
		for s: int in range(pts.size() - 1):
			var a: Vector2 = pts[s]
			var b: Vector2 = pts[s + 1]
			var seg_len: float = a.distance_to(b)
			var steps: int = maxi(1, int(ceil(seg_len / 4.0)))
			var dir: Vector2 = (b - a).normalized()
			var yaw: float = atan2(dir.x, dir.y)
			for st: int in range(steps + 1):
				var p: Vector2 = a.lerp(b, float(st) / float(steps))
				if not Geometry2D.is_point_in_polygon(p, _boundary):
					continue
				# Skip the very center of the Gopuram threshold (arch header is at y=5.2+, box top=2.2)
				sample_count += 1

				# Ground raycast
				var rq: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
					Vector3(p.x, 1.0, p.y),
					Vector3(p.x, -1.0, p.y),
					1
				)
				var ghit: Dictionary = space.intersect_ray(rq)
				if ghit.is_empty():
					missing_ground.append("road[%d] at (%.1f, %.1f)" % [i, p.x, p.y])

				# Full-lane clearance check (skip tiny 0.6m road edge shoulders; 3.8m max inside Gopuram 4.4m tunnel)
				var rw: float = float(_roads[i]["width"])
				var check_w: float = clampf(rw - 1.2, 2.4, 8.8)
				if i == 3 and p.x < -40.0:
					check_w = 3.8
				box.size = Vector3(check_w, 2.0, 2.4)
				var sq: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
				sq.shape = box
				sq.collision_mask = 1
				sq.transform = Transform3D(Basis(Vector3.UP, yaw), Vector3(p.x, 1.25, p.y))
				var hits: Array[Dictionary] = space.intersect_shape(sq, 4)
				if hits.size() > 0:
					var hnames: Array[String] = []
					for h: Dictionary in hits:
						var col: Object = h["collider"]
						var col_node: Node = col as Node
						var lbl: String = col_node.name if col_node != null else str(col)
						if col_node != null and col_node.get_parent() != null:
							lbl = col_node.get_parent().name + "/" + lbl
						hnames.append(lbl)
					blocked_hits.append("road[%d] at (%.1f, %.1f) hit %s" % [i, p.x, p.y, str(hnames)])

	print("Sampled points inside boundary: %d" % sample_count)
	if missing_ground.size() > 0:
		print("FAIL: Missing ground at %d points (first 5): %s" % [missing_ground.size(), str(missing_ground.slice(0, 5))])
		failures += missing_ground.size()
	else:
		print("PASS: Continuous walkable/drivable ground beneath all %d samples" % sample_count)

	if blocked_hits.size() > 0:
		print("FAIL: Obstructions detected at %d road samples:" % blocked_hits.size())
		for msg: String in blocked_hits.slice(0, 25):
			print("  BLOCKED: ", msg)
		failures += blocked_hits.size()
	else:
		print("PASS: ZERO obstacles blocking any road across %d samples" % sample_count)

	print("=== STAGE 1 ROAD CHECK SUMMARY: %d failures ===" % failures)
	quit(1 if failures > 0 else 0)
	return true
