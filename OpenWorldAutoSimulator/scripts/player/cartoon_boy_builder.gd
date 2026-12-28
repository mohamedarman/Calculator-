class_name CartoonBoyBuilder
extends RefCounted
## Builds a smooth, high-segment, articulated 3D cartoon boy rig matching the user's
## Three.js model definition and turnaround sheet. Uses Godot -Z forward, Y-up, soles at y=0.
## Scale: ~1.34 m tall (natural cartoon-kid proportion next to Marudham cars, bikes, and houses).

const S: float = 0.402 # Converts ~3.33 model units -> ~1.34 m tall in Godot meters


static func _mat(col: Color, rough: float = 0.65, metal: float = 0.02, spec: float = 0.35) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	m.metallic_specular = spec
	return m


static func _add_sphere(parent: Node3D, nm: String, rad: float, mat: Material, pos: Vector3, scl: Vector3 = Vector3.ONE, rot_deg: Vector3 = Vector3.ZERO, segs: int = 24, rings: int = 16) -> MeshInstance3D:
	var sm: SphereMesh = SphereMesh.new()
	sm.radius = rad * S
	sm.height = rad * 2.0 * S
	sm.radial_segments = segs
	sm.rings = rings
	sm.material = mat
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = nm
	mi.mesh = sm
	mi.position = pos * S
	mi.scale = scl
	mi.rotation_degrees = rot_deg
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(mi)
	return mi


static func _add_cyl(parent: Node3D, nm: String, rt: float, rb: float, h: float, mat: Material, pos: Vector3, scl: Vector3 = Vector3.ONE, rot_deg: Vector3 = Vector3.ZERO, segs: int = 20) -> MeshInstance3D:
	var cm: CylinderMesh = CylinderMesh.new()
	cm.top_radius = rt * S
	cm.bottom_radius = rb * S
	cm.height = h * S
	cm.radial_segments = segs
	cm.material = mat
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = nm
	mi.mesh = cm
	mi.position = pos * S
	mi.scale = scl
	mi.rotation_degrees = rot_deg
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(mi)
	return mi


