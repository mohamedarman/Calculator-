extends Node3D
## Original self-made procedural low-poly human animator (CC0-compatible).
## Builds an AnimationPlayer library with idle, walk, run, and jump clips
## and drives transitions from the parent CharacterBody3D without modifying player_controller.gd.

@export var walk_threshold: float = 0.25
@export var run_threshold: float = 5.75
@export var blend_time: float = 0.14

@onready var anim_player: AnimationPlayer = $AnimationPlayer

var _body: CharacterBody3D = null
var _current_state: String = ""


func _ready() -> void:
	_build_animations()
	# Walk up to CharacterBody3D (Player/Visual/HumanCharacter)
	var p: Node = get_parent()
	while p != null and not (p is CharacterBody3D):
		p = p.get_parent()
	_body = p as CharacterBody3D
	_play_state("idle", true)


func _process(_delta: float) -> void:
	if _body == null:
		return
	var next_state: String = _choose_state()
	if next_state != _current_state:
		_play_state(next_state, false)


func get_current_state() -> String:
	return _current_state


func get_animation_player() -> AnimationPlayer:
	return anim_player


func force_state_for_preview(state_name: String, seek_time: float = 0.0) -> void:
	_play_state(state_name, true)
	if seek_time > 0.0:
		anim_player.seek(seek_time, true)


func _choose_state() -> String:
	if _body.has_method("is_swimming") and bool(_body.call("is_swimming")):
		var sw_spd: float = Vector2(_body.velocity.x, _body.velocity.z).length()
		return "swim" if sw_spd >= 0.3 else "swim_idle"
	if not _body.is_on_floor():
		return "jump"
	var h_speed: float = Vector2(_body.velocity.x, _body.velocity.z).length()
	if h_speed >= run_threshold:
		return "run"
	if h_speed >= walk_threshold:
		return "walk"
	return "idle"


func _play_state(state_name: String, immediate: bool) -> void:
	if not anim_player.has_animation(state_name):
		return
	_current_state = state_name
	anim_player.play(state_name, 0.0 if immediate else blend_time)


func _add_track(anim: Animation, path: String, times: Array[float], values: Array) -> void:
	var track: int = anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(track, NodePath(path))
	anim.track_set_interpolation_type(track, Animation.INTERPOLATION_LINEAR)
	anim.value_track_set_update_mode(track, Animation.UPDATE_CONTINUOUS)
	for i: int in range(times.size()):
		anim.track_insert_key(track, times[i], values[i])


func _build_animations() -> void:
	var lib: AnimationLibrary = AnimationLibrary.new()
	lib.add_animation("idle", _make_idle_anim())
	lib.add_animation("walk", _make_walk_anim())
	lib.add_animation("run", _make_run_anim())
	lib.add_animation("jump", _make_jump_anim())
	lib.add_animation("swim_idle", _make_swim_idle_anim())
	lib.add_animation("swim", _make_swim_anim())
	if anim_player.has_animation_library(""):
		anim_player.remove_animation_library("")
	anim_player.add_animation_library("", lib)


func _make_idle_anim() -> Animation:
	var anim: Animation = Animation.new()
	anim.length = 2.0
	anim.loop_mode = Animation.LOOP_LINEAR
	var t: Array[float] = [0.0, 1.0, 2.0]
	_add_track(anim, "Rig/Hips:position", t, [
		Vector3(0.0, 0.88, 0.0),
		Vector3(0.0, 0.895, 0.0),
		Vector3(0.0, 0.88, 0.0),
	])
	_add_track(anim, "Rig/Hips/Torso:rotation_degrees", t, [
		Vector3(0.0, 0.0, 0.0),
		Vector3(-1.5, 0.0, 0.0),
		Vector3(0.0, 0.0, 0.0),
	])
	_add_track(anim, "Rig/Hips/Torso/HeadPivot:rotation_degrees", t, [
		Vector3(0.0, 0.0, 0.0),
		Vector3(2.0, 3.0, 0.0),
		Vector3(0.0, 0.0, 0.0),
	])
	_add_track(anim, "Rig/Hips/Torso/LeftArmPivot:rotation_degrees", t, [
		Vector3(2.0, 0.0, -5.0),
		Vector3(-2.5, 0.0, -7.0),
		Vector3(2.0, 0.0, -5.0),
	])
	_add_track(anim, "Rig/Hips/Torso/RightArmPivot:rotation_degrees", t, [
		Vector3(-2.0, 0.0, 5.0),
		Vector3(2.5, 0.0, 7.0),
		Vector3(-2.0, 0.0, 5.0),
	])
	_add_track(anim, "Rig/Hips/LeftLegPivot:rotation_degrees", t, [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO])
	_add_track(anim, "Rig/Hips/RightLegPivot:rotation_degrees", t, [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO])
	_add_track(anim, "Rig/Hips/LeftLegPivot/LowerLegPivot:rotation_degrees", t, [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO])
	_add_track(anim, "Rig/Hips/RightLegPivot/LowerLegPivot:rotation_degrees", t, [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO])
	return anim


