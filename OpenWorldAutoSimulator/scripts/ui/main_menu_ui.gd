class_name MainMenuUI
extends Control
## Full-screen live-environment Main Menu, Garage selector, and Settings drawer.
## Uses the unified UITheme design system and CenterContainer layout for exact centering on all screen sizes.

signal continue_pressed()
signal free_roam_pressed()
signal map_pressed()
signal drive_vehicle_requested(veh: Node3D)
signal settings_changed(settings: GameSettings)
signal back_to_pause_requested()

enum View { HIDDEN = 0, MAIN = 1, GARAGE = 2, SETTINGS = 3 }

var _view: int = View.HIDDEN
var _return_to_pause: bool = false
var _settings: GameSettings = null
var _vehicles_provider: Callable = Callable()

var _scrim: TextureRect = null
var _main_panel: Control = null
var _garage_wrap: CenterContainer = null
var _garage_list: VBoxContainer = null
var _settings_wrap: CenterContainer = null

var _q_btns: Array[Button] = []
var _a_btns: Array[Button] = []
var _cam_btns: Array[Button] = []
var _btn_blur: Button = null
var _btn_hud: Button = null
var _btn_fps: Button = null
var _sens_slider: HSlider = null
var _sens_val: Label = null
var _vol_slider: HSlider = null
var _vol_val: Label = null
var _btn_continue: Button = null


func setup(settings: GameSettings, vehicles_provider: Callable) -> void:
	_settings = settings
	_vehicles_provider = vehicles_provider
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fit_to_viewport()
	if get_viewport() != null and not get_viewport().size_changed.is_connected(_fit_to_viewport):
		get_viewport().size_changed.connect(_fit_to_viewport)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_scrim()
	_build_main_panel()
	_build_garage_panel()
	_build_settings_panel()
	_sync_settings_ui()
	_apply_view(View.HIDDEN, false)


func _fit_to_viewport() -> void:
	if get_viewport() == null:
		return
	var vs: Vector2 = get_viewport().get_visible_rect().size
	if vs.x > 0.0 and vs.y > 0.0:
		position = Vector2.ZERO
		size = vs


func is_open() -> bool:
	return _view != View.HIDDEN


func show_main_menu(has_started: bool = false) -> void:
	_return_to_pause = false
	if _btn_continue != null:
		_btn_continue.text = "RESUME TOUR" if has_started else "CONTINUE"
	_apply_view(View.MAIN, true)


func show_garage(from_pause: bool = false) -> void:
	_return_to_pause = from_pause
	_populate_garage()
	_apply_view(View.GARAGE, true)


func show_settings(from_pause: bool = false) -> void:
	_return_to_pause = from_pause
	_sync_settings_ui()
	_apply_view(View.SETTINGS, true)


func hide_all(animated: bool = true) -> void:
	_return_to_pause = false
	_apply_view(View.HIDDEN, animated)


func _apply_view(v: int, animated: bool) -> void:
	_view = v
	var any_open: bool = (v != View.HIDDEN)
	mouse_filter = Control.MOUSE_FILTER_STOP if any_open else Control.MOUSE_FILTER_IGNORE
	visible = true if any_open else visible

	var targets: Array = [
		[_scrim, any_open],
		[_main_panel, v == View.MAIN],
		[_garage_wrap, v == View.GARAGE],
		[_settings_wrap, v == View.SETTINGS],
	]
	for pair: Array in targets:
		var node: CanvasItem = pair[0] as CanvasItem
		var want: bool = bool(pair[1])
		if node == null:
			continue
		if want:
			if animated:
				UITheme.fade_in(node, 0.20)
			else:
				node.visible = true
				node.modulate.a = 1.0
		else:
			if animated and node.visible:
				UITheme.fade_out(node, 0.14)
			else:
				node.visible = false
	if not any_open and not animated:
		visible = false


