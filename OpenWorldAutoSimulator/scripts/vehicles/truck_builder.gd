class_name TruckBuilder
extends RefCounted
## Builds a detailed South Indian Cargo Truck visual rig with REAL articulated
## WheelFL, WheelFR, WheelRL, WheelRR rotating & steering wheel assemblies
## so vehicle_controller.gd drives genuine wheel spin & front-wheel steering!


static func build_truck_visual(visual: Node3D) -> void:
	var m_cab: StandardMaterial3D = _mat(Color(0.86, 0.42, 0.12, 1.0), 0.42, 0.28) # Warm saffron-orange cab
	var m_trim: StandardMaterial3D = _mat(Color(0.95, 0.80, 0.18, 1.0), 0.40, 0.20)
	var m_bed: StandardMaterial3D = _mat(Color(0.18, 0.36, 0.56, 1.0), 0.58, 0.18)
	var m_wood: StandardMaterial3D = _mat(Color(0.46, 0.30, 0.16, 1.0), 0.82, 0.0)
	var m_chassis: StandardMaterial3D = _mat(Color(0.14, 0.15, 0.17, 1.0), 0.65, 0.45)
	var m_glass: StandardMaterial3D = _mat(Color(0.12, 0.20, 0.28, 1.0), 0.12, 0.65)
	var m_tire: StandardMaterial3D = _mat(Color(0.08, 0.08, 0.09, 1.0), 0.88, 0.05)
	var m_rim: StandardMaterial3D = _mat(Color(0.76, 0.78, 0.82, 1.0), 0.30, 0.78)
	var m_crate: StandardMaterial3D = _mat(Color(0.68, 0.48, 0.24, 1.0), 0.86, 0.0)

	var model: Node3D = Node3D.new()
	model.name = "Model"
	visual.add_child(model)

	# Steel chassis rail
	_box(model, "Chassis", Vector3(2.05, 0.36, 6.6), Vector3(0.0, 0.62, 0.0), m_chassis)
	_box(model, "BumperFront", Vector3(2.34, 0.34, 0.30), Vector3(0.0, 0.58, -3.32), m_trim)
	_box(model, "BumperRear", Vector3(2.32, 0.28, 0.26), Vector3(0.0, 0.58, 3.30), m_chassis)

	# Cab (forward -Z)
	_box(model, "CabBody", Vector3(2.26, 1.85, 2.0), Vector3(0.0, 1.72, -2.25), m_cab)
	_box(model, "CabBand", Vector3(2.30, 0.26, 2.04), Vector3(0.0, 1.18, -2.25), m_trim)
	_box(model, "CabCrown", Vector3(2.12, 0.34, 1.75), Vector3(0.0, 2.80, -2.22), m_trim)
	_box(model, "Windshield", Vector3(1.96, 0.86, 0.08), Vector3(0.0, 2.04, -3.26), m_glass)
	_box(model, "Grille", Vector3(1.42, 0.56, 0.09), Vector3(0.0, 1.05, -3.27), m_chassis)
	for sx: float in [-1.14, 1.14]:
		_box(model, "SideWin", Vector3(0.08, 0.72, 1.05), Vector3(sx, 2.00, -2.18), m_glass)
		_box(model, "Mirror", Vector3(0.14, 0.34, 0.08), Vector3(sx * 1.12, 1.98, -2.85), m_chassis)

	# Cargo bed (rear +Z)
	_box(model, "BedFloor", Vector3(2.36, 0.24, 4.45), Vector3(0.0, 0.94, 1.05), m_chassis)
	_box(model, "BedWallL", Vector3(0.14, 1.35, 4.45), Vector3(-1.12, 1.72, 1.05), m_bed)
	_box(model, "BedWallR", Vector3(0.14, 1.35, 4.45), Vector3(1.12, 1.72, 1.05), m_bed)
	_box(model, "BedWallBack", Vector3(2.36, 1.25, 0.14), Vector3(0.0, 1.66, 3.22), m_trim)
	_box(model, "BedWallFront", Vector3(2.36, 1.45, 0.14), Vector3(0.0, 1.76, -1.12), m_bed)
	for rz: float in [-0.2, 0.8, 1.8, 2.8]:
		_box(model, "RailL", Vector3(0.18, 0.16, 0.42), Vector3(-1.14, 2.45, rz), m_wood)
		_box(model, "RailR", Vector3(0.18, 0.16, 0.42), Vector3(1.14, 2.45, rz), m_wood)

	# Cargo crates strapped inside flatbed
	_box(model, "Crate1", Vector3(0.95, 0.85, 1.15), Vector3(-0.45, 1.48, 0.1), m_crate)
	_box(model, "Crate2", Vector3(1.0, 0.72, 1.25), Vector3(0.45, 1.42, 1.4), m_crate)
	_box(model, "Crate3", Vector3(1.5, 0.65, 0.95), Vector3(0.0, 1.38, 2.5), m_wood)

	# REAL Articulated Wheels directly under Visual so vehicle_controller.gd spins & steers them!
	var wheels: Array[Dictionary] = [
		{"name": "WheelFL", "pos": Vector3(-1.12, 0.50, -2.18)},
		{"name": "WheelFR", "pos": Vector3(1.12, 0.50, -2.18)},
		{"name": "WheelRL", "pos": Vector3(-1.12, 0.50, 1.85)},
		{"name": "WheelRR", "pos": Vector3(1.12, 0.50, 1.85)},
	]
	for w: Dictionary in wheels:
		var pivot: Node3D = Node3D.new()
		pivot.name = str(w["name"])
		pivot.position = w["pos"] as Vector3
		visual.add_child(pivot)

		var tire_holder: Node3D = Node3D.new()
		tire_holder.name = "Tire"
		pivot.add_child(tire_holder)

		var tm: CylinderMesh = CylinderMesh.new()
		tm.top_radius = 0.50; tm.bottom_radius = 0.50; tm.height = 0.36; tm.radial_segments = 18; tm.material = m_tire
		var ti: MeshInstance3D = MeshInstance3D.new()
		ti.mesh = tm; ti.rotation_degrees.z = 90.0
		tire_holder.add_child(ti)

		var rm: CylinderMesh = CylinderMesh.new()
		rm.top_radius = 0.28; rm.bottom_radius = 0.28; rm.height = 0.40; rm.radial_segments = 12; rm.material = m_rim
		var ri: MeshInstance3D = MeshInstance3D.new()
		ri.mesh = rm; ri.rotation_degrees.z = 90.0
		tire_holder.add_child(ri)

		# Spoke bar so wheel rotation reads unmistakably at any speed!
		var spk: MeshInstance3D = MeshInstance3D.new()
		var sm: BoxMesh = BoxMesh.new(); sm.size = Vector3(0.43, 0.08, 0.44); sm.material = m_trim
		spk.mesh = sm
		tire_holder.add_child(spk)


static func _mat(col: Color, rough: float, metal: float) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = col; m.roughness = rough; m.metallic = metal
	return m


static func _box(parent: Node3D, nm: String, sz: Vector3, pos: Vector3, mat: Material) -> void:
	var bm: BoxMesh = BoxMesh.new(); bm.size = sz; bm.material = mat
	var mi: MeshInstance3D = MeshInstance3D.new(); mi.name = nm; mi.mesh = bm; mi.position = pos
	parent.add_child(mi)
