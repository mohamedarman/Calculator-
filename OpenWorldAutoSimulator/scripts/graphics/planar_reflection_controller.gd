class_name PlanarReflectionController
extends Node3D
## Real-time camera-matched planar reflection renderer using a SubViewport mirror camera
## reflected across the horizontal pond water plane (y = plane_y).
## Water meshes are moved to visual layer 20 so the reflection camera excludes water itself.

const WATER_LAYER_BIT: int = 1 << 19 # Visual layer 20 (1-indexed)
const GROUND_LAYER_BIT: int = 1 << 18 # Visual layer 19 (1-indexed; underside would block mirror cam)

var _plane_y: float = 0.0
var _vp: SubViewport = null
var _cam: Camera3D = null
var _water_mats: Array[ShaderMaterial] = []
var _resolution: int = 512
var _strength: float = 0.72
var _frame_skip: int = 1
var _frame_counter: int = 0
var _enabled: bool = true


func setup(plane_y: float, water_mats: Array[ShaderMaterial], water_meshes: Array[MeshInstance3D], env: Environment = null) -> void:
	_plane_y = plane_y
	_water_mats = water_mats

	# Move water surfaces to layer 20 so main camera sees them while mirror camera skips them
	for wmi: MeshInstance3D in water_meshes:
		if wmi != null and is_instance_valid(wmi):
			wmi.layers = WATER_LAYER_BIT

	_vp = SubViewport.new()
	_vp.name = "PlanarReflectionViewport"
	_vp.size = Vector2i(_resolution, _resolution)
	_vp.own_world_3d = false
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_vp.transparent_bg = false
	_vp.msaa_3d = Viewport.MSAA_DISABLED
	add_child(_vp)

	_cam = Camera3D.new()
	_cam.name = "PlanarReflectionCamera"
	_cam.cull_mask = 0xFFFFF & (~WATER_LAYER_BIT) & (~GROUND_LAYER_BIT)
	_cam.near = 0.35
	_cam.far = 650.0
	if env != null:
		_cam.environment = env
	_vp.add_child(_cam)

	_push_texture_to_materials()


func _push_texture_to_materials() -> void:
	var tex: Texture2D = _vp.get_texture() if _vp != null else null
	for sm: ShaderMaterial in _water_mats:
		if sm != null:
			if tex != null and _enabled:
				sm.set_shader_parameter("planar_reflection_tex", tex)
				sm.set_shader_parameter("planar_reflection_strength", _strength)
			else:
				sm.set_shader_parameter("planar_reflection_strength", 0.0)


func set_quality(enabled: bool, resolution: int, strength: float, frame_skip: int) -> void:
	_enabled = enabled
	_resolution = maxi(128, resolution)
	_strength = clampf(strength, 0.0, 1.0)
	_frame_skip = maxi(1, frame_skip)
	if _vp != null:
		var w: int = int(roundf(float(_resolution) * 1.7778))
		_vp.size = Vector2i(w, _resolution)
		_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if _enabled else SubViewport.UPDATE_DISABLED
	_push_texture_to_materials()


func set_environment(env: Environment) -> void:
	if _cam != null:
		_cam.environment = env


func _process(_delta: float) -> void:
	if not _enabled or _vp == null or _cam == null:
		return
	var main_vp: Viewport = get_viewport()
	if main_vp == null:
		return
	var main_cam: Camera3D = main_vp.get_camera_3d()
	if main_cam == null or main_cam == _cam:
		return

	_frame_counter += 1
	if (_frame_counter % _frame_skip) != 0:
		return

	# Match FOV & mirror position + forward direction strictly across horizontal water plane y = _plane_y
	_cam.fov = main_cam.fov
	var src_pos: Vector3 = main_cam.global_position
	var src_fwd: Vector3 = -main_cam.global_transform.basis.z
	var mirror_pos: Vector3 = Vector3(src_pos.x, 2.0 * _plane_y - src_pos.y, src_pos.z)
	var mirror_fwd: Vector3 = Vector3(src_fwd.x, -src_fwd.y, src_fwd.z).normalized()
	if absf(mirror_fwd.y) > 0.995:
		mirror_fwd = Vector3(0.0, mirror_fwd.y, -0.1).normalized()

	# Keep camera upright so SCREEN_UV.y flip maps cleanly 1:1 with main viewport
	var target: Vector3 = mirror_pos + mirror_fwd * 25.0
	_cam.global_position = mirror_pos
	_cam.look_at(target, Vector3.UP)
	_cam.current = true
