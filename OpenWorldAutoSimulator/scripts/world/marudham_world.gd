extends Node3D
## Whole-town playable world builder for "Marudham" (fictional town inspired by Kattumannarkoil).
## Combines the detailed hero street core (Bus Stand, Temple Arch, 7-tier Gopuram, textured TN houses & shops)
## with a full ~720x820 m town grid (Vellaiyur NW, Kizhakkur NE, East Avenue, Kurunji SW, 3 ponds,
## Marudham Lodge, Delta Diner, and surrounding checkered Cauvery-delta paddy fields).
## All surroundings use MultiMeshInstance3D batching (~12 extra draw calls) for 30 FPS on 4 GB RAM Android.

const TEX_DIR: String = "res://textures/kmk/"

@onready var world_env: WorldEnvironment = $WorldEnvironment
@onready var sun_light: DirectionalLight3D = $SunLight
@onready var world_root: Node3D = $WorldRoot

var _static_batch: StaticBody3D = null
var _roads: Array[Dictionary] = []

var _mat_road: StandardMaterial3D
var _mat_road_flat: StandardMaterial3D
var _mat_ground: StandardMaterial3D
var _mat_paddy_mm: StandardMaterial3D
var _mat_sidewalk: StandardMaterial3D
var _mat_stone: StandardMaterial3D
var _mat_tile_roof: StandardMaterial3D
var _mat_tile_mm: StandardMaterial3D
var _mat_wall_mm: StandardMaterial3D
var _mat_flat_roof_mm: StandardMaterial3D
var _mat_compound_mm: StandardMaterial3D
var _mat_awning: StandardMaterial3D
var _mat_wood: StandardMaterial3D
var _mat_dark: StandardMaterial3D
var _mat_metal: StandardMaterial3D
var _mat_wire: StandardMaterial3D
var _mat_gold: StandardMaterial3D
var _mat_water: StandardMaterial3D
var _mat_plaster_cache: Dictionary = {}

var _mat_road_shader: ShaderMaterial = null
var _road_mats: Array[ShaderMaterial] = []
var _water_mats: Array[ShaderMaterial] = []
var _water_meshes: Array[MeshInstance3D] = []
var _instancing: GpuInstancingManager = null
var _emissive: EmissiveLightsManager = null

# Stats exposed for verification script
var _placed_building_pts: Array[Vector2] = []
var enterable_spots: Array[Dictionary] = []
var generated_house_count: int = 0
var generated_palm_count: int = 0
var generated_shade_count: int = 0
var generated_collider_count: int = 0


func _ready() -> void:
	_roads = MarudhamMapData.get_roads()
	_init_environment()
	_init_materials()
	_static_batch = StaticBody3D.new()
	_static_batch.name = "TownStaticColliders"
	_static_batch.collision_layer = 1
	_static_batch.collision_mask = 0
	world_root.add_child(_static_batch)
	_build_whole_town()


func get_spawn_position() -> Vector3:
	return MarudhamMapData.SPAWN_POS


func get_spawn_yaw_deg() -> float:
	return MarudhamMapData.SPAWN_YAW_DEG


func get_enterable_spots() -> Array[Dictionary]:
	return enterable_spots


func get_stats() -> Dictionary:
	return {
		"houses": generated_house_count,
		"palms": generated_palm_count,
		"shade_trees": generated_shade_count,
		"colliders": generated_collider_count,
		"enterable_spots": enterable_spots.size(),
		"instanced_grass": _instancing.grass_count if _instancing != null else 0,
		"instanced_shrubs": _instancing.shrub_count if _instancing != null else 0,
		"instanced_boulders": _instancing.rock_count if _instancing != null else 0,
		"instanced_bollards": _instancing.bollard_count if _instancing != null else 0,
	}


func get_water_meshes() -> Array[MeshInstance3D]:
	return _water_meshes


func get_water_materials() -> Array[ShaderMaterial]:
	return _water_mats


func get_road_materials() -> Array[ShaderMaterial]:
	return _road_mats


func get_instancing_manager() -> GpuInstancingManager:
	return _instancing


func get_emissive_manager() -> EmissiveLightsManager:
	return _emissive


func _init_environment() -> void:
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky: Sky = Sky.new()
	var pano: PanoramaSkyMaterial = PanoramaSkyMaterial.new()
	var hdri: Texture2D = load("res://textures/pbr/belfast_sunset_puresky_1k.hdr") as Texture2D
	pano.panorama = hdri if hdri != null else load(TEX_DIR + "tex_sky_kmk.png") as Texture2D
	sky.sky_material = pano
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.36
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.66
	env.fog_enabled = true
	env.fog_light_color = Color(0.84, 0.70, 0.56, 1.0)
	env.fog_density = 0.0011
	env.fog_sky_affect = 0.14
	world_env.environment = env

	sun_light.rotation_degrees = Vector3(-19.0, -34.0, 0.0)
	sun_light.light_color = Color(1.0, 0.80, 0.56, 1.0)
	sun_light.light_energy = 0.96
	sun_light.shadow_enabled = true
	sun_light.shadow_blur = 1.4
	sun_light.directional_shadow_max_distance = 160.0


func _load_tex(fname: String) -> Texture2D:
	return load(TEX_DIR + fname) as Texture2D


func _init_materials() -> void:
	_mat_road = StandardMaterial3D.new()
	_mat_road.albedo_texture = load("res://textures/pbr/asphalt_02_diff_1k.jpg") as Texture2D
	_mat_road.albedo_color = Color(0.56, 0.56, 0.58, 1.0)
	_mat_road.normal_enabled = true
	_mat_road.normal_texture = load("res://textures/pbr/asphalt_02_nor_1k.jpg") as Texture2D
	_mat_road.normal_scale = 0.92
	_mat_road.roughness_texture = load("res://textures/pbr/asphalt_02_rough_1k.jpg") as Texture2D
	_mat_road.roughness = 0.72
	_mat_road.metallic = 0.08
	_mat_road.uv1_scale = Vector3(1.2, 6.0, 1.0)
	_mat_road.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC

	_mat_road_flat = StandardMaterial3D.new()
	_mat_road_flat.albedo_texture = load("res://textures/pbr/asphalt_02_diff_1k.jpg") as Texture2D
	_mat_road_flat.albedo_color = Color(0.62, 0.62, 0.64, 1.0)
	_mat_road_flat.roughness = 0.78
	_mat_road_flat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC

	var asp_proc: Dictionary = ProceduralTextures.make_asphalt_set(512)
	_mat_road_shader = ShaderMaterial.new()
	_mat_road_shader.shader = load("res://materials/world_road.gdshader") as Shader
	var road_diff: Texture2D = load("res://textures/pbr/asphalt_02_diff_1k.jpg") as Texture2D
	var road_nor: Texture2D = load("res://textures/pbr/asphalt_02_nor_1k.jpg") as Texture2D
	var road_rgh: Texture2D = load("res://textures/pbr/asphalt_02_rough_1k.jpg") as Texture2D
	_mat_road_shader.set_shader_parameter("albedo_tex", road_diff if road_diff != null else asp_proc["albedo"])
	_mat_road_shader.set_shader_parameter("normal_tex", road_nor if road_nor != null else asp_proc["normal"])
	_mat_road_shader.set_shader_parameter("rough_tex", road_rgh if road_rgh != null else asp_proc["roughness"])
	_mat_road_shader.set_shader_parameter("tint", Color(0.38, 0.39, 0.42, 1.0))
	_road_mats = [_mat_road_shader]

	_mat_ground = StandardMaterial3D.new()
	_mat_ground.albedo_texture = load("res://textures/pbr/aerial_grass_rock_diff_1k.jpg") as Texture2D
	_mat_ground.albedo_color = Color(0.84, 0.80, 0.68, 1.0)
	_mat_ground.roughness = 0.96
	_mat_ground.uv1_scale = Vector3(48.0, 48.0, 1.0)
	_mat_ground.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC

	_mat_paddy_mm = _flat_mat(Color.WHITE, 0.95)
	_mat_paddy_mm.vertex_color_use_as_albedo = true

	_mat_sidewalk = StandardMaterial3D.new()
	_mat_sidewalk.albedo_texture = load("res://textures/pbr/concrete_pavers_02_diff_1k.jpg") as Texture2D
	_mat_sidewalk.albedo_color = Color(0.84, 0.80, 0.74, 1.0)
	_mat_sidewalk.normal_enabled = true
	_mat_sidewalk.normal_texture = load("res://textures/pbr/concrete_pavers_02_nor_1k.jpg") as Texture2D
	_mat_sidewalk.normal_scale = 0.72
	_mat_sidewalk.roughness = 0.88
	_mat_sidewalk.uv1_scale = Vector3(1.6, 18.0, 1.0)
	_mat_sidewalk.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC

	_mat_stone = StandardMaterial3D.new()
	_mat_stone.albedo_texture = _load_tex("tex_temple_stone.png")
	_mat_stone.normal_enabled = true
	_mat_stone.normal_texture = _load_tex("tex_temple_normal.png")
	_mat_stone.normal_scale = 1.08
	_mat_stone.roughness = 0.88
	_mat_stone.uv1_scale = Vector3(1.5, 1.5, 1.0)
	_mat_stone.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC

	_mat_tile_roof = StandardMaterial3D.new()
	_mat_tile_roof.albedo_texture = _load_tex("tex_mangalore_tile.png")
	_mat_tile_roof.normal_enabled = true
	_mat_tile_roof.normal_texture = _load_tex("tex_mangalore_normal.png")
	_mat_tile_roof.normal_scale = 1.2
	_mat_tile_roof.roughness = 0.82
	_mat_tile_roof.uv1_scale = Vector3(3.0, 2.0, 1.0)
	_mat_tile_roof.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC

	_mat_tile_mm = StandardMaterial3D.new()
	_mat_tile_mm.albedo_texture = _load_tex("tex_mangalore_tile.png")
	_mat_tile_mm.roughness = 0.86
	_mat_tile_mm.vertex_color_use_as_albedo = true
	_mat_tile_mm.uv1_scale = Vector3(2.0, 1.5, 1.0)
	_mat_tile_mm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC

	_mat_wall_mm = StandardMaterial3D.new()
	_mat_wall_mm.albedo_texture = _load_tex("tex_wall_plaster.png")
	_mat_wall_mm.roughness = 0.91
	_mat_wall_mm.vertex_color_use_as_albedo = true
	_mat_wall_mm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC

	_mat_flat_roof_mm = _flat_mat(Color.WHITE, 0.90)
	_mat_flat_roof_mm.vertex_color_use_as_albedo = true

	_mat_compound_mm = _flat_mat(Color.WHITE, 0.92)
	_mat_compound_mm.vertex_color_use_as_albedo = true

	_mat_awning = StandardMaterial3D.new()
	_mat_awning.albedo_texture = _load_tex("tex_shop_corrugated.png")
	_mat_awning.roughness = 0.55
	_mat_awning.metallic = 0.25
	_mat_awning.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mat_awning.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC

	_mat_wood = _flat_mat(Color(0.28, 0.16, 0.09, 1.0), 0.78)
	_mat_dark = _flat_mat(Color(0.09, 0.08, 0.08, 1.0), 0.92)
	_mat_metal = _flat_mat(Color(0.22, 0.24, 0.26, 1.0), 0.5, 0.55)
	_mat_wire = _flat_mat(Color(0.08, 0.08, 0.09, 1.0), 0.9)
	_mat_gold = _flat_mat(Color(0.84, 0.66, 0.18, 1.0), 0.35, 0.65)
	_mat_water = _flat_mat(Color(0.11, 0.27, 0.36, 1.0), 0.20, 0.14)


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
	m.normal_scale = 0.60
	m.roughness = 0.9
	m.uv1_scale = Vector3(1.5, 1.5, 1.0)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_mat_plaster_cache[key] = m
	return m