func _build_scrim() -> void:
	# Cross-renderer GradientTexture2D scrim (identical look on WebGL2, Mobile Vulkan & OpenGL)
	_scrim = TextureRect.new()
	_scrim.name = "MenuScrim"
	_scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_scrim.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_scrim.stretch_mode = TextureRect.STRETCH_SCALE
	_scrim.mouse_filter = Control.MOUSE_FILTER_STOP
	var grad: Gradient = Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.36, 0.68, 1.0])
	grad.colors = PackedColorArray([
		Color(0.032, 0.046, 0.070, 0.88),
		Color(0.032, 0.046, 0.070, 0.62),
		Color(0.032, 0.046, 0.070, 0.20),
		Color(0.032, 0.046, 0.070, 0.06),
	])
	var tex: GradientTexture2D = GradientTexture2D.new()
	tex.gradient = grad
	tex.fill_from = Vector2(0.0, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 64
	tex.height = 8
	_scrim.texture = tex
	_scrim.visible = false
	add_child(_scrim)


func _build_main_panel() -> void:
	_main_panel = Control.new()
	_main_panel.name = "MainMenuPanel"
	_main_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_main_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_main_panel.visible = false
	add_child(_main_panel)

	var left_anchor: MarginContainer = MarginContainer.new()
	left_anchor.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	left_anchor.offset_right = 460.0
	left_anchor.add_theme_constant_override("margin_left", 52)
	left_anchor.add_theme_constant_override("margin_top", 28)
	left_anchor.add_theme_constant_override("margin_bottom", 28)
	left_anchor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_main_panel.add_child(left_anchor)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 11)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left_anchor.add_child(vb)

	# Eyebrow pill (high-contrast dark obsidian backing)
	var pill_wrap: HBoxContainer = HBoxContainer.new()
	var pill: PanelContainer = PanelContainer.new()
	pill.add_theme_stylebox_override("panel", UITheme.make_pill(Color(0.039, 0.055, 0.082, 0.84), Color(UITheme.TEAL.r, UITheme.TEAL.g, UITheme.TEAL.b, 0.68), 999, 1, 13.0, 5.0))
	var pill_lbl: Label = Label.new()
	pill_lbl.text = "●  OPEN-WORLD  ·  FREE TO PLAY"
	pill_lbl.add_theme_color_override("font_color", UITheme.TEAL)
	pill_lbl.add_theme_font_size_override("font_size", 11)
	pill.add_child(pill_lbl)
	pill_wrap.add_child(pill)
	vb.add_child(pill_wrap)

	# Display title
	var title: Label = Label.new()
	title.text = "MARUDHAM"
	title.add_theme_color_override("font_color", UITheme.GOLD)
	title.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.82))
	title.add_theme_constant_override("shadow_offset_y", 4)
	title.add_theme_font_size_override("font_size", 56)
	vb.add_child(title)

	var sub: Label = Label.new()
	sub.text = "Drive, explore & tour a sunlit South Indian town"
	sub.add_theme_color_override("font_color", Color(0.90, 0.93, 0.97, 0.95))
	sub.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.78))
	sub.add_theme_constant_override("shadow_offset_y", 2)
	sub.add_theme_font_size_override("font_size", 15)
	vb.add_child(sub)

	var spacer: Control = Control.new()
	spacer.custom_minimum_size = Vector2(0, 8)
	vb.add_child(spacer)

	# Real menu actions (zero fake buttons)
	_btn_continue = Button.new()
	_btn_continue.name = "MenuContinue"
	_btn_continue.text = "CONTINUE"
	UITheme.style_menu_item(_btn_continue, true)
	_btn_continue.pressed.connect(func() -> void: continue_pressed.emit())
	vb.add_child(_btn_continue)

	var b_roam: Button = Button.new()
	b_roam.name = "MenuFreeRoam"
	b_roam.text = "FREE ROAM"
	UITheme.style_menu_item(b_roam, false)
	b_roam.pressed.connect(func() -> void: free_roam_pressed.emit())
	vb.add_child(b_roam)

	var b_map: Button = Button.new()
	b_map.name = "MenuMap"
	b_map.text = "MAP"
	UITheme.style_menu_item(b_map, false)
	b_map.pressed.connect(func() -> void: map_pressed.emit())
	vb.add_child(b_map)

	var b_gar: Button = Button.new()
	b_gar.name = "MenuGarage"
	b_gar.text = "GARAGE"
	UITheme.style_menu_item(b_gar, false)
	b_gar.pressed.connect(func() -> void: show_garage(false))
	vb.add_child(b_gar)

	var b_set: Button = Button.new()
	b_set.name = "MenuSettings"
	b_set.text = "SETTINGS"
	UITheme.style_menu_item(b_set, false)
	b_set.pressed.connect(func() -> void: show_settings(false))
	vb.add_child(b_set)

	# Subtle bottom-right attribution on menu
	var attr: Label = Label.new()
	attr.text = "Map inspired by OpenStreetMap © contributors (ODbL 1.0)"
	attr.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	attr.offset_left = -420.0; attr.offset_right = -24.0
	attr.offset_top = -30.0; attr.offset_bottom = -10.0
	attr.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	attr.add_theme_font_size_override("font_size", 11)
	attr.add_theme_color_override("font_color", Color(0.92, 0.95, 0.98, 0.72))
	attr.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.75))
	attr.add_theme_constant_override("shadow_offset_y", 1)
	_main_panel.add_child(attr)


