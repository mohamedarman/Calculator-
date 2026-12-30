class_name WeaponSystem
extends Node
## Complete fictional combat & weapon controller attached to Player.
## Supports:
## - 3 weapons: Pulse Wrench (melee), Dart Pistol (semi), Arc Repeater (auto, pickup unlock)
## - PC controls: LMB Fire, RMB Aim, R Reload, 1/2/3 Select, Mouse Wheel / Q Cycle
## - Mobile API: set_touch_fire(), set_aim_active(), request_reload(), select_slot(), cycle_weapon()
## - Temple safe zone enforcement (weapons holstered & blocked inside MarudhamMapData.TEMPLE_RECT)
## - 3D muzzle flash, tracer bolt, impact spark particles, hit marker, procedural SFX

signal weapon_changed(state: Dictionary)
signal hit_confirmed(is_target_down: bool, label: String)
signal notice(text: String)

var _player: CharacterBody3D = null
var _cam_rig: Node3D = null
var _spring_arm: SpringArm3D = null
var _camera: Camera3D = null
var _hand_mount: Node3D = null
var _weapon_meshes: Dictionary = {}

var _unlocked: Array[bool] = [true, true, false, false, false]
var _mag: Array[int] = [0, 12, 28, 8, 24]
var _reserve: Array[int] = [0, 60, 112, 32, 96]
var _active_slot: int = 1 # Start ready with Dart Pistol (slot 2) or player can press 1..5!

var _controls_enabled: bool = true
var _paused: bool = false
var _aiming: bool = false
var _touch_fire_held: bool = false
var _touch_aim_toggle: bool = false
var _mouse_fire_held: bool = false
var _mouse_aim_held: bool = false
var _fire_cd: float = 0.0
var _reload_timer: float = 0.0
var _swing_timer: float = 0.0
var _recoil_kick: float = 0.0
var _in_temple_zone: bool = false
var _base_fov: float = 62.0
var _base_arm_x: float = 0.0
var _base_arm_len: float = 3.55
var _last_blocked_toast: float = -10.0


func setup(player_node: CharacterBody3D) -> void:
	_player = player_node
	_cam_rig = _player.get_node_or_null("CameraRig") as Node3D
	if _cam_rig != null:
		_spring_arm = _cam_rig.get_node_or_null("SpringArm3D") as SpringArm3D
		if _spring_arm != null:
			_camera = _spring_arm.get_node_or_null("Camera3D") as Camera3D
			_base_arm_x = _spring_arm.position.x
			_base_arm_len = _spring_arm.spring_length
			if _camera != null:
				_base_fov = _camera.fov
	call_deferred("_attach_hand_weapons")
	_emit_state()


func _attach_hand_weapons() -> void:
	if _player == null:
		return
	var hand: Node3D = _player.get_node_or_null("Visual/HumanCharacter/Rig/Hips/Torso/RightArmPivot/RightElbowPivot/Hand") as Node3D
	if hand == null:
		# Retry once more after character _ready finishes
		hand = _find_node_by_name(_player, "Hand") as Node3D
	if hand == null:
		return
	_hand_mount = Node3D.new()
	_hand_mount.name = "WeaponMount"
	# Forward -Z aligned with forearm pointing down/outward when aiming
	_hand_mount.position = Vector3(0.0, -0.02, -0.08)
	hand.add_child(_hand_mount)

	_weapon_meshes["wrench"] = _build_wrench_mesh()
	_weapon_meshes["dart_pistol"] = _build_pistol_mesh()
	_weapon_meshes["arc_repeater"] = _build_repeater_mesh()
	_weapon_meshes["sonic_shotgun"] = _build_shotgun_mesh()
	_weapon_meshes["plasma_carbine"] = _build_plasma_mesh()
	for k: String in _weapon_meshes.keys():
		var m: Node3D = _weapon_meshes[k] as Node3D
		_hand_mount.add_child(m)
	_refresh_weapon_visual()


func _find_node_by_name(n: Node, target: String) -> Node:
	if n.name == target:
		return n
	for c: Node in n.get_children():
		var found: Node = _find_node_by_name(c, target)
		if found != null:
			return found
	return null


func _refresh_weapon_visual() -> void:
	if _hand_mount == null:
		return
	var active_id: String = str(WeaponData.LIST[_active_slot]["id"])
	var show_w: bool = _controls_enabled and not _in_temple_zone
	for k: String in _weapon_meshes.keys():
		var m: Node3D = _weapon_meshes[k] as Node3D
		m.visible = show_w and (k == active_id)


