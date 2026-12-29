extends Node3D
## Entry runner connecting Marudham whole town, Player (with swimming), EVERY vehicle
## (DrivableCar, DrivableBike, DrivableBus, DrivableAuto, AND all moving traffic cars/bikes),
## crash-safe deferred enter/exit transitions, aerial OverviewCamera, and multi-touch HUD.

const CAR_SCENE: PackedScene = preload("res://scenes/vehicles/drivable_car.tscn")
const BIKE_SCENE: PackedScene = preload("res://scenes/vehicles/drivable_bike.tscn")
const MAX_HIJACKED_PARKED: int = 6

@onready var world: Node3D = $MarudhamWorld
@onready var player: CharacterBody3D = $Player
@onready var hud: CanvasLayer = $TouchControls
@onready var overview_cam: Camera3D = $OverviewCamera
@onready var drivable_car: CharacterBody3D = $DrivableCar
@onready var drivable_bike: CharacterBody3D = $DrivableBike
@onready var drivable_bus: CharacterBody3D = $DrivableBus
@onready var drivable_auto: CharacterBody3D = $DrivableAuto
@onready var drivable_truck: CharacterBody3D = get_node_or_null("DrivableTruck") as CharacterBody3D
@onready var drivable_van: CharacterBody3D = get_node_or_null("DrivableVan") as CharacterBody3D
@onready var drivable_car_nw: CharacterBody3D = get_node_or_null("DrivableCarNW") as CharacterBody3D
@onready var drivable_bike_east: CharacterBody3D = get_node_or_null("DrivableBikeEast") as CharacterBody3D
@onready var traffic_manager: Node3D = $TrafficManager

var _cam_rig: Node3D = null
var _active_vehicle: CharacterBody3D = null
var _vehicles: Array[CharacterBody3D] = []
var _hijacked_pool: Array[CharacterBody3D] = []
var _nearby_traffic_node: Node3D = null
var _nearby_traffic_info: Dictionary = {}
var _gfx: GraphicsManager = null
var _weapons: WeaponSystem = null
var _combat_props: CombatProps = null
var _round: RoundManager = null


func _ready() -> void:
	Engine.max_fps = 30
	_cam_rig = player.call("get_camera_rig") as Node3D
	_vehicles = [drivable_car, drivable_bike, drivable_bus, drivable_auto]
	for extra_v: CharacterBody3D in [drivable_truck, drivable_van, drivable_car_nw, drivable_bike_east]:
		if extra_v != null:
			_vehicles.append(extra_v)
	if drivable_car_nw != null and drivable_car_nw.has_method("set_body_color"):
		drivable_car_nw.call("set_body_color", Color(0.76, 0.22, 0.18, 1.0))
	_teleport_player(world.call("get_spawn_position") as Vector3, float(world.call("get_spawn_yaw_deg")))

	_weapons = WeaponSystem.new()
	_weapons.name = "WeaponSystem"
	player.add_child(_weapons)
	_weapons.setup(player)

	_combat_props = CombatProps.new()
	_combat_props.name = "CombatProps"
	add_child(_combat_props)
	_combat_props.build(player, _weapons)

	_round = RoundManager.new()
	_round.name = "RoundManager"
	add_child(_round)
	_round.setup(Callable(self, "_get_focus_position"))

	_gfx = GraphicsManager.new()
	_gfx.name = "GraphicsManager"
	add_child(_gfx)
	_gfx.setup(world, self, func() -> Array: return _vehicles)

	var sun: DirectionalLight3D = world.get_node_or_null("SunLight") as DirectionalLight3D
	hud.call("bind_targets", player, sun)
	if hud.has_method("bind_graphics_manager"):
		hud.call("bind_graphics_manager", _gfx)
	if hud.has_method("bind_weapon_system"):
		hud.call("bind_weapon_system", _weapons)
	if hud.has_method("bind_round_manager"):
		hud.call("bind_round_manager", _round, Callable(self, "restart_round"))
	hud.connect("map_mode_changed", _on_map_mode_changed)
	hud.connect("landmark_selected", _teleport_player)
	hud.connect("enter_vehicle_requested", _on_enter_requested)
	hud.connect("exit_vehicle_requested", _on_exit_vehicle)

	traffic_manager.call("bind_focus_target", Callable(self, "_get_focus_position"))
	overview_cam.look_at(Vector3(0.0, 0.0, -35.0), Vector3.UP)
	_on_map_mode_changed(false)