func _build_garage_panel() -> void:
	_garage_wrap = CenterContainer.new()
	_garage_wrap.name = "GarageWrap"
	_garage_wrap.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_garage_wrap.visible = false
	add_child(_garage_wrap)

	var panel: PanelContainer = PanelContainer.new()
	panel.name = "GaragePanel"
	panel.custom_minimum_size = Vector2(680.0, 580.0)
	panel.add_theme_stylebox_override("panel", UITheme.make_panel(UITheme.BG_PANEL, Color(UITheme.GOLD.r, UITheme.GOLD.g, UITheme.GOLD.b, 0.48), 18, 1, 24.0, 20.0))
	_garage_wrap.add_child(panel)

	var root_vb: VBoxContainer = VBoxContainer.new()
	root_vb.add_theme_constant_override("separation", 12)
	panel.add_child(root_vb)

	var hdr: HBoxContainer = HBoxContainer.new()
	var t_lbl: Label = Label.new()
	t_lbl.text = "GARAGE  ·  SELECT VEHICLE"
	t_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t_lbl.add_theme_color_override("font_color", UITheme.GOLD)
	t_lbl.add_theme_font_size_override("font_size", 20)
	hdr.add_child(t_lbl)
	var b_back: Button = Button.new()
	b_back.text = "BACK"
	UITheme.style_ghost_button(b_back, 13, 10)
	b_back.custom_minimum_size = Vector2(82, 36)
	b_back.pressed.connect(_on_subpanel_back)
	hdr.add_child(b_back)
	root_vb.add_child(hdr)

	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root_vb.add_child(scroll)

	_garage_list = VBoxContainer.new()
	_garage_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_garage_list.add_theme_constant_override("separation", 8)
	scroll.add_child(_garage_list)