func set_controls_enabled(enabled: bool) -> void:
	_controls_enabled = enabled
	if not enabled:
		_aiming = false
		_touch_aim_toggle = false
		_touch_fire_held = false
		_mouse_fire_held = false
		_mouse_aim_held = false
	_refresh_weapon_visual()
	_emit_state()


func set_paused(paused: bool) -> void:
	_paused = paused
	if paused:
		_touch_fire_held = false
		_mouse_fire_held = false
		_mouse_aim_held = false
		_aiming = false


func is_aiming() -> bool:
	return _aiming and _controls_enabled and not _in_temple_zone


func get_recoil_kick() -> float:
	return _recoil_kick


func get_swing_timer() -> float:
	return _swing_timer


func is_reloading() -> bool:
	return _reload_timer > 0.0


func get_active_pose() -> String:
	if not _controls_enabled or _in_temple_zone:
		return "none"
	if _swing_timer > 0.0:
		return "melee"
	if _reload_timer > 0.0:
		return "reload"
	var kind: String = str(WeaponData.LIST[_active_slot]["kind"])
	if kind == "melee":
		return "hold_melee"
	return "aim" if _aiming else "hold_gun"


func get_state() -> Dictionary:
	var wd: Dictionary = WeaponData.LIST[_active_slot]
	return {
		"slot": int(wd["slot"]),
		"id": str(wd["id"]),
		"name": str(wd["name"]),
		"kind": str(wd["kind"]),
		"mag": _mag[_active_slot],
		"mag_size": int(wd["mag_size"]),
		"reserve": _reserve[_active_slot],
		"reloading": _reload_timer > 0.0,
		"aiming": is_aiming(),
		"in_temple_zone": _in_temple_zone,
		"unlocked": _unlocked.duplicate(),
		"color": wd["color"] as Color,
	}


func _emit_state() -> void:
	weapon_changed.emit(get_state())


func select_slot(slot_1based: int) -> bool:
	var idx: int = slot_1based - 1
	if idx < 0 or idx >= WeaponData.LIST.size():
		return false
	if not _unlocked[idx]:
		notice.emit("%s locked — buy at Marudham Armory near Bus Stand!" % str(WeaponData.LIST[idx]["name"]))
		return false
	if idx != _active_slot:
		_active_slot = idx
		_reload_timer = 0.0
		_fire_cd = 0.0
		_refresh_weapon_visual()
		_emit_state()
	return true


func cycle_weapon(step: int) -> void:
	var n: int = WeaponData.LIST.size()
	for offset: int in range(1, n + 1):
		var idx: int = posmod(_active_slot + step * offset, n)
		if _unlocked[idx]:
			select_slot(idx + 1)
			return


func unlock_weapon(weapon_id: String, bonus_reserve: int = 28) -> void:
	for i: int in range(WeaponData.LIST.size()):
		if str(WeaponData.LIST[i]["id"]) == weapon_id:
			var was_locked: bool = not _unlocked[i]
			_unlocked[i] = true
			if int(WeaponData.LIST[i]["mag_size"]) > 0:
				_reserve[i] += bonus_reserve
				if was_locked:
					_mag[i] = int(WeaponData.LIST[i]["mag_size"])
			_active_slot = i
			_fire_cd = 0.0
			_refresh_weapon_visual()
			ProceduralAudio.play_one_shot(self, "pickup", -4.0, 1.0)
			notice.emit("Picked up %s!" % str(WeaponData.LIST[i]["name"]))
			_emit_state()
			return


func add_ammo(amount_pistol: int, amount_repeater: int) -> void:
	_reserve[1] += amount_pistol
	_reserve[2] += amount_repeater
	ProceduralAudio.play_one_shot(self, "pickup", -5.0, 1.15)
	notice.emit("+%d Dart / +%d Arc Ammo" % [amount_pistol, amount_repeater])
	_emit_state()


func is_unlocked(weapon_id: String) -> bool:
	for i: int in range(WeaponData.LIST.size()):
		if str(WeaponData.LIST[i]["id"]) == weapon_id:
			return _unlocked[i]
	return false


func equip_by_id(weapon_id: String) -> bool:
	for i: int in range(WeaponData.LIST.size()):
		if str(WeaponData.LIST[i]["id"]) == weapon_id:
			return select_slot(i + 1)
	return false