func get_graphics_manager() -> GraphicsManager:
	return _gfx


func get_weapon_system() -> WeaponSystem:
	return _weapons


func get_round_manager() -> RoundManager:
	return _round


func restart_round() -> void:
	if _active_vehicle != null and is_instance_valid(_active_vehicle):
		_on_exit_vehicle()
	_teleport_player(world.call("get_spawn_position") as Vector3, float(world.call("get_spawn_yaw_deg")))
	if _round != null:
		_round.start_round()
	if _weapons != null:
		_weapons.set_controls_enabled(true)
	if _cam_rig != null:
		_cam_rig.call("set_camera_active", true)


func _get_focus_position() -> Vector3:
	if _active_vehicle != null and is_instance_valid(_active_vehicle):
		return _active_vehicle.global_position
	return player.global_position


func _process(_delta: float) -> void:
	if _active_vehicle != null or bool(hud.call("is_map_open")):
		_nearby_traffic_node = null
		_nearby_traffic_info = {}
		hud.call("set_nearby_vehicle", null)
		return

	var best: Node3D = null
	var best_dist: float = 9999.0
	var best_kind: String = ""
	_nearby_traffic_node = null
	_nearby_traffic_info = {}

	# Check parked / pre-placed / previously hijacked drivable vehicles
	var clean_list: Array[CharacterBody3D] = []
	for v: CharacterBody3D in _vehicles:
		if v == null or not is_instance_valid(v):
			continue
		clean_list.append(v)
		var d: float = player.global_position.distance_to(v.global_position)
		if d <= float(v.get("interact_radius")) and d < best_dist:
			best = v
			best_dist = d
			best_kind = str(v.get("vehicle_kind"))
	_vehicles = clean_list

	# Also check ANY nearby moving traffic car or bike so EVERY vehicle in the town is enterable!
	var tr: Dictionary = traffic_manager.call("get_nearest_agent", player.global_position, 5.4) as Dictionary
	if not tr.is_empty() and float(tr["dist"]) < best_dist:
		best = tr["node"] as Node3D
		best_dist = float(tr["dist"])
		best_kind = str(tr["kind"])
		_nearby_traffic_node = best
		_nearby_traffic_info = tr

	hud.call("set_nearby_vehicle", best, best_kind)


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var ke: InputEventKey = event as InputEventKey
		if not ke.pressed or ke.echo:
			return
		if ke.is_action_pressed("camera_toggle") and _active_vehicle != null and is_instance_valid(_active_vehicle):
			if _active_vehicle.has_method("toggle_camera_mode"):
				_active_vehicle.call("toggle_camera_mode")
		elif ke.is_action_pressed("interact"):
			if _active_vehicle != null:
				_on_exit_vehicle()
			elif _nearby_traffic_node != null and is_instance_valid(_nearby_traffic_node):
				_on_enter_requested(_nearby_traffic_node)
			else:
				for v: CharacterBody3D in _vehicles:
					if v != null and is_instance_valid(v) and player.global_position.distance_to(v.global_position) <= float(v.get("interact_radius")):
						_on_enter_requested(v)
						break


func _on_enter_requested(target: Node3D) -> void:
	if _active_vehicle != null or target == null or not is_instance_valid(target):
		return

	var veh: CharacterBody3D = null
	if target is CharacterBody3D and target.has_method("enter_vehicle"):
		veh = target as CharacterBody3D
	else:
		# Promote moving traffic agent cleanly into a real drivable vehicle
		var claimed: Dictionary = traffic_manager.call("claim_agent", target) as Dictionary
		if claimed.is_empty():
			return
		var is_car: bool = str(claimed["kind"]) == "car"
		var packed: PackedScene = CAR_SCENE if is_car else BIKE_SCENE
		veh = packed.instantiate() as CharacterBody3D
		veh.position = claimed["pos"] as Vector3
		veh.rotation.y = float(claimed["yaw"])
		add_child(veh)
		veh.call("set_body_color", claimed["color"] as Color)
		_vehicles.append(veh)
		_hijacked_pool.append(veh)
		_trim_hijacked_pool()

	_enter_vehicle_safe(veh)


