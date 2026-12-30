class_name RoundManager
extends Node3D
## Manages the playable 5-checkpoint Marudham Landmark Tour round loop:
## Goal: Reach all 5 town landmarks before the 3:00 timer runs out.
## Rewards cash per checkpoint + completion bonus, tracks best time, and supports
## instant "Play Again" replay or "Free Roam" exploration without reloading the page.

signal money_changed(amount: int)
signal checkpoint_reached(idx: int, label: String, reward: int)
signal round_finished(won: bool, summary: Dictionary)

enum Mode { ACTIVE = 0, FINISHED = 1, FREE_ROAM = 2 }

const BASE_MONEY: int = 12500
const CHECKPOINT_REWARD: int = 500
const COMPLETION_BONUS: int = 1000
const ROUND_DURATION_SEC: float = 180.0
const TRIGGER_RADIUS: float = 11.5

const CHECKPOINTS: Array[Dictionary] = [
	{"name": "Temple Gate", "pos": Vector3(-38.0, 0.10, -14.0)},
	{"name": "Petrol Bunk", "pos": Vector3(6.0, 0.10, -88.0)},
	{"name": "Hospital", "pos": Vector3(-6.0, 0.10, -152.0)},
	{"name": "School", "pos": Vector3(105.0, 0.10, -124.0)},
	{"name": "Police Station", "pos": Vector3(105.0, 0.10, 48.0)},
]

var mode: int = Mode.ACTIVE
var current_index: int = 0
var time_left: float = ROUND_DURATION_SEC
var elapsed_sec: float = 0.0
var money: int = BASE_MONEY
var cash_earned_round: int = 0
var best_time_sec: float = -1.0

var _focus_getter: Callable = Callable()
var _beacon: Node3D = null
var _ring_mesh: MeshInstance3D = null
var _beam_mesh: MeshInstance3D = null
var _pulse: float = 0.0
var _paused: bool = false


func _ready() -> void:
	_build_beacon()
	_update_beacon_position()


func setup(focus_getter: Callable) -> void:
	_focus_getter = focus_getter
	money_changed.emit(money)


func set_paused(p: bool) -> void:
	_paused = p


func start_round() -> void:
	mode = Mode.ACTIVE
	current_index = 0
	time_left = ROUND_DURATION_SEC
	elapsed_sec = 0.0
	cash_earned_round = 0
	_update_beacon_position()
	money_changed.emit(money)


func enter_free_roam() -> void:
	mode = Mode.FREE_ROAM
	if _beacon != null:
		_beacon.visible = false


func spend_money(amount: int) -> bool:
	if amount < 0 or money < amount:
		return false
	money -= amount
	money_changed.emit(money)
	return true


func add_money(amount: int) -> void:
	money = maxi(0, money + amount)
	money_changed.emit(money)


func restore_money(amount: int) -> void:
	money = maxi(0, amount)
	money_changed.emit(money)


func get_active_target_pos() -> Vector3:
	if mode == Mode.ACTIVE and current_index < CHECKPOINTS.size():
		return CHECKPOINTS[current_index]["pos"] as Vector3
	return CHECKPOINTS[0]["pos"] as Vector3


func get_active_target_name() -> String:
	if mode == Mode.ACTIVE and current_index < CHECKPOINTS.size():
		return str(CHECKPOINTS[current_index]["name"])
	return ""


func get_hud_text(ref_pos: Vector3) -> String:
	if mode == Mode.FREE_ROAM:
		var td: int = int(round(Vector2(ref_pos.x, ref_pos.z).distance_to(Vector2(-48.0, -14.0))))
		return "● Free Roam · Temple %d m" % td if td >= 16 else "● Free Roam · At Temple Gate"
	if mode == Mode.FINISHED:
		return "● Round Complete · %d / %d" % [current_index, CHECKPOINTS.size()]
	var tgt: Vector3 = get_active_target_pos()
	var dist: int = int(round(Vector2(ref_pos.x, ref_pos.z).distance_to(Vector2(tgt.x, tgt.z))))
	var t_int: int = maxi(0, int(ceil(time_left)))
	var mins: int = t_int / 60
	var secs: int = t_int % 60
	return "● %d/%d %s · %d m · %02d:%02d" % [current_index + 1, CHECKPOINTS.size(), get_active_target_name(), dist, mins, secs]