func _add_batch_col_box(size: Vector3, world_pos: Vector3, yaw_deg: float = 0.0) -> void:
	var cs: CollisionShape3D = CollisionShape3D.new()
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	cs.position = world_pos
	cs.rotation_degrees.y = yaw_deg
	_static_batch.add_child(cs)
	generated_collider_count += 1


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
	generated_collider_count += 1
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
	generated_collider_count += 1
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
		mi.visibility_range_end_margin = 8.0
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
		mi.visibility_range_end_margin = 8.0
	parent.add_child(mi)
	if collide:
		_add_col_cyl(parent, maxf(r_top, r_bot), h, pos)
	return mi


func _add_sign_panel(parent: Node3D, tex_name: String, size: Vector2, pos: Vector3, rot_y_deg: float) -> void:
	var holder: Node3D = Node3D.new()
	holder.position = pos
	holder.rotation_degrees.y = rot_y_deg
	parent.add_child(holder)
	_add_box(holder, Vector3(size.x + 0.14, size.y + 0.14, 0.12), Vector3.ZERO, _mat_metal, Vector3.ZERO, false, 125.0)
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
	face.visibility_range_end = 125.0
	holder.add_child(face)


func _build_whole_town() -> void:
	# 1. Ground plane (continuous solid collider top at y = 0.0; layer 19 excluded from planar mirror cam below water)
	var ground_mi: MeshInstance3D = _add_box(world_root, Vector3(1240.0, 0.2, 1240.0), Vector3(0.0, -0.1, 0.0), _mat_ground, Vector3.ZERO, false, 0.0, true)
	ground_mi.layers = 1 << 18

	# 2. Checkered green Cauvery-delta paddy fields wrapping the whole town
	_build_paddy_fields(world_root)

	# 3. Single batched mesh for the entire town road network (+ hero sidewalks)
	_build_all_roads(world_root)
	# Hero sidewalks (west split cleanly at Temple Lane z=[-18..-10] so entrance is completely flush & drivable)
	_add_box(world_root, Vector3(2.8, 0.10, 38.0), Vector3(-6.4, 0.05, -37.0), _mat_sidewalk, Vector3.ZERO, false, 0.0, true)
	_add_box(world_root, Vector3(2.8, 0.10, 62.0), Vector3(-6.4, 0.05, 21.0), _mat_sidewalk, Vector3.ZERO, false, 0.0, true)
	_add_box(world_root, Vector3(2.8, 0.10, 108.0), Vector3(6.4, 0.05, -2.0), _mat_sidewalk, Vector3.ZERO, false, 0.0, true)

	# 4. All 3 ponds / tanks matching the uploaded map layout (all with water-edge barriers!)
	_build_all_ponds(world_root)

	# 5. Walkable Dravidian Temple Complex (solid closed walls/pillars/roofs, 6m East Gate, exact colliders) & Bus Stand
	TempleBuilder.build_temple(world_root, _load_tex("tex_temple_stone.png"), _load_tex("tex_temple_normal.png"), _load_tex("tex_wall_plaster.png"), _load_tex("tex_wall_normal.png"))
	_build_temple_arch(world_root, Vector3(-10.5, 0.0, -14.0))
	_spawn_glb_prop(world_root, "res://models/bus_stand.glb", Vector3(17.5, 0.0, 4.0), 0.0, Vector3.ONE, Vector3(12.0, 5.5, 25.0), Vector3(1.5, 2.75, 0.0))

	# 6. Real CC0 3D Hero Street buildings (east & west — clear of main road x=[-5..+5] and Temple Lane z=[-18..-10])
	_spawn_glb_prop(world_root, "res://models/indian_shop_row.glb", Vector3(14.5, 0.0, -28.0), -90.0, Vector3.ONE, Vector3(14.0, 8.0, 7.0), Vector3(0.0, 4.0, 0.0))
	_register_enterable_spot("hero_gun_shop", "Marudham Armory", "gun_shop", Vector3(10.1, 0.0, -28.0), Vector3(8.5, 0.12, -28.0), 90.0)
	_build_shop_sign_and_mat(world_root, Vector3(10.7, 0.0, -28.0), -90.0, "MARUDHAM ARMORY", "WEAPONS & AMMO", Color(0.86, 0.18, 0.16, 1.0), Color(1.0, 0.84, 0.34, 1.0))

	_spawn_glb_prop(world_root, "res://models/indian_kirana.glb", Vector3(13.0, 0.0, -44.0), -90.0, Vector3.ONE, Vector3(5.0, 4.5, 4.5), Vector3(0.0, 2.25, 0.0))
	_register_enterable_spot("hero_kirana", "Sri Murugan Tea & Snacks", "food_shop", Vector3(9.8, 0.0, -44.0), Vector3(8.2, 0.12, -44.0), 90.0)
	_build_shop_sign_and_mat(world_root, Vector3(10.4, 0.0, -44.0), -90.0, "TEA & SNACKS", "HOT FOOD · OPEN", Color(0.14, 0.44, 0.24, 1.0), Color(1.0, 0.90, 0.56, 1.0))

	_spawn_glb_prop(world_root, "res://models/indian_shop_row.glb", Vector3(14.5, 0.0, 32.0), -90.0, Vector3.ONE, Vector3(14.0, 8.0, 7.0), Vector3(0.0, 4.0, 0.0))
	_register_enterable_spot("hero_food_shop", "Annapoorna Mess & Chai", "food_shop", Vector3(10.1, 0.0, 32.0), Vector3(8.5, 0.12, 32.0), 90.0)
	_build_shop_sign_and_mat(world_root, Vector3(10.7, 0.0, 32.0), -90.0, "ANNAPOORNA MESS", "DOSA · IDLI · BIRYANI", Color(0.76, 0.36, 0.08, 1.0), Color(1.0, 0.92, 0.64, 1.0))

	_spawn_glb_prop(world_root, "res://models/indian_house.glb", Vector3(15.5, 0.0, 47.0), -90.0, Vector3.ONE, Vector3(9.0, 9.0, 8.5), Vector3(0.0, 4.5, 0.0))
	_register_enterable_spot("hero_house_e1", "East Main House", "house", Vector3(10.2, 0.0, 47.0), Vector3(8.6, 0.12, 47.0), 90.0)
	_build_door_mat(world_root, Vector3(10.5, 0.03, 47.0), -90.0, Color(0.68, 0.44, 0.18, 1.0))

	_spawn_glb_prop(world_root, "res://models/indian_house.glb", Vector3(-14.5, 0.0, -29.0), 90.0, Vector3.ONE, Vector3(9.0, 9.0, 8.5), Vector3(0.0, 4.5, 0.0))
	_register_enterable_spot("hero_house_w1", "Temple Lane House", "house", Vector3(-9.4, 0.0, -29.0), Vector3(-7.8, 0.12, -29.0), -90.0)
	_build_door_mat(world_root, Vector3(-9.8, 0.03, -29.0), 90.0, Color(0.68, 0.44, 0.18, 1.0))

	_spawn_glb_prop(world_root, "res://models/indian_village_house.glb", Vector3(-14.5, 0.0, -43.5), 90.0, Vector3.ONE, Vector3(8.5, 5.5, 7.5), Vector3(0.0, 2.75, 0.0))
	_register_enterable_spot("hero_house_w2", "North West Home", "house", Vector3(-9.8, 0.0, -43.5), Vector3(-8.2, 0.12, -43.5), -90.0)
	_build_door_mat(world_root, Vector3(-10.1, 0.03, -43.5), 90.0, Color(0.68, 0.44, 0.18, 1.0))

	_spawn_glb_prop(world_root, "res://models/indian_house.glb", Vector3(-14.5, 0.0, -1.0), 90.0, Vector3.ONE, Vector3(9.0, 9.0, 8.5), Vector3(0.0, 4.5, 0.0))
	_register_enterable_spot("hero_house_w3", "Heritage Courtyard Home", "house", Vector3(-9.4, 0.0, -1.0), Vector3(-7.8, 0.12, -1.0), -90.0)
	_build_door_mat(world_root, Vector3(-9.8, 0.03, -1.0), 90.0, Color(0.68, 0.44, 0.18, 1.0))

	_spawn_glb_prop(world_root, "res://models/indian_shop_row.glb", Vector3(-14.0, 0.0, 15.0), 90.0, Vector3.ONE, Vector3(14.0, 8.0, 7.0), Vector3(0.0, 4.0, 0.0))
	_register_enterable_spot("hero_general_shop", "Kaveri Mart", "general_shop", Vector3(-9.6, 0.0, 15.0), Vector3(-8.0, 0.12, 15.0), -90.0)
	_build_shop_sign_and_mat(world_root, Vector3(-10.2, 0.0, 15.0), 90.0, "KAVERI MART", "GROCERY · KITS · DRINKS", Color(0.10, 0.36, 0.62, 1.0), Color(0.76, 0.96, 1.0, 1.0))

	_spawn_glb_prop(world_root, "res://models/indian_village_house.glb", Vector3(-14.5, 0.0, 31.0), 90.0, Vector3.ONE, Vector3(8.5, 5.5, 7.5), Vector3(0.0, 2.75, 0.0))
	_register_enterable_spot("hero_house_w4", "Tile Roof Residence", "house", Vector3(-9.8, 0.0, 31.0), Vector3(-8.2, 0.12, 31.0), -90.0)
	_build_door_mat(world_root, Vector3(-10.1, 0.03, 31.0), 90.0, Color(0.68, 0.44, 0.18, 1.0))

	_spawn_glb_prop(world_root, "res://models/indian_house.glb", Vector3(-14.5, 0.0, 44.0), 90.0, Vector3.ONE, Vector3(9.0, 9.0, 8.5), Vector3(0.0, 4.5, 0.0))
	_register_enterable_spot("hero_house_w5", "South Corner House", "house", Vector3(-9.4, 0.0, 44.0), Vector3(-7.8, 0.12, 44.0), -90.0)
	_build_door_mat(world_root, Vector3(-9.8, 0.03, 44.0), 90.0, Color(0.68, 0.44, 0.18, 1.0))

	# 7. Highway crisp lane markings, black-and-white curbs, streetlights & traffic signals
	_build_highway_details(world_root)

	# 8. Detailed custom South Indian civic & commercial landmarks (Categories 8–12 & 15)
	CivicLandmarks.build_marudham_lodge(world_root, Vector3(162.0, 0.0, 18.0), _load_tex("tex_wall_plaster.png"), _load_tex("tex_wall_normal.png"), _load_tex("sign_lodge.png"))
	_register_enterable_spot("lm_lodge", "Marudham Lodge", "house", Vector3(148.0, 0.0, 18.0), Vector3(145.5, 0.12, 18.0), 90.0)

	CivicLandmarks.build_delta_diner(world_root, Vector3(-145.0, 0.0, -328.0), _load_tex("tex_wall_plaster.png"), _load_tex("tex_wall_normal.png"), _load_tex("tex_mangalore_tile.png"), _load_tex("tex_mangalore_normal.png"), _load_tex("sign_diner.png"))
	_register_enterable_spot("lm_diner", "Delta Diner", "food_shop", Vector3(-145.0, 0.0, -310.0), Vector3(-145.0, 0.12, -307.0), 0.0)

	CivicLandmarks.build_petrol_bunk(world_root, Vector3(23.0, 0.0, -88.0), -90.0, _load_tex("tex_wall_plaster.png"), _load_tex("tex_wall_normal.png"))
	_register_enterable_spot("lm_petrol", "Petrol Mart", "general_shop", Vector3(10.0, 0.0, -88.0), Vector3(7.5, 0.12, -88.0), 90.0)

	CivicLandmarks.build_hospital(world_root, Vector3(-29.0, 0.0, -152.0), 90.0, _load_tex("tex_wall_plaster.png"), _load_tex("tex_wall_normal.png"))
	_register_enterable_spot("lm_hospital", "Marudham Medicals", "general_shop", Vector3(-12.0, 0.0, -152.0), Vector3(-9.5, 0.12, -152.0), -90.0)

	CivicLandmarks.build_police_station(world_root, Vector3(105.0, 0.0, 27.0), 0.0, _load_tex("tex_wall_plaster.png"), _load_tex("tex_wall_normal.png"))
	_register_enterable_spot("lm_police", "Town Armory Annex", "gun_shop", Vector3(105.0, 0.0, 40.0), Vector3(105.0, 0.12, 43.0), 0.0)

	CivicLandmarks.build_school(world_root, Vector3(105.0, 0.0, -153.0), 0.0, _load_tex("tex_wall_plaster.png"), _load_tex("tex_wall_normal.png"), _load_tex("tex_mangalore_tile.png"), _load_tex("tex_mangalore_normal.png"))
	_register_enterable_spot("lm_school", "School Quarters", "house", Vector3(105.0, 0.0, -133.0), Vector3(105.0, 0.12, -130.0), 0.0)

	CivicLandmarks.build_garage(world_root, Vector3(105.0, 0.0, 83.0), 180.0, _load_tex("tex_wall_plaster.png"), _load_tex("tex_wall_normal.png"))
	_register_enterable_spot("lm_garage", "Auto Garage Store", "general_shop", Vector3(105.0, 0.0, 69.0), Vector3(105.0, 0.12, 66.0), 180.0)

	# 9. Batched whole-town 7-archetype Tamil Nadu & Indian buildings (LOD0/LOD1 MultiMesh, ZERO box houses!)
	_build_batched_town_houses(world_root)

	# 10. Real CC0 palms & banyan trees framing hero street, temple & all 3 ponds + batched distant groves
	_build_hero_glb_trees(world_root)
	_build_whole_map_foliage(world_root)

	# 10b. GPU-instanced grass tufts, shrubs, granite boulders, emissive bollards, horizon ridges & night lights
	_instancing = GpuInstancingManager.new()
	_instancing.name = "GpuInstancingManager"
	world_root.add_child(_instancing)
	_instancing.build(_roads, _placed_building_pts)

	_emissive = EmissiveLightsManager.new()
	_emissive.name = "EmissiveLightsManager"
	world_root.add_child(_emissive)
	_emissive.build()

	# 11. Subtle town perimeter boundary corner walls (full walkable world enclosed at ±340 x ±380 m)
	_add_batch_col_box(Vector3(MarudhamMapData.WORLD_HALF_X * 2.0, 6.0, 2.0), Vector3(0.0, 3.0, -MarudhamMapData.WORLD_HALF_Z))
	_add_batch_col_box(Vector3(MarudhamMapData.WORLD_HALF_X * 2.0, 6.0, 2.0), Vector3(0.0, 3.0, MarudhamMapData.WORLD_HALF_Z))
	_add_batch_col_box(Vector3(2.0, 6.0, MarudhamMapData.WORLD_HALF_Z * 2.0), Vector3(-MarudhamMapData.WORLD_HALF_X, 3.0, 0.0))
	_add_batch_col_box(Vector3(2.0, 6.0, MarudhamMapData.WORLD_HALF_Z * 2.0), Vector3(MarudhamMapData.WORLD_HALF_X, 3.0, 0.0))


