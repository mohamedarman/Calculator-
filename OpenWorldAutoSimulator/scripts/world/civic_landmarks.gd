class_name CivicLandmarks
extends RefCounted
## Builds detailed custom South Indian civic & commercial landmark buildings:
##   - MarudhamLodge (4-floor boutique hotel replacing the old box at (162, 0, 18))
##   - DeltaDiner (tiled veranda highway restaurant replacing the old box at (-145, 0, -328))
##   - Marudham Fuels Petrol Bunk (canopy, columns, pump islands, office cabin, totem)
##   - Kaveri General Hospital (3-story clinical building, ambulance portico, red cross, ramp)
##   - Marudham Town Police Station (khaki/cream colonnade, compound wall, flagstaff, antenna)
##   - Marudham Higher Secondary School (2-story U-campus w/ covered verandas & courtyard)
##   - Delta Auto Works Garage (dual-bay corrugated workshop, open bay, tire stacks, office)


static func build_marudham_lodge(parent: Node3D, pos: Vector3, plaster_tex: Texture2D, plaster_nor: Texture2D, sign_tex: Texture2D) -> void:
	var lg: Node3D = Node3D.new()
	lg.name = "MarudhamLodge"
	lg.position = pos
	lg.rotation_degrees.y = -90.0
	parent.add_child(lg)

	var m_main: StandardMaterial3D = _tri_mat(Color(0.86, 0.78, 0.68, 1.0), plaster_tex, plaster_nor, 0.84)
	var m_accent: StandardMaterial3D = _tri_mat(Color(0.68, 0.28, 0.26, 1.0), plaster_tex, plaster_nor, 0.82)
	var m_trim: StandardMaterial3D = _tri_mat(Color(0.95, 0.93, 0.88, 1.0), plaster_tex, plaster_nor, 0.80)
	var m_glass: StandardMaterial3D = _flat_mat(Color(0.10, 0.19, 0.28, 1.0), 0.14, 0.62)
	var m_stone: StandardMaterial3D = _flat_mat(Color(0.36, 0.35, 0.34, 1.0), 0.88, 0.04)
	var m_wood: StandardMaterial3D = _flat_mat(Color(0.36, 0.20, 0.10, 1.0), 0.68, 0.0)

	# Paved forecourt & plinth
	_box(lg, Vector3(26.0, 0.16, 22.0), Vector3(0.0, 0.08, 0.0), m_stone, false, true)
	# 4-story main hotel mass
	_box(lg, Vector3(19.6, 12.8, 11.4), Vector3(0.0, 6.56, -2.0), m_main, true, true)
	# Floor ledges & terracotta vertical core fins
	for fy: float in [3.55, 6.65, 9.75, 13.0]:
		_box(lg, Vector3(20.3, 0.32, 12.4), Vector3(0.0, fy, -1.8), m_trim, false, false)
	for fx: float in [-9.65, 9.65]:
		_box(lg, Vector3(0.9, 13.0, 12.1), Vector3(fx, 6.66, -1.9), m_accent, true, false)
	# Central glass stairwell tower
	_box(lg, Vector3(3.4, 14.4, 2.2), Vector3(0.0, 7.36, 3.65), m_accent, true, true)
	for fy: float in [5.0, 8.1, 11.2]:
		_box(lg, Vector3(2.2, 2.1, 0.16), Vector3(0.0, fy, 4.76), m_glass, false, false)
	# Grand entrance canopy & glass lobby
	_box(lg, Vector3(6.8, 0.42, 4.4), Vector3(0.0, 3.55, 5.8), m_trim, true, false)
	_box(lg, Vector3(7.0, 0.18, 4.6), Vector3(0.0, 3.82, 5.8), m_accent, false, false)
	for px: float in [-2.8, 2.8]:
		_box(lg, Vector3(0.45, 3.4, 0.45), Vector3(px, 1.86, 7.45), m_trim, true, true)
	_box(lg, Vector3(3.4, 2.7, 0.16), Vector3(0.0, 1.52, 4.72), m_glass, false, false)
	_box(lg, Vector3(0.14, 2.7, 0.22), Vector3(0.0, 1.52, 4.76), m_wood, false, false)
	# Suite balconies & framed windows across floors 1–3
	for fy: float in [3.71, 6.81, 9.91]:
		for bx: float in [-6.2, -3.2, 3.2, 6.2]:
			_box(lg, Vector3(2.5, 0.18, 1.25), Vector3(bx, fy, 4.30), m_stone, false, false)
			_box(lg, Vector3(2.5, 0.34, 0.16), Vector3(bx, fy + 0.26, 4.88), m_trim, false, false)
			_box(lg, Vector3(2.5, 0.08, 0.08), Vector3(bx, fy + 0.92, 4.88), m_glass, false, false)
			_box(lg, Vector3(1.55, 2.15, 0.16), Vector3(bx, fy + 1.08, 3.74), m_glass, false, false)
			_box(lg, Vector3(1.75, 2.30, 0.10), Vector3(bx, fy + 1.15, 3.70), m_trim, false, false)
	# Side & rear windows
	for fy: float in [2.0, 5.1, 8.2, 11.3]:
		for rx: float in [-6.4, -2.0, 2.0, 6.4]:
			_box(lg, Vector3(1.6, 1.35, 0.16), Vector3(rx, fy, -7.74), m_glass, false, false)
			_box(lg, Vector3(1.85, 0.14, 0.45), Vector3(rx, fy + 0.78, -7.90), m_trim, false, false)
	# Rooftop parapet, water tanks & crisp sign board
	_box(lg, Vector3(19.8, 0.95, 0.35), Vector3(0.0, 13.55, 3.75), m_trim, false, false)
	_box(lg, Vector3(19.8, 0.95, 0.35), Vector3(0.0, 13.55, -7.75), m_trim, false, false)
	for tx: float in [-6.5, 6.5]:
		_box(lg, Vector3(1.4, 1.3, 1.4), Vector3(tx, 13.75, -4.5), m_stone, false, false)
	_sign_board(lg, sign_tex, Vector2(9.8, 2.45), Vector3(0.0, 15.65, 3.85), 0.0, m_accent)


