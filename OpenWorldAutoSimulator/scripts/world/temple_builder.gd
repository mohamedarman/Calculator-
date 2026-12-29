class_name TempleBuilder
extends RefCounted
## Builds a solid, closed, backface-culled, properly UV-mapped (world-space triplanar),
## fully walkable South Indian Dravidian Temple Complex inside MarudhamMapData.TEMPLE_RECT.
## Zero floating/stretched polygons, exact per-wall/per-pillar colliders, wide 6.0 m East Gate
## opening directly into the courtyard, pillared Mandapam hall, and central Vimanam sanctum.


static func build_temple(parent: Node3D, stone_tex: Texture2D, stone_nor: Texture2D, plaster_tex: Texture2D, plaster_nor: Texture2D) -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "MarudhamTempleComplex"
	parent.add_child(root)

	var r: Rect2 = MarudhamMapData.TEMPLE_RECT # x: -112..-48, z: -44..+16, center z = -14
	var cx: float = r.position.x + r.size.x * 0.5 # -80.0
	var cz: float = r.position.y + r.size.y * 0.5 # -14.0
	var gate_x: float = r.end.x # -48.0

	var m_granite: StandardMaterial3D = _triplanar_mat(Color(0.76, 0.72, 0.65, 1.0), stone_tex, stone_nor, 0.88, 0.0, 0.25)
	var m_granite_dark: StandardMaterial3D = _triplanar_mat(Color(0.54, 0.50, 0.46, 1.0), stone_tex, stone_nor, 0.90, 0.0, 0.25)
	var m_floor: StandardMaterial3D = _triplanar_mat(Color(0.72, 0.68, 0.60, 1.0), stone_tex, stone_nor, 0.84, 0.0, 0.22)
	var m_white: StandardMaterial3D = _triplanar_mat(Color(0.92, 0.88, 0.82, 1.0), plaster_tex, plaster_nor, 0.86, 0.0, 0.30)
	var m_red: StandardMaterial3D = _triplanar_mat(Color(0.68, 0.19, 0.14, 1.0), plaster_tex, plaster_nor, 0.84, 0.0, 0.30)
	var m_gold: StandardMaterial3D = _flat_mat(Color(0.92, 0.72, 0.20, 1.0), 0.28, 0.78)
	var m_wood: StandardMaterial3D = _flat_mat(Color(0.32, 0.19, 0.10, 1.0), 0.78, 0.0)
	var m_glow: StandardMaterial3D = StandardMaterial3D.new()
	m_glow.albedo_color = Color(1.0, 0.86, 0.46, 1.0)
	m_glow.emission_enabled = true; m_glow.emission = Color(1.0, 0.68, 0.22, 1.0); m_glow.emission_energy_multiplier = 3.2

	# 1. Solid raised granite courtyard floor (top at y = 0.10, walkable across entire TEMPLE_RECT)
	_solid_box(root, "CourtyardFloor", Vector3(r.size.x, 0.20, r.size.y), Vector3(cx, 0.0, cz), m_floor, false, true)
	# Smooth sloped granite ramp bridging Temple Lane (y=0.062) flush into East Gate (y=0.10)
	_solid_ramp_x(root, "GateApproachSlab", Vector3(gate_x + 3.2, 0.06, cz), Vector3(gate_x - 0.1, 0.10, cz), 8.8, m_floor)

	# 2. Solid closed perimeter walls with traditional TN red & white Tirunam stripes + stone coping caps
	var wall_h: float = 4.2
	var wt: float = 1.2
	# North & South walls
	_striped_wall(root, "WallNorth", Vector3(r.size.x, wall_h, wt), Vector3(cx, wall_h * 0.5, r.position.y + wt * 0.5), m_white, m_red, m_granite_dark, false)
	_striped_wall(root, "WallSouth", Vector3(r.size.x, wall_h, wt), Vector3(cx, wall_h * 0.5, r.end.y - wt * 0.5), m_white, m_red, m_granite_dark, false)
	# West wall
	_striped_wall(root, "WallWest", Vector3(wt, wall_h, r.size.y), Vector3(r.position.x + wt * 0.5, wall_h * 0.5, cz), m_white, m_red, m_granite_dark, true)
	# East wall split cleanly around the Gatehouse wings (z = -21.8..-6.2 occupied by Gatehouse)
	var north_seg_len: float = 22.2 # -44.0 to -21.8
	_striped_wall(root, "WallEastNorth", Vector3(wt, wall_h, north_seg_len), Vector3(gate_x - wt * 0.5, wall_h * 0.5, r.position.y + north_seg_len * 0.5), m_white, m_red, m_granite_dark, true)
	var south_seg_len: float = 22.2 # -6.2 to +16.0
	_striped_wall(root, "WallEastSouth", Vector3(wt, wall_h, south_seg_len), Vector3(gate_x - wt * 0.5, wall_h * 0.5, r.end.y - south_seg_len * 0.5), m_white, m_red, m_granite_dark, true)

	# Solid corner buttress pillars (cleanly seals every perimeter corner inside & out)
	for cp: Vector3 in [
		Vector3(r.position.x + 0.7, 2.35, r.position.y + 0.7),
		Vector3(r.position.x + 0.7, 2.35, r.end.y - 0.7),
		Vector3(gate_x - 0.7, 2.35, r.position.y + 0.7),
		Vector3(gate_x - 0.7, 2.35, r.end.y - 0.7),
	]:
		_solid_box(root, "CornerPillar", Vector3(1.9, 4.7, 1.9), cp, m_granite, true, true)
		_solid_box(root, "CornerCap", Vector3(2.2, 0.35, 2.2), cp + Vector3(0.0, 2.45, 0.0), m_granite_dark, false, false)

	# 3. SOLID WALKABLE EAST GATEHOUSE + 7-TIER DRAVIDIAN RAJAGOPURAM
	# Wide open walkthrough corridor: 6.0 m wide (z = -17.0..-11.0) × 5.2 m tall (y = 0.1..5.3)
	_build_gopuram_gatehouse(root, Vector3(gate_x, 0.0, cz), m_granite, m_granite_dark, m_gold, m_wood, m_glow, plaster_tex, plaster_nor)

	# 4. Walkable Courtyard Central Axis: Brass Flagstaff (Dhvajastambham) & Balipeetham offset cleanly or wide clear flanking aisles
	_build_flagstaff(root, Vector3(-60.5, 0.10, cz), m_granite, m_gold)
	for lp: Vector3 in [Vector3(-56.0, 0.10, cz - 4.4), Vector3(-56.0, 0.10, cz + 4.4)]:
		_build_stone_lamp(root, lp, m_granite_dark, m_glow)

	# 5. WALKABLE INNER PILLARED MANDAPAM HALL (x = -88..-66, z = -25..-3)
	# Wide open aisles (6 m central aisle!), 16 solid carved granite pillars, solid flat slab roof!
	_build_mandapam_hall(root, -77.0, cz, m_granite, m_granite_dark, m_white, m_red, m_glow)

	# 6. MAIN SANCTUM (GARBHAGRIHA) SHRINE & GOLDEN VIMANAM (x = -104..-88, z = -22..-6)
	_build_sanctum_shrine(root, -96.0, cz, m_granite, m_granite_dark, m_white, m_gold, m_glow, plaster_tex, plaster_nor)

	return root


