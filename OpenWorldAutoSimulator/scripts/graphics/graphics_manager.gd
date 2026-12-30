class_name GraphicsManager
extends Node
## Central scalable 3D rendering controller for Marudham.
## Coordinates Quality tiers (Low / Medium / High / Ultra) and Atmosphere presets
## (Daytime / Sunset / Night / Rainy) across Environment, SunLight, Exponential Height Fog,
## HDR Bloom, Cinematic Colour Grading LUTs, SSAO/Volumetric hooks, Planar Reflections,
## GPU Instancing density, Emissive Night Lights, Wet Road Shaders, Motion Blur, and Rain.

enum Quality { LOW = 0, MEDIUM = 1, HIGH = 2, ULTRA = 3 }
enum Atmosphere { DAYTIME = 0, SUNSET = 1, NIGHT = 2, RAINY = 3 }

const QUALITY_NAMES: Array[String] = ["Low", "Medium", "High", "Ultra"]
const ATMOS_NAMES: Array[String] = ["Daytime", "Sunset", "Night", "Rainy"]

var current_quality: int = Quality.HIGH
var current_atmosphere: int = Atmosphere.DAYTIME
var motion_blur_enabled: bool = false

var _world: Node3D = null
var _world_env: WorldEnvironment = null
var _sun: DirectionalLight3D = null
var _planar: PlanarReflectionController = null
var _fx: PostProcessFX = null
var _instancing: GpuInstancingManager = null
var _emissive: EmissiveLightsManager = null
var _water_mats: Array[ShaderMaterial] = []
var _road_mats: Array[ShaderMaterial] = []
var _vehicles_cb: Callable = Callable()

var _lut_cache: Dictionary = {}
var _sky_hdri: Texture2D = null
var _map_open: bool = false
var _planar_paused: bool = false
var _inside_interior: bool = false


func setup(world_node: Node3D, parent_3d: Node3D, vehicles_cb: Callable = Callable()) -> void:
	_world = world_node
	_vehicles_cb = vehicles_cb
	_world_env = _world.get_node_or_null("WorldEnvironment") as WorldEnvironment
	_sun = _world.get_node_or_null("SunLight") as DirectionalLight3D
	_sky_hdri = load("res://textures/pbr/belfast_sunset_puresky_1k.hdr") as Texture2D

	if _world.has_method("get_instancing_manager"):
		_instancing = _world.call("get_instancing_manager") as GpuInstancingManager
	if _world.has_method("get_emissive_manager"):
		_emissive = _world.call("get_emissive_manager") as EmissiveLightsManager
	if _world.has_method("get_water_materials"):
		_water_mats = _world.call("get_water_materials") as Array[ShaderMaterial]
	if _world.has_method("get_road_materials"):
		_road_mats = _world.call("get_road_materials") as Array[ShaderMaterial]

	# Pre-generate 1D colour-grading LUTs (256x1, negligible memory)
	_lut_cache[Atmosphere.DAYTIME] = ProceduralTextures.make_grading_lut(
		Color(0.95, 0.98, 1.04), Color(1.02, 1.01, 0.99), Color(1.05, 1.03, 0.98), 0.01, 1.08
	)
	_lut_cache[Atmosphere.SUNSET] = ProceduralTextures.make_grading_lut(
		Color(0.88, 0.86, 1.06), Color(1.06, 0.98, 0.90), Color(1.12, 0.97, 0.82), 0.0, 1.12
	)
	_lut_cache[Atmosphere.NIGHT] = ProceduralTextures.make_grading_lut(
		Color(0.76, 0.88, 1.16), Color(0.88, 0.94, 1.10), Color(1.06, 0.98, 0.88), -0.02, 1.18
	)
	_lut_cache[Atmosphere.RAINY] = ProceduralTextures.make_grading_lut(
		Color(0.84, 0.92, 1.02), Color(0.94, 0.98, 1.03), Color(0.96, 1.00, 1.06), -0.01, 1.06
	)

	# Planar water reflection controller
	var water_meshes: Array[MeshInstance3D] = []
	if _world.has_method("get_water_meshes"):
		water_meshes = _world.call("get_water_meshes") as Array[MeshInstance3D]
	if not water_meshes.is_empty() and not _water_mats.is_empty():
		_planar = PlanarReflectionController.new()
		_planar.name = "PlanarReflectionController"
		parent_3d.add_child(_planar)
		_planar.setup(MarudhamMapData.WATER_SURFACE_Y, _water_mats, water_meshes, _world_env.environment if _world_env != null else null)

	# Motion blur + monsoon rain particles
	_fx = PostProcessFX.new()
	_fx.name = "PostProcessFX"
	add_child(_fx)
	_fx.setup(parent_3d)
	_fx.set_blur_enabled(motion_blur_enabled)

	apply_all()