func _populate_garage() -> void:
	if _garage_list == null:
		return
	for c: Node in _garage_list.get_children():
		c.queue_free()
	if not _vehicles_provider.is_valid():
		return
	var vlist: Array = _vehicles_provider.call() as Array
	var seen_kinds: Dictionary = {}
	for v: Node in vlist:
		if v == null or not is_instance_valid(v):
			continue
		var kind: String = str(v.get("vehicle_kind"))
		if seen_kinds.has(kind):
			continue
		seen_kinds[kind] = true
		var veh_node: Node3D = v as Node3D
		var vname: String = str(v.get("display_name"))
		var max_kmh: int = int(round(float(v.get("max_forward_speed")) * 3.6))
		var turn_r: float = float(v.get("max_turn_rate"))
		var hp_max: float = float(v.get("max_health"))

		var card: PanelContainer = PanelContainer.new()
		card.add_theme_stylebox_override("panel", UITheme.make_panel(Color(0.08, 0.11, 0.16, 0.86), UITheme.BORDER_SUBTLE, 12, 1, 14.0, 10.0))
		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		card.add_child(row)

		var info_vb: VBoxContainer = VBoxContainer.new()
		info_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info_vb.add_theme_constant_override("separation", 4)
		var nm: Label = Label.new()
		nm.text = "%s  ·  %d km/h" % [vname.to_upper(), max_kmh]
		nm.add_theme_color_override("font_color", UITheme.TEXT_PRIMARY)
		nm.add_theme_font_size_override("font_size", 15)
		info_vb.add_child(nm)

		var stats: Label = Label.new()
		stats.text = "Top Speed %d km/h  ·  Handling %.1f  ·  Armor %d" % [max_kmh, turn_r, int(hp_max)]
		stats.add_theme_color_override("font_color", UITheme.TEXT_MUTED)
		stats.add_theme_font_size_override("font_size", 12)
		info_vb.add_child(stats)

		var bar: ProgressBar = ProgressBar.new()
		bar.min_value = 0.0; bar.max_value = 100.0
		bar.value = clampf(float(max_kmh) / 92.0 * 100.0, 15.0, 100.0)
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(0, 6)
		bar.add_theme_stylebox_override("background", UITheme.make_panel(Color(1, 1, 1, 0.10), Color.TRANSPARENT, 3, 0, 0, 0))
		bar.add_theme_stylebox_override("fill", UITheme.make_panel(UITheme.TEAL, Color.TRANSPARENT, 3, 0, 0, 0))
		info_vb.add_child(bar)
		row.add_child(info_vb)

		var b_drive: Button = Button.new()
		b_drive.text = "DRIVE NOW"
		b_drive.custom_minimum_size = Vector2(126, 42)
		UITheme.style_primary_button(b_drive, 13, 10)
		b_drive.pressed.connect(func() -> void:
			hide_all(true)
			drive_vehicle_requested.emit(veh_node)
		)
		row.add_child(b_drive)
		_garage_list.add_child(card)


