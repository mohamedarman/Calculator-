class_name GpuInstancingManager
extends Node3D
## Procedural 3D modelling & GPU instancing (MultiMeshInstance3D) manager:
## - Curved multi-blade wind-swaying grass/paddy clusters (~1,500 instances)
## - Organic multi-lobed roadside shrubs (~240 instances)
## - Noise-displaced granite boulders/rocks (~130 instances) with procedural PBR rock textures
## - Concrete roadside reflector bollards (~100 instances) with emissive amber bands
## - Distant rolling terrain ridge ring wrapping the town horizon for depth

var _grass_mm: MultiMeshInstance3D = null
var _shrub_mm: MultiMeshInstance3D = null
var _rock_mm: MultiMeshInstance3D = null
var _bollard_post_mm: MultiMeshInstance3D = null
var _bollard_cap_mm: MultiMeshInstance3D = null

var _grass_mat: ShaderMaterial = null
var _shrub_mat: ShaderMaterial = null
var _bollard_glow_mat: StandardMaterial3D = null

var grass_count: int = 0
var shrub_count: int = 0
var rock_count: int = 0
var bollard_count: int = 0


var _extra_excl: Array[Vector2] = []


func build(roads: Array[Dictionary], building_pts: Array[Vector2] = []) -> void:
	_extra_excl = building_pts
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 20261229
	var sway_shader: Shader = load("res://materials/foliage_sway.gdshader") as Shader

	_grass_mat = ShaderMaterial.new()
	_grass_mat.shader = sway_shader
	_grass_mat.set_shader_parameter("wind_strength", 0.14)
	_grass_mat.set_shader_parameter("wind_speed", 1.7)
	_grass_mat.set_shader_parameter("tip_tint", Color(0.95, 1.05, 0.72, 1.0))

	_shrub_mat = ShaderMaterial.new()
	_shrub_mat.shader = sway_shader
	_shrub_mat.set_shader_parameter("wind_strength", 0.06)
	_shrub_mat.set_shader_parameter("wind_speed", 1.25)
	_shrub_mat.set_shader_parameter("tip_tint", Color(0.88, 1.02, 0.78, 1.0))

	# 1. Procedural Grass & Paddy Rice Tufts
	var grass_tfs: Array[Transform3D] = []
	var grass_cols: Array[Color] = []
	var g_palette: Array[Color] = [
		Color(0.24, 0.44, 0.14, 1.0),
		Color(0.32, 0.50, 0.17, 1.0),
		Color(0.38, 0.48, 0.18, 1.0),
		Color(0.19, 0.36, 0.13, 1.0),
	]
	for _i: int in range(2800):
		if grass_tfs.size() >= 1500:
			break
		var x: float = rng.randf_range(-240.0, 240.0)
		var z: float = rng.randf_range(-260.0, 260.0)
		if _is_excluded(Vector2(x, z), roads, 6.2, 2.0):
			continue
		# Avoid asphalt/sidewalk hero strip x=[-8..+8]
		if absf(x) < 8.4 and z > -55.0 and z < 55.0:
			continue
		var sc: float = rng.randf_range(0.75, 1.55)
		var b: Basis = Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(sc, rng.randf_range(0.72, 1.45) * sc, sc))
		grass_tfs.append(Transform3D(b, Vector3(x, 0.0, z)))
		grass_cols.append(g_palette[rng.randi_range(0, g_palette.size() - 1)])
	_grass_mm = _spawn_mm_colored("InstancedGrassTufts", _make_grass_tuft_mesh(), _grass_mat, grass_tfs, grass_cols, false, 130.0)
	grass_count = grass_tfs.size()

	# 2. Procedural Multi-lobed Roadside Shrubs
	var shrub_tfs: Array[Transform3D] = []
	var shrub_cols: Array[Color] = []
	var s_palette: Array[Color] = [
		Color(0.16, 0.34, 0.14, 1.0),
		Color(0.22, 0.40, 0.15, 1.0),
		Color(0.26, 0.38, 0.16, 1.0),
	]
	for _i: int in range(1100):
		if shrub_tfs.size() >= 240:
			break
		var x: float = rng.randf_range(-220.0, 220.0)
		var z: float = rng.randf_range(-240.0, 240.0)
		if _is_excluded(Vector2(x, z), roads, 7.6, 3.0):
			continue
		if absf(x) < 10.5 and z > -58.0 and z < 58.0:
			continue
		var sc: float = rng.randf_range(0.70, 1.65)
		var b: Basis = Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(sc, sc * rng.randf_range(0.78, 1.15), sc))
		shrub_tfs.append(Transform3D(b, Vector3(x, 0.0, z)))
		shrub_cols.append(s_palette[rng.randi_range(0, s_palette.size() - 1)])
	_shrub_mm = _spawn_mm_colored("InstancedShrubs", _make_shrub_mesh(), _shrub_mat, shrub_tfs, shrub_cols, false, 150.0)
	shrub_count = shrub_tfs.size()

	# 3. Procedural Noise-Displaced Granite Boulders / Rocks (crisp 256px PBR!)
	var rock_tex: Dictionary = ProceduralTextures.make_rock_set(256)
	var rock_mat: StandardMaterial3D = StandardMaterial3D.new()
	rock_mat.albedo_texture = rock_tex["albedo"] as Texture2D
	rock_mat.normal_enabled = true
	rock_mat.normal_texture = rock_tex["normal"] as Texture2D
	rock_mat.normal_scale = 0.9
	rock_mat.roughness_texture = rock_tex["roughness"] as Texture2D
	rock_mat.roughness = 0.88
	rock_mat.vertex_color_use_as_albedo = true

	var rock_tfs: Array[Transform3D] = []
	var rock_cols: Array[Color] = []
	# Cluster natural boulders near pond embankments + scattered outskirts
	for pd: Dictionary in MarudhamMapData.get_ponds():
		var r: Rect2 = pd["rect"] as Rect2
		for _j: int in range(18):
			var side: int = rng.randi_range(0, 3)
			var px: float = 0.0
			var pz: float = 0.0
			if side == 0:
				px = rng.randf_range(r.position.x, r.end.x); pz = r.position.y - rng.randf_range(1.2, 3.2)
			elif side == 1:
				px = rng.randf_range(r.position.x, r.end.x); pz = r.end.y + rng.randf_range(1.2, 3.2)
			elif side == 2:
				px = r.position.x - rng.randf_range(1.4, 3.4); pz = rng.randf_range(r.position.y, r.end.y)
			else:
				px = r.end.x + rng.randf_range(1.2, 3.2); pz = rng.randf_range(r.position.y, r.end.y)
			if MarudhamMapData.is_near_road(Vector2(px, pz), 6.2, roads):
				continue
			# Leave Pond 1 bathing ghat steps clear
			if px > r.position.x - 5.0 and px < r.position.x + 2.0 and pz > 86.0 and pz < 104.0:
				continue
			var s: float = rng.randf_range(0.35, 1.05)
			var b: Basis = Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(s * rng.randf_range(0.9, 1.45), s * rng.randf_range(0.55, 0.92), s * rng.randf_range(0.85, 1.35)))
			rock_tfs.append(Transform3D(b, Vector3(px, -0.05 * s, pz)))
			var tone: float = rng.randf_range(0.75, 1.08)
			rock_cols.append(Color(tone, tone * 0.98, tone * 0.94, 1.0))

	for _i: int in range(600):
		if rock_tfs.size() >= 130:
			break
		var x: float = rng.randf_range(-260.0, 260.0)
		var z: float = rng.randf_range(-280.0, 280.0)
		if _is_excluded(Vector2(x, z), roads, 8.5, 2.5):
			continue
		if absf(x) < 12.0 and z > -60.0 and z < 60.0:
			continue
		var s: float = rng.randf_range(0.40, 1.30)
		var b: Basis = Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(s * rng.randf_range(0.9, 1.5), s * rng.randf_range(0.45, 0.85), s))
		rock_tfs.append(Transform3D(b, Vector3(x, -0.06 * s, z)))
		var tone: float = rng.randf_range(0.72, 1.05)
		rock_cols.append(Color(tone, tone * 0.97, tone * 0.93, 1.0))
	_rock_mm = _spawn_mm_colored("InstancedBoulders", _make_boulder_mesh(rng), rock_mat, rock_tfs, rock_cols, true, 210.0)
	rock_count = rock_tfs.size()

	# 4. Concrete Roadside Reflector Bollards (with glowing amber emissive caps!)
	var post_tfs: Array[Transform3D] = []
	var cap_tfs: Array[Transform3D] = []
	for zi: int in range(-18, 19):
		var zc: float = float(zi) * 14.0
		if absf(zc - 56.0) < 9.0 or absf(zc + 58.0) < 9.0 or absf(zc + 14.0) < 7.0:
			continue
		for side: float in [-1.0, 1.0]:
			var bx: float = side * 5.25
			if zi % 2 == 0 and absf(zc) < 52.0:
				continue # Avoid cluttering bus stand / hero shops
			post_tfs.append(Transform3D(Basis.IDENTITY, Vector3(bx, 0.36, zc)))
			cap_tfs.append(Transform3D(Basis.IDENTITY, Vector3(bx, 0.64, zc)))
	for pd: Dictionary in MarudhamMapData.get_ponds():
		var r: Rect2 = pd["rect"] as Rect2
		if str(pd["style"]) != "tank":
			continue
		for k: int in range(6):
			var bz: float = lerpf(r.position.y + 4.0, r.end.y - 4.0, float(k) / 5.0)
			if bz > 86.0 and bz < 104.0:
				continue
			post_tfs.append(Transform3D(Basis.IDENTITY, Vector3(r.position.x - 1.2, 0.36, bz)))
			cap_tfs.append(Transform3D(Basis.IDENTITY, Vector3(r.position.x - 1.2, 0.64, bz)))

	var post_mesh: CylinderMesh = CylinderMesh.new()
	post_mesh.top_radius = 0.085; post_mesh.bottom_radius = 0.11; post_mesh.height = 0.72; post_mesh.radial_segments = 8
	var post_mat: StandardMaterial3D = StandardMaterial3D.new()
	post_mat.albedo_color = Color(0.76, 0.75, 0.72, 1.0); post_mat.roughness = 0.86
	post_mesh.material = post_mat

	_bollard_glow_mat = StandardMaterial3D.new()
	_bollard_glow_mat.albedo_color = Color(1.0, 0.64, 0.12, 1.0)
	_bollard_glow_mat.emission_enabled = true
	_bollard_glow_mat.emission = Color(1.0, 0.56, 0.08, 1.0)
	_bollard_glow_mat.emission_energy_multiplier = 1.4
	_bollard_glow_mat.roughness = 0.25
	var cap_mesh: CylinderMesh = CylinderMesh.new()
	cap_mesh.top_radius = 0.092; cap_mesh.bottom_radius = 0.092; cap_mesh.height = 0.12; cap_mesh.radial_segments = 8
	cap_mesh.material = _bollard_glow_mat

	_bollard_post_mm = _spawn_mm("InstancedBollards", post_mesh, post_tfs, false, 160.0)
	_bollard_cap_mm = _spawn_mm("InstancedBollardCaps", cap_mesh, cap_tfs, false, 160.0)
	bollard_count = post_tfs.size()

	# 5. Procedural Rolling Distant Horizon Ridge Skirt (natural Cauvery delta backdrop)
	_build_horizon_ridges()