func _smooth_polyline(pts: PackedVector2Array, passes: int) -> PackedVector2Array:
	if pts.size() < 3 or passes <= 0:
		return pts
	var cur: PackedVector2Array = pts
	for _p: int in range(passes):
		var nxt: PackedVector2Array = PackedVector2Array()
		nxt.append(cur[0])
		for i: int in range(cur.size() - 1):
			var a: Vector2 = cur[i]
			var b: Vector2 = cur[i + 1]
			nxt.append(a.lerp(b, 0.25))
			nxt.append(a.lerp(b, 0.75))
		nxt.append(cur[cur.size() - 1])
		cur = nxt
	return cur


func _build_all_roads(parent: Node3D) -> void:
	# Smooth mitered continuous ribbons (zero gaps on outside bends, zero overlap wedges, uniform height!)
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r_idx: int in range(_roads.size()):
		var rd: Dictionary = _roads[r_idx]
		var w: float = float(rd["width"])
		var hw: float = w * 0.5
		var y: float = (0.062 if bool(rd["is_main"]) else 0.058) + float(r_idx) * 0.00025
		var raw_pts: PackedVector2Array = rd["pts"] as PackedVector2Array
		var pts: PackedVector2Array = _smooth_polyline(raw_pts, 2 if raw_pts.size() >= 3 else 0)
		if pts.size() < 2:
			continue

		var left_edge: Array[Vector3] = []
		var right_edge: Array[Vector3] = []
		var vs: Array[float] = []
		var v_accum: float = 0.0
		for i: int in range(pts.size()):
			var p: Vector2 = pts[i]
			if i > 0:
				v_accum += p.distance_to(pts[i - 1])
			vs.append(v_accum / 12.0)

			var n_prev: Vector2 = Vector2.ZERO
			var n_next: Vector2 = Vector2.ZERO
			if i > 0:
				var d0: Vector2 = (p - pts[i - 1]).normalized()
				n_prev = Vector2(-d0.y, d0.x)
			if i < pts.size() - 1:
				var d1: Vector2 = (pts[i + 1] - p).normalized()
				n_next = Vector2(-d1.y, d1.x)

			var miter: Vector2
			var scale: float = hw
			if i == 0:
				miter = n_next
			elif i == pts.size() - 1:
				miter = n_prev
			else:
				var avg: Vector2 = n_prev + n_next
				if avg.length_squared() < 0.001:
					miter = n_next
				else:
					miter = avg.normalized()
					var dot_val: float = maxf(miter.dot(n_next), 0.55)
					scale = minf(hw / dot_val, hw * 1.45)

			var l2: Vector2 = p - miter * scale
			var r2: Vector2 = p + miter * scale
			left_edge.append(Vector3(l2.x, y, l2.y))
			right_edge.append(Vector3(r2.x, y, r2.y))

		for i: int in range(pts.size() - 1):
			var p0: Vector3 = left_edge[i]
			var p1: Vector3 = right_edge[i]
			var p2: Vector3 = right_edge[i + 1]
			var p3: Vector3 = left_edge[i + 1]
			var v0: float = vs[i]
			var v1: float = vs[i + 1]
			st.set_normal(Vector3.UP); st.set_uv(Vector2(0.0, v0)); st.add_vertex(p0)
			st.set_normal(Vector3.UP); st.set_uv(Vector2(1.0, v1)); st.add_vertex(p2)
			st.set_normal(Vector3.UP); st.set_uv(Vector2(1.0, v0)); st.add_vertex(p1)
			st.set_normal(Vector3.UP); st.set_uv(Vector2(0.0, v0)); st.add_vertex(p0)
			st.set_normal(Vector3.UP); st.set_uv(Vector2(0.0, v1)); st.add_vertex(p3)
			st.set_normal(Vector3.UP); st.set_uv(Vector2(1.0, v1)); st.add_vertex(p2)

	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = "WholeTownRoads"
	mi.mesh = st.commit()
	mi.material_override = _mat_road_shader if _mat_road_shader != null else _mat_road_flat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)


func _build_paddy_fields(parent: Node3D) -> void:
	# Checkered green Cauvery-delta paddy plots wrapping outside the town boundary (1 MultiMesh draw call!)
	var boundary: PackedVector2Array = MarudhamMapData.get_boundary_polygon()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 90210
	var colors: Array[Color] = [
		Color(0.24, 0.42, 0.16, 1.0),
		Color(0.32, 0.49, 0.18, 1.0),
		Color(0.20, 0.36, 0.14, 1.0),
		Color(0.42, 0.48, 0.21, 1.0), # ripening golden-green patch
		Color(0.28, 0.45, 0.17, 1.0),
	]
	var tfs: Array[Transform3D] = []
	var cols: Array[Color] = []
	var cell_x: float = 48.0
	var cell_z: float = 40.0
	var gx: float = -540.0
	while gx <= 540.0:
		var gz: float = -540.0
		while gz <= 540.0:
			var center: Vector2 = Vector2(gx + rng.randf_range(-3.0, 3.0), gz + rng.randf_range(-3.0, 3.0))
			if not Geometry2D.is_point_in_polygon(center, boundary):
				if not MarudhamMapData.is_near_road(center, 18.0, _roads):
					var pw: float = cell_x * rng.randf_range(0.76, 0.90)
					var pd: float = cell_z * rng.randf_range(0.76, 0.90)
					var b: Basis = Basis.IDENTITY.scaled(Vector3(pw, 1.0, pd))
					tfs.append(Transform3D(b, Vector3(center.x, 0.014, center.y)))
					cols.append(colors[rng.randi_range(0, colors.size() - 1)])
			gz += cell_z
		gx += cell_x

	var qm: PlaneMesh = PlaneMesh.new()
	qm.size = Vector2(1.0, 1.0)
	_spawn_mm_colored(parent, "DeltaPaddyFields", qm, _mat_paddy_mm, tfs, cols, false, 0.0, 0.0)


func _build_all_ponds(parent: Node3D) -> void:
	var bank_stone: StandardMaterial3D = _mat_stone.duplicate() as StandardMaterial3D
	bank_stone.uv1_scale = Vector3(8.0, 0.6, 1.0)
	var bund_mat: StandardMaterial3D = _flat_mat(Color(0.32, 0.36, 0.24, 1.0), 0.95)
	var water_mat_deep: ShaderMaterial = ShaderMaterial.new()
	water_mat_deep.shader = load("res://materials/pond_water.gdshader") as Shader
	_water_mats = [water_mat_deep]
	_water_meshes = []
	for pd: Dictionary in MarudhamMapData.get_ponds():
		var r: Rect2 = pd["rect"] as Rect2
		var cx: float = r.position.x + r.size.x * 0.5
		var cz: float = r.position.y + r.size.y * 0.5
		var is_tank: bool = str(pd["style"]) == "tank"
		# Animated 3D water surface with ripples, live planar reflection & sun sparkle at y = WATER_SURFACE_Y
		var wpm: PlaneMesh = PlaneMesh.new()
		wpm.size = Vector2(r.size.x, r.size.y)
		wpm.subdivide_width = 22
		wpm.subdivide_depth = 22
		var wmi: MeshInstance3D = MeshInstance3D.new()
		wmi.name = str(pd["name"]) + "Water"
		wmi.mesh = wpm
		wmi.material_override = water_mat_deep
		wmi.position = Vector3(cx, MarudhamMapData.WATER_SURFACE_Y, cz)
		wmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(wmi)
		_water_meshes.append(wmi)
		var em_mat: Material = bank_stone if is_tank else bund_mat
		var wall_h: float = 0.46 if is_tank else 0.34
		var wall_t: float = 1.2 if is_tank else 2.2
		# Low visual embankment edges (players walk/hop cleanly over into the pond to swim!)
		_add_box(parent, Vector3(r.size.x + wall_t, wall_h, wall_t), Vector3(cx, wall_h * 0.5, r.position.y), em_mat, Vector3.ZERO, is_tank)
		_add_box(parent, Vector3(r.size.x + wall_t, wall_h, wall_t), Vector3(cx, wall_h * 0.5, r.end.y), em_mat, Vector3.ZERO, is_tank)
		if is_tank:
			# West bank split cleanly for wide walkable Tamil Nadu bathing steps (ghat entrance, z=88..102)
			_add_box(parent, Vector3(wall_t, wall_h, 16.0), Vector3(r.position.x, wall_h * 0.5, r.position.y + 8.0), em_mat, Vector3.ZERO, true)
			_add_box(parent, Vector3(wall_t, wall_h, 16.0), Vector3(r.position.x, wall_h * 0.5, r.end.y - 8.0), em_mat, Vector3.ZERO, true)
			# Decorative granite steps descending smoothly into Pond 1 water
			for st_i: int in range(4):
				var sx: float = r.position.x - 0.6 + float(st_i) * 1.15
				var sy: float = 0.08 - float(st_i) * 0.06
				_add_box(parent, Vector3(1.2, 0.14, 14.0), Vector3(sx, sy, cz), _mat_stone, Vector3.ZERO, false)
		else:
			_add_box(parent, Vector3(wall_t, wall_h, r.size.y + wall_t), Vector3(r.position.x, wall_h * 0.5, cz), em_mat, Vector3.ZERO, false)
		_add_box(parent, Vector3(wall_t, wall_h, r.size.y + wall_t), Vector3(r.end.x, wall_h * 0.5, cz), em_mat, Vector3.ZERO, is_tank)
		if is_tank:
			for corner: Vector2 in [r.position, Vector2(r.end.x, r.position.y), Vector2(r.position.x, r.end.y), r.end]:
				_add_box(parent, Vector3(1.8, 1.15, 1.8), Vector3(corner.x, 0.575, corner.y), _mat_stone, Vector3.ZERO, false, 180.0)


