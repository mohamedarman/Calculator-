extends Node3D

const OSM_PATH: String = "res://resources/osm/kattumannarkoil_osm.json"

const FICTIONAL_SHOPS: PackedStringArray = [
	"KAVERI TEA STALL",
	"PONNI SILKS",
	"CHOLAN BAKERY",
	"DELTA MOTORS",
	"VANNAM MEDICALS",
	"UZHAVAN AGRO",
	"MARUDHAM LODGE",
]

var _osm: Dictionary = {}
var _road_segments: Array[Array] = []
var _water_polys: Array[PackedVector2Array] = []
var _building_polys: Array[PackedVector2Array] = []
var _temple_poly: PackedVector2Array = PackedVector2Array()
var _bus_poly: PackedVector2Array = PackedVector2Array()

var stats_roads: int = 0
var stats_buildings: int = 0
var stats_water: int = 0
var stats_artistic_houses: int = 0
var stats_palms: int = 0
var stats_paddy_plots: int = 0
var gopuram_world_pos: Vector3 = Vector3(8.86, 0.0, -35.61)
var bus_stand_center: Vector3 = Vector3(119.0, 0.0, 26.0)
var temple_center: Vector3 = Vector3(-66.0, 0.0, -13.0)


func _ready() -> void:
	_load_osm()
	if _osm.is_empty():
		return
	_index_footprints()
	_build_osm_roads()
	_build_osm_water()
	_build_osm_temple_and_gopuram()
	_build_osm_bus_stand()
	_build_osm_buildings()
	_build_artistic_paddy_fields()
	_build_artistic_tn_houses()
	_build_artistic_coconut_palms()


func _load_osm() -> void:
	if not FileAccess.file_exists(OSM_PATH):
		push_error("Missing OSM data file: " + OSM_PATH)
		return
	var txt: String = FileAccess.get_file_as_string(OSM_PATH)
	var parsed: Variant = JSON.parse_string(txt)
	if parsed is Dictionary:
		_osm = parsed as Dictionary
	else:
		push_error("Failed to parse OSM JSON: " + OSM_PATH)


func _to_poly2(arr: Array) -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array()
	for p: Variant in arr:
		if p is Array and (p as Array).size() >= 2:
			var pa: Array = p as Array
			out.append(Vector2(float(pa[0]), float(pa[1])))
	return out


func _poly_center(poly: PackedVector2Array) -> Vector2:
	var acc: Vector2 = Vector2.ZERO
	if poly.is_empty():
		return acc
	for p: Vector2 in poly:
		acc += p
	return acc / float(poly.size())


func _index_footprints() -> void:
	for r: Variant in _osm.get("roads", []):
		var rd: Dictionary = r as Dictionary
		var pts: PackedVector2Array = _to_poly2(rd.get("pts", []) as Array)
		var w: float = float(rd.get("width", 5.5))
		for i: int in range(pts.size() - 1):
			_road_segments.append([pts[i], pts[i + 1], w * 0.5])

	for wv: Variant in _osm.get("water", []):
		var wd: Dictionary = wv as Dictionary
		_water_polys.append(_to_poly2(wd.get("pts", []) as Array))

	for bv: Variant in _osm.get("buildings", []):
		var bd: Dictionary = bv as Dictionary
		_building_polys.append(_to_poly2(bd.get("pts", []) as Array))

	_temple_poly = _to_poly2(_osm.get("temple_wall", []) as Array)
	_bus_poly = _to_poly2(_osm.get("bus_station", []) as Array)

	var gp: Array = _osm.get("gopuram_pos", [8.86, -35.61]) as Array
	gopuram_world_pos = Vector3(float(gp[0]), 0.0, float(gp[1]))

	var bc: Vector2 = _poly_center(_bus_poly)
	bus_stand_center = Vector3(bc.x, 0.0, bc.y)
	var tc: Vector2 = _poly_center(_temple_poly)
	temple_center = Vector3(tc.x, 0.0, tc.y)