func set_density_scale(s: float) -> void:
	var sc: float = clampf(s, 0.35, 1.5)
	if _grass_mm != null:
		_grass_mm.visibility_range_end = 130.0 * sc
		if _grass_mm.multimesh != null:
			_grass_mm.multimesh.visible_instance_count = int(clampf(float(grass_count) * minf(sc, 1.0), 180.0, float(grass_count)))
	if _shrub_mm != null:
		_shrub_mm.visibility_range_end = 175.0 * sc
		if _shrub_mm.multimesh != null:
			_shrub_mm.multimesh.visible_instance_count = int(clampf(float(shrub_count) * minf(sc, 1.0), 40.0, float(shrub_count)))
	if _rock_mm != null:
		_rock_mm.visibility_range_end = 210.0 * sc


func set_weather(wetness: float, wind_mult: float, night_factor: float) -> void:
	if _grass_mat != null:
		_grass_mat.set_shader_parameter("wetness", wetness)
		_grass_mat.set_shader_parameter("wind_strength", 0.14 * wind_mult)
	if _shrub_mat != null:
		_shrub_mat.set_shader_parameter("wetness", wetness)
		_shrub_mat.set_shader_parameter("wind_strength", 0.06 * wind_mult)
	if _bollard_glow_mat != null:
		_bollard_glow_mat.emission_energy_multiplier = lerpf(0.35, 2.8, night_factor)


