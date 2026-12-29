extends CharacterBody3D
## Crash-safe arcade-realistic vehicle controller shared by Sedan, Sport Bike, Town Bus, and Auto.
## Supports GLB PBR meshes, 3P/1P cameras, gear/RPM readout, suspension pitch/roll, lean, and curb step-up.

@export var vehicle_kind: String = "car"
@export var display_name: String = "Sedan"
@export var max_forward_speed: float = 24.0
@export var max_reverse_speed: float = 8.0
@export var accel_rate: float = 11.5
@export var brake_rate: float = 20.0
@export var coast_decel: float = 8.0
@export var max_turn_rate: float = 2.05
@export var max_lean_deg: float = 0.0
@export var exit_side_offset: float = 2.25
@export var interact_radius: float = 4.9

@onready var visual: Node3D = get_node_or_null("Visual") as Node3D
@onready var camera_rig: Node3D = get_node_or_null("CameraRig") as Node3D
@onready var spring_arm: SpringArm3D = get_node_or_null("CameraRig/SpringArm3D") as SpringArm3D
@onready var follow_camera: Camera3D = get_node_or_null("CameraRig/SpringArm3D/Camera3D") as Camera3D
@onready var cockpit_camera: Camera3D = get_node_or_null("CockpitCamera") as Camera3D
@onready var brake_light_l: MeshInstance3D = get_node_or_null("Visual/BrakeLightL") as MeshInstance3D
@onready var brake_light_r: MeshInstance3D = get_node_or_null("Visual/BrakeLightR") as MeshInstance3D
@onready var rider_mesh: Node3D = get_node_or_null("Visual/Rider") as Node3D

@export var max_health: float = 100.0

signal damaged(hp: float, max_hp: float)

var _wheels_spin: Array[Node3D] = []
var _wheels_steer: Array[Node3D] = []
var _gravity: float = 16.0
var _speed: float = 0.0
var _vel_xz: Vector2 = Vector2.ZERO
var _steer_angle: float = 0.0
var _occupied: bool = false
var _paused: bool = false
var _first_person: bool = false
var _throttle_touch: float = 0.0
var _steer_touch: float = 0.0
var _handbrake_touch: bool = false
var _wheel_spin_angle: float = 0.0
var _enter_bounce: float = 0.0
var _hp: float = 100.0
var _crash_cd: float = 0.0
var _shake_timer: float = 0.0
var _shake_phase: float = 0.0
var _cam_base_y: float = 1.95
var _cam_base_len: float = 5.4
var _cam_base_pitch: float = -0.19
var _cam_base_fov: float = 64.0
var _cam_pos: Vector3 = Vector3.ZERO
var _cam_yaw: float = 0.0
var _cam_pitch: float = -0.19
var _cam_initialized: bool = false
var _mat_brake_off: StandardMaterial3D
var _mat_brake_on: StandardMaterial3D
var _rider_anim: AnimationPlayer = null
var _engine_player: AudioStreamPlayer = null
var _smoke_fx: GPUParticles3D = null