func _dist_to_segment(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab: Vector2 = b - a
	var len_sq: float = ab.length_squared()
	if len_sq < 0.0001:
		return p.distance_to(a)
	var t: float = clampf((p - a).dot(ab) / len_sq, 0.0, 1.0)
	return p.distance_to(a + ab * t)


func _is_clear(p: Vector2, pad: float, allow_temple: bool = false) -> bool:
	if absf(p.x) > 240.0 or absf(p.y) > 240.0:
		return false
	for seg: Array in _road_segments:
		var half_w: float = float(seg[2])
		if _dist_to_segment(p, seg[0] as Vector2, seg[1] as Vector2) < half_w + pad:
			return false
	for wp: PackedVector2Array in _water_polys:
		if Geometry2D.is_point_in_polygon(p, wp):
			return false
		if _min_dist_to_poly_edge(p, wp) < pad:
			return false
	for bp: PackedVector2Array in _building_polys:
		if Geometry2D.is_point_in_polygon(p, bp):
			return false
		if _min_dist_to_poly_edge(p, bp) < pad:
			return false
	if not _bus_poly.is_empty():
		if Geometry2D.is_point_in_polygon(p, _bus_poly):
			return false
		if _min_dist_to_poly_edge(p, _bus_poly) < pad * 0.6:
			return false
	if not allow_temple and not _temple_poly.is_empty():
		if Geometry2D.is_point_in_polygon(p, _temple_poly):
			return false
		if _min_dist_to_poly_edge(p, _temple_poly) < pad * 0.6:
			return false
	return true


func _min_dist_to_poly_edge(p: Vector2, poly: PackedVector2Array) -> float:
	var best: float = 99999.0
	var n: int = poly.size()
	for i: int in range(n):
		var d: float = _dist_to_segment(p, poly[i], poly[(i + 1) % n])
		if d < best:
			best = d
	return best


func _make_mat(color: Color, roughness: float = 0.88, metallic: float = 0.0, double_sided: bool = false) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = roughness
	mat.metallic = metallic
	if double_sided:
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat


func _add_tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, color: Color = Color.WHITE) -> void:
	st.set_color(color)
	st.add_vertex(a)
	st.set_color(color)
	st.add_vertex(b)
	st.set_color(color)
	st.add_vertex(c)


func _add_quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color = Color.WHITE) -> void:
	_add_tri(st, a, b, c, color)
	_add_tri(st, a, c, d, color)


func _add_flat_poly(st: SurfaceTool, poly: PackedVector2Array, y: float, color: Color = Color.WHITE) -> void:
	var tris: PackedInt32Array = Geometry2D.triangulate_polygon(poly)
	if tris.is_empty():
		return
	var i: int = 0
	while i + 2 < tris.size():
		var p0: Vector2 = poly[tris[i]]
		var p1: Vector2 = poly[tris[i + 1]]
		var p2: Vector2 = poly[tris[i + 2]]
		_add_tri(st, Vector3(p0.x, y, p0.y), Vector3(p1.x, y, p1.y), Vector3(p2.x, y, p2.y), color)
		i += 3


func _extrude_poly(st: SurfaceTool, poly: PackedVector2Array, y0: float, y1: float, wall_col: Color, roof_col: Color) -> void:
	var n: int = poly.size()
	if n < 3:
		return
	for i: int in range(n):
		var p0: Vector2 = poly[i]
		var p1: Vector2 = poly[(i + 1) % n]
		_add_quad(
			st,
			Vector3(p0.x, y0, p0.y),
			Vector3(p1.x, y0, p1.y),
			Vector3(p1.x, y1, p1.y),
			Vector3(p0.x, y1, p0.y),
			wall_col
		)
	_add_flat_poly(st, poly, y1, roof_col)


func _finish_mesh(st: SurfaceTool, parent: Node3D, node_name: String, mat: Material, cast_shadows: bool = false) -> MeshInstance3D:
	st.generate_normals()
	var mesh: ArrayMesh = st.commit()
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _get_or_create_group(group_name: String) -> Node3D:
	var existing: Node3D = get_node_or_null(group_name) as Node3D
	if existing != null:
		return existing
	var n: Node3D = Node3D.new()
	n.name = group_name
	add_child(n)
	return n


