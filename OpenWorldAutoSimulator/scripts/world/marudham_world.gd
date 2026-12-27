extends Node3D
## Playable fictional town "Marudham" inspired by Kattumannarkoil.
## Reuses the <=1K procedural textures (CC0-compatible) and architectural builders
## from the street visual upgrade, adding full StaticBody3D collisions (layer 1)
## for ground, buildings, walls, arches, bus stand, vehicles, poles, water edge, and map bounds.

const TEX_DIR: String = "res://textures/kmk/"

@onready var world_env: WorldEnvironment = $WorldEnvironment
@onready var sun_light: DirectionalLight3D = $SunLight
@onready var world_root: Node3D = $WorldRoot

# Spawn spot: clear sidewalk/forecourt beside Marudham Bus Stand facing straight through the Temple Arch to the Gopuram.
const SPAWN_POS: Vector3 = Vector3(6.6, 0.12, -16.0)
const SPAWN_YAW_DEG: float = 98.0

var _mat_road: StandardMaterial3D
var _mat_ground: StandardMaterial3D
var _mat_paddy: StandardMaterial3D
var _mat_sidewalk: StandardMaterial3D
var _mat_stone: StandardMaterial3D
var _mat_tile_roof: StandardMaterial3D
var _mat_awning: StandardMaterial3D
var _mat_wood: StandardMaterial3D
var _mat_dark: StandardMaterial3D
var _mat_metal: StandardMaterial3D
var _mat_wire: StandardMaterial3D
var _mat_gold: StandardMaterial3D
var _mat_water: StandardMaterial3D
var _mat_plaster_cache: Dictionary = {}


func _ready() -> void:
	_init_environment()
	_init_materials()
	_build_playable_town()


func get_spawn_position() -> Vector3:
	return SPAWN_POS


func get_spawn_yaw_deg() -> float:
	return SPAWN_YAW_DEG


func _init_environment() -> void:
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky: Sky = Sky.new()
	var pano: PanoramaSkyMaterial = PanoramaSkyMaterial.new()
	pano.panorama = load(TEX_DIR + "tex_sky_kmk.png") as Texture2D
	sky.sky_material = pano
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.36
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.72
	env.fog_enabled = true
	env.fog_light_color = Color(0.70, 0.75, 0.78, 1.0)
	env.fog_density = 0.0042
	env.fog_sky_affect = 0.15
	world_env.environment = env

	sun_light.light_color = Color(1.0, 0.94, 0.84, 1.0)
	sun_light.light_energy = 0.92
	sun_light.shadow_enabled = true


func _load_tex(fname: String) -> Texture2D:
	return load(TEX_DIR + fname) as Texture2D


func _init_materials() -> void:
	_mat_road = StandardMaterial3D.new()
	_mat_road.albedo_texture = _load_tex("tex_road_albedo.png")
	_mat_road.normal_enabled = true
	_mat_road.normal_texture = _load_tex("tex_road_normal.png")
	_mat_road.normal_scale = 0.28
	_mat_road.roughness = 0.94
	_mat_road.uv1_scale = Vector3(1.0, 10.0, 1.0)

	_mat_ground = StandardMaterial3D.new()
	_mat_ground.albedo_texture = _load_tex("tex_ground_albedo.png")
	_mat_ground.normal_enabled = true
	_mat_ground.normal_texture = _load_tex("tex_ground_normal.png")
	_mat_ground.normal_scale = 0.65
	_mat_ground.roughness = 0.96
	_mat_ground.uv1_scale = Vector3(22.0, 22.0, 1.0)

	_mat_paddy = _flat_mat(Color(0.28, 0.44, 0.18, 1.0), 0.96)

	_mat_sidewalk = StandardMaterial3D.new()
	_mat_sidewalk.albedo_color = Color(0.76, 0.74, 0.70, 1.0)
	_mat_sidewalk.albedo_texture = _load_tex("tex_sidewalk_albedo.png")
	_mat_sidewalk.roughness = 0.94
	_mat_sidewalk.uv1_scale = Vector3(2.0, 14.0, 1.0)

	_mat_stone = StandardMaterial3D.new()
	_mat_stone.albedo_texture = _load_tex("tex_temple_stone.png")
	_mat_stone.normal_enabled = true
	_mat_stone.normal_texture = _load_tex("tex_temple_normal.png")
	_mat_stone.normal_scale = 1.0
	_mat_stone.roughness = 0.88
	_mat_stone.uv1_scale = Vector3(1.5, 1.5, 1.0)

	_mat_tile_roof = StandardMaterial3D.new()
	_mat_tile_roof.albedo_texture = _load_tex("tex_mangalore_tile.png")
	_mat_tile_roof.normal_enabled = true
	_mat_tile_roof.normal_texture = _load_tex("tex_mangalore_normal.png")
	_mat_tile_roof.normal_scale = 1.15
	_mat_tile_roof.roughness = 0.82
	_mat_tile_roof.uv1_scale = Vector3(3.0, 2.0, 1.0)

	_mat_awning = StandardMaterial3D.new()
	_mat_awning.albedo_texture = _load_tex("tex_shop_corrugated.png")
	_mat_awning.roughness = 0.55
	_mat_awning.metallic = 0.25
	_mat_awning.cull_mode = BaseMaterial3D.CULL_DISABLED

	_mat_wood = _flat_mat(Color(0.28, 0.16, 0.09, 1.0), 0.78)
	_mat_dark = _flat_mat(Color(0.09, 0.08, 0.08, 1.0), 0.92)
	_mat_metal = _flat_mat(Color(0.22, 0.24, 0.26, 1.0), 0.5, 0.55)
	_mat_wire = _flat_mat(Color(0.08, 0.08, 0.09, 1.0), 0.9)
	_mat_gold = _flat_mat(Color(0.84, 0.66, 0.18, 1.0), 0.35, 0.65)
	_mat_water = _flat_mat(Color(0.14, 0.36, 0.46, 1.0), 0.22, 0.12)


func _flat_mat(col: Color, rough: float = 0.85, metal: float = 0.0) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	return m


func _plaster_mat(col: Color) -> StandardMaterial3D:
	var key: String = col.to_html(false)
	if _mat_plaster_cache.has(key):
		return _mat_plaster_cache[key] as StandardMaterial3D
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = col
	m.albedo_texture = _load_tex("tex_wall_plaster.png")
	m.normal_enabled = true
	m.normal_texture = _load_tex("tex_wall_normal.png")
	m.normal_scale = 0.55
	m.roughness = 0.9
	m.uv1_scale = Vector3(1.5, 1.5, 1.0)
	_mat_plaster_cache[key] = m
	return m


