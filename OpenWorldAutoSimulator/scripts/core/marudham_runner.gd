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
var _settings: GameSettings = null
var _menu_ui: MainMenuUI = null
var _menu_layer: CanvasLayer = null
var _menu_cam: Camera3D = null
var _menu_angle: float = 0.35
var _menu_active: bool = true
var _game_started: bool = false
var _radar_accum: float = 0.0
var _interiors: InteriorManager = null
var _shop_layer: CanvasLayer = null
var _shop_ui: ShopUI = null
var _enterable_spots: Array[Dictionary] = []
var _nearby_spot: Dictionary = {}
var _context_mode: String = "" # "", "enter_spot", "exit_interior", "open_shop"


func _ready() -> void:
	Engine.max_fps = 30
	_settings = GameSettings.new()
	_settings.load_settings()
	_settings.apply_audio()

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
	_gfx.motion_blur_enabled = _settings.motion_blur
	_gfx.current_quality = _settings.graphics_quality
	_gfx.current_atmosphere = _settings.atmosphere
	_gfx.setup(world, self, func() -> Array: return _vehicles)

	# Live 3D orbiting camera used as the real-time Main Menu background
	_menu_cam = Camera3D.new()
	_menu_cam.name = "MenuCamera"
	_menu_cam.fov = 50.0
	_menu_cam.near = 0.5
	_menu_cam.far = 1100.0
	add_child(_menu_cam)
	_update_menu_camera(0.0)

	var sun: DirectionalLight3D = world.get_node_or_null("SunLight") as DirectionalLight3D
	hud.call("bind_targets", player, sun)
	if hud.has_method("bind_graphics_manager"):
		hud.call("bind_graphics_manager", _gfx)
	if hud.has_method("bind_weapon_system"):
		hud.call("bind_weapon_system", _weapons)
	if hud.has_method("bind_round_manager"):
		hud.call("bind_round_manager", _round, Callable(self, "restart_round"))
	if hud.has_method("apply_settings"):
		hud.call("apply_settings", _settings)
	hud.connect("map_mode_changed", _on_map_mode_changed)
	hud.connect("landmark_selected", _teleport_player)
	hud.connect("enter_vehicle_requested", _on_enter_requested)
	hud.connect("exit_vehicle_requested", _on_exit_vehicle)
	if hud.has_signal("garage_requested"):
		hud.connect("garage_requested", func() -> void:
			_menu_ui.show_garage(true)
		)
	if hud.has_signal("settings_requested"):
		hud.connect("settings_requested", func() -> void:
			_menu_ui.show_settings(true)
		)
	if hud.has_signal("main_menu_requested"):
		hud.connect("main_menu_requested", func() -> void:
			_open_main_menu()
		)

	_menu_layer = CanvasLayer.new()
	_menu_layer.name = "MainMenuLayer"
	_menu_layer.layer = 20
	add_child(_menu_layer)
	_menu_ui = MainMenuUI.new()
	_menu_ui.name = "MainMenuUI"
	_menu_layer.add_child(_menu_ui)
	_menu_ui.setup(_settings, func() -> Array: return _vehicles)
	_menu_ui.continue_pressed.connect(_on_menu_continue)
	_menu_ui.free_roam_pressed.connect(_on_menu_free_roam)
	_menu_ui.map_pressed.connect(_on_menu_map)
	_menu_ui.drive_vehicle_requested.connect(func(v: Node3D) -> void:
		_game_started = true
		_close_main_menu(false)
		_enter_vehicle_safe(v as CharacterBody3D)
	)
	_menu_ui.settings_changed.connect(_on_settings_changed)
	_menu_ui.back_to_pause_requested.connect(func() -> void:
		if hud.has_method("_set_paused_state"):
			hud.call("_set_paused_state", true)
	)

	traffic_manager.call("bind_focus_target", Callable(self, "_get_focus_position"))
	overview_cam.look_at(Vector3(0.0, 0.0, -35.0), Vector3.UP)

	# Zero-lag furnished interiors for ALL houses & shops
	if world.has_method("get_enterable_spots"):
		_enterable_spots = world.call("get_enterable_spots") as Array[Dictionary]
	_interiors = InteriorManager.new()
	_interiors.name = "InteriorManager"
	add_child(_interiors)
	_interiors.setup(_gfx, sun)

	# Shop & Bag UI overlay
	_shop_layer = CanvasLayer.new()
	_shop_layer.name = "ShopLayer"
	_shop_layer.layer = 18
	add_child(_shop_layer)
	_shop_ui = ShopUI.new()
	_shop_ui.name = "ShopUI"
	_shop_layer.add_child(_shop_ui)
	_shop_ui.setup(_round, player, _weapons, Callable(self, "_repair_all_vehicles"), Callable(self, "_save_inventory"))
	_shop_ui.closed.connect(_on_shop_closed)
	_shop_ui.action_feedback.connect(func(msg: String, col: Color) -> void:
		if hud.has_method("_show_toast"):
			hud.call("_show_toast", msg, col)
		if hud.has_method("update_bag_count"):
			hud.call("update_bag_count", _shop_ui.get_bag_count())
	)

	# Load persistent save (money, bag, unlocked weapons, health)
	var saved: Dictionary = InventorySave.load_state()
	if not saved.is_empty():
		if saved.has("money") and _round != null:
			_round.restore_money(int(saved["money"]))
		if saved.has("bag") and (saved["bag"] is Dictionary):
			_shop_ui.set_bag((saved["bag"] as Dictionary).duplicate())
		if saved.has("unlocked_weapons") and (saved["unlocked_weapons"] is Array) and _weapons != null:
			_weapons.restore_unlocked(saved["unlocked_weapons"] as Array)
		if saved.has("health") and player.has_method("restore_health"):
			player.call("restore_health", float(saved["health"]))

	if player.has_signal("health_changed"):
		player.connect("health_changed", func(cur: float, mx: float) -> void:
			if hud.has_method("update_player_health"):
				hud.call("update_player_health", cur, mx)
		)
	if hud.has_method("update_player_health"):
		hud.call("update_player_health", float(player.get("health")), float(player.get("max_health")))
	if hud.has_method("update_bag_count"):
		hud.call("update_bag_count", _shop_ui.get_bag_count())
	if hud.has_signal("context_action_requested"):
		hud.connect("context_action_requested", _on_context_action)
	if hud.has_signal("bag_requested"):
		hud.connect("bag_requested", _open_bag)
	if _round != null:
		_round.money_changed.connect(func(_amt: int) -> void: _save_inventory())

	_open_main_menu(false)


