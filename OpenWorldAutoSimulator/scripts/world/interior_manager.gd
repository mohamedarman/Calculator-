class_name InteriorManager
extends Node3D
## Zero-lag reusable furnished 3D interiors at Vector3(0, -80, 0).
## Only ONE cell is visible at a time; entering pauses planar pond reflections and
## disables exterior sun shadows for silky-smooth FPS on Android & WebGL2.

const BASE_POS: Vector3 = Vector3(0.0, -80.0, 0.0)
const ROOM_W: float = 11.6
const ROOM_D: float = 10.6
const ROOM_H: float = 4.2

var _rooms: Dictionary = {}
var _active_spot: Dictionary = {}
var _inside: bool = false
var _gfx: GraphicsManager = null
var _sun: DirectionalLight3D = null
var _saved_sun_shadows: bool = true
var _fans: Array[Node3D] = []
var _exit_pos_local: Vector3 = Vector3(0.0, 0.0, 4.15)
var _counter_pos_local: Vector3 = Vector3(0.0, 0.0, -1.6)


func setup(gfx: GraphicsManager, sun: DirectionalLight3D) -> void:
	_gfx = gfx
	_sun = sun
	position = BASE_POS
	visible = false
	_build_room_house()
	_build_room_food_shop()
	_build_room_general_shop()
	_build_room_gun_shop()
	for k: String in _rooms.keys():
		(_rooms[k] as Node3D).visible = false


func is_inside() -> bool:
	return _inside


func get_active_spot() -> Dictionary:
	return _active_spot


func get_interior_spawn_world() -> Vector3:
	return BASE_POS + Vector3(0.0, 0.14, 1.25)


func is_near_exit(world_pos: Vector3) -> bool:
	if not _inside:
		return false
	return world_pos.distance_to(BASE_POS + _exit_pos_local) <= 2.15


func is_near_counter(world_pos: Vector3) -> bool:
	if not _inside:
		return false
	var kind: String = str(_active_spot.get("kind", "house"))
	if kind == "house":
		return false
	return world_pos.distance_to(BASE_POS + _counter_pos_local) <= 3.35


func enter_spot(spot: Dictionary, player: CharacterBody3D, cam_rig: Node3D) -> void:
	if spot.is_empty():
		return
	var kind: String = str(spot.get("kind", "house"))
	if not _rooms.has(kind):
		kind = "house"
	_active_spot = spot.duplicate()
	_active_spot["kind"] = kind
	_inside = true
	visible = true
	for k: String in _rooms.keys():
		(_rooms[k] as Node3D).visible = (k == kind)

	# Huge FPS win & crystal-clear lighting: disable exterior fog, pond reflections & sun shadows indoors
	if _gfx != null:
		if _gfx.has_method("set_interior_mode"):
			_gfx.call("set_interior_mode", true)
		else:
			_gfx.set_planar_paused(true)
	if _sun != null:
		_saved_sun_shadows = _sun.shadow_enabled
		_sun.shadow_enabled = false

	# Place player safely facing the furnished room interior
	var sp: Vector3 = get_interior_spawn_world()
	player.global_position = sp
	player.velocity = Vector3.ZERO
	var yaw_rad: float = 0.0 # Facing -Z into the room
	if cam_rig != null:
		if cam_rig.has_method("snap_yaw"):
			cam_rig.call("snap_yaw", yaw_rad)
		else:
			cam_rig.rotation.y = yaw_rad
	var vis: Node3D = player.get_node_or_null("Visual") as Node3D
	if vis != null:
		vis.rotation.y = yaw_rad
	ProceduralAudio.play_one_shot(self, "door", -4.0, 1.0)


func exit_interior(player: CharacterBody3D, cam_rig: Node3D) -> Dictionary:
	var prev: Dictionary = _active_spot.duplicate()
	_inside = false
	visible = false
	for k: String in _rooms.keys():
		(_rooms[k] as Node3D).visible = false
	_active_spot = {}

	if _gfx != null:
		if _gfx.has_method("set_interior_mode"):
			_gfx.call("set_interior_mode", false)
		else:
			_gfx.set_planar_paused(false)
	if _sun != null:
		_sun.shadow_enabled = _saved_sun_shadows

	if not prev.is_empty():
		var epos: Vector3 = prev.get("exit_pos", MarudhamMapData.SPAWN_POS) as Vector3
		var eyaw: float = deg_to_rad(float(prev.get("exit_yaw", 0.0)))
		player.global_position = epos
		player.velocity = Vector3.ZERO
		if cam_rig != null:
			if cam_rig.has_method("snap_yaw"):
				cam_rig.call("snap_yaw", eyaw)
			else:
				cam_rig.rotation.y = eyaw
		var vis: Node3D = player.get_node_or_null("Visual") as Node3D
		if vis != null:
			vis.rotation.y = eyaw
	ProceduralAudio.play_one_shot(self, "door", -4.0, 0.88)
	return prev