func _trim_hijacked_pool() -> void:
	while _hijacked_pool.size() > MAX_HIJACKED_PARKED:
		var oldest: CharacterBody3D = _hijacked_pool[0]
		if oldest == _active_vehicle:
			break
		_hijacked_pool.remove_at(0)
		_vehicles.erase(oldest)
		if is_instance_valid(oldest):
			oldest.queue_free()


func _enter_vehicle_safe(veh: CharacterBody3D) -> void:
	if veh == null or not is_instance_valid(veh):
		return
	_active_vehicle = veh
	player.visible = false
	player.call("set_controls_enabled", false)
	if _weapons != null:
		_weapons.set_controls_enabled(false)
	var col: CollisionShape3D = player.get_node_or_null("CollisionShape3D") as CollisionShape3D
	if col != null:
		col.set_deferred("disabled", true)
	if _cam_rig != null:
		_cam_rig.call("set_camera_active", false)
	veh.call("enter_vehicle")
	hud.call("set_active_vehicle", veh)


func _on_exit_vehicle() -> void:
	if _active_vehicle == null or not is_instance_valid(_active_vehicle):
		_active_vehicle = null
		hud.call("set_active_vehicle", null)
		return
	var exit_pos: Vector3 = _active_vehicle.call("exit_vehicle") as Vector3
	var exit_yaw: float = _active_vehicle.rotation.y
	_active_vehicle = null
	player.global_position = exit_pos
	player.velocity = Vector3.ZERO
	player.visible = true
	var col: CollisionShape3D = player.get_node_or_null("CollisionShape3D") as CollisionShape3D
	if col != null:
		col.set_deferred("disabled", false)
	player.call("set_controls_enabled", true)
	if _weapons != null:
		_weapons.set_controls_enabled(not bool(hud.call("is_map_open")))
	if _cam_rig != null:
		if _cam_rig.has_method("snap_yaw"):
			_cam_rig.call("snap_yaw", exit_yaw)
		else:
			_cam_rig.rotation.y = exit_yaw
		_cam_rig.call("set_camera_active", not bool(hud.call("is_map_open")))
	var visual: Node3D = player.get_node_or_null("Visual") as Node3D
	if visual != null:
		visual.rotation.y = exit_yaw
	hud.call("set_active_vehicle", null)


func _on_map_mode_changed(is_open: bool) -> void:
	overview_cam.current = is_open
	if _gfx != null:
		_gfx.set_map_open(is_open)
	else:
		var we: WorldEnvironment = world.get_node_or_null("WorldEnvironment") as WorldEnvironment
		if we != null and we.environment != null:
			we.environment.fog_enabled = not is_open
	if _active_vehicle != null and is_instance_valid(_active_vehicle):
		var vcam: Camera3D = _active_vehicle.call("get_follow_camera") as Camera3D
		if vcam != null:
			vcam.current = not is_open
		if _weapons != null:
			_weapons.set_controls_enabled(false)
	else:
		if _cam_rig != null:
			_cam_rig.call("set_camera_active", not is_open)
		player.call("set_controls_enabled", not is_open)
		if _weapons != null:
			_weapons.set_controls_enabled(not is_open)


func _teleport_player(pos: Vector3, yaw_deg: float) -> void:
	if _active_vehicle != null and is_instance_valid(_active_vehicle):
		_active_vehicle.global_position = Vector3(pos.x, maxf(pos.y, 0.08), pos.z)
		_active_vehicle.rotation.y = deg_to_rad(yaw_deg)
		if _active_vehicle.has_method("snap_chase_camera"):
			_active_vehicle.call("snap_chase_camera")
		return
	player.global_position = pos
	player.velocity = Vector3.ZERO
	var yaw_rad: float = deg_to_rad(yaw_deg)
	if _cam_rig != null:
		if _cam_rig.has_method("snap_yaw"):
			_cam_rig.call("snap_yaw", yaw_rad)
		else:
			_cam_rig.rotation.y = yaw_rad
	var visual: Node3D = player.get_node_or_null("Visual") as Node3D
	if visual != null:
		visual.rotation.y = yaw_rad