func _build_osm_roads() -> void:
	var osm_group: Node3D = _get_or_create_group("OSM_Data")
	var st_asphalt: SurfaceTool = SurfaceTool.new()
	st_asphalt.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_curb: SurfaceTool = SurfaceTool.new()
	st_curb.begin(Mesh.PRIMITIVE_TRIANGLES)

	var roads: Array = _osm.get("roads", []) as Array
	stats_roads = roads.size()
	for rv: Variant in roads:
		var rd: Dictionary = rv as Dictionary
		var pts: PackedVector2Array = _to_poly2(rd.get("pts", []) as Array)
		var width: float = float(rd.get("width", 5.5))
		var half_w: float = width * 0.5
		var hw: String = str(rd.get("highway", "residential"))
		var col: Color = Color(0.20, 0.21, 0.23, 1.0)
		if hw == "secondary" or hw == "primary":
			col = Color(0.16, 0.17, 0.19, 1.0)
		elif hw == "footway" or hw == "pedestrian":
			col = Color(0.62, 0.59, 0.54, 1.0)
		var y_road: float = 0.06 if (hw == "secondary" or hw == "primary") else 0.045

		for i: int in range(pts.size() - 1):
			var a: Vector2 = pts[i]
			var b: Vector2 = pts[i + 1]
			var seg_dir: Vector2 = b - a
			if seg_dir.length_squared() < 0.01:
				continue
			var nrm: Vector2 = Vector2(-seg_dir.y, seg_dir.x).normalized()
			var p0: Vector2 = a + nrm * half_w
			var p1: Vector2 = b + nrm * half_w
			var p2: Vector2 = b - nrm * half_w
			var p3: Vector2 = a - nrm * half_w
			_add_quad(
				st_asphalt,
				Vector3(p0.x, y_road, p0.y),
				Vector3(p1.x, y_road, p1.y),
				Vector3(p2.x, y_road, p2.y),
				Vector3(p3.x, y_road, p3.y),
				col
			)
			# Simple shoulder / sidewalk strip along main roads (default width not in OSM)
			if hw == "secondary" or hw == "primary":
				var sw: float = 1.6
				var s_col: Color = Color(0.66, 0.63, 0.57, 1.0)
				_add_quad(
					st_curb,
					Vector3((a + nrm * (half_w + sw)).x, 0.03, (a + nrm * (half_w + sw)).y),
					Vector3((b + nrm * (half_w + sw)).x, 0.03, (b + nrm * (half_w + sw)).y),
					Vector3(p1.x, 0.03, p1.y),
					Vector3(p0.x, 0.03, p0.y),
					s_col
				)
				_add_quad(
					st_curb,
					Vector3(p3.x, 0.03, p3.y),
					Vector3(p2.x, 0.03, p2.y),
					Vector3((b - nrm * (half_w + sw)).x, 0.03, (b - nrm * (half_w + sw)).y),
					Vector3((a - nrm * (half_w + sw)).x, 0.03, (a - nrm * (half_w + sw)).y),
					s_col
				)

	var road_mat: StandardMaterial3D = _make_mat(Color.WHITE, 0.92, 0.0, true)
	road_mat.vertex_color_use_as_albedo = true
	_finish_mesh(st_asphalt, osm_group, "OSMRoads", road_mat, false)

	var curb_mat: StandardMaterial3D = _make_mat(Color.WHITE, 0.95, 0.0, true)
	curb_mat.vertex_color_use_as_albedo = true
	_finish_mesh(st_curb, osm_group, "OSMRoadShoulders", curb_mat, false)


func _build_osm_water() -> void:
	var osm_group: Node3D = _get_or_create_group("OSM_Data")
	var st_water: SurfaceTool = SurfaceTool.new()
	st_water.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_bank: SurfaceTool = SurfaceTool.new()
	st_bank.begin(Mesh.PRIMITIVE_TRIANGLES)

	stats_water = _water_polys.size()
	for wp: PackedVector2Array in _water_polys:
		_add_flat_poly(st_water, wp, 0.04, Color(0.16, 0.44, 0.56, 1.0))
		var n: int = wp.size()
		for i: int in range(n):
			var a: Vector2 = wp[i]
			var b: Vector2 = wp[(i + 1) % n]
			_add_quad(
				st_bank,
				Vector3(a.x, 0.0, a.y),
				Vector3(b.x, 0.0, b.y),
				Vector3(b.x, 0.65, b.y),
				Vector3(a.x, 0.65, a.y),
				Color(0.54, 0.47, 0.36, 1.0)
			)

	var water_mat: StandardMaterial3D = _make_mat(Color.WHITE, 0.22, 0.08, true)
	water_mat.vertex_color_use_as_albedo = true
	_finish_mesh(st_water, osm_group, "OSMWater", water_mat, false)

	var bank_mat: StandardMaterial3D = _make_mat(Color.WHITE, 0.95, 0.0, true)
	bank_mat.vertex_color_use_as_albedo = true
	_finish_mesh(st_bank, osm_group, "OSMWaterBanks", bank_mat, false)


