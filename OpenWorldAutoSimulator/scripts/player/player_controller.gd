extends CharacterBody3D

signal health_changed(current: float, max_hp: float)

@export var walk_speed: float = 4.5
@export var run_speed: float = 8.0
@export var jump_velocity: float = 5.8
@export var acceleration: float = 16.0
@export var deceleration: float = 18.0
@export var turn_speed: float = 10.0
@export var max_step_height: float = 0.25
@export var step_probe_distance: float = 0.2
@export var max_health: float = 100.0
var health: float = 78.0 # Start slightly hungry so eating food immediately shows real HP gain!

@onready var visual: Node3D = $Visual
@onready var camera_rig: Node3D = $CameraRig

@export var swim_speed: float = 4.2
@export var swim_sprint_speed: float = 6.2

var _gravity: float = 9.8
var _controls_enabled: bool = true
var _touch_move_input: Vector2 = Vector2.ZERO
var _touch_sprint_held: bool = false
var _jump_queued: bool = false
var _swimming: bool = false
var _swim_time: float = 0.0
var _eat_anim_timer: float = 0.0
var _ripple_ring: MeshInstance3D = null


func _ready() -> void:
	_gravity = float(ProjectSettings.get_setting("physics/3d/default_gravity", 9.8))
	floor_snap_length = 0.25
	_build_ripple_ring()
	health_changed.emit(health, max_health)


func heal(amount: float) -> void:
	health = clampf(health + amount, 0.0, max_health)
	health_changed.emit(health, max_health)


func restore_health(val: float) -> void:
	health = clampf(val, 1.0, max_health)
	health_changed.emit(health, max_health)


func take_damage(amount: float) -> void:
	health = clampf(health - amount, 1.0, max_health)
	health_changed.emit(health, max_health)


func eat_food(label: String, heal_amt: float) -> void:
	heal(heal_amt)
	_eat_anim_timer = 0.65
	ProceduralAudio.play_one_shot(self, "eat", -4.0, randf_range(0.95, 1.06))
	if visual != null:
		var tw: Tween = create_tween()
		tw.tween_property(visual, "scale", Vector3(1.06, 0.94, 1.06), 0.12)
		tw.tween_property(visual, "scale", Vector3(0.98, 1.05, 0.98), 0.14)
		tw.tween_property(visual, "scale", Vector3.ONE, 0.14)


func _build_ripple_ring() -> void:
	var tm: TorusMesh = TorusMesh.new()
	tm.inner_radius = 0.54
	tm.outer_radius = 0.60
	tm.rings = 20
	tm.ring_segments = 6
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.86, 0.94, 0.98, 0.36)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = 0.2
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ripple_ring = MeshInstance3D.new()
	_ripple_ring.name = "SwimRipple"
	_ripple_ring.mesh = tm
	_ripple_ring.material_override = mat
	_ripple_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ripple_ring.visible = false
	_ripple_ring.scale = Vector3(1.0, 0.12, 1.0)
	add_child(_ripple_ring)


func is_swimming() -> bool:
	return _swimming


func set_move_input(input_vec: Vector2) -> void:
	_touch_move_input = input_vec.limit_length(1.0)


func set_sprint_held(held: bool) -> void:
	_touch_sprint_held = held


func request_jump() -> void:
	if _controls_enabled:
		_jump_queued = true


func set_controls_enabled(enabled: bool) -> void:
	_controls_enabled = enabled
	if not enabled:
		_touch_move_input = Vector2.ZERO
		_touch_sprint_held = false
		_jump_queued = false
		velocity = Vector3.ZERO


func get_camera_rig() -> Node3D:
	return camera_rig


