extends Node3D
## Drives the rigged 17-bone CC0 human Skeleton3D AnimationPlayer (idle, walk, run, jump, swim_idle, swim).
## Uses smooth cross-fade blending and stride-synced playback speed to avoid foot sliding.

@export var crossfade_sec: float = 0.18
@export var walk_ref_speed: float = 3.2
@export var run_ref_speed: float = 6.2

var _player: CharacterBody3D = null
var _anim_player: AnimationPlayer = null
var _current_anim: String = ""
var _jump_hold: float = 0.0
var _available: Dictionary = {}


func _ready() -> void:
	_anim_player = _find_anim_player(self)
	if _anim_player != null:
		for nm: String in _anim_player.get_animation_list():
			_available[nm] = true
			var a: Animation = _anim_player.get_animation(nm)
			if a != null:
				a.loop_mode = Animation.LOOP_NONE if nm == "jump" else Animation.LOOP_LINEAR
		_play_smooth("idle", 1.0, 0.0)
	var p: Node = get_parent()
	while p != null:
		if p is CharacterBody3D:
			_player = p as CharacterBody3D
			break
		p = p.get_parent()


func _find_anim_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for c: Node in node.get_children():
		var found: AnimationPlayer = _find_anim_player(c)
		if found != null:
			return found
	return null


func _play_smooth(target: String, spd: float = 1.0, blend: float = -1.0) -> void:
	if _anim_player == null or not _available.has(target):
		return
	var b: float = crossfade_sec if blend < 0.0 else blend
	if _current_anim != target:
		_current_anim = target
		_anim_player.play(target, b, spd)
	else:
		_anim_player.speed_scale = spd


func get_animation_names() -> PackedStringArray:
	if _anim_player == null:
		return PackedStringArray()
	return _anim_player.get_animation_list()


func get_current_animation_name() -> String:
	return _current_anim


func _process(delta: float) -> void:
	if _player == null or _anim_player == null:
		return
	var swimming: bool = _player.has_method("is_swimming") and bool(_player.call("is_swimming"))
	var horiz: float = Vector2(_player.velocity.x, _player.velocity.z).length()

	if swimming:
		_jump_hold = 0.0
		if horiz > 0.35:
			_play_smooth("swim", clampf(horiz / 4.2, 0.8, 1.5), 0.22)
		else:
			_play_smooth("swim_idle", 1.0, 0.25)
		return

	if not _player.is_on_floor():
		if _player.velocity.y > 0.8 or _jump_hold > 0.0:
			_jump_hold = maxf(_jump_hold, 0.12)
			_play_smooth("jump", 1.15, 0.10)
			return
	if _jump_hold > 0.0:
		_jump_hold = maxf(0.0, _jump_hold - delta)

	if horiz < 0.25:
		_play_smooth("idle", 1.0, 0.20)
	elif horiz < 5.6:
		# Scale playback rate linearly with ground speed so planted feet don't slide
		var rate: float = clampf(horiz / maxf(walk_ref_speed, 0.5), 0.55, 1.55)
		_play_smooth("walk", rate, 0.16)
	else:
		var rate_r: float = clampf(horiz / maxf(run_ref_speed, 0.5), 0.80, 1.50)
		_play_smooth("run", rate_r, 0.16)