func _build_settings_panel() -> void:
	_settings_wrap = CenterContainer.new()
	_settings_wrap.name = "SettingsWrap"
	_settings_wrap.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_settings_wrap.visible = false
	add_child(_settings_wrap)

	var panel: PanelContainer = PanelContainer.new()
	panel.name = "SettingsPanel"
	panel.custom_minimum_size = Vector2(680.0, 610.0)
	panel.add_theme_stylebox_override("panel", UITheme.make_panel(UITheme.BG_PANEL, Color(UITheme.GOLD.r, UITheme.GOLD.g, UITheme.GOLD.b, 0.48), 18, 1, 24.0, 18.0))
	_settings_wrap.add_child(panel)

	var root_vb: VBoxContainer = VBoxContainer.new()
	root_vb.add_theme_constant_override("separation", 10)
	panel.add_child(root_vb)

	var hdr: HBoxContainer = HBoxContainer.new()
	var t_lbl: Label = Label.new()
	t_lbl.text = "SETTINGS"
	t_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t_lbl.add_theme_color_override("font_color", UITheme.GOLD)
	t_lbl.add_theme_font_size_override("font_size", 20)
	hdr.add_child(t_lbl)
	var b_done: Button = Button.new()
	b_done.text = "DONE"
	UITheme.style_primary_button(b_done, 13, 10)
	b_done.custom_minimum_size = Vector2(90, 36)
	b_done.pressed.connect(func() -> void:
		if _settings != null:
			_settings.save_settings()
		_on_subpanel_back()
	)
	hdr.add_child(b_done)
	root_vb.add_child(hdr)

	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root_vb.add_child(scroll)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 8)
	scroll.add_child(vb)

	# 1. Graphics Quality
	vb.add_child(_make_section_label("GRAPHICS QUALITY"))
	var q_row: HBoxContainer = HBoxContainer.new()
	q_row.add_theme_constant_override("separation", 8)
	var q_names: Array[String] = ["Low", "Medium", "High", "Ultra"]
	for i: int in range(q_names.size()):
		var b: Button = Button.new()
		b.text = q_names[i]
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 38)
		b.pressed.connect(func() -> void:
			_settings.graphics_quality = i
			_emit_settings()
		)
		q_row.add_child(b)
		_q_btns.append(b)
	vb.add_child(q_row)

	# 2. Time / Atmosphere
	vb.add_child(_make_section_label("TIME & WEATHER"))
	var a_row: HBoxContainer = HBoxContainer.new()
	a_row.add_theme_constant_override("separation", 8)
	var a_names: Array[String] = ["Daytime", "Sunset", "Night", "Rainy"]
	for i: int in range(a_names.size()):
		var b: Button = Button.new()
		b.text = a_names[i]
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 38)
		b.pressed.connect(func() -> void:
			_settings.atmosphere = i
			_emit_settings()
		)
		a_row.add_child(b)
		_a_btns.append(b)
	vb.add_child(a_row)

	# 3. Vehicle Camera View
	vb.add_child(_make_section_label("VEHICLE CAMERA VIEW"))
	var c_row: HBoxContainer = HBoxContainer.new()
	c_row.add_theme_constant_override("separation", 8)
	for i: int in range(2):
		var cb: Button = Button.new()
		cb.text = "Third-Person Chase" if i == 0 else "Cockpit (First-Person)"
		cb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cb.custom_minimum_size = Vector2(0, 38)
		var is_1p: bool = (i == 1)
		cb.pressed.connect(func() -> void:
			_settings.preferred_cam_1p = is_1p
			_emit_settings()
		)
		c_row.add_child(cb)
		_cam_btns.append(cb)
	vb.add_child(c_row)

	# 4. Camera Sensitivity slider
	var sens_hdr: HBoxContainer = HBoxContainer.new()
	var s_lbl: Label = _make_section_label("CAMERA SENSITIVITY")
	s_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sens_hdr.add_child(s_lbl)
	_sens_val = Label.new()
	_sens_val.add_theme_color_override("font_color", UITheme.GOLD)
	_sens_val.add_theme_font_size_override("font_size", 13)
	sens_hdr.add_child(_sens_val)
	vb.add_child(sens_hdr)

	_sens_slider = HSlider.new()
	_sens_slider.min_value = 0.0025; _sens_slider.max_value = 0.0110; _sens_slider.step = 0.0005
	_sens_slider.custom_minimum_size = Vector2(0, 26)
	_sens_slider.value_changed.connect(func(v: float) -> void:
		if _settings != null:
			_settings.camera_sensitivity = v
			_emit_settings()
	)
	vb.add_child(_sens_slider)

	# 5. Sound Volume slider
	var vol_hdr: HBoxContainer = HBoxContainer.new()
	var v_lbl: Label = _make_section_label("SOUND VOLUME")
	v_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vol_hdr.add_child(v_lbl)
	_vol_val = Label.new()
	_vol_val.add_theme_color_override("font_color", UITheme.GOLD)
	_vol_val.add_theme_font_size_override("font_size", 13)
	vol_hdr.add_child(_vol_val)
	vb.add_child(vol_hdr)

	_vol_slider = HSlider.new()
	_vol_slider.min_value = 0.0; _vol_slider.max_value = 1.0; _vol_slider.step = 0.05
	_vol_slider.custom_minimum_size = Vector2(0, 26)
	_vol_slider.value_changed.connect(func(v: float) -> void:
		if _settings != null:
			_settings.sound_volume = v
			_settings.apply_audio()
			_emit_settings()
	)
	vb.add_child(_vol_slider)

	# 6. Toggles: Motion Blur, HUD Visibility, Dev FPS Counter
	var t_grid: GridContainer = GridContainer.new()
	t_grid.columns = 2
	t_grid.add_theme_constant_override("h_separation", 12)
	t_grid.add_theme_constant_override("v_separation", 8)
	t_grid.add_child(_make_row_label("Motion Blur"))
	_btn_blur = Button.new(); _btn_blur.custom_minimum_size = Vector2(156, 36)
	_btn_blur.pressed.connect(func() -> void:
		_settings.motion_blur = not _settings.motion_blur
		_emit_settings()
	)
	t_grid.add_child(_btn_blur)

	t_grid.add_child(_make_row_label("HUD Display"))
	_btn_hud = Button.new(); _btn_hud.custom_minimum_size = Vector2(156, 36)
	_btn_hud.pressed.connect(func() -> void:
		_settings.hud_visible = not _settings.hud_visible
		_emit_settings()
	)
	t_grid.add_child(_btn_hud)

	t_grid.add_child(_make_row_label("FPS Counter"))
	_btn_fps = Button.new(); _btn_fps.custom_minimum_size = Vector2(156, 36)
	_btn_fps.pressed.connect(func() -> void:
		_settings.show_fps = not _settings.show_fps
		_emit_settings()
	)
	t_grid.add_child(_btn_fps)
	vb.add_child(t_grid)