static func build_delta_diner(parent: Node3D, pos: Vector3, plaster_tex: Texture2D, plaster_nor: Texture2D, tile_tex: Texture2D, tile_nor: Texture2D, sign_tex: Texture2D) -> void:
	var dd: Node3D = Node3D.new()
	dd.name = "DeltaDiner"
	dd.position = pos
	parent.add_child(dd)

	var m_wall: StandardMaterial3D = _tri_mat(Color(0.92, 0.84, 0.70, 1.0), plaster_tex, plaster_nor, 0.86)
	var m_accent: StandardMaterial3D = _tri_mat(Color(0.20, 0.48, 0.32, 1.0), plaster_tex, plaster_nor, 0.84)
	var m_tile: StandardMaterial3D = _tri_mat(Color(0.96, 0.84, 0.78, 1.0), tile_tex, tile_nor, 0.78)
	var m_wood: StandardMaterial3D = _flat_mat(Color(0.38, 0.22, 0.10, 1.0), 0.68, 0.0)
	var m_stone: StandardMaterial3D = _flat_mat(Color(0.42, 0.40, 0.36, 1.0), 0.88, 0.04)
	var m_glass: StandardMaterial3D = _flat_mat(Color(0.96, 0.82, 0.56, 1.0), 0.24, 0.15)
	m_glass.emission_enabled = true; m_glass.emission = Color(1.0, 0.76, 0.38, 1.0); m_glass.emission_energy_multiplier = 0.65

	_box(dd, Vector3(28.0, 0.14, 22.0), Vector3(0.0, 0.07, 0.0), m_stone, false, true)
	# Main dining hall + raised tiled hip/gable roof
	_box(dd, Vector3(17.4, 4.6, 10.6), Vector3(0.0, 2.44, -2.2), m_wall, true, true)
	_box(dd, Vector3(18.0, 0.95, 11.2), Vector3(0.0, 0.62, -2.2), m_accent, false, false)
	_gable_box_roof(dd, Vector3(0.0, 4.74, -2.2), Vector3(19.2, 1.85, 12.6), m_tile)
	# Front wrap-around veranda canopy w/ timber posts
	_box(dd, Vector3(18.6, 0.24, 4.2), Vector3(0.0, 3.35, 4.9), m_tile, true, false)
	for px: float in [-8.2, -4.1, 0.0, 4.1, 8.2]:
		_box(dd, Vector3(0.24, 3.22, 0.24), Vector3(px, 1.74, 6.65), m_wood, true, true)
	# Wide warm dining bay windows + double teak entrance door
	_box(dd, Vector3(2.2, 2.55, 0.16), Vector3(0.0, 1.42, 3.12), m_wood, false, false)
	for wx: float in [-5.4, -2.8, 2.8, 5.4]:
		_box(dd, Vector3(2.0, 1.85, 0.16), Vector3(wx, 1.98, 3.12), m_glass, false, false)
		_box(dd, Vector3(2.18, 0.16, 0.22), Vector3(wx, 2.94, 3.15), m_wood, false, false)
	# Kitchen chimney at rear
	_box(dd, Vector3(1.2, 3.8, 1.2), Vector3(-6.2, 5.8, -5.8), m_stone, true, false)
	# Outdoor front dining tables & benches
	for tx: float in [-5.8, -2.2, 2.2, 5.8]:
		_box(dd, Vector3(1.4, 0.78, 0.85), Vector3(tx, 0.52, 5.2), m_wood, false, true)
		_box(dd, Vector3(1.4, 0.44, 0.32), Vector3(tx, 0.34, 4.45), m_wood, false, false)
		_box(dd, Vector3(1.4, 0.44, 0.32), Vector3(tx, 0.34, 5.95), m_wood, false, false)
	_sign_board(dd, sign_tex, Vector2(9.2, 2.2), Vector3(0.0, 6.55, 3.65), 0.0, m_accent)