func _add_col_box(parent: Node3D, size: Vector3, pos: Vector3, rot_deg: Vector3 = Vector3.ZERO, col_name: String = "") -> StaticBody3D:
	var sb: StaticBody3D = StaticBody3D.new()
	sb.collision_layer = 1
	sb.collision_mask = 0
	if col_name != "":
		sb.name = col_name
	sb.position = pos
	sb.rotation_degrees = rot_deg
	var cs: CollisionShape3D = CollisionShape3D.new()
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	sb.add_child(cs)
	parent.add_child(sb)
	return sb


func _add_col_cyl(parent: Node3D, radius: float, height: float, pos: Vector3) -> StaticBody3D:
	var sb: StaticBody3D = StaticBody3D.new()
	sb.collision_layer = 1
	sb.collision_mask = 0
	sb.position = pos
	var cs: CollisionShape3D = CollisionShape3D.new()
	var shape: CylinderShape3D = CylinderShape3D.new()
	shape.radius = radius
	shape.height = height
	cs.shape = shape
	sb.add_child(cs)
	parent.add_child(sb)
	return sb


func _add_box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO, cast_sh: bool = true, lod_end: float = 0.0, collide: bool = false) -> MeshInstance3D:
	var bm: BoxMesh = BoxMesh.new()
	bm.size = size
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_sh else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if lod_end > 0.0:
		mi.visibility_range_end = lod_end
		mi.visibility_range_end_margin = 6.0
	parent.add_child(mi)
	if collide:
		_add_col_box(parent, size, pos, rot_deg)
	return mi


func _add_cyl(parent: Node3D, r_top: float, r_bot: float, h: float, segs: int, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO, cast_sh: bool = true, lod_end: float = 0.0, collide: bool = false) -> MeshInstance3D:
	var cm: CylinderMesh = CylinderMesh.new()
	cm.top_radius = r_top
	cm.bottom_radius = r_bot
	cm.height = h
	cm.radial_segments = segs
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_sh else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if lod_end > 0.0:
		mi.visibility_range_end = lod_end
		mi.visibility_range_end_margin = 6.0
	parent.add_child(mi)
	if collide:
		_add_col_cyl(parent, maxf(r_top, r_bot), h, pos)
	return mi


func _add_sign_panel(parent: Node3D, tex_name: String, size: Vector2, pos: Vector3, rot_y_deg: float) -> void:
	var holder: Node3D = Node3D.new()
	holder.position = pos
	holder.rotation_degrees.y = rot_y_deg
	parent.add_child(holder)

	_add_box(holder, Vector3(size.x + 0.14, size.y + 0.14, 0.12), Vector3.ZERO, _mat_metal, Vector3.ZERO, false, 120.0)

	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_texture = _load_tex(tex_name)
	m.roughness = 0.65
	var qm: QuadMesh = QuadMesh.new()
	qm.size = size
	var face: MeshInstance3D = MeshInstance3D.new()
	face.mesh = qm
	face.material_override = m
	face.position = Vector3(0.0, 0.0, 0.075)
	face.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	face.visibility_range_end = 120.0
	holder.add_child(face)


func _build_playable_town() -> void:
	# 1. Ground plane (solid layer-1 collider top at y = 0.0) + lush delta paddy backdrop outside town
	_add_box(world_root, Vector3(320.0, 0.2, 320.0), Vector3(0.0, -0.1, 0.0), _mat_ground, Vector3.ZERO, false, 0.0, true)
	# Surrounding paddy fields beyond the town boundaries (visual delta flavor)
	_add_box(world_root, Vector3(320.0, 0.04, 80.0), Vector3(-10.0, -0.01, -98.0), _mat_paddy, Vector3.ZERO, false)
	_add_box(world_root, Vector3(320.0, 0.04, 80.0), Vector3(-10.0, -0.01, 98.0), _mat_paddy, Vector3.ZERO, false)
	_add_box(world_root, Vector3(75.0, 0.04, 240.0), Vector3(-124.0, -0.01, 0.0), _mat_paddy, Vector3.ZERO, false)

	# Main N-S road (solid top at y = 0.04) & sidewalks (solid top at y = 0.08 — low step-up friendly!)
	_add_box(world_root, Vector3(10.0, 0.04, 116.0), Vector3(0.0, 0.02, 0.0), _mat_road, Vector3.ZERO, false, 0.0, true)
	_add_box(world_root, Vector3(2.8, 0.08, 116.0), Vector3(-6.4, 0.04, 0.0), _mat_sidewalk, Vector3.ZERO, false, 0.0, true)
	_add_box(world_root, Vector3(2.8, 0.08, 116.0), Vector3(6.4, 0.04, 0.0), _mat_sidewalk, Vector3.ZERO, false, 0.0, true)

	# Temple lane branching West at z = -14 toward the Gopuram
	var lane_mat: StandardMaterial3D = _mat_road.duplicate() as StandardMaterial3D
	lane_mat.uv1_scale = Vector3(1.0, 4.5, 1.0)
	_add_box(world_root, Vector3(7.6, 0.045, 46.0), Vector3(-27.0, 0.022, -14.0), lane_mat, Vector3(0.0, 90.0, 0.0), false, 0.0, true)

	# Reservoir water east of bus stand + stone embankment wall + tall invisible water-edge barrier
	_build_reservoir_and_edges(world_root)

	# 2. Temple compound wall, walkable carved entrance arch & walkable 7-tier Rajagopuram
	_build_temple_arch(world_root, Vector3(-9.0, 0.0, -14.0))
	_build_detailed_gopuram(world_root, Vector3(-48.0, 0.0, -14.0))
	_build_temple_wall(world_root, Vector3(-48.0, 0.0, -14.0))

	# 3. East side: Marudham Bus Stand (walkable open shelter!) + commercial shopfronts
	_build_bus_stand(world_root, Vector3(16.0, 0.0, 4.0))
	_build_shop_row(world_root, Vector3(10.8, 0.0, -30.0), -90.0, ["sign_kaveri.png", "sign_vannam.png"])
	_build_shop_row(world_root, Vector3(10.8, 0.0, 34.0), -90.0, ["sign_cholan.png", "sign_delta.png"])

	# 4. West side: detailed Tamil Nadu houses (solid walls, compound walls, open gates)
	_build_modern_tn_house(world_root, Vector3(-13.5, 0.0, -29.0), 90.0, Color(0.20, 0.60, 0.56, 1.0), Color(0.84, 0.40, 0.18, 1.0), Color(0.82, 0.72, 0.72, 1.0))
	_build_tiled_house(world_root, Vector3(-13.5, 0.0, -42.5), 90.0, Color(0.84, 0.76, 0.60, 1.0), Color(0.76, 0.68, 0.56, 1.0))
	_build_modern_tn_house(world_root, Vector3(-13.5, 0.0, -1.0), 90.0, Color(0.84, 0.78, 0.66, 1.0), Color(0.74, 0.28, 0.22, 1.0), Color(0.80, 0.76, 0.70, 1.0))
	_build_shop_row(world_root, Vector3(-11.0, 0.0, 14.0), 90.0, ["sign_ponni.png", "sign_kaveri.png"])
	_build_tiled_house(world_root, Vector3(-13.5, 0.0, 29.0), 90.0, Color(0.80, 0.70, 0.58, 1.0), Color(0.70, 0.62, 0.52, 1.0))
	_build_modern_tn_house(world_root, Vector3(-13.5, 0.0, 42.5), 90.0, Color(0.66, 0.76, 0.72, 1.0), Color(0.78, 0.60, 0.28, 1.0), Color(0.76, 0.74, 0.68, 1.0))

	# 5. Street props: electric poles, wires & vehicles (all solid)
	_build_electric_poles_and_wires(world_root)
	_build_street_vehicles(world_root)

	# 6. Coconut palms (2 LODs + thin trunk colliders) & shade trees
	_build_coconut_palms_lod(world_root)
	_build_shade_trees(world_root)

	# 7. Invisible outer map perimeter walls so player cannot leave the town
	_add_col_box(world_root, Vector3(120.0, 5.0, 1.2), Vector3(-24.0, 2.5, -54.0), Vector3.ZERO, "BoundNorth")
	_add_col_box(world_root, Vector3(120.0, 5.0, 1.2), Vector3(-24.0, 2.5, 54.0), Vector3.ZERO, "BoundSouth")
	_add_col_box(world_root, Vector3(1.2, 5.0, 112.0), Vector3(-84.5, 2.5, 0.0), Vector3.ZERO, "BoundWest")


