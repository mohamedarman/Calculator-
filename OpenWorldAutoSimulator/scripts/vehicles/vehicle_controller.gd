extends CharacterBody3D
## Shared arcade CharacterBody3D controller for every drivable vehicle (car, bike, bus, auto).
## Includes defensive null/validity checks to prevent enter/exit crashes on Android,
## floor snapping, curb step-up, safe wall-clear exit probe, and SpringArm3D follow cam.

@export var vehicle_kind: String = "car" # "car", "bike", "bus", "auto"
@export var display_name: String = "Car"
@export var max_forward_speed: float = 19.0
@export var max_reverse_speed: float = 7.5
@export var accel_rate: float = 10.5
@export var brake_rate: float = 18.0
@export var coast_decel: float = 5.5
@export var max_turn_rate: float = 2.1
@export var max_lean_deg: float = 0.0
@export var exit_side_offset: float = 2.1
@export var interact_radius: float = 5.4

@onready var visual: Node3D = $Visual
@onready var cam_rig: Node3D = $CameraRig
@onready var spring_arm: SpringArm3D = $CameraRig/SpringArm3D
@onready var follow_camera: Camera3D = $CameraRig/SpringArm3D/Camera3D
@onready var rider_mesh: Node3D = get_node_or_null("Visual/RiderMesh") as Node3D
@onready var brake_light_l: MeshInstance3D = get_node_or_null("Visual/BrakeLightL") as MeshInstance3D
@onready var brake_light_r: MeshInstance3D = get_node_or_null("Visual/BrakeLightR") as MeshInstance3D

var _wheels_spin: Array[Node3D] = []
var _wheels_steer: Array[Node3D] = []
var _gravity: float = 16.0
var _speed: float = 0.0
var _occupied: bool = false
var _throttle_touch: float = 0.0
var _steer_touch: float = 0.0
var _wheel_spin_angle: float = 0.0
var _mat_brake_off: StandardMaterial3D
var _mat_brake_on: StandardMaterial3D


func _ready() -> void:
	floor_snap_length = 0.35
	if spring_arm != null:
		spring_arm.add_excluded_object(get_rid())
	if follow_camera != null:
		follow_camera.current = false
	if visual != null:
		for w_name: String in ["WheelFL", "WheelFR", "WheelRL", "WheelRR", "WheelF", "WheelR"]:
			var n: Node3D = visual.get_node_or_null(w_name) as Node3D
			if n != null:
				_wheels_spin.append(n)
				if w_name == "WheelFL" or w_name == "WheelFR" or w_name == "WheelF":
					_wheels_steer.append(n)
	if rider_mesh != null:
		rider_mesh.visible = false
	_mat_brake_off = StandardMaterial3D.new()
	_mat_brake_off.albedo_color = Color(0.55, 0.08, 0.08, 1.0)
	_mat_brake_on = StandardMaterial3D.new()
	_mat_brake_on.albedo_color = Color(1.0, 0.16, 0.12, 1.0)
	_mat_brake_on.emission_enabled = true
	_mat_brake_on.emission = Color(1.0, 0.18, 0.12, 1.0)
	_mat_brake_on.emission_energy_multiplier = 2.0
	_set_brake_lights(false)


func set_body_color(col: Color) -> void:
	if visual == null:
		return
	var target: MeshInstance3D = visual.get_node_or_null("Chassis") as MeshInstance3D
	if target == null:
		target = visual.get_node_or_null("Tank") as MeshInstance3D
	if target != null:
		var m: StandardMaterial3D = StandardMaterial3D.new()
		m.albedo_color = col
		m.roughness = 0.36
		m.metallic = 0.25
		target.material_override = m


func is_occupied() -> bool:
	return _occupied


func get_speed_kmh() -> int:
	return int(round(absf(_speed) * 3.6))


func get_signed_speed() -> float:
	return _speed


func get_follow_camera() -> Camera3D:
	return follow_camera


func set_touch_controls(throttle: float, steer: float) -> void:
	_throttle_touch = clampf(throttle, -1.0, 1.0)
	_steer_touch = clampf(steer, -1.0, 1.0)


func enter_vehicle() -> void:
	_occupied = true
	_throttle_touch = 0.0
	_steer_touch = 0.0
	if follow_camera != null and is_inside_tree():
		follow_camera.current = true
	if rider_mesh != null:
		rider_mesh.visible = true


func exit_vehicle() -> Vector3:
	_occupied = false
	_throttle_touch = 0.0
	_steer_touch = 0.0
	if follow_camera != null:
		follow_camera.current = false
	if rider_mesh != null:
		rider_mesh.visible = false
	return _find_safe_exit_pos()


func _find_safe_exit_pos() -> Vector3:
	var right: Vector3 = global_transform.basis.x.normalized()
	var back: Vector3 = global_transform.basis.z.normalized()
	var candidates: Array[Vector3] = [
		global_position - right * exit_side_offset,
		global_position + right * exit_side_offset,
		global_position + back * (exit_side_offset + 1.4),
		global_position - back * (exit_side_offset + 1.4),
	]
	if is_inside_tree() and get_world_3d() != null:
		var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
		var cap: CapsuleShape3D = CapsuleShape3D.new()
		cap.radius = 0.42
		cap.height = 1.75
		for cand: Vector3 in candidates:
			var q: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
			q.shape = cap
			q.collision_mask = 1
			q.transform = Transform3D(Basis.IDENTITY, Vector3(cand.x, cand.y + 1.05, cand.z))
			if space.intersect_shape(q, 1).is_empty():
				return Vector3(cand.x, maxf(cand.y, 0.14), cand.z)
	return Vector3(global_position.x - right.x * exit_side_offset, maxf(global_position.y, 0.25), global_position.z - right.z * exit_side_offset)