static func build_petrol_bunk(parent: Node3D, pos: Vector3, yaw_deg: float, plaster_tex: Texture2D, plaster_nor: Texture2D) -> void:
	var pb: Node3D = Node3D.new()
	pb.name = "MarudhamFuels"
	pb.position = pos; pb.rotation_degrees.y = yaw_deg
	parent.add_child(pb)

	var m_orange: StandardMaterial3D = _flat_mat(Color(0.92, 0.40, 0.10, 1.0), 0.42, 0.18)
	var m_green: StandardMaterial3D = _flat_mat(Color(0.10, 0.46, 0.24, 1.0), 0.42, 0.18)
	var m_white: StandardMaterial3D = _tri_mat(Color(0.94, 0.94, 0.92, 1.0), plaster_tex, plaster_nor, 0.78)
	var m_steel: StandardMaterial3D = _flat_mat(Color(0.26, 0.28, 0.30, 1.0), 0.46, 0.65)
	var m_pad: StandardMaterial3D = _flat_mat(Color(0.36, 0.36, 0.35, 1.0), 0.90, 0.02)
	var m_glass: StandardMaterial3D = _flat_mat(Color(0.12, 0.22, 0.32, 1.0), 0.14, 0.65)
	var m_glow: StandardMaterial3D = _flat_mat(Color(1.0, 0.96, 0.86, 1.0), 0.25, 0.0)
	m_glow.emission_enabled = true; m_glow.emission = Color(1.0, 0.94, 0.80, 1.0); m_glow.emission_energy_multiplier = 1.8

	# Concrete apron drive-in pad
	_box(pb, Vector3(24.0, 0.12, 22.0), Vector3(0.0, 0.06, 0.0), m_pad, false, true)
	# Canopy roof + striped brand fascia + glowing soffit lights
	_box(pb, Vector3(17.2, 0.65, 11.4), Vector3(0.0, 5.45, 2.2), m_white, true, false)
	_box(pb, Vector3(17.6, 0.56, 11.8), Vector3(0.0, 5.88, 2.2), m_orange, false, false)
	_box(pb, Vector3(17.7, 0.28, 11.9), Vector3(0.0, 5.46, 2.2), m_green, false, false)
	for lx: float in [-5.2, 0.0, 5.2]:
		_box(pb, Vector3(1.6, 0.08, 0.55), Vector3(lx, 5.08, 2.2), m_glow, false, false)
	# 4 canopy steel columns + 3 pump islands with dispenser kiosks
	for ix: float in [-5.2, 0.0, 5.2]:
		_box(pb, Vector3(1.6, 0.30, 5.8), Vector3(ix, 0.22, 2.2), m_white, false, true)
		_box(pb, Vector3(0.46, 5.0, 0.46), Vector3(ix, 2.75, 0.2), m_steel, true, true)
		_box(pb, Vector3(0.46, 5.0, 0.46), Vector3(ix, 2.75, 4.2), m_steel, true, true)
		_box(pb, Vector3(0.92, 1.85, 0.56), Vector3(ix, 1.24, 2.2), m_orange, true, true)
		_box(pb, Vector3(0.76, 0.42, 0.60), Vector3(ix, 1.65, 2.2), m_glass, false, false)
	# Office cabin at rear with glass front & door
	_box(pb, Vector3(14.0, 3.8, 5.6), Vector3(0.0, 2.02, -6.2), m_white, true, true)
	_box(pb, Vector3(14.6, 0.42, 6.2), Vector3(0.0, 4.02, -6.0), m_green, false, false)
	_box(pb, Vector3(5.2, 2.1, 0.16), Vector3(-2.4, 1.55, -3.38), m_glass, false, false)
	_box(pb, Vector3(1.4, 2.35, 0.16), Vector3(3.4, 1.28, -3.38), m_orange, false, false)
	# Road-side price totem pylon
	_box(pb, Vector3(1.6, 6.8, 0.65), Vector3(-9.8, 3.5, 8.2), m_green, true, true)
	_box(pb, Vector3(1.72, 1.85, 0.72), Vector3(-9.8, 5.8, 8.2), m_orange, false, false)
	_box(pb, Vector3(1.36, 1.45, 0.74), Vector3(-9.8, 3.95, 8.2), m_steel, false, false)
	for py: float in [4.32, 3.92, 3.52]:
		_box(pb, Vector3(1.12, 0.22, 0.78), Vector3(-9.8, py, 8.2), m_glow, false, false)