func _build_reservoir_and_edges(parent: Node3D) -> void:
	# Water body east of the bus stand (west edge at x = 36.0)
	_add_box(parent, Vector3(60.0, 0.05, 120.0), Vector3(66.0, 0.02, -4.0), _mat_water, Vector3.ZERO, false)
	# Distant green far bank so the reservoir feels grounded against the delta horizon
	_add_box(parent, Vector3(24.0, 0.35, 130.0), Vector3(106.0, 0.12, -4.0), _mat_paddy, Vector3.ZERO, false)
	# Properly UV-tiled granite embankment curb along the entire water edge
	var bank_stone: StandardMaterial3D = _mat_stone.duplicate() as StandardMaterial3D
	bank_stone.uv1_scale = Vector3(16.0, 0.6, 1.0)
	_add_box(parent, Vector3(0.9, 0.75, 116.0), Vector3(35.6, 0.375, 0.0), bank_stone, Vector3.ZERO, true, 0.0, false)
	# Water edge corner stone posts for clear visual readability
	for pz: float in [-48.0, -32.0, -16.0, 0.0, 16.0, 32.0, 48.0]:
		_add_box(parent, Vector3(1.1, 1.05, 1.1), Vector3(35.6, 0.525, pz), _mat_stone, Vector3.ZERO, false, 110.0)
	# Solid water-edge barrier so player cannot walk or jump into the reservoir
	_add_col_box(parent, Vector3(1.0, 4.5, 120.0), Vector3(35.6, 2.25, 0.0), Vector3.ZERO, "WaterEdgeBarrier")


func _build_temple_wall(parent: Node3D, gop_pos: Vector3) -> void:
	var white_wall: StandardMaterial3D = _plaster_mat(Color(0.82, 0.77, 0.68, 1.0))
	var red_band: StandardMaterial3D = _plaster_mat(Color(0.58, 0.20, 0.16, 1.0))
	for z_off: float in [-26.0, 26.0]:
		_add_box(parent, Vector3(0.8, 3.8, 38.0), gop_pos + Vector3(0.0, 1.9, z_off), white_wall, Vector3.ZERO, true, 0.0, true)
		_add_box(parent, Vector3(0.86, 1.25, 38.0), gop_pos + Vector3(0.0, 0.625, z_off), red_band, Vector3.ZERO, false)
	# Courtyard floor behind gopuram (solid at y = 0.12)
	_add_box(parent, Vector3(36.0, 0.12, 60.0), gop_pos + Vector3(-18.0, 0.06, 0.0), _mat_stone, Vector3.ZERO, false, 0.0, true)
	# Back & side temple courtyard enclosure walls
	_add_box(parent, Vector3(0.9, 3.8, 60.0), gop_pos + Vector3(-36.0, 1.9, 0.0), white_wall, Vector3.ZERO, true, 0.0, true)
	_add_box(parent, Vector3(36.0, 3.8, 0.9), gop_pos + Vector3(-18.0, 1.9, -30.0), white_wall, Vector3.ZERO, true, 0.0, true)
	_add_box(parent, Vector3(36.0, 3.8, 0.9), gop_pos + Vector3(-18.0, 1.9, 30.0), white_wall, Vector3.ZERO, true, 0.0, true)


func _build_temple_arch(parent: Node3D, pos: Vector3) -> void:
	var arch: Node3D = Node3D.new()
	arch.name = "TempleEntranceArch"
	arch.position = pos
	parent.add_child(arch)

	var mat_red: StandardMaterial3D = _plaster_mat(Color(0.58, 0.22, 0.17, 1.0))
	var mat_ochre: StandardMaterial3D = _plaster_mat(Color(0.76, 0.58, 0.24, 1.0))
	# Two square pillars flanking the walkable lane (center opening 6.7m wide stays open!)
	for side_z: float in [-3.9, 3.9]:
		_add_box(arch, Vector3(1.1, 0.8, 1.1), Vector3(0.0, 0.4, side_z), _mat_stone)
		_add_box(arch, Vector3(0.85, 3.8, 0.85), Vector3(0.0, 2.7, side_z), mat_red)
		_add_box(arch, Vector3(0.95, 0.55, 0.95), Vector3(0.0, 2.4, side_z), mat_ochre, Vector3.ZERO, false)
		_add_box(arch, Vector3(1.15, 0.45, 1.15), Vector3(0.0, 4.82, side_z), _mat_stone, Vector3.ZERO, false)
		_add_col_box(arch, Vector3(1.15, 5.0, 1.15), Vector3(0.0, 2.5, side_z))

	# Overhead lintel beam & carved shrine canopy (solid so camera stops at arch header)
	_add_box(arch, Vector3(1.3, 0.75, 9.2), Vector3(0.0, 5.42, 0.0), _mat_stone, Vector3.ZERO, true, 0.0, true)
	_add_box(arch, Vector3(1.5, 0.22, 9.5), Vector3(0.0, 5.9, 0.0), _mat_stone, Vector3.ZERO, false)
	for nz: float in [-2.6, 0.0, 2.6]:
		var nw: float = 2.0 if nz == 0.0 else 1.5
		_add_box(arch, Vector3(1.05, 1.35, nw), Vector3(0.0, 6.68, nz), _mat_stone)
		_add_box(arch, Vector3(1.18, 0.22, nw + 0.34), Vector3(0.0, 7.45, nz), mat_ochre, Vector3.ZERO, false)
		_add_box(arch, Vector3(1.12, 0.92, nw - 0.42), Vector3(0.0, 6.58, nz), _mat_dark, Vector3.ZERO, false, 110.0)
		_add_cyl(arch, 0.04, 0.14, 0.55, 6, Vector3(0.0, 7.82, nz), _mat_gold, Vector3.ZERO, false, 110.0)