func _process(delta: float) -> void:
	if not _inside:
		return
	for fan: Node3D in _fans:
		if fan != null and is_instance_valid(fan):
			fan.rotation.y += delta * 5.2


func _mat(col: Color, rough: float = 0.8, metal: float = 0.0, emit: float = 0.0) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	if emit > 0.0:
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = emit
	return m


func _add_box(parent: Node3D, size: Vector3, pos: Vector3, m: Material, collide: bool = true, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var bm: BoxMesh = BoxMesh.new()
	bm.size = size
	bm.material = m
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = bm
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	if collide:
		var sb: StaticBody3D = StaticBody3D.new()
		sb.collision_layer = 1
		sb.collision_mask = 0
		sb.position = pos
		sb.rotation_degrees = rot_deg
		var cs: CollisionShape3D = CollisionShape3D.new()
		var bs: BoxShape3D = BoxShape3D.new()
		bs.size = size
		cs.shape = bs
		sb.add_child(cs)
		parent.add_child(sb)
	return mi


func _add_shell(room: Node3D, floor_col: Color, wall_col: Color, trim_col: Color, light_col: Color, title_txt: String) -> void:
	var m_floor: StandardMaterial3D = _mat(floor_col, 0.45, 0.05)
	var m_wall: StandardMaterial3D = _mat(wall_col, 0.88)
	var m_trim: StandardMaterial3D = _mat(trim_col, 0.72)
	var m_ceil: StandardMaterial3D = _mat(Color(0.95, 0.94, 0.90, 1.0), 0.92)
	var m_door: StandardMaterial3D = _mat(Color(0.32, 0.18, 0.10, 1.0), 0.65)
	var m_exit_mat: StandardMaterial3D = _mat(Color(0.96, 0.76, 0.24, 1.0), 0.65, 0.0, 0.55)
	var m_win: StandardMaterial3D = _mat(Color(0.84, 0.94, 1.0, 1.0), 0.18, 0.0, 0.85)

	# Floor & Ceiling
	_add_box(room, Vector3(ROOM_W, 0.4, ROOM_D), Vector3(0.0, -0.2, 0.0), m_floor, true)
	_add_box(room, Vector3(ROOM_W, 0.3, ROOM_D), Vector3(0.0, ROOM_H + 0.15, 0.0), m_ceil, true)

	# 4 Solid Walls
	_add_box(room, Vector3(ROOM_W, ROOM_H, 0.35), Vector3(0.0, ROOM_H * 0.5, -ROOM_D * 0.5), m_wall, true) # North (back)
	_add_box(room, Vector3(ROOM_W, ROOM_H, 0.35), Vector3(0.0, ROOM_H * 0.5, ROOM_D * 0.5), m_wall, true)  # South (exit)
	_add_box(room, Vector3(0.35, ROOM_H, ROOM_D), Vector3(-ROOM_W * 0.5, ROOM_H * 0.5, 0.0), m_wall, true) # West
	_add_box(room, Vector3(0.35, ROOM_H, ROOM_D), Vector3(ROOM_W * 0.5, ROOM_H * 0.5, 0.0), m_wall, true)  # East

	# Skirting trim
	_add_box(room, Vector3(ROOM_W - 0.3, 0.22, 0.42), Vector3(0.0, 0.11, -ROOM_D * 0.5 + 0.05), m_trim, false)
	_add_box(room, Vector3(0.42, 0.22, ROOM_D - 0.3), Vector3(-ROOM_W * 0.5 + 0.05, 0.11, 0.0), m_trim, false)
	_add_box(room, Vector3(0.42, 0.22, ROOM_D - 0.3), Vector3(ROOM_W * 0.5 - 0.05, 0.11, 0.0), m_trim, false)

	# Sunlit frosted side windows
	for wx: float in [-ROOM_W * 0.5 + 0.20, ROOM_W * 0.5 - 0.20]:
		_add_box(room, Vector3(0.08, 1.45, 2.6), Vector3(wx, 2.25, -0.8), m_win, false)

	# Exit door on south wall (+Z) + glowing EXIT mat
	_add_box(room, Vector3(1.55, 2.35, 0.14), Vector3(0.0, 1.18, ROOM_D * 0.5 - 0.22), m_door, false)
	_add_box(room, Vector3(1.85, 0.04, 1.1), Vector3(0.0, 0.02, 4.15), m_exit_mat, false)
	var exit_lbl: Label3D = Label3D.new()
	exit_lbl.text = "EXIT DOOR"
	exit_lbl.font_size = 42
	exit_lbl.pixel_size = 0.007
	exit_lbl.modulate = Color(1.0, 0.88, 0.36, 1.0)
	exit_lbl.position = Vector3(0.0, 2.65, ROOM_D * 0.5 - 0.32)
	exit_lbl.rotation_degrees.y = 180.0
	room.add_child(exit_lbl)

	# Header title on back wall (-Z)
	if title_txt != "":
		var tl: Label3D = Label3D.new()
		tl.text = title_txt
		tl.font_size = 52
		tl.pixel_size = 0.0085
		tl.modulate = Color(1.0, 0.92, 0.56, 1.0)
		tl.outline_modulate = Color(0.05, 0.05, 0.08, 1.0)
		tl.outline_size = 8
		tl.position = Vector3(0.0, 3.35, -ROOM_D * 0.5 + 0.28)
		room.add_child(tl)

	# Single soft warm interior OmniLight (super cheap, crisp indoor shading!)
	var ol: OmniLight3D = OmniLight3D.new()
	ol.position = Vector3(0.0, 3.45, -0.3)
	ol.light_color = light_col
	ol.light_energy = 2.6
	ol.omni_range = 16.0
	ol.shadow_enabled = false
	room.add_child(ol)

	# Secondary glowing ceiling fixture panel
	_add_box(room, Vector3(2.2, 0.08, 0.55), Vector3(0.0, ROOM_H - 0.06, -0.4), _mat(light_col, 0.2, 0.0, 1.8), false)


func _add_ceiling_fan(room: Node3D, pos: Vector3) -> void:
	var holder: Node3D = Node3D.new()
	holder.position = pos
	room.add_child(holder)
	var m_met: StandardMaterial3D = _mat(Color(0.24, 0.22, 0.20, 1.0), 0.35, 0.7)
	_add_box(holder, Vector3(0.08, 0.45, 0.08), Vector3(0.0, 0.22, 0.0), m_met, false)
	var hub: Node3D = Node3D.new()
	holder.add_child(hub)
	_add_box(hub, Vector3(0.32, 0.14, 0.32), Vector3.ZERO, m_met, false)
	for i: int in range(3):
		var blade: MeshInstance3D = _add_box(hub, Vector3(1.15, 0.04, 0.18), Vector3.ZERO, m_met, false)
		var ang: float = float(i) * TAU / 3.0
		blade.position = Vector3(cos(ang) * 0.65, 0.0, sin(ang) * 0.65)
		blade.rotation.y = -ang
	_fans.append(hub)


func _add_shopkeeper_npc(room: Node3D, pos: Vector3, shirt_col: Color) -> void:
	var npc: Node3D = Node3D.new()
	npc.position = pos
	room.add_child(npc)
	var m_skin: StandardMaterial3D = _mat(Color(0.74, 0.50, 0.34, 1.0), 0.75)
	var m_shirt: StandardMaterial3D = _mat(shirt_col, 0.8)
	var m_pant: StandardMaterial3D = _mat(Color(0.18, 0.20, 0.26, 1.0), 0.85)
	var m_hair: StandardMaterial3D = _mat(Color(0.09, 0.08, 0.08, 1.0), 0.9)
	_add_box(npc, Vector3(0.46, 0.62, 0.28), Vector3(0.0, 1.08, 0.0), m_shirt, false)
	_add_box(npc, Vector3(0.42, 0.72, 0.24), Vector3(0.0, 0.42, 0.0), m_pant, false)
	_add_box(npc, Vector3(0.16, 0.52, 0.16), Vector3(-0.32, 1.06, 0.0), m_shirt, false)
	_add_box(npc, Vector3(0.16, 0.52, 0.16), Vector3(0.32, 1.06, 0.0), m_shirt, false)
	var head: MeshInstance3D = MeshInstance3D.new()
	var sm: SphereMesh = SphereMesh.new()
	sm.radius = 0.17; sm.height = 0.36; sm.radial_segments = 14; sm.rings = 10
	sm.material = m_skin
	head.mesh = sm; head.position = Vector3(0.0, 1.58, 0.0)
	npc.add_child(head)
	_add_box(npc, Vector3(0.34, 0.12, 0.34), Vector3(0.0, 1.72, -0.02), m_hair, false)


func _build_room_house() -> void:
	var r: Node3D = Node3D.new()
	r.name = "InteriorHouse"
	add_child(r)
	_rooms["house"] = r
	_add_shell(r, Color(0.68, 0.38, 0.24, 1.0), Color(0.95, 0.90, 0.78, 1.0), Color(0.38, 0.22, 0.12, 1.0), Color(1.0, 0.92, 0.76, 1.0), "HOME SWEET HOME")
	_add_ceiling_fan(r, Vector3(0.0, ROOM_H - 0.45, -0.5))

	var m_wood: StandardMaterial3D = _mat(Color(0.34, 0.19, 0.10, 1.0), 0.7)
	var m_sofa: StandardMaterial3D = _mat(Color(0.18, 0.40, 0.46, 1.0), 0.85)
	var m_rug: StandardMaterial3D = _mat(Color(0.76, 0.26, 0.22, 1.0), 0.95)
	var m_tv: StandardMaterial3D = _mat(Color(0.08, 0.09, 0.12, 1.0), 0.25, 0.6)
	var m_screen: StandardMaterial3D = _mat(Color(0.24, 0.56, 0.84, 1.0), 0.2, 0.0, 0.8)
	var m_bed: StandardMaterial3D = _mat(Color(0.92, 0.88, 0.76, 1.0), 0.88)
	var m_steel: StandardMaterial3D = _mat(Color(0.74, 0.78, 0.82, 1.0), 0.28, 0.85)

	# Woven floor rug + living room sofa + coffee table + wall TV
	_add_box(r, Vector3(4.2, 0.03, 2.8), Vector3(-2.1, 0.015, 0.2), m_rug, false)
	_add_box(r, Vector3(2.8, 0.48, 0.95), Vector3(-2.2, 0.24, -1.6), m_sofa, true)
	_add_box(r, Vector3(2.8, 0.62, 0.26), Vector3(-2.2, 0.66, -1.96), m_sofa, true)
	_add_box(r, Vector3(1.5, 0.42, 0.82), Vector3(-2.2, 0.21, -0.35), m_wood, true)
	_add_box(r, Vector3(1.9, 1.10, 0.10), Vector3(-2.2, 1.85, -ROOM_D * 0.5 + 0.26), m_tv, false)
	_add_box(r, Vector3(1.74, 0.94, 0.04), Vector3(-2.2, 1.85, -ROOM_D * 0.5 + 0.32), m_screen, false)

	# Bedroom wooden cot & pillow (right corner)
	_add_box(r, Vector3(2.2, 0.52, 2.6), Vector3(3.6, 0.26, -2.6), m_wood, true)
	_add_box(r, Vector3(2.0, 0.18, 2.4), Vector3(3.6, 0.60, -2.6), m_bed, false)
	_add_box(r, Vector3(1.5, 0.14, 0.48), Vector3(3.6, 0.74, -3.45), _mat(Color(0.95, 0.74, 0.26, 1.0), 0.9), false)

	# Kitchen counter & steel stove (right front wall)
	_add_box(r, Vector3(1.1, 0.92, 3.2), Vector3(4.8, 0.46, 1.4), _mat(Color(0.24, 0.26, 0.28, 1.0), 0.4), true)
	_add_box(r, Vector3(0.6, 0.14, 0.85), Vector3(4.75, 0.99, 1.0), m_steel, false)

	# Framed wall painting
	_add_box(r, Vector3(1.3, 0.95, 0.08), Vector3(2.6, 2.15, -ROOM_D * 0.5 + 0.24), _mat(Color(0.86, 0.62, 0.22, 1.0), 0.4), false)
	_add_box(r, Vector3(1.1, 0.75, 0.05), Vector3(2.6, 2.15, -ROOM_D * 0.5 + 0.29), _mat(Color(0.18, 0.52, 0.34, 1.0), 0.8), false)


func _build_room_food_shop() -> void:
	var r: Node3D = Node3D.new()
	r.name = "InteriorFoodShop"
	add_child(r)
	_rooms["food_shop"] = r
	_add_shell(r, Color(0.84, 0.78, 0.68, 1.0), Color(0.98, 0.88, 0.68, 1.0), Color(0.66, 0.28, 0.10, 1.0), Color(1.0, 0.90, 0.68, 1.0), "ANNAPOORNA MESS & CHAI")
	_add_ceiling_fan(r, Vector3(0.0, ROOM_H - 0.45, -0.2))

	var m_wood: StandardMaterial3D = _mat(Color(0.38, 0.22, 0.11, 1.0), 0.65)
	var m_counter: StandardMaterial3D = _mat(Color(0.88, 0.84, 0.76, 1.0), 0.35, 0.15)
	var m_brass: StandardMaterial3D = _mat(Color(0.92, 0.72, 0.20, 1.0), 0.25, 0.88)

	# Long serving counter + brass tea samovar + steel plate stack
	_add_box(r, Vector3(5.8, 1.06, 1.05), Vector3(0.0, 0.53, -2.55), m_counter, true)
	_add_box(r, Vector3(6.0, 0.08, 1.2), Vector3(0.0, 1.10, -2.55), m_wood, false)
	var samovar: MeshInstance3D = MeshInstance3D.new()
	var cm: CylinderMesh = CylinderMesh.new()
	cm.top_radius = 0.22; cm.bottom_radius = 0.26; cm.height = 0.64; cm.material = m_brass
	samovar.mesh = cm; samovar.position = Vector3(-1.8, 1.44, -2.55)
	r.add_child(samovar)

	# Two dining tables with benches
	for tx: float in [-3.1, 3.1]:
		_add_box(r, Vector3(2.2, 0.08, 1.1), Vector3(tx, 0.76, 0.8), m_wood, true)
		_add_box(r, Vector3(0.14, 0.76, 0.14), Vector3(tx - 0.85, 0.38, 0.45), m_wood, false)
		_add_box(r, Vector3(0.14, 0.76, 0.14), Vector3(tx + 0.85, 0.38, 0.45), m_wood, false)
		_add_box(r, Vector3(2.0, 0.08, 0.38), Vector3(tx, 0.46, 1.65), m_wood, true)

	_add_shopkeeper_npc(r, Vector3(0.0, 0.0, -3.55), Color(0.92, 0.46, 0.12, 1.0))

	var hint: Label3D = Label3D.new()
	hint.text = "PRESS [F] / BUY FOOD"
	hint.font_size = 34; hint.pixel_size = 0.007
	hint.modulate = Color(0.46, 0.96, 0.62, 1.0)
	hint.position = Vector3(0.0, 2.38, -2.55)
	r.add_child(hint)


func _build_room_general_shop() -> void:
	var r: Node3D = Node3D.new()
	r.name = "InteriorGeneralShop"
	add_child(r)
	_rooms["general_shop"] = r
	_add_shell(r, Color(0.76, 0.80, 0.84, 1.0), Color(0.92, 0.95, 0.98, 1.0), Color(0.12, 0.40, 0.68, 1.0), Color(0.92, 0.96, 1.0, 1.0), "KAVERI MART")
	_add_ceiling_fan(r, Vector3(0.0, ROOM_H - 0.45, 0.0))

	var m_shelf: StandardMaterial3D = _mat(Color(0.24, 0.30, 0.38, 1.0), 0.5, 0.3)
	var m_counter: StandardMaterial3D = _mat(Color(0.14, 0.44, 0.72, 1.0), 0.38, 0.2)
	_add_box(r, Vector3(5.2, 1.04, 1.0), Vector3(0.0, 0.52, -2.55), m_counter, true)

	# Stocked product shelves on left & right walls
	var box_cols: Array[Color] = [
		Color(0.92, 0.28, 0.24, 1.0), Color(0.22, 0.76, 0.42, 1.0),
		Color(0.98, 0.78, 0.20, 1.0), Color(0.24, 0.68, 0.96, 1.0),
	]
	for sx: float in [-4.95, 4.95]:
		_add_box(r, Vector3(0.65, 2.35, 5.2), Vector3(sx, 1.18, -0.5), m_shelf, true)
		var inward: float = 0.22 if sx < 0.0 else -0.22
		for row: int in range(3):
			for col_i: int in range(5):
				var bc: Color = box_cols[(row + col_i) % box_cols.size()]
				_add_box(r, Vector3(0.32, 0.38, 0.64), Vector3(sx + inward, 0.62 + float(row) * 0.68, -2.3 + float(col_i) * 1.1), _mat(bc, 0.5), false)

	_add_shopkeeper_npc(r, Vector3(0.0, 0.0, -3.55), Color(0.16, 0.54, 0.86, 1.0))

	var hint: Label3D = Label3D.new()
	hint.text = "PRESS [F] / BROWSE STORE"
	hint.font_size = 34; hint.pixel_size = 0.007
	hint.modulate = Color(0.46, 0.94, 1.0, 1.0)
	hint.position = Vector3(0.0, 2.38, -2.55)
	r.add_child(hint)


func _build_room_gun_shop() -> void:
	var r: Node3D = Node3D.new()
	r.name = "InteriorGunShop"
	add_child(r)
	_rooms["gun_shop"] = r
	_add_shell(r, Color(0.16, 0.17, 0.20, 1.0), Color(0.24, 0.25, 0.29, 1.0), Color(0.86, 0.20, 0.18, 1.0), Color(1.0, 0.90, 0.78, 1.0), "MARUDHAM ARMORY")

	var m_case: StandardMaterial3D = _mat(Color(0.12, 0.13, 0.16, 1.0), 0.3, 0.7)
	var m_glass: StandardMaterial3D = _mat(Color(0.45, 0.82, 0.96, 1.0), 0.12, 0.1, 0.35)
	var m_crate: StandardMaterial3D = _mat(Color(0.28, 0.34, 0.22, 1.0), 0.85)
	var m_strip: StandardMaterial3D = _mat(Color(0.98, 0.74, 0.22, 1.0), 0.3, 0.0, 1.8)

	# Glowing tactical counter
	_add_box(r, Vector3(6.2, 0.96, 1.08), Vector3(0.0, 0.48, -2.55), m_case, true)
	_add_box(r, Vector3(6.0, 0.22, 0.96), Vector3(0.0, 1.07, -2.55), m_glass, false)
	_add_box(r, Vector3(6.2, 0.05, 0.08), Vector3(0.0, 1.18, -2.02), m_strip, false)

	# Rear weapon display rack showing glowing 3D weapon silhouettes!
	var rack_x: Array[float] = [-3.2, -1.1, 1.1, 3.2]
	var rack_cols: Array[Color] = [
		Color(0.28, 0.88, 1.0, 1.0),  # Dart Pistol
		Color(1.0, 0.46, 0.20, 1.0),  # Arc Repeater
		Color(0.98, 0.78, 0.24, 1.0), # Sonic Shotgun
		Color(0.76, 0.36, 1.0, 1.0),  # Plasma Carbine
	]
	var rack_lens: Array[float] = [0.65, 1.15, 1.25, 1.38]
	for i: int in range(rack_x.size()):
		_add_box(r, Vector3(1.75, 0.90, 0.12), Vector3(rack_x[i], 2.05, -ROOM_D * 0.5 + 0.28), _mat(Color(0.10, 0.11, 0.14, 1.0), 0.5), false)
		_add_box(r, Vector3(rack_lens[i], 0.22, 0.16), Vector3(rack_x[i], 2.05, -ROOM_D * 0.5 + 0.40), _mat(rack_cols[i], 0.25, 0.5, 1.6), false)

	# Stacked ammo crates
	_add_box(r, Vector3(1.2, 0.65, 0.9), Vector3(-4.2, 0.325, -0.4), m_crate, true)
	_add_box(r, Vector3(1.2, 0.65, 0.9), Vector3(-4.2, 0.975, -0.4), m_crate, true)
	_add_box(r, Vector3(1.2, 0.65, 0.9), Vector3(4.2, 0.325, -0.4), m_crate, true)

	_add_shopkeeper_npc(r, Vector3(0.0, 0.0, -3.55), Color(0.24, 0.28, 0.22, 1.0))

	var hint: Label3D = Label3D.new()
	hint.text = "PRESS [F] / BUY WEAPONS & AMMO"
	hint.font_size = 34; hint.pixel_size = 0.007
	hint.modulate = Color(1.0, 0.82, 0.32, 1.0)
	hint.position = Vector3(0.0, 2.38, -2.55)
	r.add_child(hint)