static func build_hospital(parent: Node3D, pos: Vector3, yaw_deg: float, plaster_tex: Texture2D, plaster_nor: Texture2D) -> void:
	var h: Node3D = Node3D.new()
	h.name = "KaveriHospital"
	h.position = pos; h.rotation_degrees.y = yaw_deg
	parent.add_child(h)

	var m_white: StandardMaterial3D = _tri_mat(Color(0.95, 0.96, 0.96, 1.0), plaster_tex, plaster_nor, 0.78)
	var m_teal: StandardMaterial3D = _tri_mat(Color(0.14, 0.50, 0.54, 1.0), plaster_tex, plaster_nor, 0.80)
	var m_red: StandardMaterial3D = _flat_mat(Color(0.84, 0.14, 0.14, 1.0), 0.35, 0.05)
	var m_glass: StandardMaterial3D = _flat_mat(Color(0.12, 0.24, 0.34, 1.0), 0.12, 0.65)
	var m_stone: StandardMaterial3D = _flat_mat(Color(0.42, 0.43, 0.44, 1.0), 0.86, 0.04)

	_box(h, Vector3(30.0, 0.16, 26.0), Vector3(0.0, 0.08, 0.0), m_stone, false, true)
	# 3-story main clinical wing
	_box(h, Vector3(22.4, 10.6, 11.8), Vector3(0.0, 5.46, -2.4), m_white, true, true)
	for fy: float in [3.65, 7.15, 10.85]:
		_box(h, Vector3(23.1, 0.36, 12.6), Vector3(0.0, fy, -2.4), m_teal, false, false)
	# Ambulance portico canopy + glowing red cross emblem
	_box(h, Vector3(7.6, 0.45, 5.4), Vector3(0.0, 3.85, 6.2), m_white, true, false)
	_box(h, Vector3(7.8, 0.22, 5.6), Vector3(0.0, 4.12, 6.2), m_teal, false, false)
	for px: float in [-3.1, 3.1]:
		_box(h, Vector3(0.48, 3.65, 0.48), Vector3(px, 1.98, 8.3), m_teal, true, true)
	# Red Cross on portico & rooftop parapet
	for rc_pos: Vector3 in [Vector3(0.0, 4.55, 8.92), Vector3(0.0, 12.15, 3.72)]:
		_box(h, Vector3(1.5, 0.42, 0.16), rc_pos, m_red, false, false)
		_box(h, Vector3(0.42, 1.5, 0.16), rc_pos, m_red, false, false)
	# Sliding glass entrance + rows of clinical windows w/ sunshades
	_box(h, Vector3(4.0, 2.7, 0.18), Vector3(0.0, 1.52, 3.56), m_glass, false, false)
	for fy: float in [2.1, 5.4, 8.9]:
		for wx: float in [-8.6, -5.6, -2.6, 2.6, 5.6, 8.6]:
			if fy < 3.0 and absf(wx) < 3.0:
				continue
			_box(h, Vector3(1.9, 1.45, 0.16), Vector3(wx, fy, 3.56), m_glass, false, false)
			_box(h, Vector3(2.2, 0.14, 0.44), Vector3(wx, fy + 0.84, 3.72), m_teal, false, false)
			_box(h, Vector3(1.9, 1.45, 0.16), Vector3(wx, fy, -8.36), m_glass, false, false)
	# Rooftop parapet & HVAC boxes
	_box(h, Vector3(22.6, 0.88, 0.35), Vector3(0.0, 11.45, 3.35), m_white, false, false)
	_box(h, Vector3(22.6, 0.88, 0.35), Vector3(0.0, 11.45, -8.15), m_white, false, false)
	_box(h, Vector3(2.4, 1.4, 1.8), Vector3(-6.2, 11.7, -4.5), m_stone, false, false)
	_box(h, Vector3(2.4, 1.4, 1.8), Vector3(6.2, 11.7, -4.5), m_stone, false, false)
	# Compound wall w/ wide ambulance gate
	_compound_wall(h, 29.0, 25.0, 1.35, 8.0, m_white, m_teal)