func _build_osm_temple_and_gopuram() -> void:
	var osm_group: Node3D = _get_or_create_group("OSM_Data")
	var temple_group: Node3D = Node3D.new()
	temple_group.name = "VeeraNarayanaTemple"
	osm_group.add_child(temple_group)

	var st_floor: SurfaceTool = SurfaceTool.new()
	st_floor.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_wall: SurfaceTool = SurfaceTool.new()
	st_wall.begin(Mesh.PRIMITIVE_TRIANGLES)

	# Compound courtyard floor & perimeter wall (classic red-and-white striped Tamil Nadu temple wall tone)
	if _temple_poly.size() >= 3:
		_add_flat_poly(st_floor, _temple_poly, 0.08, Color(0.76, 0.71, 0.62, 1.0))
		var n: int = _temple_poly.size()
		for i: int in range(n):
			var a: Vector2 = _temple_poly[i]
			var b: Vector2 = _temple_poly[(i + 1) % n]
			var mid: Vector2 = (a + b) * 0.5
			# Leave a gap right at the Gopuram entrance
			var seg_len: float = a.distance_to(b)
			if seg_len < 1.0:
				continue
			_add_quad(
				st_wall,
				Vector3(a.x, 0.0, a.y),
				Vector3(b.x, 0.0, b.y),
				Vector3(b.x, 4.2, b.y),
				Vector3(a.x, 4.2, a.y),
				Color(0.88, 0.82, 0.72, 1.0)
			)
			# Red base band
			_add_quad(
				st_wall,
				Vector3(a.x, 0.0, a.y),
				Vector3(b.x, 0.0, b.y),
				Vector3(b.x, 1.35, b.y),
				Vector3(a.x, 1.35, a.y),
				Color(0.68, 0.24, 0.18, 1.0)
			)
			var _unused: Vector2 = mid

	# Temple main building multipolygon (rel/5343930)
	var outer_poly: PackedVector2Array = _to_poly2(_osm.get("temple_outer", []) as Array)
	if outer_poly.size() >= 3:
		_extrude_poly(st_wall, outer_poly, 0.08, 6.2, Color(0.86, 0.79, 0.66, 1.0), Color(0.72, 0.64, 0.50, 1.0))
	for inner_v: Variant in _osm.get("temple_inners", []) as Array:
		var inner_poly: PackedVector2Array = _to_poly2(inner_v as Array)
		if inner_poly.size() >= 3:
			_add_flat_poly(st_floor, inner_poly, 6.26, Color(0.62, 0.57, 0.48, 1.0))

	var stone_mat: StandardMaterial3D = _make_mat(Color.WHITE, 0.9, 0.0, true)
	stone_mat.vertex_color_use_as_albedo = true
	_finish_mesh(st_floor, temple_group, "TempleCourtyard", stone_mat, false)
	_finish_mesh(st_wall, temple_group, "TempleCompoundWalls", stone_mat, true)

	# Simple 5-tier Dravidian Rajagopuram at OSM node/3638762324 ("Tower")
	_build_simple_gopuram(temple_group, gopuram_world_pos)


func _build_simple_gopuram(parent: Node3D, pos: Vector3) -> void:
	var gop: Node3D = Node3D.new()
	gop.name = "TempleGopuram"
	gop.position = pos
	# Align roughly along the east temple wall edge closest to pos
	var best_yaw: float = 0.0
	var best_dist: float = 99999.0
	var p2: Vector2 = Vector2(pos.x, pos.z)
	for i: int in range(_temple_poly.size()):
		var a: Vector2 = _temple_poly[i]
		var b: Vector2 = _temple_poly[(i + 1) % _temple_poly.size()]
		var d: float = _dist_to_segment(p2, a, b)
		if d < best_dist:
			best_dist = d
			var edge: Vector2 = (b - a).normalized()
			best_yaw = atan2(edge.x, edge.y)
	gop.rotation.y = best_yaw
	parent.add_child(gop)

	var tier_colors: Array[Color] = [
		Color(0.84, 0.76, 0.62, 1.0), # base stone
		Color(0.76, 0.30, 0.22, 1.0), # tier 1 terracotta
		Color(0.88, 0.66, 0.24, 1.0), # tier 2 ochre
		Color(0.24, 0.56, 0.58, 1.0), # tier 3 teal
		Color(0.78, 0.38, 0.24, 1.0), # tier 4 warm red
		Color(0.92, 0.78, 0.38, 1.0), # tier 5 gold-cream
	]
	var widths: Array[float] = [13.0, 11.2, 9.6, 8.1, 6.7, 5.4]
	var depths: Array[float] = [8.2, 7.0, 6.0, 5.0, 4.1, 3.2]
	var heights: Array[float] = [6.4, 3.6, 3.2, 2.8, 2.4, 2.0]

	var y: float = 0.0
	for t: int in range(heights.size()):
		var bm: BoxMesh = BoxMesh.new()
		bm.size = Vector3(depths[t], heights[t], widths[t])
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.mesh = bm
		mi.material_override = _make_mat(tier_colors[t], 0.8)
		mi.position = Vector3(0.0, y + heights[t] * 0.5, 0.0)
		gop.add_child(mi)
		y += heights[t]

	# Barrel-vaulted sala cap
	var cap_mesh: CylinderMesh = CylinderMesh.new()
	cap_mesh.top_radius = 1.45
	cap_mesh.bottom_radius = 1.45
	cap_mesh.height = 5.6
	cap_mesh.radial_segments = 10
	var cap: MeshInstance3D = MeshInstance3D.new()
	cap.mesh = cap_mesh
	cap.material_override = _make_mat(Color(0.86, 0.62, 0.20, 1.0), 0.6)
	cap.rotation.x = PI * 0.5
	cap.position = Vector3(0.0, y + 0.55, 0.0)
	gop.add_child(cap)

	# 5 small golden kalasams along the top ridge
	var gold_mat: StandardMaterial3D = _make_mat(Color(0.95, 0.78, 0.20, 1.0), 0.35, 0.6)
	var k_mesh: CylinderMesh = CylinderMesh.new()
	k_mesh.top_radius = 0.06
	k_mesh.bottom_radius = 0.24
	k_mesh.height = 1.25
	k_mesh.radial_segments = 6
	for k: int in range(5):
		var km: MeshInstance3D = MeshInstance3D.new()
		km.mesh = k_mesh
		km.material_override = gold_mat
		km.position = Vector3(0.0, y + 2.35, -2.0 + float(k) * 1.0)
		gop.add_child(km)

	# Dark arched entrance doorway indicator on East/West faces
	var door_mesh: BoxMesh = BoxMesh.new()
	door_mesh.size = Vector3(8.5, 4.4, 3.8)
	var door: MeshInstance3D = MeshInstance3D.new()
	door.mesh = door_mesh
	door.material_override = _make_mat(Color(0.10, 0.08, 0.07, 1.0), 0.95)
	door.position = Vector3(0.0, 2.2, 0.0)
	door.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gop.add_child(door)


