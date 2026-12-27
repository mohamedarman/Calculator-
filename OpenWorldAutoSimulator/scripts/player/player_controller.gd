extends CharacterBody3D

@export var walk_speed: float = 4.5
@export var run_speed: float = 8.0
@export var jump_velocity: float = 5.8
@export var acceleration: float = 16.0
@export var deceleration: float = 18.0
@export var turn_speed: float = 10.0
@export var max_step_height: float = 0.25
@export var step_probe_distance: float = 0.2

@onready var visual: Node3D = $Visual
@onready var camera_rig: Node3D = $CameraRig

var _gravity: float = 9.8
var _controls_enabled: bool = true
var _touch_move_input: Vector2 = Vector2.ZERO
var _touch_sprint_held: bool = false
var _jump_queued: bool = false


func _ready() -> void:
	_gravity = float(ProjectSettings.get_setting("physics/3d/default_gravity", 9.8))
	floor_snap_length = 0.25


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
	if not is_on_floor():
		velocity.y -= _gravity * delta
	elif _controls_enabled and (Input.is_action_just_pressed("jump") or _jump_queued):
		velocity.y = jump_velocity
	_jump_queued = false

	var raw_input: Vector2 = Vector2.ZERO
	var sprinting: bool = false
	if _controls_enabled:
		raw_input = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		if raw_input.length_squared() < 0.001:
			raw_input = _touch_move_input
		sprinting = Input.is_action_pressed("sprint") or _touch_sprint_held

	var cam_basis: Basis = camera_rig.get_yaw_basis()
	var move_dir: Vector3 = (cam_basis * Vector3(raw_input.x, 0.0, raw_input.y)).normalized()

	var target_speed: float = run_speed if sprinting else walk_speed
	var target_vel_xz: Vector3 = move_dir * target_speed
	var rate: float = acceleration if move_dir.length_squared() > 0.001 else deceleration

	velocity.x = move_toward(velocity.x, target_vel_xz.x, rate * delta)
	velocity.z = move_toward(velocity.z, target_vel_xz.z, rate * delta)

	var was_on_floor: bool = is_on_floor()
	move_and_slide()

	if was_on_floor and move_dir.length_squared() > 0.001:
		_try_step_up(move_dir)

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