func add_ammo_for(weapon_id: String, amount: int) -> bool:
	for i: int in range(WeaponData.LIST.size()):
		if str(WeaponData.LIST[i]["id"]) == weapon_id:
			if int(WeaponData.LIST[i]["mag_size"]) <= 0:
				return false
			_reserve[i] += amount
			ProceduralAudio.play_one_shot(self, "pickup", -5.0, 1.15)
			notice.emit("+%d %s Ammo" % [amount, str(WeaponData.LIST[i]["name"])])
			_emit_state()
			return true
	return false


func get_unlocked_ids() -> Array[String]:
	var ids: Array[String] = []
	for i: int in range(WeaponData.LIST.size()):
		if _unlocked[i]:
			ids.append(str(WeaponData.LIST[i]["id"]))
	return ids


func restore_unlocked(ids: Array) -> void:
	for id_v: Variant in ids:
		var wid: String = str(id_v)
		for i: int in range(WeaponData.LIST.size()):
			if str(WeaponData.LIST[i]["id"]) == wid:
				_unlocked[i] = true
				break
	_refresh_weapon_visual()
	_emit_state()


func set_touch_fire(held: bool) -> void:
	_touch_fire_held = held
	if held:
		try_fire(true)


func toggle_aim() -> void:
	_touch_aim_toggle = not _touch_aim_toggle
	_aiming = _touch_aim_toggle and _controls_enabled and not _in_temple_zone
	_emit_state()


func set_aim_active(on: bool) -> void:
	_touch_aim_toggle = on
	_aiming = on and _controls_enabled and not _in_temple_zone
	_emit_state()


func request_reload() -> bool:
	if not _controls_enabled or _paused or _reload_timer > 0.0:
		return false
	var wd: Dictionary = WeaponData.LIST[_active_slot]
	if str(wd["kind"]) != "ranged":
		return false
	var mag_sz: int = int(wd["mag_size"])
	if _mag[_active_slot] >= mag_sz or _reserve[_active_slot] <= 0:
		return false
	_reload_timer = float(wd["reload_time"])
	ProceduralAudio.play_one_shot(self, "reload", -4.0, 1.0)
	_emit_state()
	return true


func is_hovering_target() -> bool:
	var hit: Dictionary = _raycast_center(float(WeaponData.LIST[_active_slot]["range"]))
	if hit.is_empty():
		return false
	var col: Object = hit.get("collider")
	if col is Node:
		var cn: Node = col as Node
		return cn.is_in_group("combat_targets") or cn.is_in_group("drivable_vehicles")
	return false


func try_fire(just_pressed: bool = true) -> bool:
	if not _controls_enabled or _paused or _player == null:
		return false
	if _in_temple_zone:
		var now: float = Time.get_ticks_msec() * 0.001
		if just_pressed and now - _last_blocked_toast > 1.8:
			_last_blocked_toast = now
			ProceduralAudio.play_one_shot(self, "blocked", -6.0, 1.0)
			notice.emit("Temple Zone · Weapons Holstered")
		return false
	if _reload_timer > 0.0 or _fire_cd > 0.0:
		return false

	var wd: Dictionary = WeaponData.LIST[_active_slot]
	var is_auto: bool = bool(wd["auto"])
	if not just_pressed and not is_auto:
		return false

	var kind: String = str(wd["kind"])
	if kind == "ranged":
		if _mag[_active_slot] <= 0:
			if just_pressed:
				request_reload()
			return false
		_mag[_active_slot] -= 1
		if _mag[_active_slot] == 0 and _reserve[_active_slot] > 0:
			_reload_timer = float(wd["reload_time"])
			ProceduralAudio.play_one_shot(self, "reload", -6.0, 1.0)
		_perform_ranged_shot(wd)
	else:
		_perform_melee_swing(wd)

	_fire_cd = float(wd["fire_rate"])
	_emit_state()
	return true


