class_name PostProcessFX
extends Node
## Hosts real velocity-driven camera motion blur (CanvasLayer below HUD so UI text stays sharp)
## and a camera-tracking 3D monsoon rain streak GPUParticles3D emitter for the Rainy preset.

var _blur_layer: CanvasLayer = null
var _blur_rect: ColorRect = null
var _blur_mat: ShaderMaterial = null
var _rain_particles: GPUParticles3D = null

var _blur_scale: float = 0.85
var _blur_enabled: bool = false
var _rain_intensity: float = 0.0
var _rain_amount_base: int = 520

var _has_prev_cam: bool = false
var _prev_cam_pos: Vector3 = Vector3.ZERO
var _prev_cam_fwd: Vector3 = Vector3.FORWARD
var _smooth_blur_dir: Vector2 = Vector2.ZERO
var _smooth_radial: float = 0.0


func set_blur_enabled(enabled: bool) -> void:
	_blur_enabled = enabled
	if _blur_layer != null:
		_blur_layer.visible = enabled
	if _blur_rect != null:
		_blur_rect.visible = enabled
	if not enabled:
		_smooth_blur_dir = Vector2.ZERO
		_smooth_radial = 0.0
		if _blur_mat != null:
			_blur_mat.set_shader_parameter("blur_dir", Vector2.ZERO)
			_blur_mat.set_shader_parameter("radial_strength", 0.0)


func is_blur_enabled() -> bool:
	return _blur_enabled


func setup(parent_3d: Node3D) -> void:
	# Layer 0 sits above 3D world and below TouchControls HUD (layer >= 1)
	_blur_layer = CanvasLayer.new()
	_blur_layer.name = "PostProcessFXLayer"
	_blur_layer.layer = 0
	_blur_layer.visible = _blur_enabled
	add_child(_blur_layer)

	_blur_mat = ShaderMaterial.new()
	_blur_mat.shader = load("res://materials/motion_blur.gdshader") as Shader
	_blur_rect = ColorRect.new()
	_blur_rect.name = "MotionBlurOverlay"
	_blur_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_blur_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_blur_rect.material = _blur_mat
	_blur_rect.visible = _blur_enabled
	_blur_layer.add_child(_blur_rect)

	# 3D monsoon rain streaks following active camera
	_rain_particles = GPUParticles3D.new()
	_rain_particles.name = "MonsoonRain"
	_rain_particles.emitting = false
	_rain_particles.amount = _rain_amount_base
	_rain_particles.lifetime = 0.95
	_rain_particles.preprocess = 0.5
	_rain_particles.visibility_aabb = AABB(Vector3(-35, -20, -35), Vector3(70, 42, 70))
	_rain_particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var pm: ParticleProcessMaterial = ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(24.0, 2.0, 24.0)
	pm.direction = Vector3(0.14, -1.0, 0.08)
	pm.spread = 4.0
	pm.initial_velocity_min = 19.0
	pm.initial_velocity_max = 26.0
	pm.gravity = Vector3(0.0, -9.8, 0.0)
	_rain_particles.process_material = pm

	var r_mesh: BoxMesh = BoxMesh.new()
	r_mesh.size = Vector3(0.022, 0.85, 0.022)
	var r_mat: StandardMaterial3D = StandardMaterial3D.new()
	r_mat.albedo_color = Color(0.84, 0.90, 0.96, 0.56)
	r_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	r_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	r_mesh.material = r_mat
	_rain_particles.draw_pass_1 = r_mesh
	parent_3d.add_child(_rain_particles)


func set_quality(blur_scale: float, rain_amount: int) -> void:
	_blur_scale = clampf(blur_scale, 0.0, 1.4)
	_rain_amount_base = maxi(0, rain_amount)
	if _rain_particles != null:
		if _rain_amount_base > 0:
			_rain_particles.amount = _rain_amount_base
		_rain_particles.emitting = (_rain_intensity > 0.05) and (_rain_amount_base > 0)


func set_rain_intensity(intensity: float) -> void:
	_rain_intensity = clampf(intensity, 0.0, 1.0)
	if _rain_particles != null:
		_rain_particles.emitting = (_rain_intensity > 0.05) and (_rain_amount_base > 0)


func _process(delta: float) -> void:
	if delta <= 0.0001:
		return
	var vp: Viewport = get_viewport()
	if vp == null:
		return
	var cam: Camera3D = vp.get_camera_3d()
	if cam == null:
		return

	if _rain_particles != null and _rain_particles.emitting:
		_rain_particles.global_position = cam.global_position + Vector3(0.0, 14.0, 0.0)

	if not _blur_enabled or _blur_scale <= 0.01:
		return

	var pos: Vector3 = cam.global_position
	var fwd: Vector3 = -cam.global_transform.basis.z
	if not _has_prev_cam:
		_prev_cam_pos = pos
		_prev_cam_fwd = fwd
		_has_prev_cam = true
		return

	var dpos: Vector3 = pos - _prev_cam_pos
	var speed: float = dpos.length() / delta
	var turn_vec: Vector3 = fwd - _prev_cam_fwd
	var right: Vector3 = cam.global_transform.basis.x
	var up: Vector3 = cam.global_transform.basis.y

	_prev_cam_pos = pos
	_prev_cam_fwd = fwd

	# Suppress spikes on teleports or camera switches
	if dpos.length() > 8.0 or turn_vec.length() > 0.7:
		_smooth_blur_dir = Vector2.ZERO
		_smooth_radial = 0.0
	else:
		var ang_x: float = (turn_vec.dot(right) / delta) * 0.0014 * _blur_scale
		var ang_y: float = (-turn_vec.dot(up) / delta) * 0.0014 * _blur_scale
		var target_dir: Vector2 = Vector2(clampf(ang_x, -0.006, 0.006), clampf(ang_y, -0.004, 0.004))
		# Only engage gentle radial speed blur above ~17 m/s (~61 km/h) so town riding stays sharp and stable
		var speed_t: float = clampf((speed - 17.0) / 24.0, 0.0, 1.0)
		var target_rad: float = speed_t * 0.010 * _blur_scale
		var w_dir: float = 1.0 - exp(-10.0 * delta)
		var w_rad: float = 1.0 - exp(-8.0 * delta)
		_smooth_blur_dir = _smooth_blur_dir.lerp(target_dir, w_dir)
		_smooth_radial = lerpf(_smooth_radial, target_rad, w_rad)

	if _blur_mat != null:
		_blur_mat.set_shader_parameter("blur_dir", _smooth_blur_dir)
		_blur_mat.set_shader_parameter("radial_strength", _smooth_radial)