func _update_menu_camera(delta: float) -> void:
	if _menu_cam == null:
		return
	_menu_angle += delta * 0.085
	var center: Vector3 = Vector3(-16.0, 6.5, -18.0)
	var radius: float = 74.0
	var cam_pos: Vector3 = Vector3(
		center.x + cos(_menu_angle) * radius,
		24.0 + sin(_menu_angle * 0.7) * 3.5,
		center.z + sin(_menu_angle) * radius
	)
	_menu_cam.global_position = cam_pos
	_menu_cam.look_at(center, Vector3.UP)


func _open_main_menu(animated: bool = true) -> void:
	_menu_active = true
	if _round != null:
		_round.set_paused(true)
	if _weapons != null:
		_weapons.set_paused(true)
	player.call("set_controls_enabled", false)
	if _active_vehicle != null and is_instance_valid(_active_vehicle) and _active_vehicle.has_method("set_paused"):
		_active_vehicle.call("set_paused", true)
	if hud.has_method("set_menu_mode"):
		hud.call("set_menu_mode", true)
	if _cam_rig != null:
		_cam_rig.call("set_camera_active", false)
	if _active_vehicle != null and is_instance_valid(_active_vehicle) and _active_vehicle.has_method("_apply_camera_active"):
		_active_vehicle.call("_apply_camera_active", false)
	if overview_cam != null:
		overview_cam.current = false
	if _menu_cam != null:
		_menu_cam.current = true
	if _menu_ui != null:
		_menu_ui.show_main_menu(_game_started)
		if not animated:
			_menu_ui.modulate.a = 1.0


func _close_main_menu(animated: bool = true) -> void:
	_menu_active = false
	if _menu_ui != null:
		_menu_ui.hide_all(animated)
	if _menu_cam != null:
		_menu_cam.current = false
	if _round != null:
		_round.set_paused(false)
	if _weapons != null:
		_weapons.set_paused(false)
	if hud.has_method("set_menu_mode"):
		hud.call("set_menu_mode", false)
	if _active_vehicle != null and is_instance_valid(_active_vehicle):
		if _active_vehicle.has_method("set_paused"):
			_active_vehicle.call("set_paused", false)
		if _active_vehicle.has_method("_apply_camera_active"):
			_active_vehicle.call("_apply_camera_active", true)
	else:
		player.call("set_controls_enabled", true)
		if _cam_rig != null:
			_cam_rig.call("set_camera_active", true)


func _on_menu_continue() -> void:
	_game_started = true
	_close_main_menu(true)


func _on_menu_free_roam() -> void:
	_game_started = true
	if _round != null:
		_round.enter_free_roam()
	_close_main_menu(true)