func _perform_ranged_shot(wd: Dictionary) -> void:
	var dmg: float = float(wd["damage"])
	var rng: float = float(wd["range"])
	var pellets: int = int(wd.get("pellets", 1))
	var spread: float = float(wd.get("spread", 0.0))
	var col_tint: Color = wd["color"] as Color
	_recoil_kick = 1.45 if pellets > 1 else 1.0
	ProceduralAudio.play_one_shot(self, str(wd["sfx"]), -4.0, randf_range(0.94, 1.08))

	var start_pos: Vector3 = _player.global_position + Vector3(0.0, 1.05, 0.0)
	if _hand_mount != null and _hand_mount.is_inside_tree():
		start_pos = _hand_mount.global_position + Vector3(0.0, 0.06, 0.0)
	_spawn_muzzle_flash(start_pos, col_tint)

	var base_from: Vector3 = start_pos
	var base_dir: Vector3 = -_camera.global_transform.basis.z if _camera != null else Vector3.FORWARD
	if _camera != null and _camera.is_inside_tree():
		var vp_size: Vector2 = _camera.get_viewport().get_visible_rect().size
		base_from = _camera.project_ray_origin(vp_size * 0.5)
		base_dir = _camera.project_ray_normal(vp_size * 0.5)
	var right_v: Vector3 = _camera.global_transform.basis.x if _camera != null else Vector3.RIGHT
	var up_v: Vector3 = _camera.global_transform.basis.y if _camera != null else Vector3.UP

	for _p: int in range(pellets):
		var dir: Vector3 = base_dir
		if spread > 0.0:
			dir = (base_dir + right_v * randf_range(-spread, spread) + up_v * randf_range(-spread, spread)).normalized()
		var hit: Dictionary = _raycast_from(base_from, dir, rng)
		var end_pos: Vector3 = base_from + dir * rng
		if not hit.is_empty():
			end_pos = hit["position"] as Vector3
			var hit_normal: Vector3 = hit.get("normal", Vector3.UP) as Vector3
			_spawn_impact_sparks(end_pos, hit_normal, col_tint)
			_apply_damage_to_collider(hit.get("collider"), dmg, end_pos, dir)
		_spawn_tracer(start_pos, end_pos, col_tint)


func _perform_melee_swing(wd: Dictionary) -> void:
	_swing_timer = 0.28
	ProceduralAudio.play_one_shot(self, str(wd["sfx"]), -4.0, randf_range(0.92, 1.12))
	var fwd: Vector3 = -_player.get_node("Visual").global_transform.basis.z.normalized()
	var hit: Dictionary = _raycast_from(_player.global_position + Vector3(0.0, 0.85, 0.0), fwd, float(wd["range"]))
	if not hit.is_empty():
		var pos: Vector3 = hit["position"] as Vector3
		_spawn_impact_sparks(pos, hit.get("normal", Vector3.UP) as Vector3, wd["color"] as Color)
		_apply_damage_to_collider(hit.get("collider"), float(wd["damage"]), pos, fwd)


func _raycast_center(max_dist: float) -> Dictionary:
	if _camera == null or not _camera.is_inside_tree():
		return {}
	var vp_size: Vector2 = _camera.get_viewport().get_visible_rect().size
	var from: Vector3 = _camera.project_ray_origin(vp_size * 0.5)
	var dir: Vector3 = _camera.project_ray_normal(vp_size * 0.5)
	return _raycast_from(from, dir, max_dist)


func _raycast_from(from: Vector3, dir: Vector3, max_dist: float) -> Dictionary:
	if _player == null or _player.get_world_3d() == null:
		return {}
	var space: PhysicsDirectSpaceState3D = _player.get_world_3d().direct_space_state
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, from + dir.normalized() * max_dist, 3)
	q.exclude = [_player.get_rid()]
	return space.intersect_ray(q)


func _apply_damage_to_collider(col: Object, dmg: float, hit_pos: Vector3, dir: Vector3) -> void:
	if col == null or not (col is Node):
		return
	var node: Node = col as Node
	if node.has_method("apply_damage"):
		var down: bool = bool(node.call("apply_damage", dmg, hit_pos, dir))
		ProceduralAudio.play_one_shot(self, "hit_spark", -5.0, randf_range(0.95, 1.15))
		var lbl: String = str(node.get("display_name")) if node.get("display_name") != null else node.name
		hit_confirmed.emit(down, lbl)
		return
	if node.get_parent() != null and node.get_parent().has_method("apply_damage"):
		var down_p: bool = bool(node.get_parent().call("apply_damage", dmg, hit_pos, dir))
		ProceduralAudio.play_one_shot(self, "hit_spark", -5.0, randf_range(0.95, 1.15))
		hit_confirmed.emit(down_p, node.get_parent().name)