func _ready() -> void:
	floor_snap_length = 0.35
	_hp = max_health
	if vehicle_kind == "truck" and visual != null and visual.get_node_or_null("Model") == null:
		TruckBuilder.build_truck_visual(visual)
	elif vehicle_kind == "van" and visual != null and visual.get_node_or_null("Model") == null:
		VanBuilder.build_van_visual(visual)
	if camera_rig != null:
		_cam_base_y = camera_rig.position.y
		camera_rig.top_level = true
	if spring_arm != null:
		_cam_base_len = spring_arm.spring_length
		_cam_base_pitch = spring_arm.rotation.x
		spring_arm.add_excluded_object(get_rid())
		if spring_arm.shape == null:
			var cam_sphere: SphereShape3D = SphereShape3D.new()
			cam_sphere.radius = 0.28
			spring_arm.shape = cam_sphere
		spring_arm.margin = maxf(spring_arm.margin, 0.28)
	if follow_camera != null:
		_cam_base_fov = follow_camera.fov
		follow_camera.current = false
	if cockpit_camera != null:
		cockpit_camera.current = false
	snap_chase_camera()
	if visual != null:
		for w_name: String in ["WheelFL", "WheelFR", "WheelRL", "WheelRR", "WheelF", "WheelR"]:
			var n: Node3D = visual.get_node_or_null(w_name) as Node3D
			if n != null:
				_wheels_spin.append(n)
				if w_name == "WheelFL" or w_name == "WheelFR" or w_name == "WheelF":
					_wheels_steer.append(n)
	if rider_mesh != null:
		rider_mesh.visible = false
		_rider_anim = _find_anim_player(rider_mesh)
	_mat_brake_off = StandardMaterial3D.new()
	_mat_brake_off.albedo_color = Color(0.55, 0.06, 0.06, 1.0)
	_mat_brake_off.emission_enabled = true
	_mat_brake_off.emission = Color(0.45, 0.04, 0.04, 1.0)
	_mat_brake_off.emission_energy_multiplier = 0.5
	_mat_brake_on = StandardMaterial3D.new()
	_mat_brake_on.albedo_color = Color(1.0, 0.14, 0.10, 1.0)
	_mat_brake_on.emission_enabled = true
	_mat_brake_on.emission = Color(1.0, 0.16, 0.10, 1.0)
	_mat_brake_on.emission_energy_multiplier = 3.2
	_set_brake_lights(false)
	_build_headlights()
	_build_engine_audio()
	_build_damage_smoke()


func _build_headlights() -> void:
	var h_mat: StandardMaterial3D = StandardMaterial3D.new()
	h_mat.albedo_color = Color(1.0, 0.96, 0.86, 1.0)
	h_mat.emission_enabled = true
	h_mat.emission = Color(1.0, 0.92, 0.72, 1.0)
	h_mat.emission_energy_multiplier = 1.6
	h_mat.roughness = 0.12
	set_meta("headlight_mat", h_mat)

	var is_bike: bool = (vehicle_kind == "bike" or vehicle_kind == "auto")
	var xs: Array[float] = []
	if is_bike:
		xs = [0.0]
	elif vehicle_kind == "bus":
		xs = [-0.78, 0.78]
	elif vehicle_kind == "truck":
		xs = [-0.82, 0.82]
	elif vehicle_kind == "van":
		xs = [-0.62, 0.62]
	else:
		xs = [-0.52, 0.52]
	var z_front: float = -0.88 if vehicle_kind == "bike" else (-1.36 if vehicle_kind == "auto" else (-4.18 if vehicle_kind == "bus" else (-3.32 if vehicle_kind == "truck" else (-2.45 if vehicle_kind == "van" else -2.02))))
	var y_h: float = 0.78 if vehicle_kind == "bike" else (0.72 if vehicle_kind == "auto" else (1.02 if vehicle_kind == "bus" else (0.88 if vehicle_kind == "truck" else (0.78 if vehicle_kind == "van" else 0.72))))

	var bulb: SphereMesh = SphereMesh.new()
	bulb.radius = 0.065 if vehicle_kind == "car" else (0.08 if is_bike else 0.11)
	bulb.height = bulb.radius * 1.2
	bulb.radial_segments = 10; bulb.rings = 6
	bulb.material = h_mat
	for hx: float in xs:
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.name = "HeadlightBulb"
		mi.mesh = bulb
		mi.position = Vector3(hx, y_h, z_front)
		mi.scale = Vector3(1.15, 0.72, 0.45) if vehicle_kind == "car" else Vector3.ONE
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)

	var spot: SpotLight3D = SpotLight3D.new()
	spot.name = "HeadlightBeam"
	spot.position = Vector3(0.0, y_h + 0.08, z_front - 0.12)
	spot.rotation_degrees = Vector3(-9.0, 0.0, 0.0)
	spot.light_color = Color(1.0, 0.92, 0.74, 1.0)
	spot.light_energy = 1.8
	spot.spot_range = 28.0
	spot.spot_angle = 40.0
	spot.spot_attenuation = 1.15
	spot.shadow_enabled = false
	spot.visible = false
	add_child(spot)
	set_meta("headlight_spot", spot)