func _build_grand_temple_compound(parent: Node3D) -> void:
	var r: Rect2 = MarudhamMapData.TEMPLE_RECT
	var cx: float = r.position.x + r.size.x * 0.5
	var cz: float = r.position.y + r.size.y * 0.5
	var white_wall: StandardMaterial3D = _plaster_mat(Color(0.84, 0.78, 0.68, 1.0))
	var red_band: StandardMaterial3D = _plaster_mat(Color(0.58, 0.20, 0.16, 1.0))
	# Stone courtyard floor (solid top at y = 0.12)
	_add_box(parent, Vector3(r.size.x, 0.12, r.size.y), Vector3(cx, 0.06, cz), _mat_stone, Vector3.ZERO, false, 0.0, true)
	# Front east compound walls flanking the Gopuram
	_add_box(parent, Vector3(0.9, 3.8, 22.0), Vector3(r.end.x, 1.9, r.position.y + 11.0), white_wall, Vector3.ZERO, true, 0.0, true)
	_add_box(parent, Vector3(0.95, 1.25, 22.0), Vector3(r.end.x, 0.625, r.position.y + 11.0), red_band, Vector3.ZERO, false)
	_add_box(parent, Vector3(0.9, 3.8, 22.0), Vector3(r.end.x, 1.9, r.end.y - 11.0), white_wall, Vector3.ZERO, true, 0.0, true)
	_add_box(parent, Vector3(0.95, 1.25, 22.0), Vector3(r.end.x, 0.625, r.end.y - 11.0), red_band, Vector3.ZERO, false)
	# North, South & West perimeter walls
	_add_box(parent, Vector3(r.size.x, 3.8, 0.9), Vector3(cx, 1.9, r.position.y), white_wall, Vector3.ZERO, true, 0.0, true)
	_add_box(parent, Vector3(r.size.x, 3.8, 0.9), Vector3(cx, 1.9, r.end.y), white_wall, Vector3.ZERO, true, 0.0, true)
	_add_box(parent, Vector3(0.9, 3.8, r.size.y), Vector3(r.position.x, 1.9, cz), white_wall, Vector3.ZERO, true, 0.0, true)
	# Inner Sanctum & Golden Vimana dome inside the courtyard (iconic aerial silhouette!)
	_add_box(parent, Vector3(18.0, 5.4, 22.0), Vector3(-86.0, 2.7, -14.0), _mat_stone, Vector3.ZERO, true, 0.0, true)
	_add_box(parent, Vector3(11.0, 3.2, 11.0), Vector3(-86.0, 7.0, -14.0), _plaster_mat(Color(0.76, 0.64, 0.42, 1.0)), Vector3.ZERO, false)
	_add_cyl(parent, 1.2, 3.8, 4.2, 8, Vector3(-86.0, 10.6, -14.0), _mat_gold, Vector3.ZERO, false)
	# Flagstaff (Dwajasthambam) east of sanctum
	_add_cyl(parent, 0.16, 0.24, 11.0, 6, Vector3(-63.0, 5.5, -14.0), _mat_gold, Vector3.ZERO, false, 0.0, true)


func _build_marudham_lodge(parent: Node3D, pos: Vector3) -> void:
	# Fictional landmark replacing the real hotel pin on East Avenue
	var lg: Node3D = Node3D.new()
	lg.name = "MarudhamLodge"
	lg.position = pos
	lg.rotation_degrees.y = -90.0
	parent.add_child(lg)
	_add_box(lg, Vector3(24.0, 0.16, 20.0), Vector3(0.0, 0.08, 0.0), _mat_sidewalk, Vector3.ZERO, false, 0.0, true)
	_add_box(lg, Vector3(18.0, 10.5, 11.5), Vector3(0.0, 5.25, -1.5), _plaster_mat(Color(0.76, 0.42, 0.52, 1.0)), Vector3.ZERO, true, 0.0, true)
	_add_box(lg, Vector3(18.6, 0.6, 12.2), Vector3(0.0, 10.7, -1.5), _plaster_mat(Color(0.90, 0.86, 0.80, 1.0)), Vector3.ZERO, false)
	for floor_y: float in [2.6, 5.6, 8.4]:
		for wx: float in [-6.0, -2.0, 2.0, 6.0]:
			_add_box(lg, Vector3(2.2, 1.4, 0.2), Vector3(wx, floor_y, 4.3), _mat_dark, Vector3.ZERO, false, 180.0)
	_add_sign_panel(lg, "sign_lodge.png", Vector2(9.2, 2.3), Vector3(0.0, 12.1, 4.2), 0.0)


func _build_delta_diner(parent: Node3D, pos: Vector3) -> void:
	# Fictional roadside eatery cluster on the NW highway (replacing real restaurant pin)
	var dd: Node3D = Node3D.new()
	dd.name = "DeltaDiner"
	dd.position = pos
	parent.add_child(dd)
	_add_box(dd, Vector3(28.0, 0.12, 22.0), Vector3(0.0, 0.06, 0.0), _mat_sidewalk, Vector3.ZERO, false, 0.0, true)
	_add_box(dd, Vector3(16.0, 4.6, 10.0), Vector3(0.0, 2.3, -2.0), _plaster_mat(Color(0.88, 0.72, 0.52, 1.0)), Vector3.ZERO, true, 0.0, true)
	_add_box(dd, Vector3(17.2, 0.45, 11.2), Vector3(0.0, 4.8, -2.0), _mat_tile_roof, Vector3.ZERO, false)
	_add_sign_panel(dd, "sign_diner.png", Vector2(8.6, 2.15), Vector3(0.0, 6.1, 3.1), 0.0)