func _spawn_muzzle_flash(pos: Vector3, col: Color) -> void:
	var parent_3d: Node = _player.get_parent()
	if parent_3d == null:
		return
	var mi: MeshInstance3D = MeshInstance3D.new()
	var sm: SphereMesh = SphereMesh.new()
	sm.radius = 0.14; sm.height = 0.28; sm.radial_segments = 8; sm.rings = 4
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = col; mat.emission_enabled = true; mat.emission = col; mat.emission_energy_multiplier = 6.0
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.material = mat
	mi.mesh = sm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent_3d.add_child(mi)
	mi.global_position = pos
	var tw: Tween = mi.create_tween()
	tw.tween_property(mi, "scale", Vector3(0.05, 0.05, 0.05), 0.065)
	tw.tween_callback(mi.queue_free)


func _spawn_tracer(a: Vector3, b: Vector3, col: Color) -> void:
	var parent_3d: Node = _player.get_parent()
	if parent_3d == null:
		return
	var d: float = a.distance_to(b)
	if d < 0.2:
		return
	var bm: BoxMesh = BoxMesh.new()
	bm.size = Vector3(0.045, 0.045, minf(d, 72.0))
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = col; mat.emission_enabled = true; mat.emission = col; mat.emission_energy_multiplier = 4.5
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.material = mat
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = bm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent_3d.add_child(mi)
	mi.global_position = a.lerp(b, 0.5)
	mi.look_at(b, Vector3.UP)
	var tw: Tween = mi.create_tween()
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.085)
	tw.tween_callback(mi.queue_free)


func _spawn_impact_sparks(pos: Vector3, normal: Vector3, col: Color) -> void:
	var parent_3d: Node = _player.get_parent()
	if parent_3d == null:
		return
	var gp: GPUParticles3D = GPUParticles3D.new()
	gp.one_shot = true; gp.amount = 10; gp.lifetime = 0.28; gp.explosiveness = 0.92
	var pm: ParticleProcessMaterial = ParticleProcessMaterial.new()
	pm.direction = normal
	pm.spread = 65.0
	pm.initial_velocity_min = 3.0; pm.initial_velocity_max = 7.5
	pm.gravity = Vector3(0.0, -14.0, 0.0)
	gp.process_material = pm
	var sm: BoxMesh = BoxMesh.new()
	sm.size = Vector3(0.06, 0.06, 0.06)
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = col; mat.emission_enabled = true; mat.emission = col; mat.emission_energy_multiplier = 4.2
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.material = mat
	gp.draw_pass_1 = sm
	parent_3d.add_child(gp)
	gp.global_position = pos + normal * 0.04
	gp.emitting = true
	get_tree().create_timer(0.45).timeout.connect(gp.queue_free)


func _build_wrench_mesh() -> Node3D:
	var r: Node3D = Node3D.new()
	var m_met: StandardMaterial3D = StandardMaterial3D.new()
	m_met.albedo_color = Color(0.76, 0.78, 0.82, 1.0); m_met.metallic = 0.8; m_met.roughness = 0.28
	var m_glow: StandardMaterial3D = StandardMaterial3D.new()
	m_glow.albedo_color = Color(1.0, 0.78, 0.22, 1.0); m_glow.emission_enabled = true; m_glow.emission = Color(1.0, 0.72, 0.14, 1.0); m_glow.emission_energy_multiplier = 2.8
	var shaft: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new(); bm.size = Vector3(0.07, 0.07, 0.56); bm.material = m_met
	shaft.mesh = bm; shaft.position = Vector3(0.0, 0.0, -0.24)
	r.add_child(shaft)
	var head: MeshInstance3D = MeshInstance3D.new()
	var hm: BoxMesh = BoxMesh.new(); hm.size = Vector3(0.18, 0.11, 0.18); hm.material = m_glow
	head.mesh = hm; head.position = Vector3(0.0, 0.0, -0.52)
	r.add_child(head)
	return r


func _build_pistol_mesh() -> Node3D:
	var r: Node3D = Node3D.new()
	var m_body: StandardMaterial3D = StandardMaterial3D.new()
	m_body.albedo_color = Color(0.18, 0.22, 0.28, 1.0); m_body.metallic = 0.6; m_body.roughness = 0.35
	var m_core: StandardMaterial3D = StandardMaterial3D.new()
	m_core.albedo_color = Color(0.28, 0.88, 1.0, 1.0); m_core.emission_enabled = true; m_core.emission = Color(0.22, 0.84, 1.0, 1.0); m_core.emission_energy_multiplier = 3.2
	var slide: MeshInstance3D = MeshInstance3D.new()
	var sm: BoxMesh = BoxMesh.new(); sm.size = Vector3(0.08, 0.11, 0.36); sm.material = m_body
	slide.mesh = sm; slide.position = Vector3(0.0, 0.04, -0.14)
	r.add_child(slide)
	var strip: MeshInstance3D = MeshInstance3D.new()
	var st: BoxMesh = BoxMesh.new(); st.size = Vector3(0.095, 0.035, 0.24); st.material = m_core
	strip.mesh = st; strip.position = Vector3(0.0, 0.05, -0.18)
	r.add_child(strip)
	return r