func _build_osm_bus_stand() -> void:
	var osm_group: Node3D = _get_or_create_group("OSM_Data")
	var bs: Node3D = Node3D.new()
	bs.name = "BusStand"
	osm_group.add_child(bs)

	if _bus_poly.size() >= 3:
		var st_apron: SurfaceTool = SurfaceTool.new()
		st_apron.begin(Mesh.PRIMITIVE_TRIANGLES)
		_add_flat_poly(st_apron, _bus_poly, 0.09, Color(0.56, 0.55, 0.52, 1.0))
		var mat: StandardMaterial3D = _make_mat(Color.WHITE, 0.92, 0.0, true)
		mat.vertex_color_use_as_albedo = true
		_finish_mesh(st_apron, bs, "BusStandApron", mat, false)

	# Fictional signboard on the bus stand roof
	var sign_lbl: Label3D = Label3D.new()
	sign_lbl.text = "KMK TOWN BUS STAND"
	sign_lbl.font_size = 48
	sign_lbl.pixel_size = 0.045
	sign_lbl.modulate = Color(1.0, 0.96, 0.72, 1.0)
	sign_lbl.outline_size = 10
	sign_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign_lbl.position = Vector3(bus_stand_center.x, 7.6, bus_stand_center.z)
	bs.add_child(sign_lbl)

	# 2 simple green/cream Tamil Nadu town bus placeholders parked at the stand
	var bus_mat: StandardMaterial3D = _make_mat(Color(0.14, 0.44, 0.24, 1.0), 0.55)
	var stripe_mat: StandardMaterial3D = _make_mat(Color(0.92, 0.90, 0.80, 1.0), 0.6)
	var wheel_mat: StandardMaterial3D = _make_mat(Color(0.12, 0.12, 0.13, 1.0), 0.9)
	for i: int in range(2):
		var bus: Node3D = Node3D.new()
		bus.position = Vector3(bus_stand_center.x + 14.0, 0.09, bus_stand_center.z - 12.0 + float(i) * 20.0)
		bs.add_child(bus)

		var body_mesh: BoxMesh = BoxMesh.new()
		body_mesh.size = Vector3(2.5, 2.7, 9.2)
		var body: MeshInstance3D = MeshInstance3D.new()
		body.mesh = body_mesh
		body.material_override = bus_mat
		body.position = Vector3(0.0, 1.75, 0.0)
		bus.add_child(body)

		var band_mesh: BoxMesh = BoxMesh.new()
		band_mesh.size = Vector3(2.56, 0.65, 9.24)
		var band: MeshInstance3D = MeshInstance3D.new()
		band.mesh = band_mesh
		band.material_override = stripe_mat
		band.position = Vector3(0.0, 2.35, 0.0)
		band.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bus.add_child(band)

		var wm: BoxMesh = BoxMesh.new()
		wm.size = Vector3(2.62, 0.78, 1.0)
		for wz: float in [-2.9, 2.9]:
			var wmi: MeshInstance3D = MeshInstance3D.new()
			wmi.mesh = wm
			wmi.material_override = wheel_mat
			wmi.position = Vector3(0.0, 0.42, wz)
			wmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			bus.add_child(wmi)