func _build_detailed_gopuram(parent: Node3D, pos: Vector3) -> void:
	var gop: Node3D = Node3D.new()
	gop.name = "DetailedGopuram"
	gop.position = pos
	parent.add_child(gop)

	var tier_cols: Array[Color] = [
		Color(0.62, 0.56, 0.46, 1.0),
		Color(0.58, 0.52, 0.44, 1.0),
		Color(0.64, 0.44, 0.34, 1.0),
		Color(0.66, 0.56, 0.36, 1.0),
		Color(0.46, 0.54, 0.52, 1.0),
		Color(0.66, 0.50, 0.34, 1.0),
		Color(0.70, 0.62, 0.46, 1.0),
	]
	# Granite base gateway — split colliders leave the 4.4 m central tunnel walkable into the courtyard!
	_add_box(gop, Vector3(10.4, 7.4, 15.6), Vector3(0.0, 3.7, 0.0), _mat_stone)
	_add_col_box(gop, Vector3(10.4, 7.4, 5.6), Vector3(0.0, 3.7, -5.0), Vector3.ZERO, "GopuramLeftWing")
	_add_col_box(gop, Vector3(10.4, 7.4, 5.6), Vector3(0.0, 3.7, 5.0), Vector3.ZERO, "GopuramRightWing")
	_add_col_box(gop, Vector3(10.4, 2.2, 4.6), Vector3(0.0, 6.3, 0.0), Vector3.ZERO, "GopuramArchHeader")

	_add_box(gop, Vector3(11.0, 0.55, 16.4), Vector3(0.0, 7.65, 0.0), _mat_stone, Vector3.ZERO, false)
	_add_box(gop, Vector3(10.6, 5.2, 4.4), Vector3(0.0, 2.6, 0.0), _mat_dark, Vector3.ZERO, false)
	for pz: float in [-6.4, -3.4, 3.4, 6.4]:
		_add_box(gop, Vector3(10.8, 7.0, 0.75), Vector3(0.0, 3.6, pz), _plaster_mat(Color(0.66, 0.58, 0.48, 1.0)), Vector3.ZERO, false, 160.0)

	var y: float = 7.9
	var w_list: Array[float] = [14.2, 12.6, 11.0, 9.5, 8.1, 6.8, 5.6]
	var d_list: Array[float] = [9.2, 8.1, 7.0, 6.0, 5.1, 4.3, 3.5]
	var h_list: Array[float] = [3.1, 2.8, 2.55, 2.3, 2.05, 1.85, 1.65]
	for t: int in range(7):
		var tmat: StandardMaterial3D = _plaster_mat(tier_cols[t])
		_add_box(gop, Vector3(d_list[t], h_list[t], w_list[t]), Vector3(0.0, y + h_list[t] * 0.5, 0.0), tmat)
		_add_box(gop, Vector3(d_list[t] + 0.55, 0.36, w_list[t] + 0.55), Vector3(0.0, y + h_list[t] + 0.16, 0.0), _mat_stone, Vector3.ZERO, false)
		var niches: int = 5 if t < 4 else 3
		for n_idx: int in range(niches):
			var nz: float = lerpf(-w_list[t] * 0.36, w_list[t] * 0.36, float(n_idx) / float(maxi(1, niches - 1)))
			_add_box(gop, Vector3(0.7, h_list[t] * 0.72, 0.95), Vector3(d_list[t] * 0.5 + 0.28, y + h_list[t] * 0.44, nz), _mat_stone, Vector3.ZERO, false, 150.0)
			_add_box(gop, Vector3(0.78, 0.32, 1.1), Vector3(d_list[t] * 0.5 + 0.28, y + h_list[t] * 0.84, nz), _plaster_mat(Color(0.76, 0.58, 0.26, 1.0)), Vector3.ZERO, false, 130.0)
		y += h_list[t] + 0.34

	_add_cyl(gop, 1.55, 1.55, 6.2, 12, Vector3(0.0, y + 0.65, 0.0), _mat_stone, Vector3(90.0, 0.0, 0.0))
	for k: int in range(7):
		var kz: float = lerpf(-2.4, 2.4, float(k) / 6.0)
		_add_cyl(gop, 0.05, 0.22, 1.25, 6, Vector3(0.0, y + 2.55, kz), _mat_gold, Vector3.ZERO, false, 180.0)