func _build_repeater_mesh() -> Node3D:
	var r: Node3D = Node3D.new()
	var m_body: StandardMaterial3D = StandardMaterial3D.new()
	m_body.albedo_color = Color(0.20, 0.20, 0.24, 1.0); m_body.metallic = 0.7; m_body.roughness = 0.32
	var m_core: StandardMaterial3D = StandardMaterial3D.new()
	m_core.albedo_color = Color(1.0, 0.48, 0.20, 1.0); m_core.emission_enabled = true; m_core.emission = Color(1.0, 0.42, 0.12, 1.0); m_core.emission_energy_multiplier = 3.4
	var body: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new(); bm.size = Vector3(0.11, 0.14, 0.66); bm.material = m_body
	body.mesh = bm; body.position = Vector3(0.0, 0.04, -0.26)
	r.add_child(body)
	var barrel: MeshInstance3D = MeshInstance3D.new()
	var cm: CylinderMesh = CylinderMesh.new(); cm.top_radius = 0.032; cm.bottom_radius = 0.032; cm.height = 0.30; cm.material = m_core
	barrel.mesh = cm; barrel.rotation_degrees.x = 90.0; barrel.position = Vector3(0.0, 0.05, -0.62)
	r.add_child(barrel)
	return r


func _build_shotgun_mesh() -> Node3D:
	var r: Node3D = Node3D.new()
	var m_body: StandardMaterial3D = StandardMaterial3D.new()
	m_body.albedo_color = Color(0.18, 0.16, 0.14, 1.0); m_body.metallic = 0.65; m_body.roughness = 0.38
	var m_gold: StandardMaterial3D = StandardMaterial3D.new()
	m_gold.albedo_color = Color(0.98, 0.78, 0.24, 1.0); m_gold.emission_enabled = true; m_gold.emission = Color(0.98, 0.74, 0.18, 1.0); m_gold.emission_energy_multiplier = 3.0
	var body: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new(); bm.size = Vector3(0.14, 0.14, 0.62); bm.material = m_body
	body.mesh = bm; body.position = Vector3(0.0, 0.04, -0.24)
	r.add_child(body)
	var b1: MeshInstance3D = MeshInstance3D.new()
	var cm: CylinderMesh = CylinderMesh.new(); cm.top_radius = 0.042; cm.bottom_radius = 0.046; cm.height = 0.42; cm.material = m_gold
	b1.mesh = cm; b1.rotation_degrees.x = 90.0; b1.position = Vector3(-0.04, 0.06, -0.58)
	r.add_child(b1)
	var b2: MeshInstance3D = MeshInstance3D.new()
	b2.mesh = cm; b2.rotation_degrees.x = 90.0; b2.position = Vector3(0.04, 0.06, -0.58)
	r.add_child(b2)
	return r


func _build_plasma_mesh() -> Node3D:
	var r: Node3D = Node3D.new()
	var m_body: StandardMaterial3D = StandardMaterial3D.new()
	m_body.albedo_color = Color(0.14, 0.12, 0.22, 1.0); m_body.metallic = 0.78; m_body.roughness = 0.26
	var m_core: StandardMaterial3D = StandardMaterial3D.new()
	m_core.albedo_color = Color(0.76, 0.36, 1.0, 1.0); m_core.emission_enabled = true; m_core.emission = Color(0.74, 0.28, 1.0, 1.0); m_core.emission_energy_multiplier = 4.0
	var body: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new(); bm.size = Vector3(0.12, 0.15, 0.76); bm.material = m_body
	body.mesh = bm; body.position = Vector3(0.0, 0.04, -0.30)
	r.add_child(body)
	var coil: MeshInstance3D = MeshInstance3D.new()
	var cm: BoxMesh = BoxMesh.new(); cm.size = Vector3(0.14, 0.05, 0.44); cm.material = m_core
	coil.mesh = cm; coil.position = Vector3(0.0, 0.06, -0.46)
	r.add_child(coil)
	return r


