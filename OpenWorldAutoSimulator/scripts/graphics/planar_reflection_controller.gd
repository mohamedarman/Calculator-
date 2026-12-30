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


var _pond_rects: Array[Rect2] = []
var _force_paused: bool = false
var _water_nearby: bool = false


func setup(plane_y: float, water_mats: Array[ShaderMaterial], water_meshes: Array[MeshInstance3D], env: Environment = null) -> void:
	_plane_y = plane_y
	_water_mats = water_mats
	_pond_rects.clear()
	for pd: Dictionary in MarudhamMapData.get_ponds():
		_pond_rects.append(pd["rect"] as Rect2)

	# Move water surfaces to layer 20 so main camera sees them while mirror camera skips them
	for wmi: MeshInstance3D in water_meshes:
		if wmi != null and is_instance_valid(wmi):
			wmi.layers = WATER_LAYER_BIT

	_vp = SubViewport.new()
	_vp.name = "PlanarReflectionViewport"
	_vp.size = Vector2i(_resolution, _resolution)
	_vp.own_world_3d = false
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_vp.transparent_bg = false
	_vp.msaa_3d = Viewport.MSAA_DISABLED
	add_child(_vp)

	_cam = Camera3D.new()
	_cam.name = "PlanarReflectionCamera"
	_cam.cull_mask = 0xFFFFF & (~WATER_LAYER_BIT) & (~GROUND_LAYER_BIT)
	_cam.near = 0.45
	_cam.far = 240.0
	if env != null:
		_cam.environment = env
	_vp.add_child(_cam)

	_push_texture_to_materials()


func set_paused(paused: bool) -> void:
	_force_paused = paused
	if paused and _vp != null:
		_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_push_texture_to_materials()


func _push_texture_to_materials() -> void:
	var tex: Texture2D = _vp.get_texture() if _vp != null else null
	var active: bool = (_enabled and _water_nearby and not _force_paused and tex != null)
	for sm: ShaderMaterial in _water_mats:
		if sm != null:
			if active:
				sm.set_shader_parameter("planar_reflection_tex", tex)
				sm.set_shader_parameter("planar_reflection_strength", _strength)
			else:
				sm.set_shader_parameter("planar_reflection_strength", 0.0)


func set_quality(enabled: bool, resolution: int, strength: float, frame_skip: int) -> void:
	_enabled = enabled
	_resolution = clampi(resolution, 128, 384)
	_strength = clampf(strength, 0.0, 1.0)
	_frame_skip = maxi(2, frame_skip)
	if _vp != null:
		var w: int = int(roundf(float(_resolution) * 1.6))
		_vp.size = Vector2i(w, _resolution)
		if not _enabled or _force_paused or not _water_nearby:
			_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_push_texture_to_materials()


func set_environment(env: Environment) -> void:
	if _cam != null:
		_cam.environment = env


func _is_near_pond(pos: Vector3) -> bool:
	var p2: Vector2 = Vector2(pos.x, pos.z)
	for r: Rect2 in _pond_rects:
		if r.grow(88.0).has_point(p2):
			return true
	return false


func _process(_delta: float) -> void:
	if not _enabled or _force_paused or _vp == null or _cam == null:
		if _vp != null and _vp.render_target_update_mode != SubViewport.UPDATE_DISABLED:
			_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		return
	var main_vp: Viewport = get_viewport()
	if main_vp == null:
		return
	var main_cam: Camera3D = main_vp.get_camera_3d()
	if main_cam == null or main_cam == _cam:
		return

	var src_pos: Vector3 = main_cam.global_position
	var near_now: bool = _is_near_pond(src_pos)
	if near_now != _water_nearby:
		_water_nearby = near_now
		_push_texture_to_materials()
		if not _water_nearby:
			_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
			return

	if not _water_nearby:
		return

	_frame_counter += 1
	if (_frame_counter % _frame_skip) != 0:
		_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		return

	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	_cam.fov = main_cam.fov
	var src_fwd: Vector3 = -main_cam.global_transform.basis.z
	var mirror_pos: Vector3 = Vector3(src_pos.x, 2.0 * _plane_y - src_pos.y, src_pos.z)
	var mirror_fwd: Vector3 = Vector3(src_fwd.x, -src_fwd.y, src_fwd.z).normalized()
	if absf(mirror_fwd.y) > 0.995:
		mirror_fwd = Vector3(0.0, mirror_fwd.y, -0.1).normalized()

	var target: Vector3 = mirror_pos + mirror_fwd * 25.0
	_cam.global_position = mirror_pos
	_cam.look_at(target, Vector3.UP)
	_cam.current = true
