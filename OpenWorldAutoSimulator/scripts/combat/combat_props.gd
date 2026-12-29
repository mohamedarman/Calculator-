class_name CombatProps
extends Node3D
## Spawns interactive fictional Combat Targets (red/white bullseye stands with HP, tilt feedback,
## shatter/respawn) and glowing World Pickups (Arc Repeater weapon crate + Ammo Crates)
## strictly on sidewalks/outskirts — clear of all 18 drivable roads!


class CombatTarget:
	extends StaticBody3D
	var display_name: String = "Target Dummy"
	var max_hp: float = 60.0
	var hp: float = 60.0
	var _respawn_timer: float = 0.0
	var _wobble: float = 0.0
	var _visual: Node3D = null
	var _hit_mat: StandardMaterial3D = null
	var _base_mat: StandardMaterial3D = null

	func setup(pos: Vector3, yaw_deg: float) -> void:
		position = pos
		rotation_degrees.y = yaw_deg
		collision_layer = 1
		collision_mask = 0
		add_to_group("combat_targets")

		var cs: CollisionShape3D = CollisionShape3D.new()
		var bs: BoxShape3D = BoxShape3D.new()
		bs.size = Vector3(0.95, 1.85, 0.35)
		cs.shape = bs; cs.position = Vector3(0.0, 0.92, 0.0)
		add_child(cs)

		_visual = Node3D.new()
		add_child(_visual)

		var m_post: StandardMaterial3D = StandardMaterial3D.new()
		m_post.albedo_color = Color(0.32, 0.24, 0.16, 1.0); m_post.roughness = 0.85
		_base_mat = StandardMaterial3D.new()
		_base_mat.albedo_color = Color(0.92, 0.20, 0.18, 1.0); _base_mat.roughness = 0.55
		_hit_mat = StandardMaterial3D.new()
		_hit_mat.albedo_color = Color(1.0, 0.92, 0.38, 1.0); _hit_mat.emission_enabled = true; _hit_mat.emission = Color(1.0, 0.82, 0.25, 1.0); _hit_mat.emission_energy_multiplier = 3.0

		var stand: MeshInstance3D = MeshInstance3D.new()
		var pm: CylinderMesh = CylinderMesh.new(); pm.top_radius = 0.06; pm.bottom_radius = 0.08; pm.height = 1.25; pm.material = m_post
		stand.mesh = pm; stand.position = Vector3(0.0, 0.62, 0.0)
		_visual.add_child(stand)

		var disc: MeshInstance3D = MeshInstance3D.new()
		var dm: CylinderMesh = CylinderMesh.new(); dm.top_radius = 0.46; dm.bottom_radius = 0.46; dm.height = 0.14; dm.radial_segments = 16; dm.material = _base_mat
		disc.mesh = dm; disc.rotation_degrees.x = 90.0; disc.position = Vector3(0.0, 1.38, 0.0)
		disc.name = "Bullseye"
		_visual.add_child(disc)

		var inner: MeshInstance3D = MeshInstance3D.new()
		var im: CylinderMesh = CylinderMesh.new(); im.top_radius = 0.22; im.bottom_radius = 0.22; im.height = 0.16; im.radial_segments = 14
		var mw: StandardMaterial3D = StandardMaterial3D.new(); mw.albedo_color = Color(0.96, 0.96, 0.96, 1.0)
		im.material = mw
		inner.mesh = im; inner.rotation_degrees.x = 90.0; inner.position = Vector3(0.0, 1.38, 0.0)
		_visual.add_child(inner)

	func apply_damage(dmg: float, _hit_pos: Vector3, _dir: Vector3) -> bool:
		if _respawn_timer > 0.0:
			return false
		hp -= dmg
		_wobble = 1.0
		var bull: MeshInstance3D = _visual.get_node_or_null("Bullseye") as MeshInstance3D
		if bull != null:
			bull.material_override = _hit_mat
			get_tree().create_timer(0.11).timeout.connect(func() -> void:
				if is_instance_valid(bull):
					bull.material_override = null
			)
		if hp <= 0.0:
			_respawn_timer = 12.0
			_visual.visible = false
			set_deferred("collision_layer", 0)
			ProceduralAudio.play_one_shot(self, "target_break", -4.0, randf_range(0.92, 1.1))
			return true
		return false

	func _process(delta: float) -> void:
		if _respawn_timer > 0.0:
			_respawn_timer -= delta
			if _respawn_timer <= 0.0:
				hp = max_hp
				_visual.visible = true
				set_deferred("collision_layer", 1)
		if _wobble > 0.0:
			_wobble = maxf(0.0, _wobble - delta * 4.0)
			_visual.rotation.x = sin(_wobble * 18.0) * _wobble * 0.34