func _unhandled_input(event: InputEvent) -> void:
	# Block all touch-to-mouse emulation so touching joystick/look/HUD never fires the gun.
	if event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if event is InputEventKey:
		var ke: InputEventKey = event as InputEventKey
		if ke.pressed and not ke.echo and _controls_enabled and not _paused and not _in_temple_zone:
			if ke.keycode == KEY_4: select_slot(4)
			elif ke.keycode == KEY_5: select_slot(5)
		return
	if not (event is InputEventMouseButton):
		return
	var mb: InputEventMouseButton = event as InputEventMouseButton
	if not mb.pressed:
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_mouse_fire_held = false
		elif mb.button_index == MOUSE_BUTTON_RIGHT:
			_mouse_aim_held = false
		return
	if not _controls_enabled or _paused or _in_temple_zone:
		return
	var hud: Node = get_tree().current_scene.get_node_or_null("TouchControls") if get_tree().current_scene != null else null
	if hud != null and hud.has_method("is_hud_blocking_point") and bool(hud.call("is_hud_blocking_point", mb.position)):
		return
	if mb.button_index == MOUSE_BUTTON_RIGHT:
		_mouse_aim_held = true
	elif mb.button_index == MOUSE_BUTTON_LEFT:
		# On touchscreens (Android / mobile browsers), ONLY the dedicated FIRE button shoots.
		if DisplayServer.is_touchscreen_available():
			return
		_mouse_fire_held = true
		try_fire(true)


func _process(delta: float) -> void:
	if _player == null:
		return
	var p2: Vector2 = Vector2(_player.global_position.x, _player.global_position.z)
	var now_temple: bool = MarudhamMapData.TEMPLE_RECT.grow(1.5).has_point(p2)
	if now_temple != _in_temple_zone:
		_in_temple_zone = now_temple
		_refresh_weapon_visual()
		if _in_temple_zone:
			_aiming = false
			_touch_aim_toggle = false
			_touch_fire_held = false
			_mouse_fire_held = false
			_mouse_aim_held = false
			notice.emit("Temple Zone · Weapons Holstered")
		_emit_state()

	_fire_cd = maxf(0.0, _fire_cd - delta)
	_swing_timer = maxf(0.0, _swing_timer - delta)
	_recoil_kick = maxf(0.0, _recoil_kick - delta * 7.0)

	if _reload_timer > 0.0:
		_reload_timer -= delta
		if _reload_timer <= 0.0:
			_reload_timer = 0.0
			var mag_sz: int = int(WeaponData.LIST[_active_slot]["mag_size"])
			var need: int = mag_sz - _mag[_active_slot]
			var take: int = mini(need, _reserve[_active_slot])
			_mag[_active_slot] += take
			_reserve[_active_slot] -= take
			_emit_state()

	if _controls_enabled and not _paused and not _in_temple_zone:
		_aiming = _mouse_aim_held or _touch_aim_toggle
		if Input.is_action_just_pressed("weapon_1"): select_slot(1)
		elif Input.is_action_just_pressed("weapon_2"): select_slot(2)
		elif Input.is_action_just_pressed("weapon_3"): select_slot(3)
		elif Input.is_action_just_pressed("weapon_next"): cycle_weapon(1)
		elif Input.is_action_just_pressed("weapon_prev"): cycle_weapon(-1)
		elif Input.is_action_just_pressed("reload"): request_reload()
		if _mouse_fire_held or _touch_fire_held:
			try_fire(false)
	else:
		_aiming = false
		_mouse_fire_held = false

	# Smooth camera aim FOV zoom + slight right-shoulder offset
	if _camera != null and _spring_arm != null and _controls_enabled:
		var target_fov: float = 48.0 if is_aiming() else _base_fov
		var target_x: float = (_base_arm_x + 0.58) if is_aiming() else _base_arm_x
		var target_len: float = (_base_arm_len * 0.72) if is_aiming() else _base_arm_len
		_camera.fov = lerpf(_camera.fov, target_fov, minf(1.0, delta * 10.0))
		_spring_arm.position.x = lerpf(_spring_arm.position.x, target_x, minf(1.0, delta * 10.0))
		_spring_arm.spring_length = lerpf(_spring_arm.spring_length, target_len, minf(1.0, delta * 10.0))