func _is_excluded(p: Vector2, roads: Array[Dictionary], road_pad: float, pond_pad: float) -> bool:
	if MarudhamMapData.is_near_road(p, road_pad, roads):
		return true
	if MarudhamMapData.TEMPLE_RECT.grow(3.5).has_point(p):
		return true
	if MarudhamMapData.is_inside_civic_landmark(p, 4.0):
		return true
	for bp: Vector2 in _extra_excl:
		if p.distance_to(bp) < 8.8:
			return true
	for pd: Dictionary in MarudhamMapData.get_ponds():
		var r: Rect2 = pd["rect"] as Rect2
		if r.grow(pond_pad).has_point(p):
			return true
	return false


func _make_grass_tuft_mesh() -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in range(3):
		var a: float = float(i) * (PI / 3.0)
		var dx: float = cos(a) * 0.34
		var dz: float = sin(a) * 0.34
		var bend_x: float = -sin(a) * 0.10
		var bend_z: float = cos(a) * 0.10
		var h: float = 0.56 + float(i % 2) * 0.12
		# Lower quad -> tapered tip blade
		st.set_color(Color(0.55, 0.55, 0.55, 1.0))
		st.add_vertex(Vector3(-dx, 0.0, -dz))
		st.add_vertex(Vector3(dx, 0.0, dz))
		st.set_color(Color(1.0, 1.0, 1.0, 1.0))
		st.add_vertex(Vector3(dx * 0.45 + bend_x, h * 0.62, dz * 0.45 + bend_z))

		st.set_color(Color(0.55, 0.55, 0.55, 1.0))
		st.add_vertex(Vector3(-dx, 0.0, -dz))
		st.set_color(Color(1.0, 1.0, 1.0, 1.0))
		st.add_vertex(Vector3(dx * 0.45 + bend_x, h * 0.62, dz * 0.45 + bend_z))
		st.add_vertex(Vector3(-dx * 0.45 + bend_x, h * 0.62, -dz * 0.45 + bend_z))

		st.add_vertex(Vector3(-dx * 0.45 + bend_x, h * 0.62, -dz * 0.45 + bend_z))
		st.add_vertex(Vector3(dx * 0.45 + bend_x, h * 0.62, dz * 0.45 + bend_z))
		st.add_vertex(Vector3(bend_x * 2.2, h, bend_z * 2.2))
	st.generate_normals()
	return st.commit()