func _build_batched_town_houses(parent: Node3D) -> void:
	# Replaces ALL legacy box buildings with 7 distinct multi-surface Tamil Nadu & Indian
	# architectural archetypes (LOD0 close detail + LOD1 silhouette) via MultiMeshInstance3D!
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 202612
	var boundary: PackedVector2Array = MarudhamMapData.get_boundary_polygon()
	var ponds: Array[Dictionary] = MarudhamMapData.get_ponds()
	var landmark_rects: Array[Rect2] = [
		Rect2(144.0, 0.0, 36.0, 38.0),    # MarudhamLodge
		Rect2(-168.0, -348.0, 46.0, 42.0),# DeltaDiner
		Rect2(6.0, -106.0, 36.0, 36.0),   # PetrolBunk
		Rect2(-50.0, -172.0, 44.0, 42.0), # Hospital
		Rect2(86.0, 10.0, 38.0, 36.0),    # PoliceStation
		Rect2(78.0, -178.0, 54.0, 50.0),  # School
		Rect2(86.0, 66.0, 38.0, 34.0),    # Garage
	]

	# Authentic warm South Indian residential wall paint palette (ZERO plain blue blocks!)
	var wall_palette: Array[Color] = [
		Color(0.92, 0.85, 0.72, 1.0), # sandstone cream
		Color(0.88, 0.74, 0.60, 1.0), # warm terracotta peach
		Color(0.93, 0.88, 0.78, 1.0), # ivory limewash
		Color(0.88, 0.79, 0.54, 1.0), # temple ochre yellow
		Color(0.76, 0.82, 0.70, 1.0), # muted paddy sage
		Color(0.86, 0.68, 0.60, 1.0), # warm clay rose
		Color(0.84, 0.78, 0.70, 1.0), # soft biscuit beige
		Color(0.80, 0.72, 0.58, 1.0), # toasted almond
	]

	# Shared PBR materials across ALL 7 archetypes (ONLY Surface 0 multiplies instance_color!)
	var m_wall: StandardMaterial3D = StandardMaterial3D.new()
	m_wall.albedo_texture = _load_tex("tex_wall_plaster.png")
	var wn: Texture2D = _load_tex("tex_wall_normal.png")
	if wn != null:
		m_wall.normal_enabled = true; m_wall.normal_texture = wn; m_wall.normal_scale = 0.55
	m_wall.vertex_color_use_as_albedo = true
	m_wall.roughness = 0.86
	m_wall.cull_mode = BaseMaterial3D.CULL_BACK

	var m_trim: StandardMaterial3D = StandardMaterial3D.new()
	m_trim.albedo_color = Color(0.95, 0.93, 0.88, 1.0)
	m_trim.albedo_texture = _load_tex("tex_wall_plaster.png")
	m_trim.roughness = 0.82
	m_trim.vertex_color_use_as_albedo = false
	m_trim.cull_mode = BaseMaterial3D.CULL_BACK

	var m_tile: StandardMaterial3D = StandardMaterial3D.new()
	m_tile.albedo_texture = _load_tex("tex_mangalore_tile.png")
	var tn: Texture2D = _load_tex("tex_mangalore_normal.png")
	if tn != null:
		m_tile.normal_enabled = true; m_tile.normal_texture = tn; m_tile.normal_scale = 0.75
	m_tile.albedo_color = Color(0.96, 0.84, 0.78, 1.0)
	m_tile.roughness = 0.78
	m_tile.vertex_color_use_as_albedo = false
	m_tile.cull_mode = BaseMaterial3D.CULL_BACK

	var m_wood: StandardMaterial3D = _flat_mat(Color(0.36, 0.21, 0.11, 1.0), 0.70, 0.0)
	m_wood.vertex_color_use_as_albedo = false
	var m_glass: StandardMaterial3D = _flat_mat(Color(0.11, 0.20, 0.29, 1.0), 0.14, 0.62)
	m_glass.vertex_color_use_as_albedo = false
	var m_stone: StandardMaterial3D = _flat_mat(Color(0.38, 0.37, 0.35, 1.0), 0.88, 0.04)
	m_stone.vertex_color_use_as_albedo = false

	var arch_mats: Array[Material] = [m_wall, m_trim, m_tile, m_wood, m_glass, m_stone]
	var archetypes: Dictionary = BuildingArchetypes.build_all(arch_mats)

	var tf_buckets: Dictionary = {}
	var col_buckets: Dictionary = {}
	for nm: String in BuildingArchetypes.NAMES:
		tf_buckets[nm] = [] as Array[Transform3D]
		col_buckets[nm] = [] as Array[Color]

	# 4-quadrant spatial LOD buckets so visibility_range measures distance from the camera
	# to the actual neighbourhood chunk instead of world origin (0,0,0)!
	var placed_pts: Array[Vector2] = []
	var q_buckets: Dictionary = {} # key: "nm|q_idx" -> {tfs: [], cols: [], nm: String, q: int}
	var gx: float = -264.0
	while gx <= 236.0:
		var gz: float = -280.0
		while gz <= 246.0:
			var px: float = gx + rng.randf_range(-1.8, 1.8)
			var pz: float = gz + rng.randf_range(-1.8, 1.8)
			var p2: Vector2 = Vector2(px, pz)
			gz += 22.0
			if rng.randf() < 0.18:
				continue # breathing room for yards, coconut groves & gardens
			if not Geometry2D.is_point_in_polygon(p2, boundary):
				continue
			if MarudhamMapData.HERO_ZONE.has_point(p2):
				continue
			if MarudhamMapData.TEMPLE_RECT.grow(10.0).has_point(p2):
				continue
			var hits_lm: bool = false
			for lr: Rect2 in landmark_rects:
				if lr.has_point(p2):
					hits_lm = true; break
			if hits_lm:
				continue
			var inside_pond: bool = false
			for pd: Dictionary in ponds:
				if (pd["rect"] as Rect2).grow(9.5).has_point(p2):
					inside_pond = true; break
			if inside_pond:
				continue

			# Smart district-aware archetype selection so neighbourhoods feel organic & varied
			var nm: String = "tn_traditional"
			var dist_center: float = p2.length()
			var near_main_road: bool = (absf(px) < 38.0 or absf(pz - 56.0) < 36.0 or absf(pz + 58.0) < 34.0)
			var roll: float = rng.randf()
			if near_main_road and roll < 0.30:
				nm = "shop_row"
			elif near_main_road and roll < 0.56:
				nm = "apartment_block"
			elif dist_center > 205.0:
				nm = "village_tile" if roll < 0.48 else ("tn_traditional" if roll < 0.84 else "modern_2f")
			elif px < -90.0 and pz < -60.0: # Vellaiyur NW residential quarter
				if roll < 0.25: nm = "tn_traditional"
				elif roll < 0.52: nm = "modern_2f"
				elif roll < 0.72: nm = "three_floor_stairs"
				elif roll < 0.88: nm = "luxury_villa"
				else: nm = "apartment_block"
			elif px > 70.0 and pz < -50.0: # Kizhakkur NE residential & campus quarter
				if roll < 0.24: nm = "modern_2f"
				elif roll < 0.46: nm = "three_floor_stairs"
				elif roll < 0.68: nm = "apartment_block"
				elif roll < 0.84: nm = "luxury_villa"
				else: nm = "tn_traditional"
			else:
				if roll < 0.24: nm = "tn_traditional"
				elif roll < 0.48: nm = "modern_2f"
				elif roll < 0.66: nm = "village_tile"
				elif roll < 0.80: nm = "three_floor_stairs"
				elif roll < 0.90: nm = "luxury_villa"
				else: nm = "shop_row"

			var fp: Vector3 = BuildingArchetypes.FOOTPRINTS[nm] as Vector3
			var scl_xz: float = rng.randf_range(0.92, 1.07)
			var scl_y: float = rng.randf_range(0.94, 1.06)
			var clearance: float = maxf(fp.x, fp.z) * 0.5 * scl_xz + 2.2
			if MarudhamMapData.is_near_road(p2, clearance, _roads):
				continue
			# Prevent any overlap between neighbouring buildings
			var overlaps: bool = false
			for other: Vector2 in placed_pts:
				if p2.distance_to(other) < 16.5:
					overlaps = true; break
			if overlaps:
				continue
			placed_pts.append(p2)

			var yaw_deg: float = _facing_nearest_road_yaw(p2)
			var rot_b: Basis = Basis(Vector3.UP, deg_to_rad(yaw_deg))
			var q_idx: int = (1 if px >= 0.0 else 0) + (2 if pz >= 0.0 else 0)
			var q_center: Vector3 = Vector3(130.0 if px >= 0.0 else -130.0, 0.0, 120.0 if pz >= 0.0 else -140.0)
			var local_tf: Transform3D = Transform3D(rot_b.scaled(Vector3(scl_xz, scl_y, scl_xz)), Vector3(px, 0.0, pz) - q_center)
			var key: String = "%s|%d" % [nm, q_idx]
			if not q_buckets.has(key):
				q_buckets[key] = {"nm": nm, "q": q_idx, "center": q_center, "tfs": [] as Array[Transform3D], "cols": [] as Array[Color]}
			(q_buckets[key]["tfs"] as Array).append(local_tf)
			(q_buckets[key]["cols"] as Array).append(wall_palette[rng.randi_range(0, wall_palette.size() - 1)])

			# Solid physics collider matching building main body footprint
			_add_batch_col_box(Vector3(fp.x * scl_xz * 0.92, fp.y * scl_y, fp.z * scl_xz * 0.92), Vector3(px, fp.y * scl_y * 0.5, pz), yaw_deg)

			# Make every single house & shop in Marudham enterable via its road-facing front door!
			var front_dir: Vector3 = (rot_b * Vector3(0.0, 0.0, 1.0)).normalized()
			var half_d: float = fp.z * scl_xz * 0.46
			var door_pos: Vector3 = Vector3(px, 0.0, pz) + front_dir * (half_d + 0.55)
			var exit_pos: Vector3 = Vector3(px, 0.12, pz) + front_dir * (half_d + 1.95)
			var b_kind: String = "house"
			var b_name: String = "Marudham Residence"
			if nm == "shop_row":
				if generated_house_count % 2 == 0:
					b_kind = "food_shop"
					b_name = "Local Tea & Tiffin Shop"
				else:
					b_kind = "general_shop"
					b_name = "Neighbourhood Provision Store"
			elif nm == "apartment_block":
				b_name = "Delta Apartments"
			elif nm == "luxury_villa":
				b_name = "Heritage Villa"
			elif nm == "village_tile":
				b_name = "Tile-Roof Home"
			elif nm == "modern_2f":
				b_name = "Modern 2-Floor House"
			elif nm == "three_floor_stairs":
				b_name = "Town Terrace Home"
			_register_enterable_spot("bldg_%d" % generated_house_count, b_name, b_kind, door_pos, exit_pos, yaw_deg)

			generated_house_count += 1
		gx += 22.5

	_placed_building_pts = placed_pts
	for key: String in q_buckets.keys():
		var b: Dictionary = q_buckets[key] as Dictionary
		var nm: String = str(b["nm"])
		var q_idx: int = int(b["q"])
		var q_center: Vector3 = b["center"] as Vector3
		var tfs: Array[Transform3D] = []
		var cols: Array[Color] = []
		for tf_v: Variant in (b["tfs"] as Array): tfs.append(tf_v as Transform3D)
		for c_v: Variant in (b["cols"] as Array): cols.append(c_v as Color)
		var pack: Dictionary = archetypes[nm] as Dictionary
		_spawn_mm_multisurf(parent, "Arch_%s_Q%d_LOD0" % [nm, q_idx], pack["lod0"] as ArrayMesh, tfs, cols, true, 0.0, 160.0, q_center)
		_spawn_mm_multisurf(parent, "Arch_%s_Q%d_LOD1" % [nm, q_idx], pack["lod1"] as ArrayMesh, tfs, cols, false, 160.0, 0.0, q_center)


func _facing_nearest_road_yaw(p: Vector2) -> float:
	var best_d: float = 99999.0
	var best_dir: Vector2 = Vector2(0.0, 1.0)
	for rd: Dictionary in _roads:
		var pts: PackedVector2Array = rd["pts"] as PackedVector2Array
		for i: int in range(pts.size() - 1):
			var a: Vector2 = pts[i]
			var b: Vector2 = pts[i + 1]
			var ab: Vector2 = b - a
			var l2: float = ab.length_squared()
			var t: float = 0.0 if l2 < 0.0001 else clampf((p - a).dot(ab) / l2, 0.0, 1.0)
			var cp: Vector2 = a + ab * t
			var d: float = p.distance_to(cp)
			if d < best_d:
				best_d = d
				best_dir = cp - p
	if absf(best_dir.x) > absf(best_dir.y):
		return 90.0 if best_dir.x > 0.0 else -90.0
	return 0.0 if best_dir.y >= 0.0 else 180.0


func _spawn_mm_multisurf(parent: Node3D, node_name: String, mesh: ArrayMesh, tfs: Array[Transform3D], cols: Array[Color], cast_sh: bool, vr_begin: float, vr_end: float, origin_pos: Vector3 = Vector3.ZERO) -> void:
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = tfs.size()
	for i: int in range(tfs.size()):
		mm.set_instance_transform(i, tfs[i])
		mm.set_instance_color(i, cols[i])
	var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mmi.name = node_name
	mmi.position = origin_pos
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_sh else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.visibility_range_begin = vr_begin
	mmi.visibility_range_end = vr_end
	parent.add_child(mmi)


func _make_gable_roof_mesh() -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var p_fl: Vector3 = Vector3(-0.5, -0.5, 0.5)
	var p_fr: Vector3 = Vector3(0.5, -0.5, 0.5)
	var p_bl: Vector3 = Vector3(-0.5, -0.5, -0.5)
	var p_br: Vector3 = Vector3(0.5, -0.5, -0.5)
	var r_l: Vector3 = Vector3(-0.5, 0.5, 0.0)
	var r_r: Vector3 = Vector3(0.5, 0.5, 0.0)
	# Front slope
	st.set_uv(Vector2(0, 1)); st.add_vertex(p_fl); st.set_uv(Vector2(1, 1)); st.add_vertex(p_fr); st.set_uv(Vector2(1, 0)); st.add_vertex(r_r)
	st.set_uv(Vector2(0, 1)); st.add_vertex(p_fl); st.set_uv(Vector2(1, 0)); st.add_vertex(r_r); st.set_uv(Vector2(0, 0)); st.add_vertex(r_l)
	# Back slope
	st.set_uv(Vector2(1, 1)); st.add_vertex(p_br); st.set_uv(Vector2(0, 1)); st.add_vertex(p_bl); st.set_uv(Vector2(0, 0)); st.add_vertex(r_l)
	st.set_uv(Vector2(1, 1)); st.add_vertex(p_br); st.set_uv(Vector2(0, 0)); st.add_vertex(r_l); st.set_uv(Vector2(1, 0)); st.add_vertex(r_r)
	# Side gables
	st.add_vertex(p_bl); st.add_vertex(p_fl); st.add_vertex(r_l)
	st.add_vertex(p_fr); st.add_vertex(p_br); st.add_vertex(r_r)
	st.generate_normals()
	return st.commit()