func _on_menu_map() -> void:
	_game_started = true
	_close_main_menu(true)
	if hud.has_method("set_map_open"):
		hud.call("set_map_open", true)


func _on_settings_changed(s: GameSettings) -> void:
	if _gfx != null:
		var need_apply: bool = (_gfx.current_quality != s.graphics_quality) or (_gfx.current_atmosphere != s.atmosphere)
		_gfx.set_motion_blur_enabled(s.motion_blur)
		if _gfx.current_quality != s.graphics_quality:
			_gfx.current_quality = s.graphics_quality
		if _gfx.current_atmosphere != s.atmosphere:
			_gfx.current_atmosphere = s.atmosphere
		if need_apply:
			_gfx.apply_all()
	if hud.has_method("apply_settings"):
		hud.call("apply_settings", s)
	if _active_vehicle != null and is_instance_valid(_active_vehicle) and _active_vehicle.has_method("set_camera_mode"):
		_active_vehicle.call("set_camera_mode", s.preferred_cam_1p)


func get_graphics_manager() -> GraphicsManager:
	return _gfx


func get_weapon_system() -> WeaponSystem:
	return _weapons


func get_round_manager() -> RoundManager:
	return _round


func get_main_menu_ui() -> MainMenuUI:
	return _menu_ui


func get_settings() -> GameSettings:
	return _settings


func get_interior_manager() -> InteriorManager:
	return _interiors


func get_shop_ui() -> ShopUI:
	return _shop_ui


func _save_inventory() -> void:
	if _round == null or _shop_ui == null:
		return
	var w_ids: Array[String] = _weapons.get_unlocked_ids() if _weapons != null else []
	InventorySave.save_state(_round.money, _shop_ui.get_bag(), w_ids, float(player.get("health")))


func _repair_all_vehicles() -> void:
	for v: CharacterBody3D in _vehicles:
		if v != null and is_instance_valid(v):
			if v.has_method("repair"):
				v.call("repair")


func _open_bag() -> void:
	if _menu_active or _shop_ui == null or bool(hud.call("is_map_open")):
		return
	_shop_ui.open_bag()
	player.call("set_controls_enabled", false)
	if _weapons != null:
		_weapons.set_paused(true)
	if _active_vehicle != null and is_instance_valid(_active_vehicle) and _active_vehicle.has_method("set_paused"):
		_active_vehicle.call("set_paused", true)
	if hud.has_method("set_shop_open"):
		hud.call("set_shop_open", true)


func _open_shop(kind: String, shop_title: String = "") -> void:
	if _shop_ui == null:
		return
	_shop_ui.open_shop(kind, shop_title)
	player.call("set_controls_enabled", false)
	if _weapons != null:
		_weapons.set_paused(true)
	if hud.has_method("set_shop_open"):
		hud.call("set_shop_open", true)


func _on_shop_closed() -> void:
	if hud.has_method("set_shop_open"):
		hud.call("set_shop_open", false)
	if _menu_active or bool(hud.call("is_map_open")):
		return
	if _active_vehicle != null and is_instance_valid(_active_vehicle):
		if _active_vehicle.has_method("set_paused"):
			_active_vehicle.call("set_paused", false)
	else:
		player.call("set_controls_enabled", true)
		if _weapons != null:
			_weapons.set_paused(false)


func _on_context_action() -> void:
	if _menu_active or _active_vehicle != null:
		return
	if _shop_ui != null and _shop_ui.is_open():
		return
	if _interiors != null and _interiors.is_inside():
		if _context_mode == "exit_interior":
			_interiors.exit_interior(player, _cam_rig)
		elif _context_mode == "open_shop":
			var act: Dictionary = _interiors.get_active_spot()
			_open_shop(str(act.get("kind", "food_shop")), str(act.get("name", "")))
		return
	if _context_mode == "enter_spot" and not _nearby_spot.is_empty() and _interiors != null:
		_interiors.enter_spot(_nearby_spot, player, _cam_rig)


func _context_label_for(kind: String) -> String:
	match kind:
		"gun_shop": return "ENTER GUN SHOP"
		"food_shop": return "ENTER FOOD SHOP"
		"general_shop": return "ENTER STORE"
		_: return "ENTER HOUSE"


func _counter_label_for(kind: String) -> String:
	match kind:
		"gun_shop": return "BUY WEAPONS & AMMO"
		"food_shop": return "BUY & EAT FOOD"
		"general_shop": return "BROWSE STORE"
		_: return "OPEN SHOP"