func _make_shrub_mesh() -> ArrayMesh:
	# Multi-lobed organic bush built from offset low-poly icosphere-like rings
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lobes: Array[Dictionary] = [
		{"c": Vector3(0.0, 0.46, 0.0), "r": Vector3(0.72, 0.56, 0.68)},
		{"c": Vector3(0.45, 0.34, 0.25), "r": Vector3(0.48, 0.42, 0.46)},
		{"c": Vector3(-0.42, 0.32, -0.22), "r": Vector3(0.50, 0.40, 0.48)},
		{"c": Vector3(0.18, 0.28, -0.44), "r": Vector3(0.44, 0.36, 0.42)},
	]
	for l: Dictionary in lobes:
		var c: Vector3 = l["c"] as Vector3
		var r: Vector3 = l["r"] as Vector3
		_append_ellipsoid(st, c, r, 7, 5)
	st.generate_normals()
	return st.commit()


func _make_boulder_mesh(rng: RandomNumberGenerator) -> ArrayMesh:
	var n: FastNoiseLite = FastNoiseLite.new()
	n.seed = rng.randi_range(1, 99999)
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = 1.65
	n.fractal_octaves = 3
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs: int = 10
	var rings: int = 7
	for ry: int in range(rings):
		var v0: float = float(ry) / float(rings)
		var v1: float = float(ry + 1) / float(rings)
		var phi0: float = v0 * PI
		var phi1: float = v1 * PI
		for rx: int in range(segs):
			var u0: float = float(rx) / float(segs)
			var u1: float = float(rx + 1) / float(segs)
			var p00: Vector3 = _rock_pt(n, phi0, u0 * TAU)
			var p10: Vector3 = _rock_pt(n, phi0, u1 * TAU)
			var p11: Vector3 = _rock_pt(n, phi1, u1 * TAU)
			var p01: Vector3 = _rock_pt(n, phi1, u0 * TAU)
			st.set_color(_ao_col(p00.y)); st.set_uv(Vector2(u0, v0)); st.add_vertex(p00)
			st.set_color(_ao_col(p11.y)); st.set_uv(Vector2(u1, v1)); st.add_vertex(p11)
			st.set_color(_ao_col(p10.y)); st.set_uv(Vector2(u1, v0)); st.add_vertex(p10)
			st.set_color(_ao_col(p00.y)); st.set_uv(Vector2(u0, v0)); st.add_vertex(p00)
			st.set_color(_ao_col(p01.y)); st.set_uv(Vector2(u0, v1)); st.add_vertex(p01)
			st.set_color(_ao_col(p11.y)); st.set_uv(Vector2(u1, v1)); st.add_vertex(p11)
	st.generate_normals()
	return st.commit()