static func _build_gopuram_gatehouse(parent: Node3D, pos: Vector3, m_granite: Material, m_dark: Material, m_gold: Material, m_wood: Material, m_glow: Material, p_tex: Texture2D, p_nor: Texture2D) -> void:
	var gop: Node3D = Node3D.new()
	gop.name = "RajagopuramGatehouse"
	gop.position = pos
	parent.add_child(gop)

	# Solid left & right wing piers (depth 9.2 m along X, width 4.8 m each along Z, leaves EXACT 6.0 m open gate!)
	_solid_box(gop, "GateWingNorth", Vector3(9.2, 7.6, 4.8), Vector3(0.0, 3.8, -5.4), m_granite, true, true)
	_solid_box(gop, "GateWingSouth", Vector3(9.2, 7.6, 4.8), Vector3(0.0, 3.8, 5.4), m_granite, true, true)
	# Carved decorative plinth base & inner arch jambs
	_solid_box(gop, "GatePlinthN", Vector3(9.8, 0.9, 5.2), Vector3(0.0, 0.45, -5.4), m_dark, false, false)
	_solid_box(gop, "GatePlinthS", Vector3(9.8, 0.9, 5.2), Vector3(0.0, 0.45, 5.4), m_dark, false, false)

	# Solid ceiling lintel spanning cleanly over the 6.0 m open walkway (y = 5.2 .. 7.6)
	_solid_box(gop, "GateHeaderLintel", Vector3(9.2, 2.4, 6.2), Vector3(0.0, 6.4, 0.0), m_granite, true, true)
	# Ornate wide cornice cap closing top of gatehouse cleanly
	_solid_box(gop, "GateCornice", Vector3(10.4, 0.55, 16.4), Vector3(0.0, 7.82, 0.0), m_dark, true, false)

	# Open massive carved wooden temple doors folded flush inside the gate wings (zero blocking!)
	_solid_box(gop, "OpenDoorN", Vector3(2.8, 4.4, 0.24), Vector3(-1.4, 2.3, -2.86), m_wood, false, false)
	_solid_box(gop, "OpenDoorS", Vector3(2.8, 4.4, 0.24), Vector3(-1.4, 2.3, 2.86), m_wood, false, false)

	# Interior gate ceiling lantern (warm sacred glow visible from both outside & inside!)
	var ol: OmniLight3D = OmniLight3D.new()
	ol.light_color = Color(1.0, 0.78, 0.42, 1.0)
	ol.light_energy = 2.6; ol.omni_range = 14.0; ol.shadow_enabled = false
	ol.position = Vector3(0.0, 4.7, 0.0)
	gop.add_child(ol)
	var bulb: MeshInstance3D = MeshInstance3D.new()
	var sm: SphereMesh = SphereMesh.new(); sm.radius = 0.22; sm.height = 0.28; sm.material = m_glow
	bulb.mesh = sm; bulb.position = Vector3(0.0, 4.95, 0.0)
	gop.add_child(bulb)

	# 7-Tier Dravidian Gopuram Tower seated solidly atop the cornice (closed BoxMesh tiers, crisp UVs!)
	var tier_cols: Array[Color] = [
		Color(0.84, 0.76, 0.64, 1.0), Color(0.82, 0.58, 0.44, 1.0),
		Color(0.76, 0.66, 0.44, 1.0), Color(0.46, 0.62, 0.58, 1.0),
		Color(0.84, 0.62, 0.42, 1.0), Color(0.78, 0.68, 0.50, 1.0),
		Color(0.88, 0.74, 0.48, 1.0),
	]
	var y: float = 8.1
	var w_list: Array[float] = [14.2, 12.6, 11.0, 9.5, 8.1, 6.8, 5.6]
	var d_list: Array[float] = [8.8, 7.8, 6.8, 5.9, 5.0, 4.2, 3.5]
	var h_list: Array[float] = [2.9, 2.65, 2.4, 2.15, 1.95, 1.75, 1.55]
	for t: int in range(7):
		var t_mat: StandardMaterial3D = _triplanar_mat(tier_cols[t], p_tex, p_nor, 0.85, 0.0, 0.25)
		_solid_box(gop, "GopTier%d" % t, Vector3(d_list[t], h_list[t], w_list[t]), Vector3(0.0, y + h_list[t] * 0.5, 0.0), t_mat, true, false)
		_solid_box(gop, "GopCornice%d" % t, Vector3(d_list[t] + 0.55, 0.34, w_list[t] + 0.55), Vector3(0.0, y + h_list[t] + 0.16, 0.0), m_dark, false, false)
		# Crisp East & West facing decorative pilasters / shrine niches
		var niches: int = 5 if t < 4 else 3
		for n_i: int in range(niches):
			var nz: float = lerpf(-w_list[t] * 0.35, w_list[t] * 0.35, float(n_i) / float(maxi(1, niches - 1)))
			for side_x: float in [-1.0, 1.0]:
				_solid_box(gop, "Niche", Vector3(0.36, h_list[t] * 0.72, 0.82), Vector3(side_x * (d_list[t] * 0.5 + 0.16), y + h_list[t] * 0.45, nz), m_granite, false, false)
		y += h_list[t] + 0.32

	# Barrel-vaulted Sala roof crown + 7 golden Kalasam finials
	var crown_cyl: CylinderMesh = CylinderMesh.new()
	crown_cyl.top_radius = 1.45; crown_cyl.bottom_radius = 1.45; crown_cyl.height = 5.8; crown_cyl.radial_segments = 16; crown_cyl.material = m_granite
	var cm: MeshInstance3D = MeshInstance3D.new()
	cm.name = "GopuramCrown"; cm.mesh = crown_cyl; cm.rotation_degrees.x = 90.0; cm.position = Vector3(0.0, y + 0.75, 0.0)
	gop.add_child(cm)
	for k: int in range(7):
		var km: CylinderMesh = CylinderMesh.new()
		km.top_radius = 0.05; km.bottom_radius = 0.22; km.height = 1.25; km.radial_segments = 10; km.material = m_gold
		var ki: MeshInstance3D = MeshInstance3D.new()
		ki.mesh = km; ki.position = Vector3(0.0, y + 2.55, lerpf(-2.2, 2.2, float(k) / 6.0))
		gop.add_child(ki)