func restart_round() -> void:
	_game_started = true
	if _menu_active:
		_close_main_menu(false)
	if _interiors != null and _interiors.is_inside():
		_interiors.exit_interior(player, _cam_rig)
	if _shop_ui != null and _shop_ui.is_open():
		_shop_ui.close()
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


func _process(delta: float) -> void:
	if _menu_active:
		_update_menu_camera(delta)
		return

	_radar_accum += delta
	if _radar_accum >= 0.14 and hud.has_method("update_radar_overlay"):
		_radar_accum = 0.0
		var has_tgt: bool = _round != null and _round.mode == RoundManager.Mode.ACTIVE
		var tgt_pos: Vector3 = _round.get_active_target_pos() if has_tgt else Vector3.ZERO
		var tr_pts: Array[Vector3] = []
		if traffic_manager != null and traffic_manager.has_method("get_agent_states"):
			for ag: Dictionary in (traffic_manager.call("get_agent_states") as Array):
				tr_pts.append(ag["pos"] as Vector3)
		hud.call("update_radar_overlay", has_tgt, tgt_pos, tr_pts)

	if _active_vehicle != null or bool(hud.call("is_map_open")) or (_shop_ui != null and _shop_ui.is_open()):
		_nearby_traffic_node = null
		_nearby_traffic_info = {}
		_nearby_spot = {}
		_context_mode = ""
		hud.call("set_nearby_vehicle", null)
		if hud.has_method("set_context_action"):
			hud.call("set_context_action", false)
		return

	# Check interior exit/counter prompts when inside any house or shop
	if _interiors != null and _interiors.is_inside():
		_nearby_traffic_node = null
		_nearby_traffic_info = {}
		_nearby_spot = {}
		hud.call("set_nearby_vehicle", null)
		if _interiors.is_near_exit(player.global_position):
			_context_mode = "exit_interior"
			if hud.has_method("set_context_action"):
				hud.call("set_context_action", true, "EXIT DOOR")
		elif _interiors.is_near_counter(player.global_position):
			_context_mode = "open_shop"
			var ak: String = str(_interiors.get_active_spot().get("kind", "food_shop"))
			if hud.has_method("set_context_action"):
				hud.call("set_context_action", true, _counter_label_for(ak))
		else:
			_context_mode = ""
			if hud.has_method("set_context_action"):
				hud.call("set_context_action", false)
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

	# Check proximity to ALL ~200+ enterable houses, shops, and civic landmarks
	var ppos: Vector3 = player.global_position
	var closest_spot: Dictionary = {}
	var closest_d: float = 5.4
	for sp: Dictionary in _enterable_spots:
		var dp: Vector3 = sp["door_pos"] as Vector3
		var d2: float = Vector2(ppos.x - dp.x, ppos.z - dp.z).length()
		if d2 < closest_d:
			closest_d = d2
			closest_spot = sp
	_nearby_spot = closest_spot
	if not closest_spot.is_empty():
		_context_mode = "enter_spot"
		if hud.has_method("set_context_action"):
			hud.call("set_context_action", true, _context_label_for(str(closest_spot.get("kind", "house"))))
	else:
		_context_mode = ""
		if hud.has_method("set_context_action"):
			hud.call("set_context_action", false)


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var ke: InputEventKey = event as InputEventKey
		if not ke.pressed or ke.echo:
			return
		if ke.keycode == KEY_B:
			if _shop_ui != null and _shop_ui.is_open():
				_shop_ui.close()
			else:
				_open_bag()
			return
		if ke.keycode == KEY_ESCAPE and _shop_ui != null and _shop_ui.is_open():
			_shop_ui.close()
			return
		if ke.is_action_pressed("camera_toggle") and _active_vehicle != null and is_instance_valid(_active_vehicle):
			if _active_vehicle.has_method("toggle_camera_mode"):
				_active_vehicle.call("toggle_camera_mode")
		elif ke.is_action_pressed("interact") or ke.keycode == KEY_E:
			if _shop_ui != null and _shop_ui.is_open():
				_shop_ui.close()
			elif _active_vehicle != null:
				_on_exit_vehicle()
			elif _context_mode != "":
				_on_context_action()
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
	if _menu_active:
		_close_main_menu(false)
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
	if veh.has_method("set_paused"):
		veh.call("set_paused", false)
	veh.call("enter_vehicle")
	if _settings != null and _settings.preferred_cam_1p and veh.has_method("set_camera_mode"):
		veh.call("set_camera_mode", true)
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
	if _interiors != null and _interiors.is_inside():
		_interiors.exit_interior(player, _cam_rig)
	if _shop_ui != null and _shop_ui.is_open():
		_shop_ui.close()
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