func _build_tiled_house(parent: Node3D, pos: Vector3, yaw_deg: float, wall_col: Color, compound_col: Color) -> void:
	var h: Node3D = Node3D.new()
	h.position = pos
	h.rotation_degrees.y = yaw_deg
	parent.add_child(h)

	var wmat: StandardMaterial3D = _plaster_mat(wall_col)
	var cmat: StandardMaterial3D = _plaster_mat(compound_col)

	# Compound wall with open front gate (solid walls & pillars)
	_add_box(h, Vector3(4.2, 1.65, 0.32), Vector3(-3.3, 0.825, 5.4), cmat, Vector3.ZERO, true, 0.0, true)
	_add_box(h, Vector3(4.2, 1.65, 0.32), Vector3(3.3, 0.825, 5.4), cmat, Vector3.ZERO, true, 0.0, true)
	_add_box(h, Vector3(0.55, 2.05, 0.55), Vector3(-1.3, 1.025, 5.4), _mat_stone, Vector3.ZERO, false, 95.0, true)
	_add_box(h, Vector3(0.55, 2.05, 0.55), Vector3(1.3, 1.025, 5.4), _mat_stone, Vector3.ZERO, false, 95.0, true)
	_add_box(h, Vector3(0.32, 1.5, 9.2), Vector3(-5.25, 0.75, 0.9), cmat, Vector3.ZERO, false, 0.0, true)
	_add_box(h, Vector3(0.32, 1.5, 9.2), Vector3(5.25, 0.75, 0.9), cmat, Vector3.ZERO, false, 0.0, true)

	# Solid house body & raised plinth
	_add_box(h, Vector3(9.6, 0.45, 7.6), Vector3(0.0, 0.225, -0.4), _mat_stone, Vector3.ZERO, false)
	_add_box(h, Vector3(9.2, 3.6, 6.2), Vector3(0.0, 2.25, -1.0), wmat, Vector3.ZERO, true, 0.0, true)
	_add_box(h, Vector3(9.4, 0.42, 2.0), Vector3(0.0, 0.21, 3.0), _mat_sidewalk, Vector3.ZERO, false)
	_add_box(h, Vector3(2.4, 0.22, 0.7), Vector3(0.0, 0.11, 4.25), _mat_stone, Vector3.ZERO, false, 80.0)
	for px: float in [-4.0, -1.5, 1.5, 4.0]:
		_add_box(h, Vector3(0.28, 3.0, 0.28), Vector3(px, 1.9, 3.7), _plaster_mat(Color(0.86, 0.80, 0.70, 1.0)), Vector3.ZERO, false, 95.0, true)

	_add_box(h, Vector3(1.55, 2.35, 0.16), Vector3(0.0, 1.62, 2.15), _mat_wood, Vector3.ZERO, false)
	_add_box(h, Vector3(1.22, 2.1, 0.12), Vector3(0.0, 1.58, 2.22), _flat_mat(Color(0.38, 0.22, 0.11, 1.0), 0.7), Vector3.ZERO, false, 85.0)

	for wx: float in [-2.85, 2.85]:
		_add_box(h, Vector3(1.45, 1.35, 0.14), Vector3(wx, 2.05, 2.15), _mat_dark, Vector3.ZERO, false)
		_add_box(h, Vector3(1.62, 0.14, 0.48), Vector3(wx, 2.8, 2.32), _mat_stone, Vector3.ZERO, false, 90.0)
		_add_box(h, Vector3(1.55, 0.08, 0.18), Vector3(wx, 2.05, 2.21), _mat_metal, Vector3.ZERO, false, 80.0)

	_add_box(h, Vector3(10.6, 0.22, 5.2), Vector3(0.0, 4.9, 1.35), _mat_tile_roof, Vector3(26.0, 0.0, 0.0))
	_add_box(h, Vector3(10.6, 0.22, 4.9), Vector3(0.0, 4.9, -3.05), _mat_tile_roof, Vector3(-26.0, 0.0, 0.0))
	_add_box(h, Vector3(10.7, 0.24, 0.42), Vector3(0.0, 5.95, -0.9), _plaster_mat(Color(0.56, 0.22, 0.15, 1.0)), Vector3.ZERO, false)


func _build_modern_tn_house(parent: Node3D, pos: Vector3, yaw_deg: float, primary_col: Color, accent_col: Color, compound_col: Color) -> void:
	var h: Node3D = Node3D.new()
	h.position = pos
	h.rotation_degrees.y = yaw_deg
	parent.add_child(h)

	var pmat: StandardMaterial3D = _plaster_mat(primary_col)
	var amat: StandardMaterial3D = _plaster_mat(accent_col)
	var cmat: StandardMaterial3D = _plaster_mat(compound_col)
	var trim: StandardMaterial3D = _plaster_mat(Color(0.86, 0.84, 0.78, 1.0))

	# Front compound wall + closed metal gate (all solid)
	_add_box(h, Vector3(4.0, 1.85, 0.34), Vector3(-3.4, 0.925, 5.6), cmat, Vector3.ZERO, true, 0.0, true)
	_add_box(h, Vector3(4.0, 1.85, 0.34), Vector3(3.4, 0.925, 5.6), cmat, Vector3.ZERO, true, 0.0, true)
	_add_box(h, Vector3(0.6, 2.25, 0.6), Vector3(-1.3, 1.125, 5.6), trim, Vector3.ZERO, false, 95.0, true)
	_add_box(h, Vector3(0.6, 2.25, 0.6), Vector3(1.3, 1.125, 5.6), trim, Vector3.ZERO, false, 95.0, true)
	_add_box(h, Vector3(2.2, 1.5, 0.08), Vector3(0.0, 0.95, 5.6), _mat_metal, Vector3.ZERO, false, 85.0, true)

	# Ground & first floor solid volumes (stops both player & camera SpringArm3D)
	_add_box(h, Vector3(9.8, 3.3, 7.6), Vector3(0.0, 1.65, -0.4), pmat, Vector3.ZERO, true, 0.0, true)
	_add_box(h, Vector3(10.2, 0.32, 8.2), Vector3(0.0, 3.38, -0.1), trim, Vector3.ZERO, false)
	_add_box(h, Vector3(9.8, 3.2, 6.2), Vector3(0.0, 5.1, -1.1), pmat, Vector3.ZERO, true, 0.0, true)
	_add_box(h, Vector3(3.12, 6.7, 7.9), Vector3(-3.6, 3.35, -0.25), amat, Vector3.ZERO, true, 0.0, true)

	_add_box(h, Vector3(10.4, 0.34, 8.4), Vector3(0.0, 6.82, 0.0), trim)
	_add_box(h, Vector3(10.2, 0.85, 0.25), Vector3(0.0, 7.38, 3.95), trim, Vector3.ZERO, false)
	_add_box(h, Vector3(3.4, 2.2, 3.0), Vector3(-2.6, 7.95, -2.0), trim, Vector3.ZERO, false)
	for rx: float in [-4.4, 4.4]:
		_add_box(h, Vector3(0.26, 0.85, 0.26), Vector3(rx, 7.35, 3.2), _mat_stone, Vector3.ZERO, false, 95.0)

	_add_box(h, Vector3(6.4, 0.92, 0.22), Vector3(1.5, 3.98, 3.65), amat, Vector3.ZERO, false)
	_add_box(h, Vector3(6.2, 0.08, 0.14), Vector3(1.5, 4.65, 3.65), _mat_metal, Vector3.ZERO, false, 85.0)
	for rx: float in [-1.0, 0.0, 1.0, 2.0, 3.0, 4.0]:
		_add_box(h, Vector3(0.06, 0.55, 0.06), Vector3(rx, 4.4, 3.65), _mat_metal, Vector3.ZERO, false, 75.0)

	_add_box(h, Vector3(1.5, 2.35, 0.14), Vector3(1.2, 1.18, 3.45), _mat_wood, Vector3.ZERO, false)
	_add_box(h, Vector3(1.3, 2.15, 0.14), Vector3(1.2, 4.62, 2.05), _mat_wood, Vector3.ZERO, false)
	for wpos: Vector3 in [Vector3(3.4, 1.85, 3.45), Vector3(3.4, 5.1, 2.05), Vector3(-0.7, 1.85, 3.45), Vector3(-3.6, 5.1, 3.74)]:
		_add_box(h, Vector3(1.4, 1.25, 0.14), wpos, _mat_dark, Vector3.ZERO, false)
		_add_box(h, Vector3(1.68, 0.14, 0.52), wpos + Vector3(0.0, 0.72, 0.18), trim, Vector3.ZERO, false, 90.0)
		_add_box(h, Vector3(1.36, 0.07, 0.08), wpos + Vector3(0.0, 0.0, 0.09), _mat_metal, Vector3.ZERO, false, 75.0)