func _make_walk_anim() -> Animation:
	# Facing -Z: +rot.x swings limb FORWARD (-Z), -rot.x swings limb BACKWARD (+Z).
	var anim: Animation = Animation.new()
	anim.length = 0.8
	anim.loop_mode = Animation.LOOP_LINEAR
	var t: Array[float] = [0.0, 0.2, 0.4, 0.6, 0.8]
	_add_track(anim, "Rig/Hips:position", t, [
		Vector3(0.0, 0.86, 0.0),
		Vector3(0.0, 0.90, 0.0),
		Vector3(0.0, 0.86, 0.0),
		Vector3(0.0, 0.90, 0.0),
		Vector3(0.0, 0.86, 0.0),
	])
	_add_track(anim, "Rig/Hips/Torso:rotation_degrees", t, [
		Vector3(-3.0, -5.0, 0.0),
		Vector3(-3.0, 0.0, 0.0),
		Vector3(-3.0, 5.0, 0.0),
		Vector3(-3.0, 0.0, 0.0),
		Vector3(-3.0, -5.0, 0.0),
	])
	_add_track(anim, "Rig/Hips/Torso/HeadPivot:rotation_degrees", t, [
		Vector3(3.0, 4.0, 0.0),
		Vector3(2.0, 0.0, 0.0),
		Vector3(3.0, -4.0, 0.0),
		Vector3(2.0, 0.0, 0.0),
		Vector3(3.0, 4.0, 0.0),
	])
	_add_track(anim, "Rig/Hips/LeftLegPivot:rotation_degrees", t, [
		Vector3(30.0, 0.0, 0.0),
		Vector3(0.0, 0.0, 0.0),
		Vector3(-28.0, 0.0, 0.0),
		Vector3(0.0, 0.0, 0.0),
		Vector3(30.0, 0.0, 0.0),
	])
	_add_track(anim, "Rig/Hips/RightLegPivot:rotation_degrees", t, [
		Vector3(-28.0, 0.0, 0.0),
		Vector3(0.0, 0.0, 0.0),
		Vector3(30.0, 0.0, 0.0),
		Vector3(0.0, 0.0, 0.0),
		Vector3(-28.0, 0.0, 0.0),
	])
	_add_track(anim, "Rig/Hips/LeftLegPivot/LowerLegPivot:rotation_degrees", t, [
		Vector3(-6.0, 0.0, 0.0),
		Vector3(-8.0, 0.0, 0.0),
		Vector3(-26.0, 0.0, 0.0),
		Vector3(-34.0, 0.0, 0.0),
		Vector3(-6.0, 0.0, 0.0),
	])
	_add_track(anim, "Rig/Hips/RightLegPivot/LowerLegPivot:rotation_degrees", t, [
		Vector3(-26.0, 0.0, 0.0),
		Vector3(-34.0, 0.0, 0.0),
		Vector3(-6.0, 0.0, 0.0),
		Vector3(-8.0, 0.0, 0.0),
		Vector3(-26.0, 0.0, 0.0),
	])
	_add_track(anim, "Rig/Hips/Torso/LeftArmPivot:rotation_degrees", t, [
		Vector3(-26.0, 0.0, -5.0),
		Vector3(0.0, 0.0, -5.0),
		Vector3(28.0, 0.0, -5.0),
		Vector3(0.0, 0.0, -5.0),
		Vector3(-26.0, 0.0, -5.0),
	])
	_add_track(anim, "Rig/Hips/Torso/RightArmPivot:rotation_degrees", t, [
		Vector3(28.0, 0.0, 5.0),
		Vector3(0.0, 0.0, 5.0),
		Vector3(-26.0, 0.0, 5.0),
		Vector3(0.0, 0.0, 5.0),
		Vector3(28.0, 0.0, 5.0),
	])
	return anim