static func _build_mandapam_hall(parent: Node3D, cx: float, cz: float, m_granite: Material, m_dark: Material, m_white: Material, m_red: Material, m_glow: Material) -> void:
	var mh: Node3D = Node3D.new()
	mh.name = "PillaredMandapam"
	parent.add_child(mh)
	# Slightly raised polished granite platform (top y=0.24) with smooth sloped entrance ramp from courtyard y=0.10
	_solid_box(mh, "MandapamFloor", Vector3(22.0, 0.28, 22.0), Vector3(cx, 0.10, cz), m_granite, false, true)
	_solid_ramp_x(mh, "MandapamRampE", Vector3(cx + 12.6, 0.10, cz), Vector3(cx + 10.9, 0.24, cz), 22.0, m_dark)
	_solid_ramp_x(mh, "MandapamRampW", Vector3(cx - 12.6, 0.10, cz), Vector3(cx - 10.9, 0.24, cz), 22.0, m_dark)
	_solid_ramp_z(mh, "MandapamRampN", Vector3(cx, 0.10, cz - 12.6), Vector3(cx, 0.24, cz - 10.9), 22.0, m_dark)
	_solid_ramp_z(mh, "MandapamRampS", Vector3(cx, 0.10, cz + 12.6), Vector3(cx, 0.24, cz + 10.9), 22.0, m_dark)
	# Solid flat roof slab + parapet cornice (y = 5.1 .. 6.2)
	_solid_box(mh, "MandapamRoof", Vector3(23.2, 0.75, 23.2), Vector3(cx, 5.45, cz), m_dark, true, true)
	_solid_box(mh, "MandapamParapetN", Vector3(23.2, 0.75, 0.7), Vector3(cx, 6.20, cz - 11.25), m_white, false, false)
	_solid_box(mh, "MandapamParapetS", Vector3(23.2, 0.75, 0.7), Vector3(cx, 6.20, cz + 11.25), m_white, false, false)
	_solid_box(mh, "MandapamParapetE", Vector3(0.7, 0.75, 23.2), Vector3(cx + 11.25, 6.20, cz), m_red, false, false)
	_solid_box(mh, "MandapamParapetW", Vector3(0.7, 0.75, 23.2), Vector3(cx - 11.25, 6.20, cz), m_white, false, false)

	# 16 solid carved granite pillars (4x4 grid, leaves wide 6.0 m clear central aisle between z=-17.0..-11.0!)
	for px: float in [cx - 8.5, cx - 2.8, cx + 2.8, cx + 8.5]:
		for pz: float in [cz - 8.6, cz - 3.6, cz + 3.6, cz + 8.6]:
			_solid_box(mh, "PillarBase", Vector3(1.18, 0.65, 1.18), Vector3(px, 0.56, pz), m_dark, false, false)
			_solid_box(mh, "PillarShaft", Vector3(0.84, 3.85, 0.84), Vector3(px, 2.80, pz), m_granite, true, true)
			_solid_box(mh, "PillarCap", Vector3(1.24, 0.45, 1.24), Vector3(px, 4.90, pz), m_dark, false, false)

	# Warm interior mandapam oil-lamp lighting
	for lx: float in [cx - 4.5, cx + 4.5]:
		var ol: OmniLight3D = OmniLight3D.new()
		ol.light_color = Color(1.0, 0.76, 0.38, 1.0)
		ol.light_energy = 2.8; ol.omni_range = 16.0; ol.shadow_enabled = false
		ol.position = Vector3(lx, 4.5, cz)
		mh.add_child(ol)
		var b: MeshInstance3D = MeshInstance3D.new()
		var sm: SphereMesh = SphereMesh.new(); sm.radius = 0.20; sm.height = 0.26; sm.material = m_glow
		b.mesh = sm; b.position = Vector3(lx, 4.82, cz)
		mh.add_child(b)