func _build_whole_map_foliage(parent: Node3D) -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 608301
	var ponds: Array[Dictionary] = MarudhamMapData.get_ponds()
	var palm_tfs: Array[Transform3D] = []
	var shade_trunk_tfs: Array[Transform3D] = []
	var shade_crown_tfs: Array[Transform3D] = []
	var shade_crown_cols: Array[Color] = []

	# Legacy distant grove palms & shade trees kept strictly outside hero street, temple, bus stand, civic landmarks, buildings & pond banks
	var attempts: int = 0
	while (palm_tfs.size() < 165 or shade_trunk_tfs.size() < 120) and attempts < 3600:
		attempts += 1
		var p: Vector2 = Vector2(rng.randf_range(-330.0, 330.0), rng.randf_range(-350.0, 340.0))
		if MarudhamMapData.is_near_road(p, 7.2, _roads):
			continue
		if MarudhamMapData.TEMPLE_RECT.grow(14.0).has_point(p):
			continue
		if MarudhamMapData.BUS_STAND_RECT.grow(14.0).has_point(p):
			continue
		if MarudhamMapData.is_inside_civic_landmark(p, 7.5):
			continue
		if Rect2(-32.0, -64.0, 68.0, 126.0).has_point(p):
			continue
		var near_bldg: bool = false
		for bp: Vector2 in _placed_building_pts:
			if p.distance_to(bp) < 10.8:
				near_bldg = true; break
		if near_bldg:
			continue
		var in_pond: bool = false
		for pd: Dictionary in ponds:
			if (pd["rect"] as Rect2).grow(14.0).has_point(p):
				in_pond = true
				break
		if in_pond:
			continue
		if palm_tfs.size() < 165 and rng.randf() < 0.56:
			var sc: float = rng.randf_range(0.88, 1.32)
			palm_tfs.append(Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(sc, sc, sc)), Vector3(p.x, 0.0, p.y)))
		elif shade_trunk_tfs.size() < 120:
			var ts: float = rng.randf_range(0.85, 1.45)
			shade_trunk_tfs.append(Transform3D(Basis.IDENTITY.scaled(Vector3(ts, ts, ts)), Vector3(p.x, 2.2 * ts, p.y)))
			shade_crown_tfs.append(Transform3D(Basis.IDENTITY.scaled(Vector3(ts * 1.15, ts * 0.85, ts * 1.15)), Vector3(p.x, 5.2 * ts, p.y)))
			shade_crown_cols.append(Color(rng.randf_range(0.14, 0.24), rng.randf_range(0.32, 0.44), rng.randf_range(0.12, 0.19), 1.0))

	generated_palm_count = palm_tfs.size()
	generated_shade_count = shade_trunk_tfs.size()

	var trunk_mat: StandardMaterial3D = _flat_mat(Color(0.38, 0.30, 0.21, 1.0), 0.95)
	var frond_mat: StandardMaterial3D = _flat_mat(Color.WHITE, 0.82)
	frond_mat.vertex_color_use_as_albedo = true
	frond_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	var trunk_lod0: ArrayMesh = _make_palm_trunk_mesh(true); trunk_lod0.surface_set_material(0, trunk_mat)
	var crown_lod0: ArrayMesh = _make_palm_crown_mesh(11, 2); crown_lod0.surface_set_material(0, frond_mat)
	var trunk_lod1: ArrayMesh = _make_palm_trunk_mesh(false); trunk_lod1.surface_set_material(0, trunk_mat)
	var crown_lod1: ArrayMesh = _make_palm_crown_mesh(5, 1); crown_lod1.surface_set_material(0, frond_mat)

	_spawn_mm(parent, "PalmsTrunkLOD0", trunk_lod0, palm_tfs, false, 0.0, 120.0)
	_spawn_mm(parent, "PalmsCrownLOD0", crown_lod0, palm_tfs, false, 0.0, 120.0)
	_spawn_mm(parent, "PalmsTrunkLOD1", trunk_lod1, palm_tfs, false, 120.0, 0.0)
	_spawn_mm(parent, "PalmsCrownLOD1", crown_lod1, palm_tfs, false, 120.0, 0.0)

	var st_mesh: CylinderMesh = CylinderMesh.new()
	st_mesh.top_radius = 0.28; st_mesh.bottom_radius = 0.44; st_mesh.height = 4.4; st_mesh.radial_segments = 6
	var sc_mesh: SphereMesh = SphereMesh.new()
	sc_mesh.radius = 3.2; sc_mesh.height = 4.0; sc_mesh.radial_segments = 8; sc_mesh.rings = 5
	var leaf_mm_mat: StandardMaterial3D = _flat_mat(Color.WHITE, 0.90)
	leaf_mm_mat.vertex_color_use_as_albedo = true
	_spawn_mm(parent, "ShadeTrunks", st_mesh, shade_trunk_tfs, false, 0.0, 260.0)
	_spawn_mm_colored(parent, "ShadeCrowns", sc_mesh, leaf_mm_mat, shade_crown_tfs, shade_crown_cols, false, 0.0, 0.0)


func _build_temple_arch(parent: Node3D, pos: Vector3) -> void:
	var arch: Node3D = Node3D.new()
	arch.name = "TempleEntranceArch"
	arch.position = pos
	parent.add_child(arch)
	var mat_red: StandardMaterial3D = _plaster_mat(Color(0.58, 0.22, 0.17, 1.0))
	var mat_ochre: StandardMaterial3D = _plaster_mat(Color(0.76, 0.58, 0.24, 1.0))
	for side_z: float in [-3.9, 3.9]:
		_add_box(arch, Vector3(1.1, 0.8, 1.1), Vector3(0.0, 0.4, side_z), _mat_stone)
		_add_box(arch, Vector3(0.85, 3.8, 0.85), Vector3(0.0, 2.7, side_z), mat_red)
		_add_box(arch, Vector3(0.95, 0.55, 0.95), Vector3(0.0, 2.4, side_z), mat_ochre, Vector3.ZERO, false)
		_add_box(arch, Vector3(1.15, 0.45, 1.15), Vector3(0.0, 4.82, side_z), _mat_stone, Vector3.ZERO, false)
		_add_col_box(arch, Vector3(1.15, 5.0, 1.15), Vector3(0.0, 2.5, side_z))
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
		Color(0.62, 0.56, 0.46, 1.0), Color(0.58, 0.52, 0.44, 1.0),
		Color(0.64, 0.44, 0.34, 1.0), Color(0.66, 0.56, 0.36, 1.0),
		Color(0.46, 0.54, 0.52, 1.0), Color(0.66, 0.50, 0.34, 1.0),
		Color(0.70, 0.62, 0.46, 1.0),
	]
	_add_box(gop, Vector3(10.4, 7.4, 15.6), Vector3(0.0, 3.7, 0.0), _mat_stone)
	_add_col_box(gop, Vector3(10.4, 7.4, 5.6), Vector3(0.0, 3.7, -5.0), Vector3.ZERO, "GopuramLeftWing")
	_add_col_box(gop, Vector3(10.4, 7.4, 5.6), Vector3(0.0, 3.7, 5.0), Vector3.ZERO, "GopuramRightWing")
	_add_col_box(gop, Vector3(10.4, 2.2, 4.6), Vector3(0.0, 6.3, 0.0), Vector3.ZERO, "GopuramArchHeader")
	_add_box(gop, Vector3(11.0, 0.55, 16.4), Vector3(0.0, 7.65, 0.0), _mat_stone, Vector3.ZERO, false)
	_add_box(gop, Vector3(10.6, 5.2, 4.4), Vector3(0.0, 2.6, 0.0), _mat_dark, Vector3.ZERO, false)
	var y: float = 7.9
	var w_list: Array[float] = [14.2, 12.6, 11.0, 9.5, 8.1, 6.8, 5.6]
	var d_list: Array[float] = [9.2, 8.1, 7.0, 6.0, 5.1, 4.3, 3.5]
	var h_list: Array[float] = [3.1, 2.8, 2.55, 2.3, 2.05, 1.85, 1.65]
	for t: int in range(7):
		_add_box(gop, Vector3(d_list[t], h_list[t], w_list[t]), Vector3(0.0, y + h_list[t] * 0.5, 0.0), _plaster_mat(tier_cols[t]))
		_add_box(gop, Vector3(d_list[t] + 0.55, 0.36, w_list[t] + 0.55), Vector3(0.0, y + h_list[t] + 0.16, 0.0), _mat_stone, Vector3.ZERO, false)
		var niches: int = 5 if t < 4 else 3
		for n_idx: int in range(niches):
			var nz: float = lerpf(-w_list[t] * 0.36, w_list[t] * 0.36, float(n_idx) / float(maxi(1, niches - 1)))
			_add_box(gop, Vector3(0.7, h_list[t] * 0.72, 0.95), Vector3(d_list[t] * 0.5 + 0.28, y + h_list[t] * 0.44, nz), _mat_stone, Vector3.ZERO, false, 180.0)
		y += h_list[t] + 0.34
	_add_cyl(gop, 1.55, 1.55, 6.2, 12, Vector3(0.0, y + 0.65, 0.0), _mat_stone, Vector3(90.0, 0.0, 0.0))
	for k: int in range(7):
		_add_cyl(gop, 0.05, 0.22, 1.25, 6, Vector3(0.0, y + 2.55, lerpf(-2.4, 2.4, float(k) / 6.0)), _mat_gold, Vector3.ZERO, false, 240.0)


func _build_tiled_house(parent: Node3D, pos: Vector3, yaw_deg: float, wall_col: Color, compound_col: Color) -> void:
	var h: Node3D = Node3D.new()
	h.position = pos; h.rotation_degrees.y = yaw_deg
	parent.add_child(h)
	var wmat: StandardMaterial3D = _plaster_mat(wall_col)
	var cmat: StandardMaterial3D = _plaster_mat(compound_col)
	_add_box(h, Vector3(4.2, 1.65, 0.32), Vector3(-3.3, 0.825, 5.4), cmat, Vector3.ZERO, true, 0.0, true)
	_add_box(h, Vector3(4.2, 1.65, 0.32), Vector3(3.3, 0.825, 5.4), cmat, Vector3.ZERO, true, 0.0, true)
	_add_box(h, Vector3(0.55, 2.05, 0.55), Vector3(-1.3, 1.025, 5.4), _mat_stone, Vector3.ZERO, false, 110.0, true)
	_add_box(h, Vector3(0.55, 2.05, 0.55), Vector3(1.3, 1.025, 5.4), _mat_stone, Vector3.ZERO, false, 110.0, true)
	_add_box(h, Vector3(0.32, 1.5, 9.2), Vector3(-5.25, 0.75, 0.9), cmat, Vector3.ZERO, false, 0.0, true)
	_add_box(h, Vector3(0.32, 1.5, 9.2), Vector3(5.25, 0.75, 0.9), cmat, Vector3.ZERO, false, 0.0, true)
	_add_box(h, Vector3(9.6, 0.45, 7.6), Vector3(0.0, 0.225, -0.4), _mat_stone, Vector3.ZERO, false)
	_add_box(h, Vector3(9.2, 3.6, 6.2), Vector3(0.0, 2.25, -1.0), wmat, Vector3.ZERO, true, 0.0, true)
	_add_box(h, Vector3(9.4, 0.42, 2.0), Vector3(0.0, 0.21, 3.0), _mat_sidewalk, Vector3.ZERO, false)
	for px: float in [-4.0, -1.5, 1.5, 4.0]:
		_add_box(h, Vector3(0.28, 3.0, 0.28), Vector3(px, 1.9, 3.7), _plaster_mat(Color(0.86, 0.80, 0.70, 1.0)), Vector3.ZERO, false, 110.0, true)
	_add_box(h, Vector3(1.55, 2.35, 0.16), Vector3(0.0, 1.62, 2.15), _mat_wood, Vector3.ZERO, false)
	for wx: float in [-2.85, 2.85]:
		_add_box(h, Vector3(1.45, 1.35, 0.14), Vector3(wx, 2.05, 2.15), _mat_dark, Vector3.ZERO, false)
		_add_box(h, Vector3(1.62, 0.14, 0.48), Vector3(wx, 2.8, 2.32), _mat_stone, Vector3.ZERO, false, 100.0)
	_add_box(h, Vector3(10.6, 0.22, 5.2), Vector3(0.0, 4.9, 1.35), _mat_tile_roof, Vector3(26.0, 0.0, 0.0))
	_add_box(h, Vector3(10.6, 0.22, 4.9), Vector3(0.0, 4.9, -3.05), _mat_tile_roof, Vector3(-26.0, 0.0, 0.0))