func _build_engine_audio() -> void:
	_engine_player = AudioStreamPlayer.new()
	_engine_player.name = "EngineAudio"
	_engine_player.stream = ProceduralAudio.get_sfx("engine_loop")
	_engine_player.volume_db = -18.0
	_engine_player.autoplay = false
	add_child(_engine_player)


func _build_damage_smoke() -> void:
	_smoke_fx = GPUParticles3D.new()
	_smoke_fx.name = "DamageSmoke"
	_smoke_fx.emitting = false
	_smoke_fx.amount = 14
	_smoke_fx.lifetime = 0.85
	_smoke_fx.position = Vector3(0.0, 1.05, -1.6 if vehicle_kind != "bike" else -0.4)
	var pm: ParticleProcessMaterial = ParticleProcessMaterial.new()
	pm.direction = Vector3(0.0, 1.0, 0.1)
	pm.spread = 22.0
	pm.initial_velocity_min = 1.1; pm.initial_velocity_max = 2.4
	pm.gravity = Vector3(0.0, 1.2, 0.0)
	_smoke_fx.process_material = pm
	var sm: SphereMesh = SphereMesh.new()
	sm.radius = 0.24; sm.height = 0.48; sm.radial_segments = 8; sm.rings = 4
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.28, 0.28, 0.30, 0.55)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.material = mat
	_smoke_fx.draw_pass_1 = sm
	add_child(_smoke_fx)


func get_health_norm() -> float:
	return clampf(_hp / maxf(max_health, 1.0), 0.0, 1.0)


func repair() -> void:
	_hp = max_health
	if _smoke_fx != null:
		_smoke_fx.emitting = false
	damaged.emit(_hp, max_health)


func apply_damage(dmg: float, hit_pos: Vector3 = Vector3.ZERO, _dir: Vector3 = Vector3.ZERO) -> bool:
	var prev: float = _hp
	_hp = maxf(0.0, _hp - maxf(0.0, dmg))
	if dmg >= 6.0:
		_shake_timer = minf(0.18, _shake_timer + 0.14)
	if _smoke_fx != null:
		_smoke_fx.emitting = get_health_norm() < 0.48
	if _hp < prev:
		damaged.emit(_hp, max_health)
		if hit_pos != Vector3.ZERO and _occupied:
			ProceduralAudio.play_one_shot(self, "crash_thud", -7.0, randf_range(0.88, 1.15))
	return _hp <= 0.0 and prev > 0.0


func set_paused(paused: bool) -> void:
	_paused = paused
	if _engine_player != null:
		_engine_player.stream_paused = paused


func set_handbrake_held(held: bool) -> void:
	_handbrake_touch = held


func set_headlights_intensity(night_factor: float) -> void:
	var nf: float = clampf(night_factor, 0.0, 1.0)
	if has_meta("headlight_mat"):
		var h_mat: StandardMaterial3D = get_meta("headlight_mat") as StandardMaterial3D
		if h_mat != null:
			h_mat.emission_energy_multiplier = lerpf(0.20, 5.2, nf)
	if has_meta("headlight_spot"):
		var spot: SpotLight3D = get_meta("headlight_spot") as SpotLight3D
		if spot != null:
			spot.visible = nf > 0.25
			spot.light_energy = lerpf(0.0, 5.8, nf)


func _find_anim_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for c: Node in node.get_children():
		var f: AnimationPlayer = _find_anim_player(c)
		if f != null:
			return f
	return null


