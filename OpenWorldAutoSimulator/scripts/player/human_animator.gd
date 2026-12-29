extends Node3D
## Drives the articulated 3D cartoon boy AnimationPlayer with ALL 9 clips:
## idle, walk, run, jump, land, swim_idle, swim, sit_bike, sit_car.
## Supports smooth cross-fade blending, ground-speed-matched stride rate, turning lean, and natural eye blinks.

@export var crossfade_sec: float = 0.16
@export var walk_ref_speed: float = 3.6
@export var run_ref_speed: float = 6.8

var _parts: Dictionary = {}
var _anim: AnimationPlayer = null
var _player: CharacterBody3D = null
var _current_anim: String = ""
var _was_in_air: bool = false
var _land_timer: float = 0.0
var _blink_timer: float = 2.6
var _prev_yaw: float = 0.0
var _turn_roll: float = 0.0


func _ready() -> void:
	_parts = CartoonBoyBuilder.build_rig(self)
	_build_animations()
	var p: Node = get_parent()
	while p != null:
		if p is CharacterBody3D:
			_player = p as CharacterBody3D
			break
		p = p.get_parent()
	if _player != null:
		var vis: Node3D = _player.get_node_or_null("Visual") as Node3D
		if vis != null:
			_prev_yaw = vis.rotation.y
	_play_smooth("idle", 1.0, 0.0)


func get_animation_names() -> PackedStringArray:
	if _anim == null:
		return PackedStringArray()
	return _anim.get_animation_list()


func get_current_animation_name() -> String:
	return _current_anim


func play_clip(clip_name: String, blend: float = 0.14) -> void:
	_play_smooth(clip_name, 1.0, blend)


func _play_smooth(target: String, spd: float = 1.0, blend: float = -1.0) -> void:
	if _anim == null or not _anim.has_animation(target):
		return
	var b: float = crossfade_sec if blend < 0.0 else blend
	if _current_anim != target:
		_current_anim = target
		_anim.play(target, b, spd)
	else:
		_anim.speed_scale = spd


func _process(delta: float) -> void:
	# Natural cartoon eye blink
	_blink_timer -= delta
	var eyes: Array = _parts.get("eyes", []) as Array
	if _blink_timer <= 0.12 and _blink_timer > 0.0:
		for e: Node3D in eyes:
			e.scale.y = 0.12
	else:
		for e: Node3D in eyes:
			e.scale.y = 1.0
		if _blink_timer <= 0.0:
			_blink_timer = randf_range(2.6, 5.2)

	if _player == null or _anim == null:
		return
	# When mounted on a vehicle as Rider, keep the vehicle-assigned sit_bike / sit_car pose!
	if _player.has_method("is_occupied"):
		return

	# Smooth turning bank/lean on the rig when turning rapidly
	var vis: Node3D = _player.get_node_or_null("Visual") as Node3D
	if vis != null and delta > 0.0001:
		var dy: float = wrapf(vis.rotation.y - _prev_yaw, -PI, PI)
		_prev_yaw = vis.rotation.y
		var target_roll: float = clampf((dy / delta) * 0.025, -0.14, 0.14)
		_turn_roll = lerpf(_turn_roll, target_roll, minf(1.0, delta * 10.0))
		var rig: Node3D = _parts.get("rig") as Node3D
		if rig != null:
			rig.rotation.z = _turn_roll

	var swimming: bool = _player.has_method("is_swimming") and bool(_player.call("is_swimming"))
	var horiz: float = Vector2(_player.velocity.x, _player.velocity.z).length()
	var on_floor: bool = _player.is_on_floor()

	if swimming:
		_was_in_air = false
		_land_timer = 0.0
		if horiz > 0.35:
			_play_smooth("swim", clampf(horiz / 4.2, 0.85, 1.45), 0.20)
		else:
			_play_smooth("swim_idle", 1.0, 0.22)
		return

	if not on_floor:
		_was_in_air = true
		_land_timer = 0.0
		_play_smooth("jump", 1.0, 0.10)
		return

	if _was_in_air:
		_was_in_air = false
		_land_timer = 0.22
		_play_smooth("land", 1.0, 0.06)
		return

	if _land_timer > 0.0:
		_land_timer -= delta
		return

	if horiz < 0.20:
		_play_smooth("idle", 1.0, 0.18)
	elif horiz < 5.6:
		_play_smooth("walk", clampf(horiz / maxf(walk_ref_speed, 0.5), 0.55, 1.45), 0.14)
	else:
		_play_smooth("run", clampf(horiz / maxf(run_ref_speed, 0.5), 0.80, 1.45), 0.14)

	# Additive right-arm weapon pose synchronized with WeaponSystem
	var ws: Node = _player.get_node_or_null("WeaponSystem")
	if ws != null and ws.has_method("get_active_pose"):
		var pose: String = str(ws.call("get_active_pose"))
		var r_arm: Node3D = _parts.get("r_arm") as Node3D
		var r_elb: Node3D = _parts.get("r_elbow") as Node3D
		if r_arm != null and r_elb != null and pose != "none":
			var kick: float = float(ws.call("get_recoil_kick"))
			var sw: float = float(ws.call("get_swing_timer"))
			var target_ax: float = 0.0
			var target_az: float = 0.0
			var target_ex: float = 0.0
			match pose:
				"aim":
					target_ax = 86.0 + kick * 16.0
					target_az = 6.0
					target_ex = 10.0 - kick * 6.0
				"hold_gun":
					target_ax = 54.0 + kick * 14.0
					target_az = 12.0
					target_ex = 32.0
				"hold_melee":
					target_ax = 28.0
					target_az = 18.0
					target_ex = 24.0
				"melee":
					var p: float = clampf(sw / 0.28, 0.0, 1.0)
					target_ax = lerpf(25.0, 118.0, sin(p * PI))
					target_az = lerpf(16.0, -24.0, sin(p * PI))
					target_ex = 18.0
				"reload":
					target_ax = 42.0
					target_az = -28.0
					target_ex = 72.0
			r_arm.rotation_degrees.x = lerpf(r_arm.rotation_degrees.x, target_ax, minf(1.0, delta * 16.0))
			r_arm.rotation_degrees.z = lerpf(r_arm.rotation_degrees.z, target_az, minf(1.0, delta * 16.0))
			r_elb.rotation_degrees.x = lerpf(r_elb.rotation_degrees.x, target_ex, minf(1.0, delta * 16.0))