func _rock_pt(n: FastNoiseLite, phi: float, theta: float) -> Vector3:
	var dir: Vector3 = Vector3(sin(phi) * cos(theta), cos(phi), sin(phi) * sin(theta))
	var d: float = 0.72 + (n.get_noise_3d(dir.x, dir.y, dir.z) * 0.5 + 0.5) * 0.42
	var y: float = maxf(dir.y * d * 0.85, -0.18)
	return Vector3(dir.x * d, y + 0.18, dir.z * d)


func _ao_col(y: float) -> Color:
	var t: float = clampf(y * 1.1 + 0.35, 0.48, 1.0)
	return Color(t, t, t, 1.0)


func _append_ellipsoid(st: SurfaceTool, c: Vector3, r: Vector3, segs: int, rings: int) -> void:
	for ry: int in range(rings):
		var phi0: float = (float(ry) / float(rings)) * PI
		var phi1: float = (float(ry + 1) / float(rings)) * PI
		for rx: int in range(segs):
			var th0: float = (float(rx) / float(segs)) * TAU
			var th1: float = (float(rx + 1) / float(segs)) * TAU
			var p00: Vector3 = c + Vector3(sin(phi0) * cos(th0) * r.x, cos(phi0) * r.y, sin(phi0) * sin(th0) * r.z)
			var p10: Vector3 = c + Vector3(sin(phi0) * cos(th1) * r.x, cos(phi0) * r.y, sin(phi0) * sin(th1) * r.z)
			var p11: Vector3 = c + Vector3(sin(phi1) * cos(th1) * r.x, cos(phi1) * r.y, sin(phi1) * sin(th1) * r.z)
			var p01: Vector3 = c + Vector3(sin(phi1) * cos(th0) * r.x, cos(phi1) * r.y, sin(phi1) * sin(th0) * r.z)
			st.set_color(_ao_col(p00.y)); st.add_vertex(p00)
			st.set_color(_ao_col(p11.y)); st.add_vertex(p11)
			st.set_color(_ao_col(p10.y)); st.add_vertex(p10)
			st.set_color(_ao_col(p00.y)); st.add_vertex(p00)
			st.set_color(_ao_col(p01.y)); st.add_vertex(p01)
			st.set_color(_ao_col(p11.y)); st.add_vertex(p11)