func _build_modern_tn_house(parent: Node3D, pos: Vector3, yaw_deg: float, primary_col: Color, accent_col: Color, compound_col: Color) -> void:
	var h: Node3D = Node3D.new()
	h.position = pos; h.rotation_degrees.y = yaw_deg
	parent.add_child(h)
	var pmat: StandardMaterial3D = _plaster_mat(primary_col)
	var amat: StandardMaterial3D = _plaster_mat(accent_col)
	var cmat: StandardMaterial3D = _plaster_mat(compound_col)
	var trim: StandardMaterial3D = _plaster_mat(Color(0.86, 0.84, 0.78, 1.0))
	_add_box(h, Vector3(4.0, 1.85, 0.34), Vector3(-3.4, 0.925, 5.6), cmat, Vector3.ZERO, true, 0.0, true)
	_add_box(h, Vector3(4.0, 1.85, 0.34), Vector3(3.4, 0.925, 5.6), cmat, Vector3.ZERO, true, 0.0, true)
	_add_box(h, Vector3(0.6, 2.25, 0.6), Vector3(-1.3, 1.125, 5.6), trim, Vector3.ZERO, false, 110.0, true)
	_add_box(h, Vector3(0.6, 2.25, 0.6), Vector3(1.3, 1.125, 5.6), trim, Vector3.ZERO, false, 110.0, true)
	_add_box(h, Vector3(2.2, 1.5, 0.08), Vector3(0.0, 0.95, 5.6), _mat_metal, Vector3.ZERO, false, 95.0, true)
	_add_box(h, Vector3(9.8, 3.3, 7.6), Vector3(0.0, 1.65, -0.4), pmat, Vector3.ZERO, true, 0.0, true)
	_add_box(h, Vector3(10.2, 0.32, 8.2), Vector3(0.0, 3.38, -0.1), trim, Vector3.ZERO, false)
	_add_box(h, Vector3(9.8, 3.2, 6.2), Vector3(0.0, 5.1, -1.1), pmat, Vector3.ZERO, true, 0.0, true)
	_add_box(h, Vector3(3.12, 6.7, 7.9), Vector3(-3.6, 3.35, -0.25), amat, Vector3.ZERO, true, 0.0, true)
	_add_box(h, Vector3(10.4, 0.34, 8.4), Vector3(0.0, 6.82, 0.0), trim)
	_add_box(h, Vector3(10.2, 0.85, 0.25), Vector3(0.0, 7.38, 3.95), trim, Vector3.ZERO, false)
	_add_box(h, Vector3(6.4, 0.92, 0.22), Vector3(1.5, 3.98, 3.65), amat, Vector3.ZERO, false)
	_add_box(h, Vector3(6.2, 0.08, 0.14), Vector3(1.5, 4.65, 3.65), _mat_metal, Vector3.ZERO, false, 90.0)
	_add_box(h, Vector3(1.5, 2.35, 0.14), Vector3(1.2, 1.18, 3.45), _mat_wood, Vector3.ZERO, false)
	_add_box(h, Vector3(1.3, 2.15, 0.14), Vector3(1.2, 4.62, 2.05), _mat_wood, Vector3.ZERO, false)
	for wpos: Vector3 in [Vector3(3.4, 1.85, 3.45), Vector3(3.4, 5.1, 2.05), Vector3(-0.7, 1.85, 3.45), Vector3(-3.6, 5.1, 3.74)]:
		_add_box(h, Vector3(1.4, 1.25, 0.14), wpos, _mat_dark, Vector3.ZERO, false)
		_add_box(h, Vector3(1.68, 0.14, 0.52), wpos + Vector3(0.0, 0.72, 0.18), trim, Vector3.ZERO, false, 100.0)


func _build_bus_stand(parent: Node3D, pos: Vector3) -> void:
	var bs: Node3D = Node3D.new()
	bs.name = "BusStand"
	bs.position = pos
	parent.add_child(bs)
	_add_box(bs, Vector3(22.0, 0.14, 42.0), Vector3(2.0, 0.07, 0.0), _mat_sidewalk, Vector3.ZERO, false, 0.0, true)
	_add_box(bs, Vector3(10.5, 0.42, 34.0), Vector3(0.5, 5.2, 0.0), _plaster_mat(Color(0.84, 0.80, 0.76, 1.0)), Vector3.ZERO, true, 0.0, true)
	_add_box(bs, Vector3(4.2, 0.16, 34.4), Vector3(-5.6, 4.45, 0.0), _mat_awning, Vector3(0.0, 0.0, 14.0), false)
	for pz: float in [-14.0, -7.0, 0.0, 7.0, 14.0]:
		_add_box(bs, Vector3(0.45, 5.0, 0.45), Vector3(-3.8, 2.5, pz), _plaster_mat(Color(0.76, 0.72, 0.66, 1.0)), Vector3.ZERO, false, 0.0, true)
		_add_box(bs, Vector3(0.45, 5.0, 0.45), Vector3(4.4, 2.5, pz), _plaster_mat(Color(0.76, 0.72, 0.66, 1.0)), Vector3.ZERO, false, 0.0, true)
	_add_box(bs, Vector3(0.4, 4.2, 32.0), Vector3(5.2, 2.1, 0.0), _plaster_mat(Color(0.86, 0.80, 0.74, 1.0)), Vector3.ZERO, true, 0.0, true)
	_add_sign_panel(bs, "sign_bus_stand.png", Vector2(7.8, 1.9), Vector3(-4.95, 6.25, -4.0), -90.0)


func _build_shop_row(parent: Node3D, pos: Vector3, yaw_deg: float, signs: Array[String]) -> void:
	var row: Node3D = Node3D.new()
	row.position = pos; row.rotation_degrees.y = yaw_deg
	parent.add_child(row)
	var body_colors: Array[Color] = [Color(0.86, 0.82, 0.74, 1.0), Color(0.80, 0.74, 0.64, 1.0)]
	for i: int in range(signs.size()):
		var sx: float = -4.2 + float(i) * 8.4
		_add_box(row, Vector3(8.0, 4.2, 6.6), Vector3(sx, 2.1, -0.5), _plaster_mat(body_colors[i % body_colors.size()]), Vector3.ZERO, true, 0.0, true)
		_add_box(row, Vector3(5.4, 2.75, 0.2), Vector3(sx, 1.55, 2.86), _mat_dark, Vector3.ZERO, false)
		_add_box(row, Vector3(7.6, 0.26, 1.1), Vector3(sx, 0.13, 3.3), _mat_stone, Vector3.ZERO, false, 95.0)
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
		west_xs.append(wp); east_xs.append(ep)
		for p: Vector3 in [wp, ep]:
			var side_sign: float = 1.0 if p.x < 0.0 else -1.0
			_add_cyl(parent, 0.11, 0.18, 9.2, 6, p + Vector3(0.0, 4.6, 0.0), pole_mat, Vector3.ZERO, true, 160.0, true)
			_add_box(parent, Vector3(1.8, 0.12, 0.12), p + Vector3(0.0, 8.6, 0.0), _mat_metal, Vector3.ZERO, false, 120.0)
			_add_box(parent, Vector3(1.4, 0.08, 0.08), p + Vector3(side_sign * 0.65, 7.6, 0.0), _mat_metal, Vector3(0.0, 0.0, -side_sign * 14.0), false, 110.0)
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
	wmi.visibility_range_end = 125.0
	parent.add_child(wmi)


func _add_sag_wire(st: SurfaceTool, a: Vector3, b: Vector3, sag: float) -> void:
	var segs: int = 6
	var up: Vector3 = Vector3(0.0, 0.025, 0.0)
	for s: int in range(segs):
		var t0: float = float(s) / float(segs)
		var t1: float = float(s + 1) / float(segs)
		var p0: Vector3 = a.lerp(b, t0) - Vector3(0.0, sin(t0 * PI) * sag, 0.0)
		var p1: Vector3 = a.lerp(b, t1) - Vector3(0.0, sin(t1 * PI) * sag, 0.0)
		st.add_vertex(p0 - up); st.add_vertex(p1 - up); st.add_vertex(p1 + up)
		st.add_vertex(p0 - up); st.add_vertex(p1 + up); st.add_vertex(p0 + up)


func _build_street_vehicles(_parent: Node3D) -> void:
	# Bus and Auto-rickshaw are now real enterable/drivable CharacterBody3D scenes in marudham_playable.tscn.
	pass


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
			st.add_vertex(c0 + Vector3(cos(a0) * r0, 0.0, sin(a0) * r0))
			st.add_vertex(c0 + Vector3(cos(a1) * r0, 0.0, sin(a1) * r0))
			st.add_vertex(c1 + Vector3(cos(a1) * r1, 0.0, sin(a1) * r1))
			st.add_vertex(c0 + Vector3(cos(a0) * r0, 0.0, sin(a0) * r0))
			st.add_vertex(c1 + Vector3(cos(a1) * r1, 0.0, sin(a1) * r1))
			st.add_vertex(c1 + Vector3(cos(a0) * r1, 0.0, sin(a0) * r1))
	st.generate_normals()
	return st.commit()


func _make_palm_crown_mesh(fronds: int, segments: int) -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var top: Vector3 = Vector3(0.95 if segments > 1 else 0.35, 11.1, 0.0)
	var c0: Color = Color(0.14, 0.34, 0.14, 1.0)
	var c1: Color = Color(0.20, 0.44, 0.16, 1.0)
	var c2: Color = Color(0.28, 0.50, 0.18, 1.0)
	for f: int in range(fronds):
		var a: float = float(f) * TAU / float(fronds) + (0.2 if f % 2 == 0 else 0.0)
		var dir: Vector3 = Vector3(cos(a), 0.0, sin(a))
		var side: Vector3 = Vector3(-dir.z, 0.0, dir.x)
		var droop: float = -0.35 if f % 3 == 0 else 0.15
		if segments >= 2:
			var p1l: Vector3 = top + dir * 1.8 + Vector3(0.0, 0.95 + droop, 0.0) + side * 0.52
			var p1r: Vector3 = top + dir * 1.8 + Vector3(0.0, 0.95 + droop, 0.0) - side * 0.52
			var p2l: Vector3 = top + dir * 3.4 + Vector3(0.0, 0.25 + droop, 0.0) + side * 0.34
			var p2r: Vector3 = top + dir * 3.4 + Vector3(0.0, 0.25 + droop, 0.0) - side * 0.34
			var tip: Vector3 = top + dir * 4.7 + Vector3(0.0, -1.35 + droop, 0.0)
			st.set_color(c0); st.add_vertex(top); st.set_color(c1); st.add_vertex(p1l); st.set_color(c1); st.add_vertex(p1r)
			st.set_color(c1); st.add_vertex(p1l); st.set_color(c1); st.add_vertex(p2l); st.set_color(c1); st.add_vertex(p1r)
			st.set_color(c1); st.add_vertex(p1r); st.set_color(c1); st.add_vertex(p2l); st.set_color(c1); st.add_vertex(p2r)
			st.set_color(c1); st.add_vertex(p2l); st.set_color(c2); st.add_vertex(tip); st.set_color(c1); st.add_vertex(p2r)
		else:
			st.set_color(c0); st.add_vertex(top)
			st.set_color(c1); st.add_vertex(top + dir * 2.2 + Vector3(0.0, 0.6, 0.0) + side * 0.6)
			st.set_color(c2); st.add_vertex(top + dir * 4.3 + Vector3(0.0, -0.9, 0.0))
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


func _spawn_mm_colored(parent: Node3D, node_name: String, mesh: Mesh, mat: Material, tfs: Array[Transform3D], cols: Array[Color], cast_sh: bool, vr_begin: float, vr_end: float) -> void:
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = tfs.size()
	for i: int in range(tfs.size()):
		mm.set_instance_transform(i, tfs[i])
		mm.set_instance_color(i, cols[i])
	var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mmi.name = node_name
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_sh else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.visibility_range_begin = vr_begin
	mmi.visibility_range_end = vr_end
	parent.add_child(mmi)


var _glb_cache: Dictionary = {}