func _track_rot(anim: Animation, path: String, times: Array[float], degs: Array[Vector3]) -> void:
	var tr: int = anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(tr, NodePath(path + ":rotation_degrees"))
	anim.track_set_interpolation_type(tr, Animation.INTERPOLATION_CUBIC)
	for i: int in range(times.size()):
		anim.track_insert_key(tr, times[i], degs[i])


func _track_pos(anim: Animation, path: String, times: Array[float], vals: Array[Vector3]) -> void:
	var tr: int = anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(tr, NodePath(path + ":position"))
	anim.track_set_interpolation_type(tr, Animation.INTERPOLATION_CUBIC)
	for i: int in range(times.size()):
		anim.track_insert_key(tr, times[i], vals[i])


func _build_animations() -> void:
	_anim = AnimationPlayer.new()
	_anim.name = "AnimationPlayer"
	add_child(_anim)
	var lib: AnimationLibrary = AnimationLibrary.new()
	var hy: float = float(_parts["hips_base_y"])

	var H: String = "Rig/Hips"
	var T: String = "Rig/Hips/Torso"
	var HD: String = "Rig/Hips/Torso/Head"
	var LA: String = "Rig/Hips/Torso/LeftArmPivot"
	var LE: String = "Rig/Hips/Torso/LeftArmPivot/LeftElbowPivot"
	var RA: String = "Rig/Hips/Torso/RightArmPivot"
	var RE: String = "Rig/Hips/Torso/RightArmPivot/RightElbowPivot"
	var LL: String = "Rig/Hips/LeftLegPivot"
	var LK: String = "Rig/Hips/LeftLegPivot/LeftKneePivot"
	var RL: String = "Rig/Hips/RightLegPivot"
	var RK: String = "Rig/Hips/RightLegPivot/RightKneePivot"

	# 1. IDLE (relaxed arms, gentle playful breathing + tiny head tilt!)
	var a_idle: Animation = Animation.new(); a_idle.length = 2.0; a_idle.loop_mode = Animation.LOOP_LINEAR
	_track_pos(a_idle, H, [0.0, 1.0, 2.0], [Vector3(0, hy, 0), Vector3(0, hy + 0.012, 0), Vector3(0, hy, 0)])
	_track_rot(a_idle, H, [0.0, 2.0], [Vector3.ZERO, Vector3.ZERO])
	_track_rot(a_idle, T, [0.0, 1.0, 2.0], [Vector3(2, 0, 0), Vector3(4, 0, 0), Vector3(2, 0, 0)])
	_track_rot(a_idle, HD, [0.0, 1.0, 2.0], [Vector3(-1, -4, 0), Vector3(2, 4, 0), Vector3(-1, -4, 0)])
	_track_rot(a_idle, LA, [0.0, 1.0, 2.0], [Vector3(4, 0, -14), Vector3(7, 0, -18), Vector3(4, 0, -14)])
	_track_rot(a_idle, LE, [0.0, 2.0], [Vector3(14, 0, 0), Vector3(14, 0, 0)])
	_track_rot(a_idle, RA, [0.0, 1.0, 2.0], [Vector3(4, 0, 14), Vector3(7, 0, 18), Vector3(4, 0, 14)])
	_track_rot(a_idle, RE, [0.0, 2.0], [Vector3(14, 0, 0), Vector3(14, 0, 0)])
	_track_rot(a_idle, LL, [0.0, 2.0], [Vector3.ZERO, Vector3.ZERO])
	_track_rot(a_idle, LK, [0.0, 2.0], [Vector3.ZERO, Vector3.ZERO])
	_track_rot(a_idle, RL, [0.0, 2.0], [Vector3.ZERO, Vector3.ZERO])
	_track_rot(a_idle, RK, [0.0, 2.0], [Vector3.ZERO, Vector3.ZERO])
	lib.add_animation("idle", a_idle)

	# 2. WALK (bouncy cartoon toddler stride!)
	var a_walk: Animation = Animation.new(); a_walk.length = 0.72; a_walk.loop_mode = Animation.LOOP_LINEAR
	var wt: Array[float] = [0.0, 0.18, 0.36, 0.54, 0.72]
	_track_pos(a_walk, H, wt, [Vector3(0, hy, 0), Vector3(0, hy + 0.032, 0), Vector3(0, hy, 0), Vector3(0, hy + 0.032, 0), Vector3(0, hy, 0)])
	_track_rot(a_walk, H, wt, [Vector3(0, 6, 0), Vector3(0, 0, 3), Vector3(0, -6, 0), Vector3(0, 0, -3), Vector3(0, 6, 0)])
	_track_rot(a_walk, T, wt, [Vector3(-4, -5, 0), Vector3(-5, 0, 0), Vector3(-4, 5, 0), Vector3(-5, 0, 0), Vector3(-4, -5, 0)])
	_track_rot(a_walk, HD, wt, [Vector3(3, 0, 2), Vector3(1, 0, 0), Vector3(3, 0, -2), Vector3(1, 0, 0), Vector3(3, 0, 2)])
	_track_rot(a_walk, LL, wt, [Vector3(30, 0, 0), Vector3(6, 0, 0), Vector3(-28, 0, 0), Vector3(10, 0, 0), Vector3(30, 0, 0)])
	_track_rot(a_walk, LK, wt, [Vector3(-12, 0, 0), Vector3(-6, 0, 0), Vector3(-22, 0, 0), Vector3(-36, 0, 0), Vector3(-12, 0, 0)])
	_track_rot(a_walk, RL, wt, [Vector3(-28, 0, 0), Vector3(10, 0, 0), Vector3(30, 0, 0), Vector3(6, 0, 0), Vector3(-28, 0, 0)])
	_track_rot(a_walk, RK, wt, [Vector3(-22, 0, 0), Vector3(-36, 0, 0), Vector3(-12, 0, 0), Vector3(-6, 0, 0), Vector3(-22, 0, 0)])
	_track_rot(a_walk, LA, wt, [Vector3(-28, 0, -16), Vector3(0, 0, -16), Vector3(28, 0, -16), Vector3(0, 0, -16), Vector3(-28, 0, -16)])
	_track_rot(a_walk, LE, wt, [Vector3(24, 0, 0), Vector3(20, 0, 0), Vector3(26, 0, 0), Vector3(20, 0, 0), Vector3(24, 0, 0)])
	_track_rot(a_walk, RA, wt, [Vector3(28, 0, 16), Vector3(0, 0, 16), Vector3(-28, 0, 16), Vector3(0, 0, 16), Vector3(28, 0, 16)])
	_track_rot(a_walk, RE, wt, [Vector3(26, 0, 0), Vector3(20, 0, 0), Vector3(24, 0, 0), Vector3(20, 0, 0), Vector3(26, 0, 0)])
	lib.add_animation("walk", a_walk)

	# 3. RUN (fast lean-forward cartoon sprint!)
	var a_run: Animation = Animation.new(); a_run.length = 0.44; a_run.loop_mode = Animation.LOOP_LINEAR
	var rt: Array[float] = [0.0, 0.11, 0.22, 0.33, 0.44]
	_track_pos(a_run, H, rt, [Vector3(0, hy + 0.01, 0), Vector3(0, hy + 0.072, 0), Vector3(0, hy + 0.01, 0), Vector3(0, hy + 0.072, 0), Vector3(0, hy + 0.01, 0)])
	_track_rot(a_run, H, rt, [Vector3(-10, 9, 0), Vector3(-12, 0, 4), Vector3(-10, -9, 0), Vector3(-12, 0, -4), Vector3(-10, 9, 0)])
	_track_rot(a_run, T, rt, [Vector3(-10, -8, 0), Vector3(-12, 0, 0), Vector3(-10, 8, 0), Vector3(-12, 0, 0), Vector3(-10, -8, 0)])
	_track_rot(a_run, HD, rt, [Vector3(12, 0, 0), Vector3(14, 0, 0), Vector3(12, 0, 0), Vector3(14, 0, 0), Vector3(12, 0, 0)])
	_track_rot(a_run, LL, rt, [Vector3(52, 0, 0), Vector3(10, 0, 0), Vector3(-44, 0, 0), Vector3(14, 0, 0), Vector3(52, 0, 0)])
	_track_rot(a_run, LK, rt, [Vector3(-22, 0, 0), Vector3(-12, 0, 0), Vector3(-48, 0, 0), Vector3(-68, 0, 0), Vector3(-22, 0, 0)])
	_track_rot(a_run, RL, rt, [Vector3(-44, 0, 0), Vector3(14, 0, 0), Vector3(52, 0, 0), Vector3(10, 0, 0), Vector3(-44, 0, 0)])
	_track_rot(a_run, RK, rt, [Vector3(-48, 0, 0), Vector3(-68, 0, 0), Vector3(-22, 0, 0), Vector3(-12, 0, 0), Vector3(-48, 0, 0)])
	_track_rot(a_run, LA, rt, [Vector3(-56, 0, -20), Vector3(0, 0, -22), Vector3(52, 0, -20), Vector3(0, 0, -22), Vector3(-56, 0, -20)])
	_track_rot(a_run, LE, rt, [Vector3(58, 0, 0), Vector3(48, 0, 0), Vector3(58, 0, 0), Vector3(48, 0, 0), Vector3(58, 0, 0)])
	_track_rot(a_run, RA, rt, [Vector3(52, 0, 20), Vector3(0, 0, 22), Vector3(-56, 0, 20), Vector3(0, 0, 22), Vector3(52, 0, 20)])
	_track_rot(a_run, RE, rt, [Vector3(58, 0, 0), Vector3(48, 0, 0), Vector3(58, 0, 0), Vector3(48, 0, 0), Vector3(58, 0, 0)])
	lib.add_animation("run", a_run)

	# 4. JUMP (arms excited up, knees tucked!)
	var a_jmp: Animation = Animation.new(); a_jmp.length = 0.5; a_jmp.loop_mode = Animation.LOOP_NONE
	_track_pos(a_jmp, H, [0.0, 0.25, 0.5], [Vector3(0, hy, 0), Vector3(0, hy + 0.05, 0), Vector3(0, hy + 0.03, 0)])
	_track_rot(a_jmp, T, [0.0, 0.5], [Vector3(-8, 0, 0), Vector3(6, 0, 0)])
	_track_rot(a_jmp, HD, [0.0, 0.5], [Vector3(6, 0, 0), Vector3(-4, 0, 0)])
	_track_rot(a_jmp, LA, [0.0, 0.25, 0.5], [Vector3(120, 0, -32), Vector3(135, 0, -36), Vector3(110, 0, -28)])
	_track_rot(a_jmp, LE, [0.0, 0.5], [Vector3(24, 0, 0), Vector3(18, 0, 0)])
	_track_rot(a_jmp, RA, [0.0, 0.25, 0.5], [Vector3(120, 0, 32), Vector3(135, 0, 36), Vector3(110, 0, 28)])
	_track_rot(a_jmp, RE, [0.0, 0.5], [Vector3(24, 0, 0), Vector3(18, 0, 0)])
	_track_rot(a_jmp, LL, [0.0, 0.5], [Vector3(46, 0, -6), Vector3(28, 0, -4)])
	_track_rot(a_jmp, LK, [0.0, 0.5], [Vector3(-68, 0, 0), Vector3(-42, 0, 0)])
	_track_rot(a_jmp, RL, [0.0, 0.5], [Vector3(22, 0, 6), Vector3(38, 0, 4)])
	_track_rot(a_jmp, RK, [0.0, 0.5], [Vector3(-42, 0, 0), Vector3(-62, 0, 0)])
	lib.add_animation("jump", a_jmp)

	# 5. LAND (crisp knee-bend squash & recover!)
	var a_land: Animation = Animation.new(); a_land.length = 0.26; a_land.loop_mode = Animation.LOOP_NONE
	_track_pos(a_land, H, [0.0, 0.09, 0.26], [Vector3(0, hy, 0), Vector3(0, hy - 0.11, 0), Vector3(0, hy, 0)])
	_track_rot(a_land, T, [0.0, 0.09, 0.26], [Vector3(-6, 0, 0), Vector3(-16, 0, 0), Vector3(0, 0, 0)])
	_track_rot(a_land, LA, [0.0, 0.09, 0.26], [Vector3(24, 0, -42), Vector3(18, 0, -56), Vector3(4, 0, -14)])
	_track_rot(a_land, RA, [0.0, 0.09, 0.26], [Vector3(24, 0, 42), Vector3(18, 0, 56), Vector3(4, 0, 14)])
	_track_rot(a_land, LL, [0.0, 0.09, 0.26], [Vector3(12, 0, 0), Vector3(40, 0, 0), Vector3(0, 0, 0)])
	_track_rot(a_land, LK, [0.0, 0.09, 0.26], [Vector3(-18, 0, 0), Vector3(-58, 0, 0), Vector3(0, 0, 0)])
	_track_rot(a_land, RL, [0.0, 0.09, 0.26], [Vector3(12, 0, 0), Vector3(40, 0, 0), Vector3(0, 0, 0)])
	_track_rot(a_land, RK, [0.0, 0.09, 0.26], [Vector3(-18, 0, 0), Vector3(-58, 0, 0), Vector3(0, 0, 0)])
	lib.add_animation("land", a_land)

	# 6. SWIM_IDLE (upright treading water!)
	var a_swi: Animation = Animation.new(); a_swi.length = 1.6; a_swi.loop_mode = Animation.LOOP_LINEAR
	var st: Array[float] = [0.0, 0.4, 0.8, 1.2, 1.6]
	_track_pos(a_swi, H, st, [Vector3(0, hy, 0), Vector3(0, hy + 0.03, 0), Vector3(0, hy - 0.02, 0), Vector3(0, hy + 0.03, 0), Vector3(0, hy, 0)])
	_track_rot(a_swi, H, st, [Vector3(-8, 0, 0), Vector3(-8, 0, 0), Vector3(-8, 0, 0), Vector3(-8, 0, 0), Vector3(-8, 0, 0)])
	_track_rot(a_swi, LA, st, [Vector3(38, 0, -48), Vector3(24, 0, -68), Vector3(38, 0, -48), Vector3(24, 0, -34), Vector3(38, 0, -48)])
	_track_rot(a_swi, RA, st, [Vector3(38, 0, 48), Vector3(24, 0, 34), Vector3(38, 0, 48), Vector3(24, 0, 68), Vector3(38, 0, 48)])
	_track_rot(a_swi, LL, st, [Vector3(24, 0, 0), Vector3(-16, 0, 0), Vector3(24, 0, 0), Vector3(-16, 0, 0), Vector3(24, 0, 0)])
	_track_rot(a_swi, RL, st, [Vector3(-16, 0, 0), Vector3(24, 0, 0), Vector3(-16, 0, 0), Vector3(24, 0, 0), Vector3(-16, 0, 0)])
	lib.add_animation("swim_idle", a_swi)

	# 7. SWIM (horizontal freestyle crawl + flutter kick!)
	var a_sw: Animation = Animation.new(); a_sw.length = 0.88; a_sw.loop_mode = Animation.LOOP_LINEAR
	var swt: Array[float] = [0.0, 0.22, 0.44, 0.66, 0.88]
	_track_rot(a_sw, H, swt, [Vector3(-68, 0, 6), Vector3(-68, 0, 0), Vector3(-68, 0, -6), Vector3(-68, 0, 0), Vector3(-68, 0, 6)])
	_track_rot(a_sw, HD, swt, [Vector3(52, 0, 0), Vector3(54, 0, 0), Vector3(52, 0, 0), Vector3(54, 0, 0), Vector3(52, 0, 0)])
	_track_rot(a_sw, LA, swt, [Vector3(145, 0, -24), Vector3(35, 0, -48), Vector3(-25, 0, -24), Vector3(65, 0, -18), Vector3(145, 0, -24)])
	_track_rot(a_sw, RA, swt, [Vector3(-25, 0, 24), Vector3(65, 0, 18), Vector3(145, 0, 24), Vector3(35, 0, 48), Vector3(-25, 0, 24)])
	_track_rot(a_sw, LL, swt, [Vector3(18, 0, 0), Vector3(-18, 0, 0), Vector3(18, 0, 0), Vector3(-18, 0, 0), Vector3(18, 0, 0)])
	_track_rot(a_sw, RL, swt, [Vector3(-18, 0, 0), Vector3(18, 0, 0), Vector3(-18, 0, 0), Vector3(18, 0, 0), Vector3(-18, 0, 0)])
	lib.add_animation("swim", a_sw)

	# 8. SIT_BIKE (leaning forward gripping handlebars!)
	var a_sb: Animation = Animation.new(); a_sb.length = 0.8; a_sb.loop_mode = Animation.LOOP_LINEAR
	_track_pos(a_sb, H, [0.0, 0.4, 0.8], [Vector3(0, hy - 0.14, 0), Vector3(0, hy - 0.128, 0), Vector3(0, hy - 0.14, 0)])
	_track_rot(a_sb, T, [0.0, 0.8], [Vector3(-20, 0, 0), Vector3(-20, 0, 0)])
	_track_rot(a_sb, HD, [0.0, 0.8], [Vector3(20, 0, 0), Vector3(20, 0, 0)])
	_track_rot(a_sb, LA, [0.0, 0.8], [Vector3(68, 0, -14), Vector3(68, 0, -14)])
	_track_rot(a_sb, LE, [0.0, 0.8], [Vector3(22, 0, 0), Vector3(22, 0, 0)])
	_track_rot(a_sb, RA, [0.0, 0.8], [Vector3(68, 0, 14), Vector3(68, 0, 14)])
	_track_rot(a_sb, RE, [0.0, 0.8], [Vector3(22, 0, 0), Vector3(22, 0, 0)])
	_track_rot(a_sb, LL, [0.0, 0.8], [Vector3(62, 0, -18), Vector3(62, 0, -18)])
	_track_rot(a_sb, LK, [0.0, 0.8], [Vector3(-82, 0, 0), Vector3(-82, 0, 0)])
	_track_rot(a_sb, RL, [0.0, 0.8], [Vector3(62, 0, 18), Vector3(62, 0, 18)])
	_track_rot(a_sb, RK, [0.0, 0.8], [Vector3(-82, 0, 0), Vector3(-82, 0, 0)])
	lib.add_animation("sit_bike", a_sb)

	# 9. SIT_CAR (seated cleanly with hands forward!)
	var a_sc: Animation = Animation.new(); a_sc.length = 0.8; a_sc.loop_mode = Animation.LOOP_LINEAR
	_track_pos(a_sc, H, [0.0, 0.8], [Vector3(0, hy - 0.16, 0), Vector3(0, hy - 0.16, 0)])
	_track_rot(a_sc, T, [0.0, 0.8], [Vector3(4, 0, 0), Vector3(4, 0, 0)])
	_track_rot(a_sc, LA, [0.0, 0.8], [Vector3(58, 0, -12), Vector3(58, 0, -12)])
	_track_rot(a_sc, LE, [0.0, 0.8], [Vector3(36, 0, 0), Vector3(36, 0, 0)])
	_track_rot(a_sc, RA, [0.0, 0.8], [Vector3(58, 0, 12), Vector3(58, 0, 12)])
	_track_rot(a_sc, RE, [0.0, 0.8], [Vector3(36, 0, 0), Vector3(36, 0, 0)])
	_track_rot(a_sc, LL, [0.0, 0.8], [Vector3(82, 0, -6), Vector3(82, 0, -6)])
	_track_rot(a_sc, LK, [0.0, 0.8], [Vector3(-76, 0, 0), Vector3(-76, 0, 0)])
	_track_rot(a_sc, RL, [0.0, 0.8], [Vector3(82, 0, 6), Vector3(82, 0, 6)])
	_track_rot(a_sc, RK, [0.0, 0.8], [Vector3(-76, 0, 0), Vector3(-76, 0, 0)])
	lib.add_animation("sit_car", a_sc)

	_anim.add_animation_library("", lib)