func set_body_color(col: Color) -> void:
	# Tint PBR textures subtly instead of replacing them with flat untextured color
	if visual == null:
		return
	var model_root: Node = visual.get_node_or_null("Model")
	if model_root == null:
		return
	_tint_meshes(model_root, col)


func _tint_meshes(node: Node, col: Color) -> void:
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		if mi.mesh != null and mi.mesh.get_surface_count() > 0:
			var base: Material = mi.get_active_material(0)
			if base is StandardMaterial3D:
				var dup: StandardMaterial3D = (base as StandardMaterial3D).duplicate() as StandardMaterial3D
				dup.albedo_color = Color.WHITE.lerp(col, 0.42)
				mi.material_override = dup
	for c: Node in node.get_children():
		_tint_meshes(c, col)


func is_occupied() -> bool:
	return _occupied


func is_first_person() -> bool:
	return _first_person


func toggle_camera_mode() -> void:
	if not _occupied:
		return
	_first_person = not _first_person
	_apply_camera_active(true)


func set_camera_mode(first_person: bool) -> void:
	if _first_person == first_person:
		return
	_first_person = first_person
	if _occupied:
		_apply_camera_active(true)


func _apply_camera_active(active: bool) -> void:
	if follow_camera != null:
		follow_camera.current = active and not _first_person
	if cockpit_camera != null:
		cockpit_camera.current = active and _first_person
	if rider_mesh != null:
		rider_mesh.visible = _occupied and not _first_person


func get_speed_kmh() -> int:
	return int(round(absf(_speed) * 3.6))


func get_signed_speed() -> float:
	return _speed


func get_gear_label() -> String:
	if _speed < -0.35:
		return "R"
	var kmh: float = absf(_speed) * 3.6
	if kmh < 1.5:
		return "N"
	if kmh < 18.0:
		return "1"
	if kmh < 34.0:
		return "2"
	if kmh < 52.0:
		return "3"
	if kmh < 70.0:
		return "4"
	return "5"


func get_rpm_norm() -> float:
	var kmh: float = absf(_speed) * 3.6
	if kmh < 1.5:
		return 0.14
	var g_span: float = 18.0
	var frac: float = fmod(kmh, g_span) / g_span
	return clampf(0.28 + frac * 0.64, 0.14, 0.96)


func get_follow_camera() -> Camera3D:
	if _first_person and cockpit_camera != null:
		return cockpit_camera
	return follow_camera


func set_touch_controls(throttle: float, steer: float) -> void:
	_throttle_touch = clampf(throttle, -1.0, 1.0)
	_steer_touch = clampf(steer, -1.0, 1.0)


func snap_chase_camera() -> void:
	if camera_rig == null:
		return
	var desired_pos: Vector3 = global_position + Vector3(0.0, _cam_base_y, 0.0)
	_cam_pos = desired_pos
	_cam_yaw = rotation.y
	_cam_pitch = _cam_base_pitch
	_cam_initialized = true
	camera_rig.global_position = _cam_pos
	camera_rig.rotation = Vector3(0.0, _cam_yaw, 0.0)
	if spring_arm != null:
		spring_arm.rotation = Vector3(_cam_pitch, 0.0, 0.0)
		spring_arm.spring_length = _cam_base_len
	if follow_camera != null:
		follow_camera.fov = _cam_base_fov
		follow_camera.h_offset = 0.0
		follow_camera.v_offset = 0.0


func enter_vehicle() -> void:
	_occupied = true
	_first_person = false
	_throttle_touch = 0.0
	_steer_touch = 0.0
	_handbrake_touch = false
	_enter_bounce = 1.0
	snap_chase_camera()
	if _engine_player != null and _engine_player.stream != null and not _engine_player.playing:
		_engine_player.play()
	if is_inside_tree():
		_apply_camera_active(true)
	if rider_mesh != null:
		if rider_mesh.has_method("play_clip"):
			rider_mesh.call("play_clip", "sit_bike" if vehicle_kind == "bike" else "sit_car", 0.08)
		else:
			if _rider_anim == null:
				_rider_anim = _find_anim_player(rider_mesh)
			if _rider_anim != null:
				var clip: String = "sit_bike" if vehicle_kind == "bike" else "sit_car"
				if _rider_anim.has_animation(clip):
					var a: Animation = _rider_anim.get_animation(clip)
					if a != null:
						a.loop_mode = Animation.LOOP_LINEAR
					_rider_anim.play(clip, 0.12)