func _make_run_anim() -> Animation:
	var anim: Animation = Animation.new()
	anim.length = 0.52
	anim.loop_mode = Animation.LOOP_LINEAR
	var t: Array[float] = [0.0, 0.13, 0.26, 0.39, 0.52]
	_add_track(anim, "Rig/Hips:position", t, [
		Vector3(0.0, 0.85, 0.0),
		Vector3(0.0, 0.94, 0.0),
		Vector3(0.0, 0.85, 0.0),
		Vector3(0.0, 0.94, 0.0),
		Vector3(0.0, 0.85, 0.0),
	])
	_add_track(anim, "Rig/Hips/Torso:rotation_degrees", t, [
		Vector3(-12.0, -9.0, 0.0),
		Vector3(-12.0, 0.0, 0.0),
		Vector3(-12.0, 9.0, 0.0),
		Vector3(-12.0, 0.0, 0.0),
		Vector3(-12.0, -9.0, 0.0),
	])
	_add_track(anim, "Rig/Hips/Torso/HeadPivot:rotation_degrees", t, [
		Vector3(10.0, 7.0, 0.0),
		Vector3(8.0, 0.0, 0.0),
		Vector3(10.0, -7.0, 0.0),
		Vector3(8.0, 0.0, 0.0),
		Vector3(10.0, 7.0, 0.0),
	])
	_add_track(anim, "Rig/Hips/LeftLegPivot:rotation_degrees", t, [
		Vector3(52.0, 0.0, 0.0),
		Vector3(8.0, 0.0, 0.0),
		Vector3(-48.0, 0.0, 0.0),
		Vector3(8.0, 0.0, 0.0),
		Vector3(52.0, 0.0, 0.0),
	])
	_add_track(anim, "Rig/Hips/RightLegPivot:rotation_degrees", t, [
		Vector3(-48.0, 0.0, 0.0),
		Vector3(8.0, 0.0, 0.0),
		Vector3(52.0, 0.0, 0.0),
		Vector3(8.0, 0.0, 0.0),
		Vector3(-48.0, 0.0, 0.0),
	])
	_add_track(anim, "Rig/Hips/LeftLegPivot/LowerLegPivot:rotation_degrees", t, [
		Vector3(-14.0, 0.0, 0.0),
		Vector3(-24.0, 0.0, 0.0),
		Vector3(-56.0, 0.0, 0.0),
		Vector3(-64.0, 0.0, 0.0),
		Vector3(-14.0, 0.0, 0.0),
	])
	_add_track(anim, "Rig/Hips/RightLegPivot/LowerLegPivot:rotation_degrees", t, [
		Vector3(-56.0, 0.0, 0.0),
		Vector3(-64.0, 0.0, 0.0),
		Vector3(-14.0, 0.0, 0.0),
		Vector3(-24.0, 0.0, 0.0),
		Vector3(-56.0, 0.0, 0.0),
	])
	_add_track(anim, "Rig/Hips/Torso/LeftArmPivot:rotation_degrees", t, [
		Vector3(-52.0, 0.0, -8.0),
		Vector3(8.0, 0.0, -8.0),
		Vector3(54.0, 0.0, -8.0),
		Vector3(8.0, 0.0, -8.0),
		Vector3(-52.0, 0.0, -8.0),
	])
	_add_track(anim, "Rig/Hips/Torso/RightArmPivot:rotation_degrees", t, [
		Vector3(54.0, 0.0, 8.0),
		Vector3(8.0, 0.0, 8.0),
		Vector3(-52.0, 0.0, 8.0),
		Vector3(8.0, 0.0, 8.0),
		Vector3(54.0, 0.0, 8.0),
	])
	return anim