func _build_horizon_ridges() -> void:
	# Soft distant Cauvery delta treeline/ridge hills encircling the flat town beyond ±520 m
	var n: FastNoiseLite = FastNoiseLite.new()
	n.seed = 3309
	n.frequency = 0.008
	n.fractal_octaves = 3
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps: int = 72
	var r_in: float = 520.0
	var r_mid: float = 680.0
	var r_out: float = 880.0
	for i: int in range(steps):
		var a0: float = float(i) * TAU / float(steps)
		var a1: float = float(i + 1) * TAU / float(steps)
		var h0: float = 10.0 + maxf(0.0, n.get_noise_2d(cos(a0) * 180.0, sin(a0) * 180.0) + 0.35) * 38.0
		var h1: float = 10.0 + maxf(0.0, n.get_noise_2d(cos(a1) * 180.0, sin(a1) * 180.0) + 0.35) * 38.0
		var p_in0: Vector3 = Vector3(cos(a0) * r_in, -0.5, sin(a0) * r_in)
		var p_in1: Vector3 = Vector3(cos(a1) * r_in, -0.5, sin(a1) * r_in)
		var p_m0: Vector3 = Vector3(cos(a0) * r_mid, h0, sin(a0) * r_mid)
		var p_m1: Vector3 = Vector3(cos(a1) * r_mid, h1, sin(a1) * r_mid)
		var p_o0: Vector3 = Vector3(cos(a0) * r_out, -2.0, sin(a0) * r_out)
		var p_o1: Vector3 = Vector3(cos(a1) * r_out, -2.0, sin(a1) * r_out)
		var c_low: Color = Color(0.24, 0.33, 0.21, 1.0)
		var c_top: Color = Color(0.32, 0.42, 0.29, 1.0)
		st.set_color(c_low); st.add_vertex(p_in0); st.set_color(c_top); st.add_vertex(p_m1); st.set_color(c_top); st.add_vertex(p_m0)
		st.set_color(c_low); st.add_vertex(p_in0); st.set_color(c_low); st.add_vertex(p_in1); st.set_color(c_top); st.add_vertex(p_m1)
		st.set_color(c_top); st.add_vertex(p_m0); st.set_color(c_low); st.add_vertex(p_o1); st.set_color(c_low); st.add_vertex(p_o0)
		st.set_color(c_top); st.add_vertex(p_m0); st.set_color(c_top); st.add_vertex(p_m1); st.set_color(c_low); st.add_vertex(p_o1)
	st.generate_normals()
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.96
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = "HorizonRidges"
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _spawn_mm(nm: String, mesh: Mesh, tfs: Array[Transform3D], cast_sh: bool, vr_end: float) -> MultiMeshInstance3D:
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = tfs.size()
	for i: int in range(tfs.size()):
		mm.set_instance_transform(i, tfs[i])
	var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mmi.name = nm
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_sh else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.visibility_range_end = vr_end
	add_child(mmi)
	return mmi


func _spawn_mm_colored(nm: String, mesh: Mesh, mat: Material, tfs: Array[Transform3D], cols: Array[Color], cast_sh: bool, vr_end: float) -> MultiMeshInstance3D:
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = tfs.size()
	for i: int in range(tfs.size()):
		mm.set_instance_transform(i, tfs[i])
		mm.set_instance_color(i, cols[i])
	var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mmi.name = nm
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_sh else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.visibility_range_end = vr_end
	add_child(mmi)
	return mmi