func exit_vehicle() -> Vector3:
	_occupied = false
	_first_person = false
	_throttle_touch = 0.0
	_steer_touch = 0.0
	_handbrake_touch = false
	_speed *= 0.25
	_vel_xz *= 0.25
	_enter_bounce = 0.8
	if _engine_player != null:
		_engine_player.stop()
	_apply_camera_active(false)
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
	_crash_cd = maxf(0.0, _crash_cd - delta)
	_shake_timer = maxf(0.0, _shake_timer - delta)

	var throttle: float = 0.0
	var steer_in: float = 0.0
	var handbrake: bool = false
	if _occupied and not _paused:
		var kb_t: float = Input.get_axis("move_back", "move_forward")
		var kb_s: float = Input.get_axis("move_left", "move_right")
		throttle = kb_t if absf(kb_t) > 0.01 else _throttle_touch
		steer_in = kb_s if absf(kb_s) > 0.01 else _steer_touch
		handbrake = Input.is_action_pressed("handbrake") or _handbrake_touch

	# Smooth progressive steering response (softened for bike stability)
	var steer_resp: float = 6.2 if vehicle_kind == "bike" else 7.2
	_steer_angle = lerpf(_steer_angle, steer_in, 1.0 - exp(-steer_resp * delta))

	var in_pond: bool = MarudhamMapData.is_point_in_pond(Vector2(global_position.x, global_position.z))
	var dmg_mult: float = 0.65 if get_health_norm() < 0.25 else 1.0
	var eff_max_fwd: float = max_forward_speed * (0.42 if in_pond else 1.0) * dmg_mult
	var eff_max_rev: float = max_reverse_speed * (0.45 if in_pond else 1.0) * dmg_mult

	var braking: bool = handbrake
	if handbrake:
		_speed = move_toward(_speed, 0.0, brake_rate * 1.12 * delta)
	elif throttle > 0.05:
		if _speed < -0.2:
			_speed = move_toward(_speed, 0.0, brake_rate * delta)
			braking = true
		else:
			var spd_frac: float = clampf(absf(_speed) / maxf(eff_max_fwd, 1.0), 0.0, 1.0)
			var eff_accel: float = accel_rate * lerpf(1.0, 0.55, spd_frac * spd_frac)
			_speed = move_toward(_speed, eff_max_fwd * throttle, eff_accel * delta)
	elif throttle < -0.05:
		if _speed > 0.2:
			_speed = move_toward(_speed, 0.0, brake_rate * delta)
			braking = true
		else:
			_speed = move_toward(_speed, -eff_max_rev * absf(throttle), (accel_rate * 0.72) * delta)
	else:
		_speed = move_toward(_speed, 0.0, coast_decel * delta)

	_set_brake_lights(braking or (_occupied and throttle < -0.05))

	# Engine pitch scaling with live RPM
	if _engine_player != null and _occupied:
		var rpm: float = get_rpm_norm()
		_engine_player.pitch_scale = lerpf(0.75, 1.95, rpm)
		_engine_player.volume_db = lerpf(-22.0, -10.5, clampf(absf(_speed) / maxf(max_forward_speed, 1.0), 0.0, 1.0))

	var abs_spd: float = absf(_speed)
	if abs_spd > 0.15 and absf(_steer_angle) > 0.01:
		var low_speed_ramp: float = clampf(abs_spd / 4.8, 0.22, 1.0)
		var high_speed_damp: float = lerpf(1.0, 0.58 if vehicle_kind == "bike" else 0.74, clampf((abs_spd - 8.0) / 14.0, 0.0, 1.0))
		var dir_sign: float = 1.0 if _speed >= 0.0 else -1.0
		var hb_yaw: float = 1.28 if (handbrake and abs_spd > 4.0) else 1.0
		rotation.y += -_steer_angle * max_turn_rate * low_speed_ramp * high_speed_damp * hb_yaw * dir_sign * delta

	# Decoupled heading vs world XZ velocity for genuine lateral tire grip & handbrake drift
	var fwd3: Vector3 = -global_transform.basis.z
	var fwd2: Vector2 = Vector2(fwd3.x, fwd3.z).normalized()
	var desired_vel: Vector2 = fwd2 * _speed
	var lateral_grip: float = 2.6 if handbrake else (10.5 if vehicle_kind == "bike" else (6.8 if vehicle_kind == "truck" or vehicle_kind == "bus" else (7.8 if vehicle_kind == "van" else 8.8)))
	_vel_xz = _vel_xz.lerp(desired_vel, 1.0 - exp(-lateral_grip * delta))

	velocity.x = _vel_xz.x
	velocity.z = _vel_xz.y
	if is_on_floor():
		velocity.y = 0.0
	else:
		velocity.y -= _gravity * delta

	var prev_pos: Vector3 = global_position
	move_and_slide()
	if abs_spd > 0.2 and is_on_floor():
		_try_curb_step_up(fwd3 * (1.0 if _speed >= 0.0 else -1.0))

	if get_slide_collision_count() > 0:
		for i: int in range(get_slide_collision_count()):
			var col: KinematicCollision3D = get_slide_collision(i)
			var hit_h: float = col.get_position().y - global_position.y
			if absf(col.get_normal().y) < 0.45 and hit_h > 0.22:
				var moved_h: float = Vector2(global_position.x - prev_pos.x, global_position.z - prev_pos.z).length() / maxf(delta, 0.001)
				if moved_h < abs_spd * 0.55:
					if abs_spd > 6.5 and _crash_cd <= 0.0:
						var dmg: float = clampf((abs_spd - 5.0) * 1.4, 4.0, 22.0)
						apply_damage(dmg, col.get_position(), col.get_normal())
						_crash_cd = 0.45
					_speed *= 0.35
					_vel_xz *= 0.35
				break

	_wheel_spin_angle -= _speed * delta * 2.8
	for w: Node3D in _wheels_spin:
		var mesh_child: Node3D = w.get_node_or_null("Tire") as Node3D
		if mesh_child != null:
			mesh_child.rotation.x = _wheel_spin_angle
	for sw: Node3D in _wheels_steer:
		sw.rotation_degrees.y = lerpf(sw.rotation_degrees.y, -_steer_angle * 26.0, 1.0 - exp(-8.5 * delta))

	# Smooth suspension dynamics (no wall-clock road vibration so the frame stays calm and grounded)
	if visual != null:
		if _enter_bounce > 0.0:
			_enter_bounce = maxf(0.0, _enter_bounce - delta * 2.4)
		var bounce_y: float = -sin(_enter_bounce * PI) * 0.050 if _enter_bounce > 0.0 else 0.0
		visual.position.y = lerpf(visual.position.y, bounce_y, 1.0 - exp(-10.0 * delta))
		if max_lean_deg > 0.1:
			var speed_frac: float = clampf(abs_spd / 10.0, 0.0, 1.0)
			var target_roll: float = -_steer_angle * speed_frac * deg_to_rad(max_lean_deg)
			visual.rotation.z = lerp_angle(visual.rotation.z, target_roll, 1.0 - exp(-6.5 * delta))
			visual.rotation.x = lerpf(visual.rotation.x, clampf(throttle * -0.025 + (0.032 if braking else 0.0), -0.032, 0.038), 1.0 - exp(-5.5 * delta))
		else:
			var roll_mult: float = 0.065 if (vehicle_kind == "truck" or vehicle_kind == "bus") else (0.056 if vehicle_kind == "van" else 0.048)
			var target_pitch: float = clampf(throttle * -0.024 + (0.040 if braking else 0.0), -0.032, 0.045)
			var target_roll_c: float = _steer_angle * clampf(abs_spd / 14.0, 0.0, 1.0) * roll_mult
			visual.rotation.x = lerpf(visual.rotation.x, target_pitch, 1.0 - exp(-7.0 * delta))
			visual.rotation.z = lerpf(visual.rotation.z, target_roll_c, 1.0 - exp(-7.0 * delta))


