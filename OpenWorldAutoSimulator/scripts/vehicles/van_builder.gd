class_name VanBuilder
extends RefCounted
## Builds a South Indian Delivery / Passenger Van visual rig with REAL articulated
## WheelFL, WheelFR, WheelRL, WheelRR rotating & front-steering wheel assemblies.


static func build_van_visual(visual: Node3D) -> void:
	var m_body: StandardMaterial3D = _mat(Color(0.92, 0.94, 0.96, 1.0), 0.34, 0.18) # Clean white body
	var m_stripe: StandardMaterial3D = _mat(Color(0.08, 0.56, 0.62, 1.0), 0.36, 0.22) # Teal service stripe
	var m_trim: StandardMaterial3D = _mat(Color(0.14, 0.16, 0.18, 1.0), 0.62, 0.42)
	var m_glass: StandardMaterial3D = _mat(Color(0.10, 0.18, 0.26, 1.0), 0.10, 0.68)
	var m_tire: StandardMaterial3D = _mat(Color(0.08, 0.08, 0.09, 1.0), 0.88, 0.04)
	var m_rim: StandardMaterial3D = _mat(Color(0.80, 0.82, 0.86, 1.0), 0.26, 0.80)

	var model: Node3D = Node3D.new()
	model.name = "Model"
	visual.add_child(model)

	_box(model, "Chassis", Vector3(1.88, 0.28, 4.75), Vector3(0.0, 0.48, 0.0), m_trim)
	_box(model, "LowerBody", Vector3(1.98, 0.92, 4.86), Vector3(0.0, 1.04, 0.0), m_body)
	_box(model, "StripeBand", Vector3(2.02, 0.22, 4.88), Vector3(0.0, 0.98, 0.0), m_stripe)
	_box(model, "CabinUpper", Vector3(1.92, 0.84, 4.48), Vector3(0.0, 1.88, 0.12), m_body)
	_box(model, "RoofRack", Vector3(1.52, 0.10, 3.0), Vector3(0.0, 2.38, 0.40), m_trim)

	# Windshield, rear glass, side windows
	_box(model, "Windshield", Vector3(1.74, 0.66, 0.08), Vector3(0.0, 1.82, -2.14), m_glass)
	_box(model, "RearGlass", Vector3(1.56, 0.56, 0.08), Vector3(0.0, 1.82, 2.37), m_glass)
	_box(model, "Grille", Vector3(1.24, 0.34, 0.09), Vector3(0.0, 0.86, -2.44), m_trim)
	_box(model, "BumperF", Vector3(2.04, 0.24, 0.22), Vector3(0.0, 0.52, -2.42), m_trim)
	_box(model, "BumperR", Vector3(2.04, 0.24, 0.22), Vector3(0.0, 0.52, 2.42), m_trim)
	for sx: float in [-0.98, 0.98]:
		_box(model, "FrontSideWin", Vector3(0.06, 0.58, 1.15), Vector3(sx, 1.84, -1.25), m_glass)
		_box(model, "MidSideWin", Vector3(0.06, 0.58, 1.45), Vector3(sx, 1.84, 0.35), m_glass)
		_box(model, "Mirror", Vector3(0.14, 0.26, 0.08), Vector3(sx * 1.08, 1.66, -1.82), m_trim)

	var wheels: Array[Dictionary] = [
		{"name": "WheelFL", "pos": Vector3(-0.96, 0.38, -1.52)},
		{"name": "WheelFR", "pos": Vector3(0.96, 0.38, -1.52)},
		{"name": "WheelRL", "pos": Vector3(-0.96, 0.38, 1.42)},
		{"name": "WheelRR", "pos": Vector3(0.96, 0.38, 1.42)},
	]
	for w: Dictionary in wheels:
		var pivot: Node3D = Node3D.new()
		pivot.name = str(w["name"])
		pivot.position = w["pos"] as Vector3
		visual.add_child(pivot)
		var th: Node3D = Node3D.new(); th.name = "Tire"; pivot.add_child(th)
		var tm: CylinderMesh = CylinderMesh.new()
		tm.top_radius = 0.38; tm.bottom_radius = 0.38; tm.height = 0.26; tm.radial_segments = 18; tm.material = m_tire
		var ti: MeshInstance3D = MeshInstance3D.new(); ti.mesh = tm; ti.rotation_degrees.z = 90.0; th.add_child(ti)
		var rm: CylinderMesh = CylinderMesh.new()
		rm.top_radius = 0.22; rm.bottom_radius = 0.22; rm.height = 0.29; rm.radial_segments = 12; rm.material = m_rim
		var ri: MeshInstance3D = MeshInstance3D.new(); ri.mesh = rm; ri.rotation_degrees.z = 90.0; th.add_child(ri)
		var spk: MeshInstance3D = MeshInstance3D.new()
		var sm: BoxMesh = BoxMesh.new(); sm.size = Vector3(0.32, 0.06, 0.34); sm.material = m_stripe
		spk.mesh = sm; th.add_child(spk)


static func _mat(col: Color, rough: float, metal: float) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = col; m.roughness = rough; m.metallic = metal
	return m


static func _box(parent: Node3D, nm: String, sz: Vector3, pos: Vector3, mat: Material) -> void:
	var bm: BoxMesh = BoxMesh.new(); bm.size = sz; bm.material = mat
	var mi: MeshInstance3D = MeshInstance3D.new(); mi.name = nm; mi.mesh = bm; mi.position = pos
	parent.add_child(mi)