func _build_osm_buildings() -> void:
	var osm_group: Node3D = _get_or_create_group("OSM_Data")
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var palette: Array[Color] = [
		Color(0.90, 0.85, 0.74, 1.0), # lime cream
		Color(0.88, 0.76, 0.56, 1.0), # ochre
		Color(0.82, 0.64, 0.58, 1.0), # soft terracotta
		Color(0.72, 0.82, 0.78, 1.0), # pale mint
		Color(0.74, 0.80, 0.88, 1.0), # pale blue
	]
	var buildings: Array = _osm.get("buildings", []) as Array
	stats_buildings = buildings.size()
	for i: int in range(buildings.size()):
		var bd: Dictionary = buildings[i] as Dictionary
		var poly: PackedVector2Array = _to_poly2(bd.get("pts", []) as Array)
		if poly.size() < 3:
			continue
		var is_shed: bool = bool(bd.get("is_bus_shed", false))
		var h: float = 5.8 if is_shed else (4.4 + float((i * 7) % 4) * 1.15)
		var wall_col: Color = Color(0.84, 0.82, 0.76, 1.0) if is_shed else palette[i % palette.size()]
		var roof_col: Color = Color(0.46, 0.48, 0.52, 1.0) if is_shed else Color(0.68, 0.64, 0.58, 1.0)
		_extrude_poly(st, poly, 0.0, h, wall_col, roof_col)

	var mat: StandardMaterial3D = _make_mat(Color.WHITE, 0.88, 0.0, true)
	mat.vertex_color_use_as_albedo = true
	_finish_mesh(st, osm_group, "OSMBuildings", mat, true)


func _build_artistic_paddy_fields() -> void:
	var art_group: Node3D = _get_or_create_group("Artistic_Fill")
	var st_field: SurfaceTool = SurfaceTool.new()
	st_field.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_bund: SurfaceTool = SurfaceTool.new()
	st_bund.begin(Mesh.PRIMITIVE_TRIANGLES)

	var field_col_a: Color = Color(0.28, 0.58, 0.20, 1.0)
	var field_col_b: Color = Color(0.36, 0.64, 0.22, 1.0)
	var bund_col: Color = Color(0.48, 0.40, 0.26, 1.0)

	# Place lush green paddy rectangles ONLY in clear open edges (west, southwest, south)
	var plot_size: float = 28.0
	var count: int = 0
	for gx: int in range(-220, 220, 32):
		for gz: int in range(-220, 220, 32):
			var c: Vector2 = Vector2(float(gx) + 14.0, float(gz) + 14.0)
			# Focus paddy plots on outer agricultural edges around the town block
			if c.length() < 120.0 and c.x > -160.0 and c.y < 100.0:
				continue
			if not _is_clear(c, 16.0):
				continue
			var hs: float = plot_size * 0.5
			var poly: PackedVector2Array = PackedVector2Array([
				Vector2(c.x - hs, c.y - hs),
				Vector2(c.x + hs, c.y - hs),
				Vector2(c.x + hs, c.y + hs),
				Vector2(c.x - hs, c.y + hs),
			])
			_add_flat_poly(st_field, poly, 0.03, field_col_a if (count % 2 == 0) else field_col_b)
			# Raised mud bund strips
			for i: int in range(4):
				var a: Vector2 = poly[i]
				var b: Vector2 = poly[(i + 1) % 4]
				_add_quad(
					st_bund,
					Vector3(a.x, 0.0, a.y),
					Vector3(b.x, 0.0, b.y),
					Vector3(b.x, 0.28, b.y),
					Vector3(a.x, 0.28, a.y),
					bund_col
				)
			count += 1

	stats_paddy_plots = count
	if count > 0:
		var fmat: StandardMaterial3D = _make_mat(Color.WHITE, 0.96, 0.0, true)
		fmat.vertex_color_use_as_albedo = true
		_finish_mesh(st_field, art_group, "PaddyFields", fmat, false)
		_finish_mesh(st_bund, art_group, "PaddyBunds", fmat, false)