func _build_bus_stand(parent: Node3D, pos: Vector3) -> void:
	var bs: Node3D = Node3D.new()
	bs.name = "BusStand"
	bs.position = pos
	parent.add_child(bs)

	# Solid concrete apron matching main road edge (top at y = 0.14)
	_add_box(bs, Vector3(22.0, 0.14, 42.0), Vector3(2.0, 0.07, 0.0), _mat_sidewalk, Vector3.ZERO, false, 0.0, true)
	# Canopy roof (solid so camera stops below roof)
	_add_box(bs, Vector3(10.5, 0.42, 34.0), Vector3(0.5, 5.2, 0.0), _plaster_mat(Color(0.84, 0.80, 0.76, 1.0)), Vector3.ZERO, true, 0.0, true)
	_add_box(bs, Vector3(4.2, 0.16, 34.4), Vector3(-5.6, 4.45, 0.0), _mat_awning, Vector3(0.0, 0.0, 14.0), false)
	# Solid structural pillars (wide bays stay walkable inside shelter)
	for pz: float in [-14.0, -7.0, 0.0, 7.0, 14.0]:
		_add_box(bs, Vector3(0.45, 5.0, 0.45), Vector3(-3.8, 2.5, pz), _plaster_mat(Color(0.76, 0.72, 0.66, 1.0)), Vector3.ZERO, false, 0.0, true)
		_add_box(bs, Vector3(0.45, 5.0, 0.45), Vector3(4.4, 2.5, pz), _plaster_mat(Color(0.76, 0.72, 0.66, 1.0)), Vector3.ZERO, false, 0.0, true)
	# Solid back wall
	_add_box(bs, Vector3(0.4, 4.2, 32.0), Vector3(5.2, 2.1, 0.0), _plaster_mat(Color(0.86, 0.80, 0.74, 1.0)), Vector3.ZERO, true, 0.0, true)
	_add_sign_panel(bs, "sign_bus_stand.png", Vector2(7.8, 1.9), Vector3(-4.95, 6.25, -4.0), -90.0)


func _build_shop_row(parent: Node3D, pos: Vector3, yaw_deg: float, signs: Array[String]) -> void:
	var row: Node3D = Node3D.new()
	row.position = pos
	row.rotation_degrees.y = yaw_deg
	parent.add_child(row)

	var body_colors: Array[Color] = [
		Color(0.86, 0.82, 0.74, 1.0),
		Color(0.80, 0.74, 0.64, 1.0),
	]
	for i: int in range(signs.size()):
		var sx: float = -4.2 + float(i) * 8.4
		_add_box(row, Vector3(8.0, 4.2, 6.6), Vector3(sx, 2.1, -0.5), _plaster_mat(body_colors[i % body_colors.size()]), Vector3.ZERO, true, 0.0, true)
		_add_box(row, Vector3(5.4, 2.75, 0.2), Vector3(sx, 1.55, 2.86), _mat_dark, Vector3.ZERO, false)
		_add_box(row, Vector3(7.6, 0.26, 1.1), Vector3(sx, 0.13, 3.3), _mat_stone, Vector3.ZERO, false, 90.0)
		_add_box(row, Vector3(7.8, 0.1, 2.2), Vector3(sx, 3.15, 3.7), _mat_awning, Vector3(16.0, 0.0, 0.0), false)
		for px: float in [sx - 3.4, sx + 3.4]:
			_add_cyl(row, 0.05, 0.05, 2.9, 6, Vector3(px, 1.45, 4.5), _mat_metal, Vector3.ZERO, false, 85.0)
		_add_sign_panel(row, signs[i], Vector2(5.6, 1.4), Vector3(sx, 4.25, 2.95), 0.0)


func _build_electric_poles_and_wires(parent: Node3D) -> void:
	var pole_mat: StandardMaterial3D = _plaster_mat(Color(0.56, 0.54, 0.50, 1.0))
	var west_xs: Array[Vector3] = []
	var east_xs: Array[Vector3] = []
	for z: float in [-42.0, -24.0, -6.0, 12.0, 30.0, 46.0]:
		var wp: Vector3 = Vector3(-5.8, 0.0, z)
		var ep: Vector3 = Vector3(5.8, 0.0, z)
		west_xs.append(wp)
		east_xs.append(ep)
		for p: Vector3 in [wp, ep]:
			var side_sign: float = 1.0 if p.x < 0.0 else -1.0
			_add_cyl(parent, 0.11, 0.18, 9.2, 6, p + Vector3(0.0, 4.6, 0.0), pole_mat, Vector3.ZERO, true, 0.0, true)
			_add_box(parent, Vector3(1.8, 0.12, 0.12), p + Vector3(0.0, 8.6, 0.0), _mat_metal, Vector3.ZERO, false, 110.0)
			_add_box(parent, Vector3(1.4, 0.08, 0.08), p + Vector3(side_sign * 0.65, 7.6, 0.0), _mat_metal, Vector3(0.0, 0.0, -side_sign * 14.0), false, 100.0)
			_add_box(parent, Vector3(0.45, 0.16, 0.25), p + Vector3(side_sign * 1.3, 7.75, 0.0), _flat_mat(Color(0.75, 0.74, 0.70, 1.0), 0.5), Vector3.ZERO, false, 95.0)

	var hm: Vector3 = Vector3(6.2, 0.0, -10.5)
	_add_cyl(parent, 0.14, 0.28, 16.5, 8, hm + Vector3(0.0, 8.25, 0.0), _mat_metal, Vector3.ZERO, true, 0.0, true)
	_add_cyl(parent, 1.1, 1.1, 0.22, 8, hm + Vector3(0.0, 16.5, 0.0), _mat_metal, Vector3.ZERO, false)

	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in range(west_xs.size() - 1):
		for ox: float in [-0.75, 0.0, 0.75]:
			_add_sag_wire(st, west_xs[i] + Vector3(ox, 8.65, 0.0), west_xs[i + 1] + Vector3(ox, 8.65, 0.0), 0.55)
			_add_sag_wire(st, east_xs[i] + Vector3(ox, 8.65, 0.0), east_xs[i + 1] + Vector3(ox, 8.65, 0.0), 0.55)
	for i: int in [1, 3, 4]:
		_add_sag_wire(st, west_xs[i] + Vector3(0.6, 8.45, 0.0), east_xs[i] + Vector3(-0.6, 8.45, 0.0), 0.65)
	st.generate_normals()
	var wmi: MeshInstance3D = MeshInstance3D.new()
	wmi.name = "OverheadWires"
	wmi.mesh = st.commit()
	wmi.material_override = _mat_wire
	wmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wmi.visibility_range_end = 115.0
	parent.add_child(wmi)