func _process(delta: float) -> void:
	if not _occupied or _first_person or camera_rig == null:
		if follow_camera != null:
			follow_camera.h_offset = 0.0
			follow_camera.v_offset = 0.0
		return
	var dt: float = clampf(delta, 0.0, 0.1)
	var is_bike: bool = (vehicle_kind == "bike")
	var desired_pos: Vector3 = global_position + Vector3(0.0, _cam_base_y, 0.0)
	if not _cam_initialized or _cam_pos.distance_to(desired_pos) > 12.0:
		snap_chase_camera()
		return

	# Decoupled exponential smoothing kills 60 Hz physics vs 30 Hz render jitter and curb pop
	var w_xz: float = 1.0 - exp(-(12.0 if is_bike else 11.0) * dt)
	var w_y: float = 1.0 - exp(-(6.5 if is_bike else 7.0) * dt)
	_cam_pos.x = lerpf(_cam_pos.x, desired_pos.x, w_xz)
	_cam_pos.z = lerpf(_cam_pos.z, desired_pos.z, w_xz)
	_cam_pos.y = lerpf(_cam_pos.y, desired_pos.y, w_y)

	var abs_spd: float = absf(_speed)
	var yaw_rate: float = (5.5 if abs_spd > 2.5 else 3.2) if is_bike else (6.0 if abs_spd > 2.5 else 3.8)
	_cam_yaw = lerp_angle(_cam_yaw, rotation.y, 1.0 - exp(-yaw_rate * dt))

	# Gentle speed-based pullback, horizon pitch lift, and FOV (keeps the road clearly visible ahead)
	var spd_norm: float = clampf(abs_spd / maxf(max_forward_speed, 1.0), 0.0, 1.0)
	var target_len: float = _cam_base_len + spd_norm * (0.65 if is_bike else 0.50)
	var target_pitch: float = _cam_base_pitch + spd_norm * deg_to_rad(1.6 if is_bike else 1.0)
	var target_fov: float = _cam_base_fov + spd_norm * (5.0 if is_bike else 3.5)
	_cam_pitch = lerpf(_cam_pitch, target_pitch, 1.0 - exp(-5.0 * dt))

	# Horizon stays strictly level (zero roll/banking on camera)
	camera_rig.global_position = _cam_pos
	camera_rig.rotation = Vector3(0.0, _cam_yaw, 0.0)
	if spring_arm != null:
		spring_arm.rotation = Vector3(_cam_pitch, 0.0, 0.0)
		spring_arm.spring_length = lerpf(spring_arm.spring_length, target_len, 1.0 - exp(-5.0 * dt))
	if follow_camera != null:
		follow_camera.fov = lerpf(follow_camera.fov, target_fov, 1.0 - exp(-4.5 * dt))
		if _shake_timer > 0.0:
			_shake_phase += dt * 42.0
			var amp: float = 0.024 * clampf(_shake_timer / 0.18, 0.0, 1.0)
			follow_camera.h_offset = sin(_shake_phase) * amp
			follow_camera.v_offset = cos(_shake_phase * 1.3) * amp * 0.7
		else:
			follow_camera.h_offset = 0.0
			follow_camera.v_offset = 0.0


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