static func build_police_station(parent: Node3D, pos: Vector3, yaw_deg: float, plaster_tex: Texture2D, plaster_nor: Texture2D) -> void:
	var ps: Node3D = Node3D.new()
	ps.name = "MarudhamPoliceStation"
	ps.position = pos; ps.rotation_degrees.y = yaw_deg
	parent.add_child(ps)

	var m_khaki: StandardMaterial3D = _tri_mat(Color(0.84, 0.76, 0.60, 1.0), plaster_tex, plaster_nor, 0.84)
	var m_blue: StandardMaterial3D = _flat_mat(Color(0.12, 0.24, 0.54, 1.0), 0.50, 0.12)
	var m_red: StandardMaterial3D = _flat_mat(Color(0.76, 0.14, 0.14, 1.0), 0.48, 0.10)
	var m_trim: StandardMaterial3D = _tri_mat(Color(0.94, 0.92, 0.88, 1.0), plaster_tex, plaster_nor, 0.82)
	var m_wood: StandardMaterial3D = _flat_mat(Color(0.32, 0.19, 0.10, 1.0), 0.70, 0.0)
	var m_glass: StandardMaterial3D = _flat_mat(Color(0.12, 0.18, 0.26, 1.0), 0.16, 0.58)
	var m_stone: StandardMaterial3D = _flat_mat(Color(0.42, 0.40, 0.36, 1.0), 0.88, 0.04)

	_box(ps, Vector3(26.0, 0.16, 22.0), Vector3(0.0, 0.08, 0.0), m_stone, false, true)
	# 2-story station with blue/red Tamil Nadu police band
	_box(ps, Vector3(17.8, 7.2, 10.6), Vector3(0.0, 3.76, -2.0), m_khaki, true, true)
	_box(ps, Vector3(18.2, 0.45, 11.0), Vector3(0.0, 3.85, -2.0), m_blue, false, false)
	_box(ps, Vector3(18.2, 0.22, 11.0), Vector3(0.0, 4.20, -2.0), m_red, false, false)
	_box(ps, Vector3(18.6, 0.36, 11.4), Vector3(0.0, 7.54, -2.0), m_trim, false, false)
	# Rooftop Police Station badge signboard + parapet
	_box(ps, Vector3(18.2, 0.65, 0.30), Vector3(0.0, 8.0, 3.2), m_trim, false, false)
	_box(ps, Vector3(7.4, 1.45, 0.28), Vector3(0.0, 8.9, 3.22), m_blue, false, false)
	_box(ps, Vector3(7.6, 0.26, 0.32), Vector3(0.0, 9.6, 3.22), m_red, false, false)
	# Raised colonnade veranda & entry steps
	_box(ps, Vector3(16.6, 0.46, 3.2), Vector3(0.0, 0.30, 4.8), m_stone, false, true)
	_box(ps, Vector3(17.0, 0.28, 3.5), Vector3(0.0, 3.68, 4.9), m_trim, true, false)
	for px: float in [-7.2, -3.6, 0.0, 3.6, 7.2]:
		_box(ps, Vector3(0.38, 3.25, 0.38), Vector3(px, 2.08, 6.2), m_trim, true, true)
	_box(ps, Vector3(2.2, 2.6, 0.18), Vector3(0.0, 1.65, 3.35), m_wood, false, false)
	for fy: float in [2.1, 5.5]:
		for wx: float in [-6.2, -3.1, 3.1, 6.2]:
			_box(ps, Vector3(1.5, 1.35, 0.16), Vector3(wx, fy, 3.35), m_glass, false, false)
			_box(ps, Vector3(1.8, 0.14, 0.45), Vector3(wx, fy + 0.78, 3.52), m_trim, false, false)
	# Rooftop radio antenna mast & flagstaff
	_box(ps, Vector3(0.18, 6.5, 0.18), Vector3(5.6, 10.9, -4.2), m_stone, true, false)
	_box(ps, Vector3(0.14, 7.2, 0.14), Vector3(-9.2, 3.7, 7.6), m_trim, true, true)
	_box(ps, Vector3(1.6, 0.95, 0.08), Vector3(-8.4, 6.7, 7.6), m_blue, false, false)
	_compound_wall(ps, 25.0, 21.0, 1.45, 6.2, m_khaki, m_blue)