func _physics_process(delta: float) -> void:
	var in_pond: bool = MarudhamMapData.is_point_in_pond(Vector2(global_position.x, global_position.z))
	_swimming = in_pond and global_position.y <= MarudhamMapData.WATER_SURFACE_Y + 0.22

	var raw_input: Vector2 = Vector2.ZERO
	var sprinting: bool = false
	if _controls_enabled:
		raw_input = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		if raw_input.length_squared() < 0.001:
			raw_input = _touch_move_input
		sprinting = Input.is_action_pressed("sprint") or _touch_sprint_held

	var cam_basis: Basis = camera_rig.get_yaw_basis()
	var move_dir: Vector3 = (cam_basis * Vector3(raw_input.x, 0.0, raw_input.y)).normalized()

	if _swimming:
		_swim_time += delta
		var target_spd: float = swim_sprint_speed if sprinting else swim_speed
		var target_vel_xz: Vector3 = move_dir * target_spd
		velocity.x = move_toward(velocity.x, target_vel_xz.x, 12.0 * delta)
		velocity.z = move_toward(velocity.z, target_vel_xz.z, 12.0 * delta)
		if _controls_enabled and (Input.is_action_just_pressed("jump") or _jump_queued):
			velocity.y = jump_velocity * 1.05
			_swimming = false
		else:
			velocity.y = move_toward(velocity.y, 0.0, 14.0 * delta)
		_jump_queued = false
		move_and_slide()
		var bob: float = sin(_swim_time * 3.2) * 0.04
		var is_moving: bool = move_dir.length_squared() > 0.01
		var target_vis_y: float = (-0.54 if is_moving else -0.66) + bob
		visual.position.y = lerpf(visual.position.y, target_vis_y, 8.0 * delta)
		if _ripple_ring != null:
			_ripple_ring.visible = true
			var pulse: float = 1.0 + fmod(_swim_time * 0.9, 1.0) * (1.25 if is_moving else 0.7)
			_ripple_ring.scale = Vector3(pulse, 0.12, pulse)
			_ripple_ring.global_position = Vector3(global_position.x, MarudhamMapData.WATER_SURFACE_Y + 0.02, global_position.z)
	else:
		if not is_on_floor():
			velocity.y -= _gravity * delta
		elif _controls_enabled and (Input.is_action_just_pressed("jump") or _jump_queued):
			velocity.y = jump_velocity
		_jump_queued = false

		var target_speed: float = run_speed if sprinting else walk_speed
		var target_vel_xz: Vector3 = move_dir * target_speed
		var rate: float = acceleration if move_dir.length_squared() > 0.001 else deceleration

		velocity.x = move_toward(velocity.x, target_vel_xz.x, rate * delta)
		velocity.z = move_toward(velocity.z, target_vel_xz.z, rate * delta)

		var was_on_floor: bool = is_on_floor()
		move_and_slide()

		if was_on_floor and move_dir.length_squared() > 0.001:
			_try_step_up(move_dir)

		visual.position.y = lerpf(visual.position.y, 0.0, 12.0 * delta)
		if _ripple_ring != null:
			_ripple_ring.visible = false

	if move_dir.length_squared() > 0.001:
		var target_yaw: float = atan2(-move_dir.x, -move_dir.z)
		visual.rotation.y = lerp_angle(visual.rotation.y, target_yaw, turn_speed * delta)


func _try_step_up(move_dir: Vector3) -> void:
	var hit_curb: bool = false
	for i: int in range(get_slide_collision_count()):
		var col: KinematicCollision3D = get_slide_collision(i)
		var n: Vector3 = col.get_normal()
		# A CapsuleShape3D hitting a sharp vertical curb edge reports a diagonal normal (y < 0.7).
		if n.y < 0.7 and Vector2(n.x, n.z).length() > 0.2:
			hit_curb = true
			break
	if not hit_curb:
		return

	var up_motion: Vector3 = Vector3(0.0, max_step_height, 0.0)
	if test_move(global_transform, up_motion):
		return

	var raised: Transform3D = global_transform.translated(up_motion)
	var forward_motion: Vector3 = move_dir * step_probe_distance
	if test_move(raised, forward_motion):
		return

	var ahead: Transform3D = raised.translated(forward_motion)
	var down_result: KinematicCollision3D = KinematicCollision3D.new()
	if not test_move(ahead, Vector3(0.0, -max_step_height - 0.02, 0.0), down_result):
		return
	if down_result.get_normal().y < 0.6:
		return

	var target_y: float = ahead.origin.y + down_result.get_travel().y
	var step_delta_y: float = target_y - global_position.y
	if step_delta_y > 0.02 and step_delta_y <= max_step_height:
		global_position = Vector3(
			global_position.x + forward_motion.x,
			target_y + 0.01,
			global_position.z + forward_motion.z
		)