func set_motion_blur_enabled(enabled: bool) -> void:
	motion_blur_enabled = enabled
	if _fx != null:
		_fx.set_blur_enabled(enabled)


func set_quality(q: int) -> void:
	current_quality = clampi(q, Quality.LOW, Quality.ULTRA)
	apply_all()


func set_atmosphere(a: int) -> void:
	current_atmosphere = clampi(a, Atmosphere.DAYTIME, Atmosphere.RAINY)
	apply_all()


func set_map_open(is_open: bool) -> void:
	_map_open = is_open
	if _world_env != null and _world_env.environment != null:
		_world_env.environment.fog_enabled = (not is_open) and (not _inside_interior)


func set_interior_mode(inside: bool) -> void:
	_inside_interior = inside
	set_planar_paused(inside)
	if _world_env != null and _world_env.environment != null:
		_world_env.environment.fog_enabled = (not inside) and (not _map_open)
		_world_env.environment.ambient_light_energy = 0.22 if inside else _day_ambient_energy()


func _day_ambient_energy() -> float:
	match current_atmosphere:
		Atmosphere.SUNSET: return 0.26
		Atmosphere.NIGHT: return 0.46
		Atmosphere.RAINY: return 0.38
		_: return 0.36


func set_planar_paused(paused: bool) -> void:
	_planar_paused = paused
	if _planar != null and _planar.has_method("set_paused"):
		_planar.call("set_paused", paused)


func get_summary() -> String:
	return "%s · %s" % [QUALITY_NAMES[current_quality], ATMOS_NAMES[current_atmosphere]]