static func build_school(parent: Node3D, pos: Vector3, yaw_deg: float, plaster_tex: Texture2D, plaster_nor: Texture2D, tile_tex: Texture2D, tile_nor: Texture2D) -> void:
	var sc: Node3D = Node3D.new()
	sc.name = "MarudhamSchool"
	sc.position = pos; sc.rotation_degrees.y = yaw_deg
	parent.add_child(sc)

	var m_ochre: StandardMaterial3D = _tri_mat(Color(0.88, 0.72, 0.48, 1.0), plaster_tex, plaster_nor, 0.86)
	var m_trim: StandardMaterial3D = _tri_mat(Color(0.94, 0.91, 0.84, 1.0), plaster_tex, plaster_nor, 0.82)
	var m_tile: StandardMaterial3D = _tri_mat(Color(0.95, 0.82, 0.76, 1.0), tile_tex, tile_nor, 0.78)
	var m_wood: StandardMaterial3D = _flat_mat(Color(0.36, 0.22, 0.10, 1.0), 0.70, 0.0)
	var m_glass: StandardMaterial3D = _flat_mat(Color(0.14, 0.20, 0.26, 1.0), 0.18, 0.50)
	var m_stone: StandardMaterial3D = _flat_mat(Color(0.46, 0.44, 0.38, 1.0), 0.88, 0.02)

	# Courtyard assembly ground
	_box(sc, Vector3(40.0, 0.12, 34.0), Vector3(0.0, 0.06, 0.0), m_stone, false, true)
	# U-shaped 2-story school campus (main north block + east & west wings)
	_box(sc, Vector3(32.0, 7.6, 8.6), Vector3(0.0, 3.92, -8.5), m_ochre, true, true)
	_gable_box_roof(sc, Vector3(0.0, 7.72, -8.5), Vector3(33.4, 2.0, 10.2), m_tile)
	for side_x: float in [-11.8, 11.8]:
		_box(sc, Vector3(8.4, 7.2, 13.5), Vector3(side_x, 3.72, 2.2), m_ochre, true, true)
		_box(sc, Vector3(8.8, 0.32, 13.9), Vector3(side_x, 3.78, 2.2), m_trim, false, false)
		_gable_box_roof(sc, Vector3(side_x, 7.32, 2.2), Vector3(9.6, 1.6, 14.8), m_tile)
		# Front-facing classroom windows & chajja hoods on BOTH wings!
		for fy: float in [2.1, 5.4]:
			for ox: float in [-2.05, 2.05]:
				_box(sc, Vector3(1.65, 1.38, 0.16), Vector3(side_x + ox, fy, 8.98), m_glass, false, false)
				_box(sc, Vector3(1.92, 0.14, 0.44), Vector3(side_x + ox, fy + 0.80, 9.14), m_trim, false, false)
			for oz: float in [-2.2, 2.2, 6.2]:
				var sx_out: float = side_x + (4.24 if side_x > 0.0 else -4.24)
				_box(sc, Vector3(0.16, 1.35, 1.6), Vector3(sx_out, fy, oz), m_glass, false, false)
	# Covered corridor colonnade pillars along main block
	_box(sc, Vector3(26.0, 0.28, 2.6), Vector3(0.0, 3.90, -3.2), m_trim, false, false)
	for px: float in [-7.5, -3.8, 0.0, 3.8, 7.5]:
		_box(sc, Vector3(0.36, 7.4, 0.36), Vector3(px, 3.82, -2.2), m_trim, true, true)
	# Classroom windows & doors
	for wx: float in [-9.0, -5.0, -1.0, 3.0, 7.0]:
		_box(sc, Vector3(1.85, 1.45, 0.16), Vector3(wx, 2.0, -4.18), m_glass, false, false)
		_box(sc, Vector3(1.85, 1.45, 0.16), Vector3(wx, 5.5, -4.18), m_glass, false, false)
	_box(sc, Vector3(2.2, 2.6, 0.18), Vector3(0.0, 1.42, -4.18), m_wood, false, false)
	# Central assembly flagpole
	_box(sc, Vector3(1.4, 0.55, 1.4), Vector3(0.0, 0.36, 5.2), m_trim, false, true)
	_box(sc, Vector3(0.14, 9.2, 0.14), Vector3(0.0, 4.9, 5.2), m_trim, true, true)
	_compound_wall(sc, 39.0, 33.0, 1.50, 7.6, m_ochre, m_trim)


