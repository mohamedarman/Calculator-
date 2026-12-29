class_name EmissiveLightsManager
extends Node3D
## Manages emissive streetlights, glowing shop/house windows, temple deepam lanterns,
## bus-stand lamps, pooled distance-limited OmniLight3D nodes for mobile night illumination,
## and baked-style radial ground contact AO discs under hero street props.

var _lamp_bulb_mat: StandardMaterial3D = null
var _window_warm_mat: StandardMaterial3D = null
var _temple_glow_mat: StandardMaterial3D = null
var _neon_sign_mat: StandardMaterial3D = null
var _omni_lights: Array[OmniLight3D] = []
var _max_active_lights: int = 8
var _night_factor: float = 0.45


func build() -> void:
	_lamp_bulb_mat = StandardMaterial3D.new()
	_lamp_bulb_mat.albedo_color = Color(1.0, 0.90, 0.72, 1.0)
	_lamp_bulb_mat.emission_enabled = true
	_lamp_bulb_mat.emission = Color(1.0, 0.74, 0.36, 1.0)
	_lamp_bulb_mat.emission_energy_multiplier = 2.6
	_lamp_bulb_mat.roughness = 0.15

	_window_warm_mat = StandardMaterial3D.new()
	_window_warm_mat.albedo_color = Color(0.95, 0.80, 0.52, 1.0)
	_window_warm_mat.emission_enabled = true
	_window_warm_mat.emission = Color(1.0, 0.72, 0.34, 1.0)
	_window_warm_mat.emission_energy_multiplier = 1.6
	_window_warm_mat.roughness = 0.12

	_temple_glow_mat = StandardMaterial3D.new()
	_temple_glow_mat.albedo_color = Color(1.0, 0.82, 0.42, 1.0)
	_temple_glow_mat.emission_enabled = true
	_temple_glow_mat.emission = Color(1.0, 0.62, 0.16, 1.0)
	_temple_glow_mat.emission_energy_multiplier = 3.2
	_temple_glow_mat.roughness = 0.20

	_neon_sign_mat = StandardMaterial3D.new()
	_neon_sign_mat.albedo_color = Color(0.32, 0.92, 1.0, 1.0)
	_neon_sign_mat.emission_enabled = true
	_neon_sign_mat.emission = Color(0.24, 0.86, 1.0, 1.0)
	_neon_sign_mat.emission_energy_multiplier = 2.2
	_neon_sign_mat.roughness = 0.20

	# 1. Hero streetlamp glowing globes + pooled warm sodium-vapor OmniLight3D
	var bulb_mesh: SphereMesh = SphereMesh.new()
	bulb_mesh.radius = 0.24; bulb_mesh.height = 0.30; bulb_mesh.radial_segments = 10; bulb_mesh.rings = 6
	bulb_mesh.material = _lamp_bulb_mat

	var lamp_zs: Array[float] = [-46.0, -24.0, 2.0, 26.0, 48.0, 74.0]
	for lz: float in lamp_zs:
		for side: float in [-1.0, 1.0]:
			var lamp_pos: Vector3 = Vector3(side * 5.6, 5.55, lz)
			var bi: MeshInstance3D = MeshInstance3D.new()
			bi.mesh = bulb_mesh
			bi.position = lamp_pos
			bi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(bi)

			var ol: OmniLight3D = OmniLight3D.new()
			ol.light_color = Color(1.0, 0.78, 0.44, 1.0)
			ol.light_energy = 1.6
			ol.omni_range = 17.5
			ol.omni_attenuation = 1.35
			ol.shadow_enabled = false
			ol.position = lamp_pos + Vector3(0.0, -0.35, 0.0)
			add_child(ol)
			_omni_lights.append(ol)

	# 2. Glowing warm temple arch & gopuram deepam lanterns
	var lantern_spots: Array[Vector3] = [
		Vector3(-10.5, 4.4, -18.2), Vector3(-10.5, 4.4, -9.8),
		Vector3(-58.0, 4.8, -19.5), Vector3(-58.0, 4.8, -8.5),
		Vector3(11.4, 3.6, -2.5), Vector3(11.4, 3.6, 10.5),
	]
	var lm: SphereMesh = SphereMesh.new()
	lm.radius = 0.28; lm.height = 0.36; lm.radial_segments = 10; lm.rings = 6
	lm.material = _temple_glow_mat
	for p: Vector3 in lantern_spots:
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.mesh = lm; mi.position = p
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		var ol: OmniLight3D = OmniLight3D.new()
		ol.light_color = Color(1.0, 0.68, 0.28, 1.0)
		ol.light_energy = 2.0
		ol.omni_range = 15.0
		ol.shadow_enabled = false
		ol.position = p
		add_child(ol)
		_omni_lights.append(ol)

	# 3. Emissive shopfront fascia glow strips & house window accents along hero street
	var strip_mesh: BoxMesh = BoxMesh.new()
	strip_mesh.size = Vector3(0.10, 0.26, 6.4)
	strip_mesh.material = _neon_sign_mat
	for p: Vector3 in [Vector3(10.6, 4.15, -28.0), Vector3(10.6, 4.15, 32.0), Vector3(-10.1, 4.15, 15.0)]:
		var sm: MeshInstance3D = MeshInstance3D.new()
		sm.mesh = strip_mesh; sm.position = p
		sm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(sm)

	var win_mesh: BoxMesh = BoxMesh.new()
	win_mesh.size = Vector3(0.12, 1.15, 1.35)
	win_mesh.material = _window_warm_mat
	for wp: Vector3 in [
		Vector3(11.1, 5.4, 45.0), Vector3(11.1, 5.4, 49.0),
		Vector3(-10.2, 5.4, -27.2), Vector3(-10.2, 5.4, -30.8),
		Vector3(-10.2, 5.4, 0.8), Vector3(-10.2, 5.4, -2.8),
		Vector3(-10.2, 5.4, 42.2), Vector3(-10.2, 5.4, 45.8),
		Vector3(11.1, 2.3, -44.0),
	]:
		var wm: MeshInstance3D = MeshInstance3D.new()
		wm.mesh = win_mesh; wm.position = wp
		wm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(wm)

	# 4. Baked-style soft radial contact AO shadow discs under hero poles & landmark bases
	_build_contact_ao_discs(lamp_zs)
	apply_state(_night_factor, _max_active_lights)


