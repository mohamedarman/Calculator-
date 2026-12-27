extends Node3D
## Entry runner connecting Marudham whole town, Player, Drivable Car & Bike,
## Indian LEFT-hand TrafficManager, aerial OverviewCamera, and multi-touch HUD.

@onready var world: Node3D = $MarudhamWorld
@onready var player: CharacterBody3D = $Player
@onready var hud: CanvasLayer = $TouchControls
@onready var overview_cam: Camera3D = $OverviewCamera
@onready var drivable_car: CharacterBody3D = $DrivableCar
@onready var drivable_bike: CharacterBody3D = $DrivableBike
@onready var traffic_manager: Node3D = $TrafficManager

var _cam_rig: Node3D = null
var _active_vehicle: CharacterBody3D = null
var _vehicles: Array[CharacterBody3D] = []


func _ready() -> void:
	Engine.max_fps = 30
	_cam_rig = player.call("get_camera_rig") as Node3D
	_vehicles = [drivable_car, drivable_bike]
	_teleport_player(world.call("get_spawn_position") as Vector3, float(world.call("get_spawn_yaw_deg")))

	var sun: DirectionalLight3D = world.get_node_or_null("SunLight") as DirectionalLight3D
	hud.call("bind_targets", player, sun)
	hud.connect("map_mode_changed", _on_map_mode_changed)
	hud.connect("landmark_selected", _teleport_player)
	hud.connect("enter_vehicle_requested", _on_enter_vehicle)
	hud.connect("exit_vehicle_requested", _on_exit_vehicle)

	traffic_manager.call("bind_focus_target", Callable(self, "_get_focus_position"))
	overview_cam.look_at(Vector3(0.0, 0.0, -35.0), Vector3.UP)
	_on_map_mode_changed(false)


func _get_focus_position() -> Vector3:
	if _active_vehicle != null:
		return _active_vehicle.global_position
	return player.global_position


func _process(_delta: float) -> void:
	if _active_vehicle != null or bool(hud.call("is_map_open")):
		hud.call("set_nearby_vehicle", null)
		return
	var best: CharacterBody3D = null
	var best_dist: float = 9999.0
	for v: CharacterBody3D in _vehicles:
		var d: float = player.global_position.distance_to(v.global_position)
		if d <= float(v.get("interact_radius")) and d < best_dist:
			best = v
			best_dist = d
	hud.call("set_nearby_vehicle", best)


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var ke: InputEventKey = event as InputEventKey
		if ke.pressed and not ke.echo and (ke.keycode == KEY_E or ke.keycode == KEY_F):
			if _active_vehicle != null:
				_on_exit_vehicle()
			else:
				for v: CharacterBody3D in _vehicles:
					if player.global_position.distance_to(v.global_position) <= float(v.get("interact_radius")):
						_on_enter_vehicle(v)
						break


func _on_enter_vehicle(veh: Node3D) -> void:
	if _active_vehicle != null or veh == null:
		return
	_active_vehicle = veh as CharacterBody3D
	player.visible = false
	player.call("set_controls_enabled", false)
	(player.get_node("CollisionShape3D") as CollisionShape3D).disabled = true
	if _cam_rig != null:
		_cam_rig.call("set_camera_active", false)
	_active_vehicle.call("enter_vehicle")
	hud.call("set_active_vehicle", _active_vehicle)


func _on_exit_vehicle() -> void:
	if _active_vehicle == null:
		return
	var exit_pos: Vector3 = _active_vehicle.call("exit_vehicle") as Vector3
	var exit_yaw: float = _active_vehicle.rotation.y
	_active_vehicle = null
	player.global_position = exit_pos
	player.velocity = Vector3.ZERO
	player.visible = true
	(player.get_node("CollisionShape3D") as CollisionShape3D).disabled = false
	player.call("set_controls_enabled", true)
	if _cam_rig != null:
		_cam_rig.rotation.y = exit_yaw
		_cam_rig.call("set_camera_active", not bool(hud.call("is_map_open")))
	var visual: Node3D = player.get_node_or_null("Visual") as Node3D
	if visual != null:
		visual.rotation.y = exit_yaw
	hud.call("set_active_vehicle", null)


func _on_map_mode_changed(is_open: bool) -> void:
	overview_cam.current = is_open
	var we: WorldEnvironment = world.get_node_or_null("WorldEnvironment") as WorldEnvironment
	if we != null and we.environment != null:
		we.environment.fog_enabled = not is_open
	if _active_vehicle != null:
		var vcam: Camera3D = _active_vehicle.call("get_follow_camera") as Camera3D
		if vcam != null:
			vcam.current = not is_open
	else:
		if _cam_rig != null:
			_cam_rig.call("set_camera_active", not is_open)
		player.call("set_controls_enabled", not is_open)


func _teleport_player(pos: Vector3, yaw_deg: float) -> void:
	if _active_vehicle != null:
		_active_vehicle.global_position = Vector3(pos.x, maxf(pos.y, 0.08), pos.z)
		_active_vehicle.rotation.y = deg_to_rad(yaw_deg)
		return
	player.global_position = pos
	player.velocity = Vector3.ZERO
	var yaw_rad: float = deg_to_rad(yaw_deg)
	if _cam_rig != null:
		_cam_rig.rotation.y = yaw_rad
	var visual: Node3D = player.get_node_or_null("Visual") as Node3D
	if visual != null:
		visual.rotation.y = yaw_rad