static func build_garage(parent: Node3D, pos: Vector3, yaw_deg: float, plaster_tex: Texture2D, plaster_nor: Texture2D) -> void:
	var g: Node3D = Node3D.new()
	g.name = "DeltaAutoWorks"
	g.position = pos; g.rotation_degrees.y = yaw_deg
	parent.add_child(g)

	var m_wall: StandardMaterial3D = _tri_mat(Color(0.80, 0.78, 0.72, 1.0), plaster_tex, plaster_nor, 0.88)
	var m_roof: StandardMaterial3D = _flat_mat(Color(0.24, 0.34, 0.42, 1.0), 0.70, 0.24)
	var m_yellow: StandardMaterial3D = _flat_mat(Color(0.92, 0.72, 0.14, 1.0), 0.45, 0.12)
	var m_dark: StandardMaterial3D = _flat_mat(Color(0.14, 0.15, 0.16, 1.0), 0.82, 0.15)
	var m_pad: StandardMaterial3D = _flat_mat(Color(0.36, 0.36, 0.35, 1.0), 0.90, 0.04)
	var m_glass: StandardMaterial3D = _flat_mat(Color(0.12, 0.20, 0.28, 1.0), 0.16, 0.60)

	_box(g, Vector3(24.0, 0.14, 20.0), Vector3(0.0, 0.07, 0.0), m_pad, false, true)
	# Workshop rear & side walls (open service bay facing +Z!)
	_box(g, Vector3(14.8, 5.4, 0.65), Vector3(-2.6, 2.84, -6.2), m_wall, true, true)
	_box(g, Vector3(0.65, 5.4, 10.6), Vector3(-9.7, 2.84, -1.2), m_wall, true, true)
	_box(g, Vector3(0.65, 5.4, 10.6), Vector3(4.5, 2.84, -1.2), m_wall, true, true)
	# Sloped corrugated metal shed roof + signboard fascia
	_gable_box_roof(g, Vector3(-2.6, 5.54, -1.2), Vector3(15.6, 1.65, 11.4), m_roof)
	_box(g, Vector3(15.2, 0.92, 0.36), Vector3(-2.6, 5.10, 4.18), m_yellow, false, false)
	# Bay divider column + half-closed shutter on left bay
	_box(g, Vector3(0.45, 5.0, 0.45), Vector3(-2.6, 2.64, 3.85), m_yellow, true, true)
	_box(g, Vector3(6.4, 2.2, 0.14), Vector3(-6.1, 3.7, 3.92), m_dark, false, false)
	# Adjacent office cabin
	_box(g, Vector3(6.6, 3.6, 8.8), Vector3(8.0, 1.94, -1.6), m_wall, true, true)
	_box(g, Vector3(7.2, 0.32, 9.4), Vector3(8.0, 3.86, -1.6), m_yellow, false, false)
	_box(g, Vector3(3.2, 1.6, 0.16), Vector3(8.0, 1.9, 2.82), m_glass, false, false)
	# Stacked spare tires & oil drum props
	for tpos: Vector3 in [Vector3(-8.4, 0.38, 1.8), Vector3(-8.4, 0.88, 1.8), Vector3(3.2, 0.38, 2.6)]:
		var cm: CylinderMesh = CylinderMesh.new(); cm.top_radius = 0.42; cm.bottom_radius = 0.42; cm.height = 0.36; cm.radial_segments = 12; cm.material = m_dark
		var mi: MeshInstance3D = MeshInstance3D.new(); mi.mesh = cm; mi.position = tpos; g.add_child(mi)
	_compound_wall(g, 23.0, 19.0, 1.25, 10.2, m_wall, m_yellow)