func _build_artistic_tn_houses() -> void:
	var art_group: Node3D = _get_or_create_group("Artistic_Fill")
	var st_walls: SurfaceTool = SurfaceTool.new()
	st_walls.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_roofs: SurfaceTool = SurfaceTool.new()
	st_roofs.begin(Mesh.PRIMITIVE_TRIANGLES)

	var wall_colors: Array[Color] = [
		Color(0.95, 0.88, 0.68, 1.0), # turmeric yellow
		Color(0.92, 0.78, 0.76, 1.0), # rose pink
		Color(0.76, 0.88, 0.82, 1.0), # pastel green
		Color(0.78, 0.86, 0.94, 1.0), # sky blue
		Color(0.94, 0.90, 0.82, 1.0), # lime white
	]
	var tile_red: Color = Color(0.70, 0.30, 0.18, 1.0)
	var flat_grey: Color = Color(0.72, 0.69, 0.64, 1.0)

	# Sample candidate spots along town roads where OSM lacks building footprints
	var placed: Array[Vector2] = []
	var house_idx: int = 0
	var shop_idx: int = 0
	for seg: Array in _road_segments:
		if house_idx >= 34:
			break
		var a: Vector2 = seg[0] as Vector2
		var b: Vector2 = seg[1] as Vector2
		var half_w: float = float(seg[2])
		var dir: Vector2 = b - a
		var slen: float = dir.length()
		if slen < 18.0:
			continue
		var nrm: Vector2 = Vector2(-dir.y, dir.x).normalized()
		var d_norm: Vector2 = dir / slen
		for side: float in [-1.0, 1.0]:
			var steps: int = maxi(1, int(slen / 26.0))
			for s: int in range(steps):
				var t: float = (float(s) + 0.5) / float(steps)
				var base: Vector2 = a + d_norm * (t * slen)
				var c: Vector2 = base + nrm * (side * (half_w + 8.0))
				if not _is_clear(c, 5.8):
					continue
				var too_close: bool = false
				for ex: Vector2 in placed:
					if c.distance_to(ex) < 13.5:
						too_close = true
						break
				if too_close:
					continue
				placed.append(c)
				var w: float = 8.4 if (house_idx % 2 == 0) else 6.8
				var d: float = 7.0
				var h: float = 3.8 if (house_idx % 3 != 0) else 6.2
				var yaw: float = atan2(d_norm.y, d_norm.x)
				var right: Vector2 = Vector2(cos(yaw), sin(yaw))
				var fwd: Vector2 = Vector2(-sin(yaw), cos(yaw))
				var poly: PackedVector2Array = PackedVector2Array([
					c - right * (w * 0.5) - fwd * (d * 0.5),
					c + right * (w * 0.5) - fwd * (d * 0.5),
					c + right * (w * 0.5) + fwd * (d * 0.5),
					c - right * (w * 0.5) + fwd * (d * 0.5),
				])
				var wc: Color = wall_colors[house_idx % wall_colors.size()]
				if house_idx % 2 == 0:
					# Sloped Mangalore-tile pitched roof Tamil Nadu house
					_extrude_poly(st_walls, poly, 0.0, h, wc, wc)
					var r0: Vector2 = c - right * (w * 0.55)
					var r1: Vector2 = c + right * (w * 0.55)
					var ridge_h: float = h + 1.8
					var e0: Vector2 = poly[0]
					var e1: Vector2 = poly[1]
					var e2: Vector2 = poly[2]
					var e3: Vector2 = poly[3]
					_add_quad(st_roofs, Vector3(e0.x, h, e0.y), Vector3(e1.x, h, e1.y), Vector3(r1.x, ridge_h, r1.y), Vector3(r0.x, ridge_h, r0.y), tile_red)
					_add_quad(st_roofs, Vector3(e2.x, h, e2.y), Vector3(e3.x, h, e3.y), Vector3(r0.x, ridge_h, r0.y), Vector3(r1.x, ridge_h, r1.y), tile_red)
					_add_tri(st_roofs, Vector3(e3.x, h, e3.y), Vector3(e0.x, h, e0.y), Vector3(r0.x, ridge_h, r0.y), wc)
					_add_tri(st_roofs, Vector3(e1.x, h, e1.y), Vector3(e2.x, h, e2.y), Vector3(r1.x, ridge_h, r1.y), wc)
				else:
					# Flat terrace house / small shop
					_extrude_poly(st_walls, poly, 0.0, h, wc, flat_grey)
					if shop_idx < FICTIONAL_SHOPS.size():
						var lbl: Label3D = Label3D.new()
						lbl.text = FICTIONAL_SHOPS[shop_idx]
						lbl.font_size = 34
						lbl.pixel_size = 0.032
						lbl.modulate = Color(1.0, 0.96, 0.78, 1.0)
						lbl.outline_size = 8
						lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
						lbl.position = Vector3(c.x, h + 1.0, c.y)
						art_group.add_child(lbl)
						shop_idx += 1
				house_idx += 1
				if house_idx >= 34:
					break
			if house_idx >= 34:
				break

	stats_artistic_houses = house_idx
	if house_idx > 0:
		var mat: StandardMaterial3D = _make_mat(Color.WHITE, 0.88, 0.0, true)
		mat.vertex_color_use_as_albedo = true
		_finish_mesh(st_walls, art_group, "ArtisticTNHouses", mat, true)
		_finish_mesh(st_roofs, art_group, "ArtisticTNHouseRoofs", mat, true)