static func _add_cap(parent: Node3D, nm: String, rad: float, h: float, mat: Material, pos: Vector3, scl: Vector3 = Vector3.ONE, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var cm: CapsuleMesh = CapsuleMesh.new()
	cm.radius = rad * S
	cm.height = h * S
	cm.radial_segments = 16
	cm.rings = 6
	cm.material = mat
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = nm
	mi.mesh = cm
	mi.position = pos * S
	mi.scale = scl
	mi.rotation_degrees = rot_deg
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(mi)
	return mi


static func build_rig(owner_root: Node3D) -> Dictionary:
	# Palette translated directly from user's Three.js script & reference sheet
	var m_skin: StandardMaterial3D = _mat(Color(0.988, 0.776, 0.627, 1.0), 0.58, 0.0, 0.30)
	var m_ear_in: StandardMaterial3D = _mat(Color(0.88, 0.58, 0.46, 1.0), 0.72, 0.0, 0.15)
	var m_dark: StandardMaterial3D = _mat(Color(0.11, 0.11, 0.125, 1.0), 0.42, 0.04, 0.48)
	var m_red: StandardMaterial3D = _mat(Color(0.90, 0.16, 0.16, 1.0), 0.78, 0.0, 0.22)
	var m_yellow: StandardMaterial3D = _mat(Color(0.95, 0.82, 0.14, 1.0), 0.74, 0.0, 0.24)
	var m_shoe: StandardMaterial3D = _mat(Color(0.94, 0.78, 0.12, 1.0), 0.52, 0.04, 0.42)
	var m_white: StandardMaterial3D = _mat(Color(0.98, 0.98, 0.99, 1.0), 0.55, 0.0, 0.35)
	var m_eye_w: StandardMaterial3D = _mat(Color(1.0, 1.0, 1.0, 1.0), 0.14, 0.0, 0.75)
	var m_pupil: StandardMaterial3D = _mat(Color(0.06, 0.06, 0.08, 1.0), 0.08, 0.05, 0.85)
	var m_mouth: StandardMaterial3D = _mat(Color(0.58, 0.15, 0.16, 1.0), 0.68, 0.0, 0.15)

	# Note: Three.js model faces +Z; Godot forward is -Z -> mirror Z signs cleanly!
	# Bottom of yellow shoe: leg base at hip_y = 0.60, foot offset down by ~0.60 -> soles at y=0.0!
	var rig: Node3D = Node3D.new()
	rig.name = "Rig"
	owner_root.add_child(rig)

	var hips: Node3D = Node3D.new()
	hips.name = "Hips"
	# Ground reference: soles flush at y=0.0 (-0.10 + -0.44 + -0.36 = -0.90)
	hips.position = Vector3(0.0, 0.90 * S, 0.0)
	rig.add_child(hips)

	# --- YELLOW SHORTS (pelvis) ---
	_add_sphere(hips, "ShortsHip", 0.54, m_yellow, Vector3(0.0, 0.02, 0.0), Vector3(1.02, 0.58, 0.96), Vector3.ZERO, 24, 14)
	_add_cyl(hips, "ShortsBody", 0.54, 0.55, 0.44, m_yellow, Vector3(0.0, -0.04, 0.0), Vector3(1.0, 1.0, 0.94))

	# --- TORSO (red long-sleeved t-shirt) ---
	var torso: Node3D = Node3D.new()
	torso.name = "Torso"
	torso.position = Vector3(0.0, 0.14 * S, 0.0)
	hips.add_child(torso)

	_add_cyl(torso, "ShirtBody", 0.48, 0.55, 1.06, m_red, Vector3(0.0, 0.52, 0.0), Vector3(1.0, 1.0, 0.92))
	_add_sphere(torso, "Shoulders", 0.50, m_red, Vector3(0.0, 0.92, 0.0), Vector3(1.02, 0.44, 0.92))
	_add_sphere(torso, "Belly", 0.54, m_red, Vector3(0.0, 0.22, -0.06), Vector3(0.98, 0.62, 0.96))
	# Short neck
	_add_cyl(torso, "Neck", 0.20, 0.24, 0.26, m_skin, Vector3(0.0, 1.08, 0.0))

	# --- HEAD (Signature bulbous cheeks, smooth ears, dark hair cap, thick brows, eyes, open mouth!) ---
	var head: Node3D = Node3D.new()
	head.name = "Head"
	head.position = Vector3(0.0, 1.12 * S, 0.0)
	torso.add_child(head)

	var h_center: Vector3 = Vector3(0.0, 0.58, 0.0)
	# Cranium / face base
	_add_sphere(head, "Skull", 0.84, m_skin, h_center, Vector3(1.13, 0.96, 1.06), Vector3.ZERO, 30, 20)
	# Signature plump cheeks protruding slightly forward (-Z in Godot!)
	_add_sphere(head, "CheekL", 0.48, m_skin, h_center + Vector3(-0.42, -0.17, -0.34), Vector3(1.08, 0.88, 1.12), Vector3.ZERO, 22, 16)
	_add_sphere(head, "CheekR", 0.48, m_skin, h_center + Vector3(0.42, -0.17, -0.34), Vector3(1.08, 0.88, 1.12), Vector3.ZERO, 22, 16)
	# Rounded ears + subtle inner recess
	for sgn: float in [-1.0, 1.0]:
		var side: String = "L" if sgn < 0.0 else "R"
		_add_sphere(head, "Ear" + side, 0.20, m_skin, h_center + Vector3(sgn * 0.95, -0.06, 0.06), Vector3(0.85, 1.12, 0.78))
		_add_sphere(head, "EarIn" + side, 0.11, m_ear_in, h_center + Vector3(sgn * 0.98, -0.07, 0.01), Vector3(0.75, 0.95, 0.60))

	# Smooth dark hair cap + back + forehead fringe + sideburns
	_add_sphere(head, "HairCap", 0.87, m_dark, h_center + Vector3(0.0, 0.14, 0.16), Vector3(1.12, 0.92, 1.02), Vector3.ZERO, 28, 20)
	_add_sphere(head, "HairBack", 0.72, m_dark, h_center + Vector3(0.0, -0.04, 0.34), Vector3(1.16, 0.86, 0.86))
	_add_sphere(head, "HairFringe", 0.42, m_dark, h_center + Vector3(0.0, 0.48, -0.22), Vector3(1.42, 0.56, 0.96))
	for sgn: float in [-1.0, 1.0]:
		var side: String = "L" if sgn < 0.0 else "R"
		_add_sphere(head, "Sideburn" + side, 0.28, m_dark, h_center + Vector3(sgn * 0.62, 0.24, 0.12), Vector3(0.92, 1.12, 1.05))

	# Thick curved signature eyebrows (smooth capsules hugging the forehead curve!)
	for sgn: float in [-1.0, 1.0]:
		var side: String = "L" if sgn < 0.0 else "R"
		_add_cap(head, "BrowMain" + side, 0.084, 0.40, m_dark, h_center + Vector3(sgn * 0.32, 0.35, -0.760), Vector3(1.0, 1.0, 0.65), Vector3(14.0, -sgn * 22.0, 90.0 - sgn * 14.0))
		_add_sphere(head, "BrowEndOut" + side, 0.080, m_dark, h_center + Vector3(sgn * 0.49, 0.29, -0.695), Vector3(1.0, 0.95, 0.68))
		_add_sphere(head, "BrowEndIn" + side, 0.080, m_dark, h_center + Vector3(sgn * 0.16, 0.37, -0.785), Vector3(1.0, 0.95, 0.68))

	# Glossy cartoon eyes (with node refs for subtle natural blinking!)
	var eye_nodes: Array[Node3D] = []
	for sgn: float in [-1.0, 1.0]:
		var side: String = "L" if sgn < 0.0 else "R"
		var eg: Node3D = Node3D.new()
		eg.name = "Eye" + side
		eg.position = (h_center + Vector3(sgn * 0.30, 0.09, -0.805)) * S
		head.add_child(eg)
		_add_sphere(eg, "Sclera", 0.172, m_eye_w, Vector3.ZERO, Vector3(1.0, 1.16, 0.44), Vector3.ZERO, 20, 14)
		_add_sphere(eg, "Pupil", 0.072, m_pupil, Vector3(0.0, -0.01, -0.074), Vector3(1.0, 1.10, 0.48), Vector3.ZERO, 16, 12)
		_add_sphere(eg, "Highlight", 0.024, m_eye_w, Vector3(sgn * 0.021, 0.030, -0.110), Vector3.ONE, Vector3.ZERO, 10, 8)
		eye_nodes.append(eg)

	# Surprised open oval mouth
	_add_sphere(head, "Mouth", 0.105, m_mouth, h_center + Vector3(0.0, -0.25, -0.86), Vector3(0.92, 1.24, 0.45), Vector3.ZERO, 18, 12)

	# --- ARMS (Long red sleeves matching turnaround photo + rounded skin fists!) ---
	# Built pointing downward naturally (-Y) so animations swing cleanly with zero T-pose stiffness!
	var arm_pivots: Dictionary = {}
	for sgn: float in [-1.0, 1.0]:
		var side: String = "Left" if sgn < 0.0 else "Right"
		var sh: Node3D = Node3D.new()
		sh.name = side + "ArmPivot"
		sh.position = Vector3(sgn * 0.54 * S, 0.88 * S, 0.0)
		torso.add_child(sh)
		_add_sphere(sh, "ShoulderCap", 0.175, m_red, Vector3.ZERO, Vector3.ONE, Vector3.ZERO, 16, 12)
		_add_cap(sh, "UpperSleeve", 0.155, 0.58, m_red, Vector3(0.0, -0.22, 0.0))

		var elbow: Node3D = Node3D.new()
		elbow.name = side + "ElbowPivot"
		elbow.position = Vector3(0.0, -0.42 * S, 0.0)
		sh.add_child(elbow)
		_add_cap(elbow, "LowerSleeve", 0.135, 0.52, m_red, Vector3(0.0, -0.20, 0.0))
		# Wrist skin cuff + rounded cartoon fist
		_add_cyl(elbow, "Wrist", 0.095, 0.095, 0.10, m_skin, Vector3(0.0, -0.46, 0.0))
		_add_sphere(elbow, "Hand", 0.135, m_skin, Vector3(0.0, -0.56, 0.0), Vector3(1.0, 1.05, 1.02), Vector3.ZERO, 16, 12)
		_add_sphere(elbow, "Thumb", 0.06, m_skin, Vector3(-sgn * 0.08, -0.54, -0.09), Vector3(1.0, 1.15, 0.9), Vector3.ZERO, 10, 8)
		arm_pivots[side + "Arm"] = sh
		arm_pivots[side + "Elbow"] = elbow

	# --- LEGS (Yellow short cuff -> skin leg -> white sock -> yellow shoe flush at y=0.0!) ---
	var leg_pivots: Dictionary = {}
	for sgn: float in [-1.0, 1.0]:
		var side: String = "Left" if sgn < 0.0 else "Right"
		var hip_j: Node3D = Node3D.new()
		hip_j.name = side + "LegPivot"
		hip_j.position = Vector3(sgn * 0.24 * S, -0.10 * S, 0.0)
		hips.add_child(hip_j)
		_add_cyl(hip_j, "ShortsCuff", 0.275, 0.268, 0.26, m_yellow, Vector3(0.0, -0.10, 0.0))
		_add_cyl(hip_j, "Thigh", 0.132, 0.122, 0.30, m_skin, Vector3(0.0, -0.30, 0.0))

		var knee: Node3D = Node3D.new()
		knee.name = side + "KneePivot"
		knee.position = Vector3(0.0, -0.44 * S, 0.0)
		hip_j.add_child(knee)
		_add_cyl(knee, "Calf", 0.118, 0.108, 0.22, m_skin, Vector3(0.0, -0.09, 0.0))
		_add_cyl(knee, "Sock", 0.128, 0.120, 0.14, m_white, Vector3(0.0, -0.21, 0.0))
		# Yellow shoe + white sole flush at y=0.0 (-0.10 + -0.44 + -0.36 = -0.90 = -hips.position.y!)
		_add_sphere(knee, "Shoe", 0.145, m_shoe, Vector3(0.0, -0.27, -0.09), Vector3(1.06, 0.62, 1.56), Vector3.ZERO, 18, 12)
		_add_cyl(knee, "Sole", 0.135, 0.135, 0.050, m_white, Vector3(0.0, -0.335, -0.09), Vector3(1.05, 1.0, 1.50), Vector3.ZERO, 16)
		leg_pivots[side + "Leg"] = hip_j
		leg_pivots[side + "Knee"] = knee

	return {
		"rig": rig,
		"hips": hips,
		"hips_base_y": hips.position.y,
		"torso": torso,
		"head": head,
		"eyes": eye_nodes,
		"l_arm": arm_pivots["LeftArm"],
		"l_elbow": arm_pivots["LeftElbow"],
		"r_arm": arm_pivots["RightArm"],
		"r_elbow": arm_pivots["RightElbow"],
		"l_leg": leg_pivots["LeftLeg"],
		"l_knee": leg_pivots["LeftKnee"],
		"r_leg": leg_pivots["RightLeg"],
		"r_knee": leg_pivots["RightKnee"],
	}