func apply_all() -> void:
	if _world_env == null or _sun == null:
		return

	var is_web: bool = OS.has_feature("web")

	# Quality tier parameters — tighter shadow_dist increases shadow sharpness near the player
	# while cutting distant casters for huge mobile/WebGL2 FPS wins.
	var shadow_size: int = 2048
	var shadow_dist: float = 125.0
	var shadow_blur: float = 1.4
	var msaa: Viewport.MSAA = Viewport.MSAA_DISABLED
	var refl_on: bool = true
	var refl_res: int = 320
	var refl_str: float = 0.72
	var refl_skip: int = 2
	var inst_density: float = 1.0
	var bloom_on: bool = true
	var bloom_scale: float = 1.0
	var blur_scale: float = 0.85
	var rain_count: int = 420
	var max_lights: int = 8
	var ssao_on: bool = false
	var vol_fog_on: bool = false

	match current_quality:
		Quality.LOW:
			shadow_size = 1024; shadow_dist = 70.0; shadow_blur = 0.8
			msaa = Viewport.MSAA_DISABLED
			refl_on = false; refl_res = 128; refl_str = 0.0; refl_skip = 3
			inst_density = 0.45; bloom_on = false; bloom_scale = 0.0
			blur_scale = 0.0; rain_count = 0; max_lights = 2
		Quality.MEDIUM:
			shadow_size = 1024 if is_web else 2048; shadow_dist = 105.0; shadow_blur = 1.1
			msaa = Viewport.MSAA_DISABLED
			refl_on = true; refl_res = 256; refl_str = 0.56; refl_skip = 3
			inst_density = 0.72; bloom_on = true; bloom_scale = 0.72
			blur_scale = 0.45; rain_count = 200; max_lights = 4
		Quality.HIGH:
			shadow_size = 2048; shadow_dist = 125.0; shadow_blur = 1.4
			msaa = Viewport.MSAA_DISABLED if is_web else Viewport.MSAA_2X
			refl_on = true; refl_res = 320; refl_str = 0.76; refl_skip = 2
			inst_density = 1.0; bloom_on = true; bloom_scale = 1.0
			blur_scale = 0.85; rain_count = 480; max_lights = 8
			ssao_on = not is_web
		Quality.ULTRA:
			shadow_size = 2048 if is_web else 4096; shadow_dist = 160.0; shadow_blur = 1.8
			msaa = Viewport.MSAA_2X if is_web else Viewport.MSAA_4X
			refl_on = true; refl_res = 384; refl_str = 0.84; refl_skip = 2
			inst_density = 1.25; bloom_on = true; bloom_scale = 1.15
			blur_scale = 1.0; rain_count = 720; max_lights = 12
			ssao_on = not is_web; vol_fog_on = not is_web

	# Viewport MSAA & directional shadow atlas (safe on all renderers)
	var vp: Viewport = get_viewport()
	if vp != null:
		vp.msaa_3d = msaa
	RenderingServer.directional_shadow_atlas_set_size(shadow_size, true)
	_sun.directional_shadow_max_distance = shadow_dist
	_sun.shadow_blur = shadow_blur

	# Atmosphere parameters
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky: Sky = Sky.new()
	sky.radiance_size = Sky.RADIANCE_SIZE_128 if current_quality <= Quality.MEDIUM else Sky.RADIANCE_SIZE_256

	var night_factor: float = 0.0
	var wetness: float = 0.0
	var wind_mult: float = 1.0
	var rain_int: float = 0.0
	var water_shallow: Color = Color(0.08, 0.28, 0.34, 0.88)
	var water_deep: Color = Color(0.02, 0.12, 0.22, 0.95)
	var water_horizon: Color = Color(0.82, 0.68, 0.56, 1.0)
	var sun_col: Color = Color(1.0, 0.80, 0.56, 1.0)
	var fog_col: Color = Color(0.84, 0.70, 0.56, 1.0)
	var fog_density: float = 0.0014
	var fog_height: float = 14.0
	var fog_height_density: float = 0.045
	var exposure: float = 0.74
	var contrast: float = 1.08
	var saturation: float = 1.08
	var glow_intensity: float = 0.42
	var glow_bloom: float = 0.10
	var glow_threshold: float = 1.05

	match current_atmosphere:
		Atmosphere.DAYTIME:
			var psky: ProceduralSkyMaterial = ProceduralSkyMaterial.new()
			psky.sky_top_color = Color(0.14, 0.42, 0.84, 1.0)
			psky.sky_horizon_color = Color(0.70, 0.84, 0.96, 1.0)
			psky.ground_bottom_color = Color(0.20, 0.19, 0.16, 1.0)
			psky.ground_horizon_color = Color(0.62, 0.72, 0.80, 1.0)
			psky.sun_angle_max = 18.0
			sky.sky_material = psky
			_sun.rotation_degrees = Vector3(-46.0, 38.0, 0.0)
			sun_col = Color(1.0, 0.96, 0.88, 1.0)
			_sun.light_energy = 1.22
			env.ambient_light_color = Color(0.72, 0.84, 1.0, 1.0)
			env.ambient_light_energy = 0.36
			fog_col = Color(0.70, 0.82, 0.94, 1.0)
			fog_density = 0.00065; fog_height = 6.0; fog_height_density = 0.015
			exposure = 0.62; contrast = 1.12; saturation = 1.12
			glow_intensity = 0.18; glow_bloom = 0.03; glow_threshold = 1.28
			water_shallow = Color(0.04, 0.24, 0.34, 0.88)
			water_deep = Color(0.01, 0.10, 0.22, 0.95)
			water_horizon = Color(0.68, 0.82, 0.94, 1.0)
			night_factor = 0.0; wetness = 0.0; wind_mult = 0.9; rain_int = 0.0

		Atmosphere.SUNSET:
			if _sky_hdri != null:
				var pano: PanoramaSkyMaterial = PanoramaSkyMaterial.new()
				pano.panorama = _sky_hdri
				sky.sky_material = pano
			else:
				var psky: ProceduralSkyMaterial = ProceduralSkyMaterial.new()
				psky.sky_top_color = Color(0.20, 0.18, 0.42, 1.0)
				psky.sky_horizon_color = Color(0.92, 0.52, 0.30, 1.0)
				sky.sky_material = psky
			_sun.rotation_degrees = Vector3(-18.5, -34.0, 0.0)
			sun_col = Color(1.0, 0.72, 0.44, 1.0)
			_sun.light_energy = 0.88
			env.ambient_light_color = Color(0.76, 0.64, 0.62, 1.0)
			env.ambient_light_energy = 0.26
			fog_col = Color(0.78, 0.58, 0.46, 1.0)
			fog_density = 0.00095; fog_height = 9.0; fog_height_density = 0.028
			exposure = 0.54; contrast = 1.14; saturation = 1.14
			glow_intensity = 0.36; glow_bloom = 0.08; glow_threshold = 1.10
			water_shallow = Color(0.03, 0.15, 0.24, 0.90)
			water_deep = Color(0.01, 0.06, 0.14, 0.96)
			water_horizon = Color(0.84, 0.60, 0.44, 1.0)
			night_factor = 0.45; wetness = 0.0; wind_mult = 1.0; rain_int = 0.0

		Atmosphere.NIGHT:
			var nsky: ProceduralSkyMaterial = ProceduralSkyMaterial.new()
			nsky.sky_top_color = Color(0.04, 0.08, 0.20, 1.0)
			nsky.sky_horizon_color = Color(0.14, 0.22, 0.40, 1.0)
			nsky.ground_bottom_color = Color(0.03, 0.05, 0.10, 1.0)
			nsky.ground_horizon_color = Color(0.10, 0.16, 0.28, 1.0)
			nsky.energy_multiplier = 1.25
			sky.sky_material = nsky
			_sun.rotation_degrees = Vector3(-34.0, 128.0, 0.0)
			sun_col = Color(0.58, 0.74, 1.0, 1.0) # Cool bright moonlight
			_sun.light_energy = 0.62
			env.ambient_light_color = Color(0.32, 0.44, 0.68, 1.0)
			env.ambient_light_energy = 0.46
			fog_col = Color(0.12, 0.18, 0.34, 1.0)
			fog_density = 0.0014; fog_height = 8.0; fog_height_density = 0.038
			exposure = 0.94; contrast = 1.12; saturation = 1.08
			glow_intensity = 0.62; glow_bloom = 0.14; glow_threshold = 0.86
			water_shallow = Color(0.03, 0.12, 0.22, 0.90)
			water_deep = Color(0.01, 0.05, 0.12, 0.96)
			water_horizon = Color(0.18, 0.26, 0.46, 1.0)
			night_factor = 1.0; wetness = 0.12; wind_mult = 0.75; rain_int = 0.0

		Atmosphere.RAINY:
			var rsky: ProceduralSkyMaterial = ProceduralSkyMaterial.new()
			rsky.sky_top_color = Color(0.18, 0.23, 0.29, 1.0)
			rsky.sky_horizon_color = Color(0.42, 0.48, 0.56, 1.0)
			rsky.ground_bottom_color = Color(0.12, 0.14, 0.16, 1.0)
			rsky.ground_horizon_color = Color(0.34, 0.39, 0.45, 1.0)
			rsky.sun_angle_max = 6.0
			sky.sky_material = rsky
			_sun.rotation_degrees = Vector3(-42.0, -25.0, 0.0)
			sun_col = Color(0.76, 0.85, 0.96, 1.0)
			_sun.light_energy = 0.66
			env.ambient_light_color = Color(0.48, 0.56, 0.66, 1.0)
			env.ambient_light_energy = 0.38
			fog_col = Color(0.42, 0.48, 0.56, 1.0)
			fog_density = 0.0019; fog_height = 12.0; fog_height_density = 0.038
			exposure = 0.66; contrast = 1.12; saturation = 0.90
			glow_intensity = 0.48; glow_bloom = 0.11; glow_threshold = 0.96
			water_shallow = Color(0.05, 0.13, 0.19, 0.92)
			water_deep = Color(0.02, 0.06, 0.11, 0.97)
			water_horizon = Color(0.42, 0.48, 0.56, 1.0)
			night_factor = 0.72; wetness = 1.0; wind_mult = 2.0; rain_int = 1.0

	_sun.light_color = sun_col
	_sun.shadow_enabled = true

	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.72
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY

	# ACES cinematic tonemapping + 1D LUT colour grading
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = exposure
	env.tonemap_white = 1.35
	env.adjustment_enabled = true
	env.adjustment_brightness = 1.0
	env.adjustment_contrast = contrast
	env.adjustment_saturation = saturation
	if _lut_cache.has(current_atmosphere):
		env.adjustment_color_correction = _lut_cache[current_atmosphere] as Texture2D

	# Exponential Height Fog
	env.fog_enabled = not _map_open
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_light_color = fog_col
	env.fog_density = fog_density
	env.fog_height = fog_height
	env.fog_height_density = fog_height_density
	env.fog_sky_affect = 0.16
	env.fog_sun_scatter = 0.18 if current_atmosphere == Atmosphere.SUNSET else 0.06

	# HDR Bloom (calibrated so emissive lights glow softly without overexposing white walls)
	env.glow_enabled = bloom_on
	if bloom_on:
		env.glow_normalized = true
		env.glow_intensity = glow_intensity * bloom_scale
		env.glow_bloom = glow_bloom * bloom_scale
		env.glow_hdr_threshold = glow_threshold
		env.glow_hdr_scale = 1.6
		env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT

	# Native SSAO & Volumetric Fog (enabled on Forward+; Mobile/Compatibility receive baked contact AO + height fog)
	var renderer_method: String = str(ProjectSettings.get_setting("rendering/renderer/rendering_method", "mobile"))
	if renderer_method == "forward_plus":
		env.ssao_enabled = ssao_on
		env.ssao_radius = 1.1
		env.ssao_intensity = 1.4
		env.volumetric_fog_enabled = vol_fog_on
		env.volumetric_fog_density = 0.004 if current_atmosphere == Atmosphere.RAINY else 0.0018
		env.volumetric_fog_albedo = fog_col

	_world_env.environment = env

	# Propagate atmosphere to all subsystems
	var sun_dir: Vector3 = -_sun.global_transform.basis.z
	for sm: ShaderMaterial in _water_mats:
		if sm != null:
			sm.set_shader_parameter("shallow_color", water_shallow)
			sm.set_shader_parameter("deep_color", water_deep)
			sm.set_shader_parameter("sky_horizon_color", water_horizon)
			sm.set_shader_parameter("sun_color", sun_col)
			sm.set_shader_parameter("sun_dir", -sun_dir)
			sm.set_shader_parameter("rain_intensity", rain_int)

	for rm: ShaderMaterial in _road_mats:
		if rm != null:
			rm.set_shader_parameter("wetness", wetness)

	if _planar != null:
		_planar.set_environment(env)
		_planar.set_quality(refl_on, refl_res, refl_str, refl_skip)

	if _instancing != null:
		_instancing.set_density_scale(inst_density)
		_instancing.set_weather(wetness, wind_mult, night_factor)

	if _emissive != null:
		_emissive.apply_state(night_factor, max_lights)

	if _fx != null:
		_fx.set_quality(blur_scale, rain_count)
		_fx.set_rain_intensity(rain_int)

	# Update vehicle headlight emission & SpotLight beams
	if _vehicles_cb.is_valid():
		var vlist: Array = _vehicles_cb.call() as Array
		for v: Node in vlist:
			if v != null and is_instance_valid(v) and v.has_method("set_headlights_intensity"):
				v.call("set_headlights_intensity", night_factor)