func get_summary(won: bool) -> Dictionary:
	return {
		"won": won,
		"reached": current_index,
		"total": CHECKPOINTS.size(),
		"elapsed": elapsed_sec,
		"time_left": maxf(0.0, time_left),
		"earned": cash_earned_round,
		"money": money,
		"best_time": best_time_sec,
	}


func _process(delta: float) -> void:
	if _beacon != null and _beacon.visible:
		_pulse += delta * 2.8
		if _ring_mesh != null:
			var sc: float = 1.0 + sin(_pulse) * 0.08
			_ring_mesh.scale = Vector3(sc, 1.0, sc)
		if _beam_mesh != null:
			_beam_mesh.rotation.y += delta * 1.1


func _physics_process(delta: float) -> void:
	if mode != Mode.ACTIVE or _paused:
		return

	elapsed_sec += delta
	time_left = maxf(0.0, time_left - delta)

	if _focus_getter.is_valid():
		var pos: Vector3 = _focus_getter.call() as Vector3
		var tgt: Vector3 = get_active_target_pos()
		var d2: float = Vector2(pos.x, pos.z).distance_to(Vector2(tgt.x, tgt.z))
		if d2 <= TRIGGER_RADIUS:
			_collect_current_checkpoint()
			return

	if time_left <= 0.0:
		_finish_round(false)


func _collect_current_checkpoint() -> void:
	var nm: String = str(CHECKPOINTS[current_index]["name"])
	var reward: int = CHECKPOINT_REWARD
	money += reward
	cash_earned_round += reward
	money_changed.emit(money)
	checkpoint_reached.emit(current_index + 1, nm, reward)
	ProceduralAudio.play_one_shot(self, "pickup", -4.0, 1.12)
	current_index += 1
	if current_index >= CHECKPOINTS.size():
		money += COMPLETION_BONUS
		cash_earned_round += COMPLETION_BONUS
		money_changed.emit(money)
		if best_time_sec < 0.0 or elapsed_sec < best_time_sec:
			best_time_sec = elapsed_sec
		_finish_round(true)
	else:
		_update_beacon_position()


func _finish_round(won: bool) -> void:
	mode = Mode.FINISHED
	if _beacon != null:
		_beacon.visible = false
	ProceduralAudio.play_one_shot(self, "target_hit" if won else "reload", -3.0, 1.0)
	round_finished.emit(won, get_summary(won))


func _build_beacon() -> void:
	_beacon = Node3D.new()
	_beacon.name = "CheckpointBeacon"
	add_child(_beacon)

	var mat_beam: StandardMaterial3D = StandardMaterial3D.new()
	mat_beam.albedo_color = Color(1.0, 0.80, 0.16, 0.34)
	mat_beam.emission_enabled = true
	mat_beam.emission = Color(1.0, 0.72, 0.12, 1.0)
	mat_beam.emission_energy_multiplier = 2.4
	mat_beam.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_beam.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat_beam.cull_mode = BaseMaterial3D.CULL_DISABLED

	var cyl: CylinderMesh = CylinderMesh.new()
	cyl.top_radius = 1.65; cyl.bottom_radius = 2.15; cyl.height = 38.0; cyl.radial_segments = 16
	cyl.material = mat_beam
	_beam_mesh = MeshInstance3D.new()
	_beam_mesh.mesh = cyl
	_beam_mesh.position = Vector3(0.0, 19.0, 0.0)
	_beam_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_beacon.add_child(_beam_mesh)

	var mat_ring: StandardMaterial3D = StandardMaterial3D.new()
	mat_ring.albedo_color = Color(1.0, 0.90, 0.25, 0.88)
	mat_ring.emission_enabled = true
	mat_ring.emission = Color(1.0, 0.82, 0.18, 1.0)
	mat_ring.emission_energy_multiplier = 2.6
	mat_ring.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_ring.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	var tor: TorusMesh = TorusMesh.new()
	tor.inner_radius = 4.6; tor.outer_radius = 5.4; tor.rings = 24; tor.ring_segments = 6
	tor.material = mat_ring
	_ring_mesh = MeshInstance3D.new()
	_ring_mesh.mesh = tor
	_ring_mesh.position = Vector3(0.0, 0.35, 0.0)
	_ring_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_beacon.add_child(_ring_mesh)


func _update_beacon_position() -> void:
	if _beacon == null:
		return
	if mode == Mode.ACTIVE and current_index < CHECKPOINTS.size():
		_beacon.visible = true
		_beacon.global_position = CHECKPOINTS[current_index]["pos"] as Vector3
	else:
		_beacon.visible = false