func _make_jump_anim() -> Animation:
	var anim: Animation = Animation.new()
	anim.length = 0.45
	anim.loop_mode = Animation.LOOP_NONE
	var t: Array[float] = [0.0, 0.18, 0.45]
	_add_track(anim, "Rig/Hips:position", t, [
		Vector3(0.0, 0.86, 0.0),
		Vector3(0.0, 0.94, 0.0),
		Vector3(0.0, 0.91, 0.0),
	])
	_add_track(anim, "Rig/Hips/Torso:rotation_degrees", t, [
		Vector3(-10.0, 0.0, 0.0),
		Vector3(-6.0, 0.0, 0.0),
		Vector3(-4.0, 0.0, 0.0),
	])
	_add_track(anim, "Rig/Hips/Torso/HeadPivot:rotation_degrees", t, [
		Vector3(6.0, 0.0, 0.0),
		Vector3(4.0, 0.0, 0.0),
		Vector3(2.0, 0.0, 0.0),
	])
	_add_track(anim, "Rig/Hips/LeftLegPivot:rotation_degrees", t, [
		Vector3(36.0, 0.0, 0.0),
		Vector3(48.0, 0.0, 0.0),
		Vector3(28.0, 0.0, 0.0),
	])
	_add_track(anim, "Rig/Hips/RightLegPivot:rotation_degrees", t, [
		Vector3(-22.0, 0.0, 0.0),
		Vector3(-30.0, 0.0, 0.0),
		Vector3(-18.0, 0.0, 0.0),
	])
	_add_track(anim, "Rig/Hips/LeftLegPivot/LowerLegPivot:rotation_degrees", t, [
		Vector3(-48.0, 0.0, 0.0),
		Vector3(-62.0, 0.0, 0.0),
		Vector3(-34.0, 0.0, 0.0),
	])
	_add_track(anim, "Rig/Hips/RightLegPivot/LowerLegPivot:rotation_degrees", t, [
		Vector3(-32.0, 0.0, 0.0),
		Vector3(-42.0, 0.0, 0.0),
		Vector3(-24.0, 0.0, 0.0),
	])
	_add_track(anim, "Rig/Hips/Torso/LeftArmPivot:rotation_degrees", t, [
		Vector3(52.0, 0.0, -24.0),
		Vector3(74.0, 0.0, -28.0),
		Vector3(42.0, 0.0, -22.0),
	])
	_add_track(anim, "Rig/Hips/Torso/RightArmPivot:rotation_degrees", t, [
		Vector3(44.0, 0.0, 24.0),
		Vector3(68.0, 0.0, 28.0),
		Vector3(38.0, 0.0, 22.0),
	])
	return anim


func _make_swim_idle_anim() -> Animation:
	var anim: Animation = Animation.new()
	anim.length = 1.4
	anim.loop_mode = Animation.LOOP_LINEAR
	var t: Array[float] = [0.0, 0.7, 1.4]
	_add_track(anim, "Rig/Hips:position", t, [
		Vector3(0.0, 0.88, 0.0),
		Vector3(0.0, 0.94, 0.0),
		Vector3(0.0, 0.88, 0.0),
	])
	_add_track(anim, "Rig/Hips/Torso:rotation_degrees", t, [
		Vector3(-6.0, 0.0, 0.0),
		Vector3(-10.0, 0.0, 0.0),
		Vector3(-6.0, 0.0, 0.0),
	])
	_add_track(anim, "Rig/Hips/Torso/HeadPivot:rotation_degrees", t, [
		Vector3(10.0, 0.0, 0.0),
		Vector3(12.0, 0.0, 0.0),
		Vector3(10.0, 0.0, 0.0),
	])
	_add_track(anim, "Rig/Hips/Torso/LeftArmPivot:rotation_degrees", t, [
		Vector3(24.0, 0.0, -52.0),
		Vector3(40.0, 0.0, -28.0),
		Vector3(24.0, 0.0, -52.0),
	])
	_add_track(anim, "Rig/Hips/Torso/RightArmPivot:rotation_degrees", t, [
		Vector3(24.0, 0.0, 52.0),
		Vector3(40.0, 0.0, 28.0),
		Vector3(24.0, 0.0, 52.0),
	])
	_add_track(anim, "Rig/Hips/LeftLegPivot:rotation_degrees", t, [Vector3(14.0, 0.0, 0.0), Vector3(-16.0, 0.0, 0.0), Vector3(14.0, 0.0, 0.0)])
	_add_track(anim, "Rig/Hips/RightLegPivot:rotation_degrees", t, [Vector3(-16.0, 0.0, 0.0), Vector3(14.0, 0.0, 0.0), Vector3(-16.0, 0.0, 0.0)])
	_add_track(anim, "Rig/Hips/LeftLegPivot/LowerLegPivot:rotation_degrees", t, [Vector3(-24.0, 0.0, 0.0), Vector3(-12.0, 0.0, 0.0), Vector3(-24.0, 0.0, 0.0)])
	_add_track(anim, "Rig/Hips/RightLegPivot/LowerLegPivot:rotation_degrees", t, [Vector3(-12.0, 0.0, 0.0), Vector3(-24.0, 0.0, 0.0), Vector3(-12.0, 0.0, 0.0)])
	return anim