func _add_sag_wire(st: SurfaceTool, a: Vector3, b: Vector3, sag: float) -> void:
	var segs: int = 6
	var r: float = 0.025
	var up: Vector3 = Vector3(0.0, r, 0.0)
	for s: int in range(segs):
		var t0: float = float(s) / float(segs)
		var t1: float = float(s + 1) / float(segs)
		var p0: Vector3 = a.lerp(b, t0) - Vector3(0.0, sin(t0 * PI) * sag, 0.0)
		var p1: Vector3 = a.lerp(b, t1) - Vector3(0.0, sin(t1 * PI) * sag, 0.0)
		st.add_vertex(p0 - up)
		st.add_vertex(p1 - up)
		st.add_vertex(p1 + up)
		st.add_vertex(p0 - up)
		st.add_vertex(p1 + up)
		st.add_vertex(p0 + up)


func _build_street_vehicles(parent: Node3D) -> void:
	# Green/cream town bus parked at Marudham Bus Stand bay (solid)
	var bus: Node3D = Node3D.new()
	bus.name = "TownBus"
	bus.position = Vector3(9.4, 0.14, 1.5)
	parent.add_child(bus)
	_add_box(bus, Vector3(2.45, 2.55, 8.8), Vector3(0.0, 1.7, 0.0), _flat_mat(Color(0.14, 0.42, 0.24, 1.0), 0.55), Vector3.ZERO, true, 0.0, true)
	_add_box(bus, Vector3(2.5, 0.62, 8.84), Vector3(0.0, 2.25, 0.0), _flat_mat(Color(0.86, 0.84, 0.74, 1.0), 0.6), Vector3.ZERO, false)
	for wz: float in [-2.8, 2.8]:
		_add_box(bus, Vector3(2.56, 0.76, 0.92), Vector3(0.0, 0.4, wz), _mat_dark, Vector3.ZERO, false)

	# Auto-rickshaw parked along main road shoulder (solid)
	var auto: Node3D = Node3D.new()
	auto.name = "AutoRickshaw"
	auto.position = Vector3(3.6, 0.04, -22.5)
	auto.rotation_degrees.y = 180.0
	parent.add_child(auto)
	_add_box(auto, Vector3(1.3, 1.0, 2.4), Vector3(0.0, 0.7, 0.0), _flat_mat(Color(0.12, 0.12, 0.13, 1.0), 0.7), Vector3.ZERO, true, 0.0, true)
	_add_box(auto, Vector3(1.26, 0.68, 2.15), Vector3(0.0, 1.52, -0.08), _flat_mat(Color(0.88, 0.70, 0.14, 1.0), 0.55), Vector3.ZERO, false)


func _build_coconut_palms_lod(parent: Node3D) -> void:
	var spots: Array[Vector3] = [
		Vector3(-24.0, 0.0, -34.0), Vector3(-28.0, 0.0, -44.0),
		Vector3(-22.0, 0.0, 4.0), Vector3(-26.0, 0.0, 22.0),
		Vector3(-28.0, 0.0, -24.0), Vector3(-34.0, 0.0, 2.0),
		Vector3(-39.0, 0.0, -34.0), Vector3(-42.0, 0.0, 10.0),
		Vector3(24.0, 0.0, -24.0), Vector3(26.0, 0.0, -40.0),
		Vector3(28.0, 0.0, 22.0), Vector3(26.0, 0.0, 38.0),
		Vector3(33.0, 0.0, -14.0), Vector3(33.0, 0.0, 8.0),
		Vector3(33.0, 0.0, 28.0), Vector3(33.0, 0.0, -32.0),
		Vector3(-18.0, 0.0, -52.0), Vector3(14.0, 0.0, -50.0),
	]

	var trunk_mat: StandardMaterial3D = _flat_mat(Color(0.38, 0.30, 0.21, 1.0), 0.95)
	var frond_mat: StandardMaterial3D = _flat_mat(Color.WHITE, 0.82)
	frond_mat.vertex_color_use_as_albedo = true
	frond_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	var trunk_lod0: ArrayMesh = _make_palm_trunk_mesh(true)
	trunk_lod0.surface_set_material(0, trunk_mat)
	var crown_lod0: ArrayMesh = _make_palm_crown_mesh(11, 2)
	crown_lod0.surface_set_material(0, frond_mat)
	var trunk_lod1: ArrayMesh = _make_palm_trunk_mesh(false)
	trunk_lod1.surface_set_material(0, trunk_mat)
	var crown_lod1: ArrayMesh = _make_palm_crown_mesh(5, 1)
	crown_lod1.surface_set_material(0, frond_mat)

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 608301
	var tfs: Array[Transform3D] = []
	for p: Vector3 in spots:
		var b: Basis = Basis(Vector3.UP, rng.randf_range(0.0, TAU))
		var s: float = rng.randf_range(0.9, 1.25)
		b = b.scaled(Vector3(s, s, s))
		tfs.append(Transform3D(b, p))
		_add_col_cyl(parent, 0.32 * s, 5.0, p + Vector3(0.0, 2.5, 0.0))

	_spawn_mm(parent, "PalmsTrunkLOD0", trunk_lod0, tfs, true, 0.0, 70.0)
	_spawn_mm(parent, "PalmsCrownLOD0", crown_lod0, tfs, false, 0.0, 70.0)
	_spawn_mm(parent, "PalmsTrunkLOD1", trunk_lod1, tfs, false, 70.0, 280.0)
	_spawn_mm(parent, "PalmsCrownLOD1", crown_lod1, tfs, false, 70.0, 280.0)