func _set_brake_lights(on: bool) -> void:
	var m: StandardMaterial3D = _mat_brake_on if on else _mat_brake_off
	if brake_light_l != null:
		brake_light_l.material_override = m
	if brake_light_r != null:
		brake_light_r.material_override = m


func _physics_process(delta: float) -> void:
	if not is_inside_tree():
		return
	var throttle: float = 0.0
	var steer: float = 0.0
	if _occupied:
		var kb_t: float = Input.get_axis("move_back", "move_forward")
		var kb_s: float = Input.get_axis("move_left", "move_right")
		throttle = kb_t if absf(kb_t) > 0.01 else _throttle_touch
		steer = kb_s if absf(kb_s) > 0.01 else _steer_touch

	# Gently resist driving through deep pond water while keeping controls safe & crash-free
	var in_pond: bool = MarudhamMapData.is_point_in_pond(Vector2(global_position.x, global_position.z))
	var eff_max_fwd: float = max_forward_speed * (0.42 if in_pond else 1.0)
	var eff_max_rev: float = max_reverse_speed * (0.45 if in_pond else 1.0)

	var braking: bool = false
	if throttle > 0.05:
		if _speed < -0.2:
			_speed = move_toward(_speed, 0.0, brake_rate * delta)
			braking = true
		else:
			_speed = move_toward(_speed, eff_max_fwd * throttle, accel_rate * delta)
	elif throttle < -0.05:
		if _speed > 0.2:
			_speed = move_toward(_speed, 0.0, brake_rate * delta)
			braking = true
		else:
			_speed = move_toward(_speed, -eff_max_rev * absf(throttle), (accel_rate * 0.72) * delta)
	else:
		_speed = move_toward(_speed, 0.0, coast_decel * delta)

	_set_brake_lights(braking or (_occupied and throttle < -0.05))

	var abs_spd: float = absf(_speed)
	if abs_spd > 0.15 and absf(steer) > 0.01:
		var speed_factor: float = clampf(abs_spd / 4.5, 0.25, 1.0)
		var dir_sign: float = 1.0 if _speed >= 0.0 else -1.0
		rotation.y += -steer * max_turn_rate * speed_factor * dir_sign * delta

	var fwd: Vector3 = -global_transform.basis.z
	velocity.x = fwd.x * _speed
	velocity.z = fwd.z * _speed
	if is_on_floor():
		velocity.y = 0.0
	else:
		velocity.y -= _gravity * delta

	var prev_pos: Vector3 = global_position
	move_and_slide()
	if abs_spd > 0.2 and is_on_floor():
		_try_curb_step_up(fwd * (1.0 if _speed >= 0.0 else -1.0))

	if get_slide_collision_count() > 0:
		for i: int in range(get_slide_collision_count()):
			var col: KinematicCollision3D = get_slide_collision(i)
			var hit_h: float = col.get_position().y - global_position.y
			if absf(col.get_normal().y) < 0.45 and hit_h > 0.22:
				var moved_h: float = Vector2(global_position.x - prev_pos.x, global_position.z - prev_pos.z).length() / maxf(delta, 0.001)
				if moved_h < abs_spd * 0.55:
					_speed *= 0.35
				break

	_wheel_spin_angle -= _speed * delta * 2.8
	var steer_vis_deg: float = -steer * 26.0
	for w: Node3D in _wheels_spin:
		var mesh_child: Node3D = w.get_node_or_null("Tire") as Node3D
		if mesh_child != null:
			mesh_child.rotation.x = _wheel_spin_angle
	for sw: Node3D in _wheels_steer:
		sw.rotation_degrees.y = lerpf(sw.rotation_degrees.y, steer_vis_deg, 10.0 * delta)

	if visual != null:
		if max_lean_deg > 0.1:
			var speed_frac: float = clampf(abs_spd / 9.0, 0.0, 1.0)
			var target_roll: float = -steer * speed_frac * deg_to_rad(max_lean_deg)
			visual.rotation.z = lerp_angle(visual.rotation.z, target_roll, 9.0 * delta)
		else:
			var target_pitch: float = clampf(throttle * -0.025, -0.03, 0.03)
			visual.rotation.x = lerpf(visual.rotation.x, target_pitch, 6.0 * delta)


func _try_curb_step_up(move_dir: Vector3) -> void:
	var hit_curb: bool = false
	for i: int in range(get_slide_collision_count()):
		var col: KinematicCollision3D = get_slide_collision(i)
		var n: Vector3 = col.get_normal()
		if absf(n.y) < 0.6 and Vector2(n.x, n.z).length() > 0.3:
			hit_curb = true
			break
	if not hit_curb:
		return
	var max_h: float = 0.22
	var up_vec: Vector3 = Vector3(0.0, max_h, 0.0)
	if test_move(global_transform, up_vec):
		return
	var raised: Transform3D = global_transform.translated(up_vec)
	var fwd_step: Vector3 = move_dir.normalized() * 0.28
	if test_move(raised, fwd_step):
		return
	var ahead: Transform3D = raised.translated(fwd_step)
	var down_res: KinematicCollision3D = KinematicCollision3D.new()
	if not test_move(ahead, Vector3(0.0, -max_h - 0.04, 0.0), down_res):
		return
	if down_res.get_normal().y < 0.7:
		return
	var target_y: float = ahead.origin.y + down_res.get_travel().y
	if target_y > global_position.y + 0.01 and target_y - global_position.y <= max_h:
		global_position = Vector3(global_position.x + fwd_step.x, target_y + 0.005, global_position.z + fwd_step.z)