func _make_swim_anim() -> Animation:
	# Horizontal freestyle stroke (-72 deg forward pitch, alternating sweeping arm strokes + flutter kick)
	var anim: Animation = Animation.new()
	anim.length = 0.9
	anim.loop_mode = Animation.LOOP_LINEAR
	var t: Array[float] = [0.0, 0.225, 0.45, 0.675, 0.9]
	_add_track(anim, "Rig/Hips:position", t, [
		Vector3(0.0, 0.88, 0.0),
		Vector3(0.0, 0.91, 0.0),
		Vector3(0.0, 0.88, 0.0),
		Vector3(0.0, 0.91, 0.0),
		Vector3(0.0, 0.88, 0.0),
	])
	_add_track(anim, "Rig/Hips/Torso:rotation_degrees", t, [
		Vector3(-68.0, -10.0, 0.0),
		Vector3(-68.0, 0.0, 0.0),
		Vector3(-68.0, 10.0, 0.0),
		Vector3(-68.0, 0.0, 0.0),
		Vector3(-68.0, -10.0, 0.0),
	])
	_add_track(anim, "Rig/Hips/Torso/HeadPivot:rotation_degrees", t, [
		Vector3(52.0, 0.0, 0.0),
		Vector3(54.0, 0.0, 0.0),
		Vector3(52.0, 0.0, 0.0),
		Vector3(54.0, 0.0, 0.0),
		Vector3(52.0, 0.0, 0.0),
	])
	_add_track(anim, "Rig/Hips/Torso/LeftArmPivot:rotation_degrees", t, [
		Vector3(165.0, 0.0, -18.0),
		Vector3(85.0, 0.0, -42.0),
		Vector3(-25.0, 0.0, -18.0),
		Vector3(85.0, 0.0, -52.0),
		Vector3(165.0, 0.0, -18.0),
	])
	_add_track(anim, "Rig/Hips/Torso/RightArmPivot:rotation_degrees", t, [
		Vector3(-25.0, 0.0, 18.0),
		Vector3(85.0, 0.0, 52.0),
		Vector3(165.0, 0.0, 18.0),
		Vector3(85.0, 0.0, 42.0),
		Vector3(-25.0, 0.0, 18.0),
	])
	_add_track(anim, "Rig/Hips/LeftLegPivot:rotation_degrees", t, [
		Vector3(-56.0, 0.0, 0.0),
		Vector3(-76.0, 0.0, 0.0),
		Vector3(-56.0, 0.0, 0.0),
		Vector3(-76.0, 0.0, 0.0),
		Vector3(-56.0, 0.0, 0.0),
	])
	_add_track(anim, "Rig/Hips/RightLegPivot:rotation_degrees", t, [
		Vector3(-76.0, 0.0, 0.0),
		Vector3(-56.0, 0.0, 0.0),
		Vector3(-76.0, 0.0, 0.0),
		Vector3(-56.0, 0.0, 0.0),
		Vector3(-76.0, 0.0, 0.0),
	])
	_add_track(anim, "Rig/Hips/LeftLegPivot/LowerLegPivot:rotation_degrees", t, [
		Vector3(-10.0, 0.0, 0.0),
		Vector3(-22.0, 0.0, 0.0),
		Vector3(-10.0, 0.0, 0.0),
		Vector3(-22.0, 0.0, 0.0),
		Vector3(-10.0, 0.0, 0.0),
	])
	_add_track(anim, "Rig/Hips/RightLegPivot/LowerLegPivot:rotation_degrees", t, [
		Vector3(-22.0, 0.0, 0.0),
		Vector3(-10.0, 0.0, 0.0),
		Vector3(-22.0, 0.0, 0.0),
		Vector3(-10.0, 0.0, 0.0),
		Vector3(-22.0, 0.0, 0.0),
	])
	return anim