func _build_artistic_coconut_palms() -> void:
	var art_group: Node3D = _get_or_create_group("Artistic_Fill")
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 608301  # Kattumannarkoil pincode for deterministic placement

	var palm_transforms: Array[Transform3D] = []
	var attempts: int = 0
	while palm_transforms.size() < 75 and attempts < 600:
		attempts += 1
		var p: Vector2 = Vector2(rng.randf_range(-230.0, 230.0), rng.randf_range(-230.0, 230.0))
		if not _is_clear(p, 5.5):
			continue
		var yaw: float = rng.randf_range(0.0, TAU)
		var tilt: float = rng.randf_range(0.05, 0.14)
		var s: float = rng.randf_range(0.85, 1.32)
		var b: Basis = Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, tilt)
		b = b.scaled(Vector3(s, s, s))
		palm_transforms.append(Transform3D(b, Vector3(p.x, 0.0, p.y)))

	stats_palms = palm_transforms.size()
	if palm_transforms.is_empty():
		return

	# Trunk mesh (1 draw call for all palms)
	var trunk_mesh: CylinderMesh = CylinderMesh.new()
	trunk_mesh.top_radius = 0.18
	trunk_mesh.bottom_radius = 0.34
	trunk_mesh.height = 10.5
	trunk_mesh.radial_segments = 6
	var trunk_mat: StandardMaterial3D = _make_mat(Color(0.45, 0.35, 0.24, 1.0), 0.95)
	trunk_mesh.material = trunk_mat

	var trunk_mm: MultiMesh = MultiMesh.new()
	trunk_mm.transform_format = MultiMesh.TRANSFORM_3D
	trunk_mm.mesh = trunk_mesh
	trunk_mm.instance_count = palm_transforms.size()
	for i: int in range(palm_transforms.size()):
		var t: Transform3D = palm_transforms[i]
		t.origin += t.basis * Vector3(0.0, 5.25, 0.0)
		trunk_mm.set_instance_transform(i, t)

	var trunk_mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	trunk_mmi.name = "CoconutTrunks"
	trunk_mmi.multimesh = trunk_mm
	trunk_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	art_group.add_child(trunk_mmi)

	# Frond crown mesh (7 arching blades in 1 single ArrayMesh, 1 MultiMesh draw call!)
	var st_frond: SurfaceTool = SurfaceTool.new()
	st_frond.begin(Mesh.PRIMITIVE_TRIANGLES)
	var frond_col: Color = Color(0.20, 0.48, 0.18, 1.0)
	var frond_tip_col: Color = Color(0.30, 0.56, 0.20, 1.0)
	for f: int in range(7):
		var a: float = float(f) * TAU / 7.0
		var dir: Vector3 = Vector3(cos(a), 0.0, sin(a))
		var side: Vector3 = Vector3(-dir.z, 0.0, dir.x)
		var p0: Vector3 = Vector3(0.0, 0.0, 0.0)
		var p1l: Vector3 = dir * 1.9 + Vector3(0.0, 0.85, 0.0) + side * 0.55
		var p1r: Vector3 = dir * 1.9 + Vector3(0.0, 0.85, 0.0) - side * 0.55
		var p2: Vector3 = dir * 4.2 + Vector3(0.0, -0.75, 0.0)
		_add_tri(st_frond, p0, p1l, p1r, frond_col)
		_add_tri(st_frond, p1l, p2, p1r, frond_tip_col)
	st_frond.generate_normals()
	var crown_mesh: ArrayMesh = st_frond.commit()
	var frond_mat: StandardMaterial3D = _make_mat(Color.WHITE, 0.85, 0.0, true)
	frond_mat.vertex_color_use_as_albedo = true
	crown_mesh.surface_set_material(0, frond_mat)

	var crown_mm: MultiMesh = MultiMesh.new()
	crown_mm.transform_format = MultiMesh.TRANSFORM_3D
	crown_mm.mesh = crown_mesh
	crown_mm.instance_count = palm_transforms.size()
	for i: int in range(palm_transforms.size()):
		var t: Transform3D = palm_transforms[i]
		t.origin += t.basis * Vector3(0.0, 10.4, 0.0)
		crown_mm.set_instance_transform(i, t)

	var crown_mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	crown_mmi.name = "CoconutCrowns"
	crown_mmi.multimesh = crown_mm
	crown_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	art_group.add_child(crown_mmi)