class PickupCrate:
	extends Node3D
	var pickup_kind: String = "ammo" # "arc_repeater" or "ammo"
	var _cooldown: float = 0.0
	var _vis: Node3D = null
	var _t: float = 0.0

	func setup(pos: Vector3, kind: String) -> void:
		position = pos
		pickup_kind = kind
		_vis = Node3D.new()
		add_child(_vis)
		var col: Color = Color(1.0, 0.48, 0.18, 1.0) if kind == "arc_repeater" else Color(0.24, 0.90, 0.62, 1.0)
		var m_glow: StandardMaterial3D = StandardMaterial3D.new()
		m_glow.albedo_color = col; m_glow.emission_enabled = true; m_glow.emission = col; m_glow.emission_energy_multiplier = 2.8
		m_glow.roughness = 0.25

		var crate: MeshInstance3D = MeshInstance3D.new()
		var bm: BoxMesh = BoxMesh.new()
		bm.size = Vector3(0.75, 0.42, 0.32) if kind == "arc_repeater" else Vector3(0.56, 0.44, 0.44)
		bm.material = m_glow
		crate.mesh = bm; crate.position = Vector3(0.0, 0.65, 0.0)
		_vis.add_child(crate)

		var ring: MeshInstance3D = MeshInstance3D.new()
		var tm: TorusMesh = TorusMesh.new(); tm.inner_radius = 0.62; tm.outer_radius = 0.72; tm.rings = 18; tm.ring_segments = 6; tm.material = m_glow
		ring.mesh = tm; ring.position = Vector3(0.0, 0.12, 0.0); ring.scale = Vector3(1.0, 0.25, 1.0)
		_vis.add_child(ring)

	func check_player(player: Node3D, weapon_sys: WeaponSystem) -> void:
		if _cooldown > 0.0 or player == null or weapon_sys == null or not player.visible:
			return
		if player.global_position.distance_to(global_position) < 1.85:
			if pickup_kind == "arc_repeater":
				weapon_sys.unlock_weapon("arc_repeater", 56)
				_cooldown = 25.0
			else:
				weapon_sys.add_ammo(24, 42)
				_cooldown = 18.0
			_vis.visible = false

	func _process(delta: float) -> void:
		_t += delta
		if _cooldown > 0.0:
			_cooldown -= delta
			if _cooldown <= 0.0:
				_vis.visible = true
		elif _vis != null:
			_vis.rotation.y += delta * 1.4
			_vis.position.y = sin(_t * 3.0) * 0.12


var _pickups: Array[PickupCrate] = []
var _player: Node3D = null
var _weapon_sys: WeaponSystem = null


func build(player_node: Node3D, weapon_sys: WeaponSystem) -> void:
	_player = player_node
	_weapon_sys = weapon_sys

	# Target stands safely on sidewalks & pond outskirts (zero road blocking!)
	var target_spots: Array[Dictionary] = [
		{"pos": Vector3(8.5, 0.08, -20.5), "yaw": -90.0},
		{"pos": Vector3(8.5, 0.08, -14.0), "yaw": -90.0},
		{"pos": Vector3(-8.2, 0.08, -26.0), "yaw": 90.0},
		{"pos": Vector3(-8.2, 0.08, 6.0), "yaw": 90.0},
		{"pos": Vector3(8.2, 0.08, 22.0), "yaw": -90.0},
		{"pos": Vector3(14.0, 0.05, 76.0), "yaw": 180.0},
	]
	for ts: Dictionary in target_spots:
		var t: CombatTarget = CombatTarget.new()
		add_child(t)
		t.setup(ts["pos"] as Vector3, float(ts["yaw"]))

	# Weapon & Ammo Pickups near spawn, hero street, and Pond 1
	var p_specs: Array[Dictionary] = [
		{"pos": Vector3(7.4, 0.08, -9.0), "kind": "arc_repeater"},
		{"pos": Vector3(-7.4, 0.08, -6.5), "kind": "ammo"},
		{"pos": Vector3(7.4, 0.08, 28.0), "kind": "ammo"},
		{"pos": Vector3(11.0, 0.05, 84.0), "kind": "ammo"},
	]
	for ps: Dictionary in p_specs:
		var pk: PickupCrate = PickupCrate.new()
		add_child(pk)
		pk.setup(ps["pos"] as Vector3, str(ps["kind"]))
		_pickups.append(pk)


func _process(_delta: float) -> void:
	for pk: PickupCrate in _pickups:
		if pk != null and is_instance_valid(pk):
			pk.check_player(_player, _weapon_sys)