func _make_palm_trunk_mesh(curved: bool) -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs: int = 5 if curved else 2
	var sides: int = 6 if curved else 5
	var total_h: float = 11.2
	for s: int in range(segs):
		var t0: float = float(s) / float(segs)
		var t1: float = float(s + 1) / float(segs)
		var x0: float = sin(t0 * PI * 0.6) * (0.95 if curved else 0.35)
		var x1: float = sin(t1 * PI * 0.6) * (0.95 if curved else 0.35)
		var r0: float = lerpf(0.32, 0.16, t0)
		var r1: float = lerpf(0.32, 0.16, t1)
		var c0: Vector3 = Vector3(x0, t0 * total_h, 0.0)
		var c1: Vector3 = Vector3(x1, t1 * total_h, 0.0)
		for k: int in range(sides):
			var a0: float = float(k) * TAU / float(sides)
			var a1: float = float(k + 1) * TAU / float(sides)
			var v00: Vector3 = c0 + Vector3(cos(a0) * r0, 0.0, sin(a0) * r0)
			var v01: Vector3 = c0 + Vector3(cos(a1) * r0, 0.0, sin(a1) * r0)
			var v10: Vector3 = c1 + Vector3(cos(a0) * r1, 0.0, sin(a0) * r1)
			var v11: Vector3 = c1 + Vector3(cos(a1) * r1, 0.0, sin(a1) * r1)
			st.add_vertex(v00); st.add_vertex(v01); st.add_vertex(v11)
			st.add_vertex(v00); st.add_vertex(v11); st.add_vertex(v10)
	st.generate_normals()
	return st.commit()


func _make_palm_crown_mesh(fronds: int, segments: int) -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var top: Vector3 = Vector3(0.95 if segments > 1 else 0.35, 11.1, 0.0)
	var col_base: Color = Color(0.14, 0.34, 0.14, 1.0)
	var col_mid: Color = Color(0.20, 0.44, 0.16, 1.0)
	var col_tip: Color = Color(0.28, 0.50, 0.18, 1.0)
	for f: int in range(fronds):
		var a: float = float(f) * TAU / float(fronds) + (0.2 if f % 2 == 0 else 0.0)
		var dir: Vector3 = Vector3(cos(a), 0.0, sin(a))
		var side: Vector3 = Vector3(-dir.z, 0.0, dir.x)
		var droop: float = -0.35 if f % 3 == 0 else 0.15
		if segments >= 2:
			var p0: Vector3 = top
			var p1l: Vector3 = top + dir * 1.8 + Vector3(0.0, 0.95 + droop, 0.0) + side * 0.52
			var p1r: Vector3 = top + dir * 1.8 + Vector3(0.0, 0.95 + droop, 0.0) - side * 0.52
			var p2l: Vector3 = top + dir * 3.4 + Vector3(0.0, 0.25 + droop, 0.0) + side * 0.34
			var p2r: Vector3 = top + dir * 3.4 + Vector3(0.0, 0.25 + droop, 0.0) - side * 0.34
			var tip: Vector3 = top + dir * 4.7 + Vector3(0.0, -1.35 + droop, 0.0)
			st.set_color(col_base); st.add_vertex(p0)
			st.set_color(col_mid); st.add_vertex(p1l)
			st.set_color(col_mid); st.add_vertex(p1r)
			st.set_color(col_mid); st.add_vertex(p1l)
			st.set_color(col_mid); st.add_vertex(p2l)
			st.set_color(col_mid); st.add_vertex(p1r)
			st.set_color(col_mid); st.add_vertex(p1r)
			st.set_color(col_mid); st.add_vertex(p2l)
			st.set_color(col_mid); st.add_vertex(p2r)
			st.set_color(col_mid); st.add_vertex(p2l)
			st.set_color(col_tip); st.add_vertex(tip)
			st.set_color(col_mid); st.add_vertex(p2r)
		else:
			st.set_color(col_base); st.add_vertex(top)
			st.set_color(col_mid); st.add_vertex(top + dir * 2.2 + Vector3(0.0, 0.6, 0.0) + side * 0.6)
			st.set_color(col_tip); st.add_vertex(top + dir * 4.3 + Vector3(0.0, -0.9, 0.0))
	st.generate_normals()
	return st.commit()


func _spawn_mm(parent: Node3D, node_name: String, mesh: Mesh, tfs: Array[Transform3D], cast_sh: bool, vr_begin: float, vr_end: float) -> void:
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = tfs.size()
	for i: int in range(tfs.size()):
		mm.set_instance_transform(i, tfs[i])
	var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mmi.name = node_name
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_sh else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.visibility_range_begin = vr_begin
	mmi.visibility_range_end = vr_end
	parent.add_child(mmi)


func _build_shade_trees(parent: Node3D) -> void:
	var spots: Array[Vector3] = [
		Vector3(-24.0, 0.0, -7.5), Vector3(-34.0, 0.0, -21.0),
		Vector3(-36.0, 0.0, -4.0), Vector3(14.0, 0.0, -18.5),
		Vector3(24.0, 0.0, 42.0), Vector3(-26.0, 0.0, 38.0),
	]
	var trunk_mat: StandardMaterial3D = _flat_mat(Color(0.32, 0.24, 0.16, 1.0), 0.95)
	var leaf_a: StandardMaterial3D = _flat_mat(Color(0.16, 0.34, 0.14, 1.0), 0.9)
	var leaf_b: StandardMaterial3D = _flat_mat(Color(0.22, 0.42, 0.16, 1.0), 0.9)
	for p: Vector3 in spots:
		_add_cyl(parent, 0.28, 0.42, 4.2, 6, p + Vector3(0.0, 2.1, 0.0), trunk_mat, Vector3.ZERO, true, 0.0, true)
		for offset: Vector3 in [Vector3(0.0, 5.4, 0.0), Vector3(1.8, 4.7, 0.9), Vector3(-1.7, 4.8, -0.8), Vector3(0.4, 4.9, -1.6)]:
			var sm: SphereMesh = SphereMesh.new()
			sm.radius = 2.6
			sm.height = 3.4
			sm.radial_segments = 8
			sm.rings = 5
			var mi: MeshInstance3D = MeshInstance3D.new()
			mi.mesh = sm
			mi.material_override = leaf_a if offset.x >= 0.0 else leaf_b
			mi.position = p + offset
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			parent.add_child(mi)