static func _build_sanctum_shrine(parent: Node3D, cx: float, cz: float, m_granite: Material, m_dark: Material, m_white: Material, m_gold: Material, m_glow: Material, p_tex: Texture2D, p_nor: Texture2D) -> void:
	var sh: Node3D = Node3D.new()
	sh.name = "MainSanctum"
	parent.add_child(sh)
	# Solid outer sanctum walls leaving east doorway open (4.4 m wide) with smooth ramp from Mandapam floor (y=0.24 -> 0.40)
	_solid_box(sh, "SanctumBase", Vector3(14.0, 0.40, 14.0), Vector3(cx, 0.20, cz), m_dark, true, true)
	_solid_ramp_x(sh, "SanctumRampE", Vector3(cx + 8.6, 0.24, cz), Vector3(cx + 6.9, 0.40, cz), 5.2, m_dark)
	_solid_box(sh, "SanctumWallW", Vector3(1.2, 6.2, 13.6), Vector3(cx - 6.2, 3.5, cz), m_granite, true, true)
	_solid_box(sh, "SanctumWallN", Vector3(13.6, 6.2, 1.2), Vector3(cx, 3.5, cz - 6.2), m_granite, true, true)
	_solid_box(sh, "SanctumWallS", Vector3(13.6, 6.2, 1.2), Vector3(cx, 3.5, cz + 6.2), m_granite, true, true)
	_solid_box(sh, "SanctumWallEN", Vector3(1.2, 6.2, 4.6), Vector3(cx + 6.2, 3.5, cz - 4.5), m_granite, true, true)
	_solid_box(sh, "SanctumWallES", Vector3(1.2, 6.2, 4.6), Vector3(cx + 6.2, 3.5, cz + 4.5), m_granite, true, true)
	_solid_box(sh, "SanctumLintel", Vector3(1.4, 1.8, 4.6), Vector3(cx + 6.2, 5.7, cz), m_dark, true, true)
	_solid_box(sh, "SanctumRoof", Vector3(14.6, 0.85, 14.6), Vector3(cx, 6.8, cz), m_dark, true, true)

	# Glowing altar pedestal inside the sanctum (clearly visible through east doorway!)
	_solid_box(sh, "AltarPlinth", Vector3(2.8, 1.2, 3.6), Vector3(cx - 2.6, 1.0, cz), m_white, false, true)
	var orb: MeshInstance3D = MeshInstance3D.new()
	var sm: SphereMesh = SphereMesh.new(); sm.radius = 0.55; sm.height = 1.1; sm.material = m_glow
	orb.mesh = sm; orb.position = Vector3(cx - 2.6, 2.35, cz)
	sh.add_child(orb)
	var al: OmniLight3D = OmniLight3D.new()
	al.light_color = Color(1.0, 0.72, 0.28, 1.0); al.light_energy = 3.8; al.omni_range = 14.0; al.shadow_enabled = false
	al.position = Vector3(cx - 1.2, 2.8, cz)
	sh.add_child(al)

	# 3-Tier Golden Vimanam tower directly above the Sanctum
	var y: float = 7.2
	for t: int in range(3):
		var s: float = lerpf(9.6, 5.0, float(t) / 2.0)
		var h: float = 2.4 - float(t) * 0.35
		var tm: StandardMaterial3D = _triplanar_mat(Color(0.88, 0.72, 0.34, 1.0), p_tex, p_nor, 0.72, 0.15, 0.25)
		_solid_box(sh, "VimanaTier%d" % t, Vector3(s, h, s), Vector3(cx, y + h * 0.5, cz), tm, true, false)
		y += h
	var dome: MeshInstance3D = MeshInstance3D.new()
	var dm: SphereMesh = SphereMesh.new(); dm.radius = 1.95; dm.height = 3.2; dm.radial_segments = 16; dm.rings = 10; dm.material = m_gold
	dome.mesh = dm; dome.position = Vector3(cx, y + 0.85, cz)
	sh.add_child(dome)
	var kal: MeshInstance3D = MeshInstance3D.new()
	var km: CylinderMesh = CylinderMesh.new(); km.top_radius = 0.05; km.bottom_radius = 0.28; km.height = 1.6; km.radial_segments = 10; km.material = m_gold
	kal.mesh = km; kal.position = Vector3(cx, y + 2.95, cz)
	sh.add_child(kal)