func _build_contact_ao_discs(lamp_zs: Array[float]) -> void:
	var img: Image = Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y: int in range(64):
		for x: int in range(64):
			var d: float = Vector2(float(x) / 63.0 - 0.5, float(y) / 63.0 - 0.5).length() * 2.0
			var a: float = clampf(pow(1.0 - clampf(d, 0.0, 1.0), 1.8) * 0.42, 0.0, 0.42)
			img.set_pixel(x, y, Color(0.02, 0.02, 0.03, a))
	var tex: ImageTexture = ImageTexture.create_from_image(img)
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.cull_mode = BaseMaterial3D.CULL_BACK

	var tfs: Array[Transform3D] = []
	for lz: float in lamp_zs:
		tfs.append(Transform3D(Basis.IDENTITY.scaled(Vector3(2.4, 1.0, 2.4)), Vector3(6.8, 0.072, lz)))
		tfs.append(Transform3D(Basis.IDENTITY.scaled(Vector3(2.4, 1.0, 2.4)), Vector3(-6.8, 0.072, lz)))
	# Soft AO pool under hero palm & banyan trunks
	for p: Vector3 in [
		Vector3(-22.0, 0.02, -23.0), Vector3(-34.0, 0.02, -23.0), Vector3(-44.0, 0.02, -24.0),
		Vector3(-22.0, 0.02, -5.0), Vector3(-36.0, 0.02, -5.0), Vector3(-42.0, 0.02, 18.0),
		Vector3(-54.0, 0.02, 24.0), Vector3(60.5, 0.02, 72.0),
	]:
		tfs.append(Transform3D(Basis.IDENTITY.scaled(Vector3(4.8, 1.0, 4.8)), p))

	var pm: PlaneMesh = PlaneMesh.new()
	pm.size = Vector2(1.0, 1.0)
	pm.material = mat
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = pm
	mm.instance_count = tfs.size()
	for i: int in range(tfs.size()):
		mm.set_instance_transform(i, tfs[i])
	var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mmi.name = "ContactAODiscs"
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.visibility_range_end = 150.0
	add_child(mmi)


func apply_state(night_factor: float, max_active_lights: int) -> void:
	_night_factor = clampf(night_factor, 0.0, 1.0)
	_max_active_lights = maxi(0, max_active_lights)
	if _lamp_bulb_mat != null:
		_lamp_bulb_mat.emission_energy_multiplier = lerpf(0.15, 5.4, _night_factor)
	if _window_warm_mat != null:
		_window_warm_mat.emission_energy_multiplier = lerpf(0.0, 2.8, _night_factor)
	if _temple_glow_mat != null:
		_temple_glow_mat.emission_energy_multiplier = lerpf(0.15, 5.6, _night_factor)
	if _neon_sign_mat != null:
		_neon_sign_mat.emission_energy_multiplier = lerpf(0.15, 3.8, _night_factor)

	for i: int in range(_omni_lights.size()):
		var ol: OmniLight3D = _omni_lights[i]
		if ol == null:
			continue
		var allow: bool = (_night_factor > 0.18) and (i < _max_active_lights)
		ol.visible = allow
		ol.omni_range = 24.0
		ol.light_energy = lerpf(0.0, 5.2, _night_factor)