func _get_glb(path: String) -> PackedScene:
	if not _glb_cache.has(path):
		_glb_cache[path] = load(path) as PackedScene
	return _glb_cache[path] as PackedScene


func _spawn_glb_prop(parent: Node3D, path: String, pos: Vector3, yaw_deg: float, scl: Vector3 = Vector3.ONE, col_size: Vector3 = Vector3.ZERO, col_offset: Vector3 = Vector3.ZERO) -> Node3D:
	var ps: PackedScene = _get_glb(path)
	if ps == null:
		return null
	var inst: Node3D = ps.instantiate() as Node3D
	if inst == null:
		return null
	inst.position = pos
	inst.rotation_degrees.y = yaw_deg
	inst.scale = scl
	parent.add_child(inst)
	if col_size.x > 0.01 and col_size.y > 0.01 and col_size.z > 0.01:
		var world_off: Vector3 = col_offset.rotated(Vector3.UP, deg_to_rad(yaw_deg))
		_add_batch_col_box(col_size, pos + world_off, yaw_deg)
	return inst


func _build_highway_details(parent: Node3D) -> void:
	# 1. Crisp dashed white highway lane markings cleanly above asphalt y=0.062 (no Z-fighting!)
	var dash_mat: StandardMaterial3D = _flat_mat(Color(0.92, 0.91, 0.86, 1.0), 0.72)
	var dash_tfs: Array[Transform3D] = []
	for z_i: int in range(-32, 33):
		var zc: float = float(z_i) * 8.0
		if absf(zc - 56.0) < 5.8 or absf(zc + 58.0) < 5.8:
			continue
		dash_tfs.append(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.082, zc)))
	var dash_mesh: BoxMesh = BoxMesh.new()
	dash_mesh.size = Vector3(0.20, 0.022, 3.6)
	dash_mesh.material = dash_mat
	_spawn_mm(parent, "HighwayCenterDashes", dash_mesh, dash_tfs, false, 0.0, 180.0)

	# 2. Black-and-white striped Indian roadside curb blocks seated flush along sidewalk edge (x=±4.92, top y=0.175)
	var curb_w_tfs: Array[Transform3D] = []
	var curb_b_tfs: Array[Transform3D] = []
	for zi: int in range(-45, 45):
		var zc: float = float(zi) * 2.4
		if absf(zc - 56.0) < 6.4 or absf(zc + 58.0) < 6.4:
			continue
		if zi % 2 == 0:
			curb_w_tfs.append(Transform3D(Basis.IDENTITY, Vector3(4.92, 0.095, zc)))
		else:
			curb_b_tfs.append(Transform3D(Basis.IDENTITY, Vector3(4.92, 0.095, zc)))
		if zc > -18.5 and zc < -9.5:
			continue
		if zi % 2 == 0:
			curb_b_tfs.append(Transform3D(Basis.IDENTITY, Vector3(-4.92, 0.095, zc)))
		else:
			curb_w_tfs.append(Transform3D(Basis.IDENTITY, Vector3(-4.92, 0.095, zc)))
	var cb_w: BoxMesh = BoxMesh.new(); cb_w.size = Vector3(0.22, 0.16, 2.38); cb_w.material = _flat_mat(Color(0.88, 0.87, 0.84, 1.0), 0.85)
	var cb_b: BoxMesh = BoxMesh.new(); cb_b.size = Vector3(0.22, 0.16, 2.38); cb_b.material = _flat_mat(Color(0.14, 0.14, 0.15, 1.0), 0.85)
	_spawn_mm(parent, "CurbsWhite", cb_w, curb_w_tfs, false, 0.0, 120.0)
	_spawn_mm(parent, "CurbsBlack", cb_b, curb_b_tfs, false, 0.0, 120.0)

	# 3. Real CC0 double-arm streetlights along sidewalks (clear of drivable road x=[-5..+5])
	for lz: float in [-46.0, -24.0, 2.0, 26.0, 48.0, 74.0]:
		_spawn_glb_prop(parent, "res://models/street_lamp.glb", Vector3(6.8, 0.0, lz), 90.0, Vector3.ONE)
		_spawn_glb_prop(parent, "res://models/street_lamp.glb", Vector3(-6.8, 0.0, lz), 90.0, Vector3.ONE)
		_add_col_cyl(parent, 0.22, 6.0, Vector3(6.8, 3.0, lz))
		_add_col_cyl(parent, 0.22, 6.0, Vector3(-6.8, 3.0, lz))

	# 4. Real CC0 traffic signals at main crossroads (z = 56 & z = -58)
	_spawn_glb_prop(parent, "res://models/traffic_light.glb", Vector3(6.6, 0.0, 49.5), 180.0, Vector3.ONE)
	_spawn_glb_prop(parent, "res://models/traffic_light.glb", Vector3(-6.6, 0.0, 62.5), 0.0, Vector3.ONE)
	_spawn_glb_prop(parent, "res://models/traffic_light.glb", Vector3(6.6, 0.0, -51.5), 180.0, Vector3.ONE)


func _build_hero_glb_trees(parent: Node3D) -> void:
	# Real CC0 coconut palms & lush banyan trees along Temple Lane, Hero Street & Pond banks with trunk collisions!
	var palm_spots: Array[Vector3] = [
		Vector3(-22.0, 0.0, -23.0), Vector3(-34.0, 0.0, -23.0), Vector3(-44.0, 0.0, -24.0),
		Vector3(-22.0, 0.0, -5.0), Vector3(-36.0, 0.0, -5.0),
		Vector3(24.0, 0.0, -18.0), Vector3(26.0, 0.0, 20.0),
		Vector3(10.0, 0.0, 70.0), Vector3(24.0, 0.0, 68.0), Vector3(44.0, 0.0, 68.0),
		Vector3(62.0, 0.0, 82.0), Vector3(62.0, 0.0, 106.0), Vector3(46.0, 0.0, 121.0),
		Vector3(22.0, 0.0, 122.0),
		Vector3(-24.0, 0.0, 118.0), Vector3(-74.0, 0.0, 128.0),
		Vector3(156.0, 0.0, -214.0), Vector3(178.0, 0.0, -230.0),
	]
	for i: int in range(palm_spots.size()):
		var p: Vector3 = palm_spots[i]
		var sc: float = 0.92 + float(i % 4) * 0.11
		_spawn_glb_prop(parent, "res://models/coconut_palm.glb", p, float(i * 53), Vector3(sc, sc, sc))
		_add_col_cyl(parent, 0.34 * sc, 6.0, p + Vector3(0.0, 3.0, 0.0))

	var banyan_spots: Array[Vector3] = [
		Vector3(-42.0, 0.0, 18.0), Vector3(-54.0, 0.0, 24.0),
		Vector3(28.0, 0.0, -36.0), Vector3(30.0, 0.0, 42.0),
		Vector3(-18.0, 0.0, 74.0), Vector3(60.5, 0.0, 72.0),
		Vector3(-34.0, 0.0, 160.0),
	]
	for i: int in range(banyan_spots.size()):
		var bp: Vector3 = banyan_spots[i]
		var bsc: float = 0.95 + float(i % 3) * 0.15
		_spawn_glb_prop(parent, "res://models/banyan_tree.glb", bp, float(i * 77), Vector3(bsc, bsc, bsc))
		_add_col_cyl(parent, 1.35 * bsc, 5.0, bp + Vector3(0.0, 2.5, 0.0))


func _register_enterable_spot(id: String, display_name: String, kind: String, door_pos: Vector3, exit_pos: Vector3, exit_yaw_deg: float) -> void:
	enterable_spots.append({
		"id": id,
		"name": display_name,
		"kind": kind,
		"door_pos": door_pos,
		"exit_pos": exit_pos,
		"exit_yaw": exit_yaw_deg,
	})


func _build_door_mat(parent: Node3D, pos: Vector3, yaw_deg: float, col: Color) -> void:
	var mat: StandardMaterial3D = _flat_mat(col, 0.85)
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = 0.35
	var bm: BoxMesh = BoxMesh.new()
	bm.size = Vector3(1.6, 0.04, 0.95)
	bm.material = mat
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = bm
	mi.position = pos
	mi.rotation_degrees.y = yaw_deg
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 90.0
	parent.add_child(mi)


func _build_shop_sign_and_mat(parent: Node3D, pos: Vector3, yaw_deg: float, title: String, subtitle: String, bg_col: Color, accent_col: Color) -> void:
	var holder: Node3D = Node3D.new()
	holder.position = pos
	holder.rotation_degrees.y = yaw_deg
	parent.add_child(holder)

	# Glowing fascia signboard facing outward (+Z in holder local space)
	var board_mat: StandardMaterial3D = StandardMaterial3D.new()
	board_mat.albedo_color = bg_col
	board_mat.roughness = 0.38
	board_mat.emission_enabled = true
	board_mat.emission = bg_col
	board_mat.emission_energy_multiplier = 0.55
	var board_mesh: BoxMesh = BoxMesh.new()
	board_mesh.size = Vector3(5.8, 1.18, 0.16)
	board_mesh.material = board_mat
	var board: MeshInstance3D = MeshInstance3D.new()
	board.mesh = board_mesh
	board.position = Vector3(0.0, 2.95, 0.0)
	board.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	board.visibility_range_end = 150.0
	holder.add_child(board)

	# Gold border trim frame
	var trim_mat: StandardMaterial3D = StandardMaterial3D.new()
	trim_mat.albedo_color = accent_col
	trim_mat.emission_enabled = true
	trim_mat.emission = accent_col
	trim_mat.emission_energy_multiplier = 0.9
	var trim_top: BoxMesh = BoxMesh.new()
	trim_top.size = Vector3(6.0, 0.09, 0.20)
	trim_top.material = trim_mat
	for ty: float in [3.56, 2.34]:
		var tm: MeshInstance3D = MeshInstance3D.new()
		tm.mesh = trim_top
		tm.position = Vector3(0.0, ty, 0.0)
		tm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		tm.visibility_range_end = 150.0
		holder.add_child(tm)

	# Crisp Label3D title & subtitle facing the street
	var l_title: Label3D = Label3D.new()
	l_title.text = title
	l_title.font_size = 54
	l_title.pixel_size = 0.0085
	l_title.modulate = accent_col
	l_title.outline_modulate = Color(0.06, 0.06, 0.08, 1.0)
	l_title.outline_size = 10
	l_title.position = Vector3(0.0, 3.10, 0.11)
	l_title.visibility_range_end = 140.0
	holder.add_child(l_title)

	var l_sub: Label3D = Label3D.new()
	l_sub.text = subtitle
	l_sub.font_size = 28
	l_sub.pixel_size = 0.0075
	l_sub.modulate = Color(1.0, 0.98, 0.92, 0.96)
	l_sub.outline_modulate = Color(0.06, 0.06, 0.08, 1.0)
	l_sub.outline_size = 6
	l_sub.position = Vector3(0.0, 2.62, 0.11)
	l_sub.visibility_range_end = 110.0
	holder.add_child(l_sub)

	# Glowing entrance doorway marker mat flush on sidewalk
	var mat_col: Color = accent_col
	var mat_mesh: BoxMesh = BoxMesh.new()
	mat_mesh.size = Vector3(2.2, 0.04, 1.15)
	var m_floor: StandardMaterial3D = _flat_mat(mat_col, 0.65)
	m_floor.emission_enabled = true
	m_floor.emission = mat_col
	m_floor.emission_energy_multiplier = 0.55
	mat_mesh.material = m_floor
	var mi_mat: MeshInstance3D = MeshInstance3D.new()
	mi_mat.mesh = mat_mesh
	mi_mat.position = Vector3(0.0, 0.12, 0.72)
	mi_mat.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi_mat.visibility_range_end = 90.0
	holder.add_child(mi_mat)