static func _build_flagstaff(parent: Node3D, pos: Vector3, m_granite: Material, m_gold: Material) -> void:
	_solid_box(parent, "FlagBase", Vector3(1.8, 0.9, 1.8), pos + Vector3(0.0, 0.45, 0.0), m_granite, true, true)
	var pole: CylinderMesh = CylinderMesh.new()
	pole.top_radius = 0.12; pole.bottom_radius = 0.20; pole.height = 9.5; pole.radial_segments = 12; pole.material = m_gold
	var pi: MeshInstance3D = MeshInstance3D.new()
	pi.name = "Dhvajastambham"; pi.mesh = pole; pi.position = pos + Vector3(0.0, 5.6, 0.0)
	parent.add_child(pi)
	_solid_box(parent, "FlagCross", Vector3(1.4, 0.16, 0.16), pos + Vector3(0.0, 9.6, 0.0), m_gold, false, false)


static func _build_stone_lamp(parent: Node3D, pos: Vector3, m_dark: Material, m_glow: Material) -> void:
	_solid_box(parent, "DeepamBase", Vector3(0.95, 0.55, 0.95), pos + Vector3(0.0, 0.275, 0.0), m_dark, true, true)
	var st: CylinderMesh = CylinderMesh.new()
	st.top_radius = 0.14; st.bottom_radius = 0.22; st.height = 2.6; st.radial_segments = 10; st.material = m_dark
	var si: MeshInstance3D = MeshInstance3D.new(); si.mesh = st; si.position = pos + Vector3(0.0, 1.8, 0.0)
	parent.add_child(si)
	var flame: MeshInstance3D = MeshInstance3D.new()
	var sm: SphereMesh = SphereMesh.new(); sm.radius = 0.22; sm.height = 0.34; sm.material = m_glow
	flame.mesh = sm; flame.position = pos + Vector3(0.0, 3.25, 0.0)
	parent.add_child(flame)