func _on_subpanel_back() -> void:
	if _return_to_pause:
		_apply_view(View.HIDDEN, true)
		back_to_pause_requested.emit()
	else:
		_apply_view(View.MAIN, true)


func _emit_settings() -> void:
	_sync_settings_ui()
	if _settings != null:
		settings_changed.emit(_settings)


func _sync_settings_ui() -> void:
	if _settings == null:
		return
	for i: int in range(_q_btns.size()):
		if i == _settings.graphics_quality:
			UITheme.style_primary_button(_q_btns[i], 13, 10)
		else:
			UITheme.style_secondary_button(_q_btns[i], 13, 10)
	for i: int in range(_a_btns.size()):
		if i == _settings.atmosphere:
			UITheme.style_primary_button(_a_btns[i], 13, 10)
		else:
			UITheme.style_secondary_button(_a_btns[i], 13, 10)
	for i: int in range(_cam_btns.size()):
		var active_c: bool = (i == 1) == _settings.preferred_cam_1p
		if active_c:
			UITheme.style_primary_button(_cam_btns[i], 13, 10)
		else:
			UITheme.style_secondary_button(_cam_btns[i], 13, 10)
	if _sens_slider != null:
		_sens_slider.set_value_no_signal(_settings.camera_sensitivity)
	if _sens_val != null:
		_sens_val.text = "%.1fx" % (_settings.camera_sensitivity / 0.0055)
	if _vol_slider != null:
		_vol_slider.set_value_no_signal(_settings.sound_volume)
	if _vol_val != null:
		_vol_val.text = "%d%%" % int(round(_settings.sound_volume * 100.0))
	if _btn_blur != null:
		_btn_blur.text = "ON" if _settings.motion_blur else "OFF (Crisp)"
		if _settings.motion_blur:
			UITheme.style_primary_button(_btn_blur, 13, 10)
		else:
			UITheme.style_secondary_button(_btn_blur, 13, 10)
	if _btn_hud != null:
		_btn_hud.text = "FULL HUD" if _settings.hud_visible else "MINIMAL"
		if _settings.hud_visible:
			UITheme.style_primary_button(_btn_hud, 13, 10)
		else:
			UITheme.style_secondary_button(_btn_hud, 13, 10)
	if _btn_fps != null:
		_btn_fps.text = "SHOWN" if _settings.show_fps else "HIDDEN"
		if _settings.show_fps:
			UITheme.style_primary_button(_btn_fps, 13, 10)
		else:
			UITheme.style_secondary_button(_btn_fps, 13, 10)


func _make_section_label(txt: String) -> Label:
	var l: Label = Label.new()
	l.text = txt
	l.add_theme_color_override("font_color", UITheme.TEXT_MUTED)
	l.add_theme_font_size_override("font_size", 11)
	return l


func _make_row_label(txt: String) -> Label:
	var l: Label = Label.new()
	l.text = txt
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.add_theme_color_override("font_color", UITheme.TEXT_PRIMARY)
	l.add_theme_font_size_override("font_size", 14)
	return l