# ---------------------------------------------------------------------------
# SHARED LANDMARK HELPERS
# ---------------------------------------------------------------------------
static func _compound_wall(parent: Node3D, w: float, d: float, h: float, gate_w: float, m_wall: Material, m_cap: Material) -> void:
	var hw: float = w * 0.5
	var hd: float = d * 0.5
	_box(parent, Vector3(0.32, h, d), Vector3(-hw, h * 0.5, 0.0), m_wall, true, true)
	_box(parent, Vector3(0.42, 0.16, d + 0.1), Vector3(-hw, h + 0.08, 0.0), m_cap, false, false)
	_box(parent, Vector3(0.32, h, d), Vector3(hw, h * 0.5, 0.0), m_wall, true, true)
	_box(parent, Vector3(0.42, 0.16, d + 0.1), Vector3(hw, h + 0.08, 0.0), m_cap, false, false)
	_box(parent, Vector3(w, h, 0.32), Vector3(0.0, h * 0.5, -hd), m_wall, true, true)
	_box(parent, Vector3(w + 0.1, 0.16, 0.42), Vector3(0.0, h + 0.08, -hd), m_cap, false, false)
	var seg_w: float = maxf(1.2, (w - gate_w) * 0.5)
	for s: float in [-1.0, 1.0]:
		var sx: float = s * (gate_w * 0.5 + seg_w * 0.5)
		_box(parent, Vector3(seg_w, h, 0.32), Vector3(sx, h * 0.5, hd), m_wall, true, true)
		_box(parent, Vector3(seg_w + 0.1, 0.16, 0.42), Vector3(sx, h + 0.08, hd), m_cap, false, false)
		_box(parent, Vector3(0.56, h + 0.45, 0.56), Vector3(s * (gate_w * 0.5 + 0.2), (h + 0.45) * 0.5, hd), m_cap, true, true)


static func _gable_box_roof(parent: Node3D, base_center: Vector3, sz: Vector3, mat: Material) -> void:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	BuildingArchetypes._gable_roof(st, Vector3.ZERO, sz, 0.22)
	var mesh: ArrayMesh = st.commit()
	mesh.surface_set_material(0, mat)
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = mesh; mi.position = base_center
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(mi)


static func _sign_board(parent: Node3D, tex: Texture2D, sz: Vector2, pos: Vector3, yaw_deg: float, back_mat: Material) -> void:
	_box(parent, Vector3(sz.x + 0.35, sz.y + 0.35, 0.24), pos, back_mat, false, false)
	if tex == null:
		return
	var sm: StandardMaterial3D = StandardMaterial3D.new()
	sm.albedo_texture = tex
	sm.roughness = 0.45
	sm.cull_mode = BaseMaterial3D.CULL_BACK
	var qm: QuadMesh = QuadMesh.new(); qm.size = sz; qm.material = sm
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = qm; mi.position = pos + Vector3(0.0, 0.0, 0.14); mi.rotation_degrees.y = yaw_deg
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)


static func _box(parent: Node3D, sz: Vector3, pos: Vector3, mat: Material, cast_sh: bool, collide: bool) -> void:
	var bm: BoxMesh = BoxMesh.new(); bm.size = sz; bm.material = mat
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = bm; mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_sh else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	if collide:
		var sb: StaticBody3D = StaticBody3D.new()
		sb.collision_layer = 1; sb.collision_mask = 0; sb.position = pos
		var cs: CollisionShape3D = CollisionShape3D.new()
		var bs: BoxShape3D = BoxShape3D.new(); bs.size = sz
		cs.shape = bs; sb.add_child(cs); parent.add_child(sb)


static func _tri_mat(col: Color, diff: Texture2D, nor: Texture2D, rough: float) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = col
	if diff != null: m.albedo_texture = diff
	if nor != null:
		m.normal_enabled = true; m.normal_texture = nor; m.normal_scale = 0.65
	m.uv1_triplanar = true; m.uv1_scale = Vector3(0.28, 0.28, 0.28)
	m.roughness = rough; m.cull_mode = BaseMaterial3D.CULL_BACK
	return m


static func _flat_mat(col: Color, rough: float, metal: float) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = col; m.roughness = rough; m.metallic = metal
	m.cull_mode = BaseMaterial3D.CULL_BACK
	return m