static func _striped_wall(parent: Node3D, nm: String, sz: Vector3, pos: Vector3, m_white: Material, m_red: Material, m_cap: Material, along_z: bool) -> void:
	_solid_box(parent, nm, sz, pos, m_white, true, true)
	var band_sz: Vector3 = Vector3(sz.x + 0.08, 0.85, sz.z) if along_z else Vector3(sz.x, 0.85, sz.z + 0.08)
	_solid_box(parent, nm + "RedLow", band_sz, pos + Vector3(0.0, -sz.y * 0.28, 0.0), m_red, false, false)
	_solid_box(parent, nm + "RedMid", band_sz, pos + Vector3(0.0, sz.y * 0.14, 0.0), m_red, false, false)
	_solid_box(parent, nm + "Cap", Vector3(sz.x + 0.35, 0.28, sz.z + 0.35), pos + Vector3(0.0, sz.y * 0.5 + 0.14, 0.0), m_cap, false, false)


static func _solid_box(parent: Node3D, nm: String, sz: Vector3, pos: Vector3, mat: Material, cast_sh: bool, collide: bool) -> MeshInstance3D:
	var bm: BoxMesh = BoxMesh.new(); bm.size = sz; bm.material = mat
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = nm; mi.mesh = bm; mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_sh else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	if collide:
		var sb: StaticBody3D = StaticBody3D.new()
		sb.collision_layer = 1; sb.collision_mask = 0
		var cs: CollisionShape3D = CollisionShape3D.new()
		var bs: BoxShape3D = BoxShape3D.new(); bs.size = sz
		cs.shape = bs; sb.position = pos
		sb.add_child(cs); parent.add_child(sb)
	return mi


static func _solid_ramp_x(parent: Node3D, nm: String, p_low: Vector3, p_high: Vector3, width_z: float, mat: Material) -> void:
	var dx: float = p_high.x - p_low.x
	var dy: float = p_high.y - p_low.y
	var length: float = sqrt(dx * dx + dy * dy)
	var t: Vector3 = Vector3(dx, dy, 0.0).normalized()
	var n: Vector3 = Vector3(-t.y, t.x, 0.0)
	if n.y < 0.0:
		n = -n
	var z_ax: Vector3 = t.cross(n).normalized()
	var basis: Basis = Basis(t, n, z_ax)
	var thickness: float = 0.24
	var center: Vector3 = (p_low + p_high) * 0.5 - n * (thickness * 0.5)
	_solid_oriented_box(parent, nm, Vector3(length, thickness, width_z), Transform3D(basis, center), mat)


static func _solid_ramp_z(parent: Node3D, nm: String, p_low: Vector3, p_high: Vector3, width_x: float, mat: Material) -> void:
	var dz: float = p_high.z - p_low.z
	var dy: float = p_high.y - p_low.y
	var length: float = sqrt(dz * dz + dy * dy)
	var t: Vector3 = Vector3(0.0, dy, dz).normalized()
	var n: Vector3 = Vector3(0.0, t.z, -t.y)
	if n.y < 0.0:
		n = -n
	var x_ax: Vector3 = n.cross(t).normalized()
	var basis: Basis = Basis(x_ax, n, t)
	var thickness: float = 0.24
	var center: Vector3 = (p_low + p_high) * 0.5 - n * (thickness * 0.5)
	_solid_oriented_box(parent, nm, Vector3(width_x, thickness, length), Transform3D(basis, center), mat)


static func _solid_oriented_box(parent: Node3D, nm: String, sz: Vector3, xform: Transform3D, mat: Material) -> void:
	var bm: BoxMesh = BoxMesh.new(); bm.size = sz; bm.material = mat
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = nm; mi.mesh = bm; mi.transform = xform
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	var sb: StaticBody3D = StaticBody3D.new()
	sb.collision_layer = 1; sb.collision_mask = 0; sb.transform = xform
	var cs: CollisionShape3D = CollisionShape3D.new()
	var bs: BoxShape3D = BoxShape3D.new(); bs.size = sz
	cs.shape = bs
	sb.add_child(cs); parent.add_child(sb)


static func _triplanar_mat(col: Color, diff: Texture2D, nor: Texture2D, rough: float, metal: float, tri_scale: float) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = col
	if diff != null:
		m.albedo_texture = diff
	if nor != null:
		m.normal_enabled = true
		m.normal_texture = nor
		m.normal_scale = 0.72
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(tri_scale, tri_scale, tri_scale)
	m.roughness = rough
	m.metallic = metal
	m.cull_mode = BaseMaterial3D.CULL_BACK
	return m


static func _flat_mat(col: Color, rough: float, metal: float) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = col; m.roughness = rough; m.metallic = metal
	m.cull_mode = BaseMaterial3D.CULL_BACK
	return m
