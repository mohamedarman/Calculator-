extends CanvasLayer
## Simultaneous multi-touch HUD for both on-foot exploration and vehicle driving.
## Features: left joystick, right look drag, Run/Jump, BIG contextual Enter/Exit buttons,
## dedicated multi-touch steering + Gas/Brake pedals, live speedometer, circular minimap, and MAP overview.

signal map_mode_changed(is_map_open: bool)
signal landmark_selected(pos: Vector3, yaw_deg: float)
signal enter_vehicle_requested(vehicle: Node3D)
signal exit_vehicle_requested()

@export var joystick_radius: float = 68.0
@export var joystick_deadzone: float = 0.14
@export var look_sensitivity: float = 0.0055

@onready var root_control: Control = $Root
@onready var joystick_base: Panel = $Root/JoystickBase
@onready var joystick_knob: Panel = $Root/JoystickBase/JoystickKnob
@onready var btn_run_visual: Panel = $Root/BtnRunVisual
@onready var btn_run_label: Label = $Root/BtnRunVisual/Label
@onready var btn_jump_visual: Panel = $Root/BtnJumpVisual

# Driving touch controls (shown only when inside a car or bike)
@onready var drive_controls: Control = $Root/DriveControls
@onready var btn_steer_left: Panel = $Root/DriveControls/BtnSteerLeft
@onready var btn_steer_right: Panel = $Root/DriveControls/BtnSteerRight
@onready var btn_brake: Panel = $Root/DriveControls/BtnBrake
@onready var btn_gas: Panel = $Root/DriveControls/BtnGas
@onready var speed_label: Label = $Root/TopLeftBar/VBox/SpeedLabel

# BIG contextual Enter / Exit buttons
@onready var btn_enter_vehicle: Button = $Root/BtnEnterVehicle
@onready var btn_exit_vehicle: Button = $Root/BtnExitVehicle

@onready var fps_label: Label = $Root/TopLeftBar/VBox/FpsLabel
@onready var info_label: Label = $Root/TopLeftBar/VBox/InfoLabel
@onready var btn_shadows: Button = $Root/TopLeftBar/VBox/ToggleRow/BtnShadows
@onready var btn_cap: Button = $Root/TopLeftBar/VBox/ToggleRow/BtnCap
@onready var district_label: Label = $Root/TopRightPanel/VBox/DistrictLabel
@onready var minimap: Control = $Root/TopRightPanel/VBox/Minimap
@onready var btn_map: Button = $Root/TopRightPanel/VBox/BtnMap
@onready var landmark_bar: PanelContainer = $Root/LandmarkBar
@onready var landmark_row: HBoxContainer = $Root/LandmarkBar/LandmarkRow
@onready var credit_label: Label = $Root/CreditLabel
@onready var look_hint: Label = $Root/LookHint

var _player: Node = null
var _camera_rig: Node3D = null
var _sun_light: DirectionalLight3D = null
var _active_vehicle: Node3D = null
var _nearby_vehicle: Node3D = null

var _move_finger_id: int = -1
var _look_finger_id: int = -1
var _run_finger_id: int = -1
var _jump_finger_id: int = -1
var _steer_l_id: int = -1
var _steer_r_id: int = -1
var _gas_id: int = -1
var _brake_id: int = -1

var _mouse_move_active: bool = false
var _mouse_look_active: bool = false
var _mouse_drive_action: String = ""

var _joystick_center: Vector2 = Vector2.ZERO
var _move_vec: Vector2 = Vector2.ZERO
var _run_toggled: bool = false
var _map_open: bool = false
var _fps_accum: float = 0.0
var _cap_30: bool = true

var _style_run_off: StyleBoxFlat
var _style_run_on: StyleBoxFlat
var _style_jump_off: StyleBoxFlat
var _style_jump_on: StyleBoxFlat


func _ready() -> void:
	_style_run_off = _make_circle_style(Color(0.10, 0.14, 0.18, 0.62), Color(0.82, 0.88, 0.92, 0.72), 44)
	_style_run_on = _make_circle_style(Color(0.88, 0.50, 0.12, 0.88), Color(1.0, 0.90, 0.64, 0.95), 44)
	_style_jump_off = _make_circle_style(Color(0.12, 0.34, 0.42, 0.66), Color(0.76, 0.92, 0.96, 0.80), 50)
	_style_jump_on = _make_circle_style(Color(0.22, 0.66, 0.74, 0.92), Color(1.0, 1.0, 1.0, 0.98), 50)
	btn_run_visual.add_theme_stylebox_override("panel", _style_run_off)
	btn_jump_visual.add_theme_stylebox_override("panel", _style_jump_off)

	var method: String = str(ProjectSettings.get_setting("rendering/renderer/rendering_method", "mobile"))
	var renderer_short: String = "Mobile" if method == "mobile" else method.capitalize()
	var gpu: String = RenderingServer.get_video_adapter_name()
	if gpu.length() > 24:
		gpu = gpu.substr(0, 24)
	info_label.text = "%s · %s" % [renderer_short, gpu if gpu != "" else "GPU"]

	btn_shadows.pressed.connect(_on_toggle_shadows)
	btn_cap.pressed.connect(_on_toggle_cap)
	btn_map.pressed.connect(_on_toggle_map)
	btn_enter_vehicle.pressed.connect(func() -> void:
		if _nearby_vehicle != null:
			enter_vehicle_requested.emit(_nearby_vehicle)
	)
	btn_exit_vehicle.pressed.connect(func() -> void:
		exit_vehicle_requested.emit()
	)
	_build_landmark_buttons()
	_build_pro_hud_widgets()
	_update_fps_buttons()
	_apply_mode_ui()
	call_deferred("_refresh_joystick_home")


var _speedometer: Control = null
var _btn_cam_mode: Button = null
var _nav_label: Label = null
var _pause_overlay: ColorRect = null
var _money_panel: PanelContainer = null
var _money_label: Label = null
var _round_mgr: RoundManager = null
var _restart_cb: Callable = Callable()
var _round_overlay: ColorRect = null
var _round_title: Label = null
var _round_stats: Label = null
var _btn_pause: Button = null
var _gfx_manager: Node = null
var _opt_quality: OptionButton = null
var _opt_atmos: OptionButton = null

var _weapon_sys: WeaponSystem = null
var _btn_weapon: Button = null
var _btn_fire: Button = null
var _btn_aim: Button = null
var _btn_reload: Button = null
var _btn_handbrake: Button = null
var _veh_hp_bar: ProgressBar = null
var _crosshair: Control = null
var _crosshair_dot: ColorRect = null
var _toast_label: Label = null
var _toast_timer: float = 0.0
var _hit_flash_timer: float = 0.0
var _fire_finger_id: int = -1
var _hb_finger_id: int = -1


func bind_graphics_manager(gfx: Node) -> void:
	_gfx_manager = gfx
	if _gfx_manager == null:
		return
	if _opt_quality != null:
		_opt_quality.selected = int(_gfx_manager.get("current_quality"))
	if _opt_atmos != null:
		_opt_atmos.selected = int(_gfx_manager.get("current_atmosphere"))


func bind_weapon_system(ws: WeaponSystem) -> void:
	_weapon_sys = ws
	if _weapon_sys == null:
		return
	_weapon_sys.weapon_changed.connect(_on_weapon_changed)
	_weapon_sys.hit_confirmed.connect(func(is_down: bool, lbl: String) -> void:
		_hit_flash_timer = 0.22
		if is_down:
			_show_toast("%s destroyed!" % lbl, Color(1.0, 0.85, 0.28, 1.0))
	)
	_weapon_sys.notice.connect(func(txt: String) -> void:
		_show_toast(txt, Color(0.56, 0.94, 1.0, 1.0))
	)
	_on_weapon_changed(_weapon_sys.get_state())


func _show_toast(msg: String, col: Color = Color.WHITE) -> void:
	if _toast_label == null:
		return
	_toast_label.text = msg
	_toast_label.add_theme_color_override("font_color", col)
	_toast_label.visible = true
	_toast_timer = 2.4


func _on_weapon_changed(st: Dictionary) -> void:
	if _btn_weapon == null:
		return
	var slot_n: int = int(st.get("slot", 1))
	var wname: String = str(st.get("name", "Weapon"))
	var kind: String = str(st.get("kind", "melee"))
	if bool(st.get("in_temple_zone", false)):
		_btn_weapon.text = "TEMPLE · HOLSTERED"
	elif bool(st.get("reloading", false)):
		_btn_weapon.text = "[%d] %s · RELOAD" % [slot_n, wname]
	elif kind == "ranged":
		_btn_weapon.text = "[%d] %s  %d/%d" % [slot_n, wname, int(st.get("mag", 0)), int(st.get("reserve", 0))]
	else:
		_btn_weapon.text = "[%d] %s · ∞" % [slot_n, wname]
	if _btn_aim != null:
		var is_aim: bool = bool(st.get("aiming", false))
		_btn_aim.modulate = Color(0.42, 0.96, 1.0, 1.0) if is_aim else Color(1, 1, 1, 0.92)


func bind_round_manager(rm: RoundManager, restart_cb: Callable) -> void:
	_round_mgr = rm
	_restart_cb = restart_cb
	if _round_mgr != null:
		_round_mgr.money_changed.connect(func(amount: int) -> void:
			if _money_label != null:
				_money_label.text = "$ " + _format_money(amount)
		)
		_round_mgr.checkpoint_reached.connect(func(idx: int, label: String, reward: int) -> void:
			_show_toast("Checkpoint %d/5: %s (+$%d)" % [idx, label, reward])
		)
		_round_mgr.round_finished.connect(_on_round_finished)
		if _money_label != null:
			_money_label.text = "$ " + _format_money(_round_mgr.money)


func _format_money(val: int) -> String:
	var s: String = str(absi(val))
	var out: String = ""
	var count: int = 0
	for i: int in range(s.length() - 1, -1, -1):
		if count > 0 and count % 3 == 0:
			out = "," + out
		out = s[i] + out
		count += 1
	return ("-" if val < 0 else "") + out


func _on_round_finished(won: bool, summary: Dictionary) -> void:
	if _round_overlay == null:
		return
	var elapsed: float = float(summary.get("elapsed", 0.0))
	var best: float = float(summary.get("best_time", -1.0))
	var reached: int = int(summary.get("reached", 0))
	var total: int = int(summary.get("total", 5))
	var earned: int = int(summary.get("earned", 0))
	var best_txt: String = ("%d:%02d" % [int(best) / 60, int(best) % 60]) if best >= 0.0 else "--:--"
	_round_title.text = "ROUND COMPLETE!" if won else "TIME'S UP!"
	_round_title.add_theme_color_override("font_color", Color(0.98, 0.80, 0.24, 1.0) if won else Color(1.0, 0.44, 0.34, 1.0))
	_round_stats.text = "Checkpoints: %d / %d\nTime: %d:%02d  ·  Best: %s\nCash Earned: +$%s" % [
		reached, total, int(elapsed) / 60, int(elapsed) % 60, best_txt, _format_money(earned)
	]
	_round_overlay.visible = true
	if _weapon_sys != null:
		_weapon_sys.set_paused(true)
	if _active_vehicle != null and is_instance_valid(_active_vehicle) and _active_vehicle.has_method("set_paused"):
		_active_vehicle.call("set_paused", true)
	_clear_all_touch_states()


func _set_paused_state(paused: bool) -> void:
	if _pause_overlay != null:
		_pause_overlay.visible = paused
	if _round_mgr != null:
		_round_mgr.set_paused(paused)
	if _weapon_sys != null:
		_weapon_sys.set_paused(paused)
	if _active_vehicle != null and is_instance_valid(_active_vehicle) and _active_vehicle.has_method("set_paused"):
		_active_vehicle.call("set_paused", paused)
	if paused:
		_clear_all_touch_states()


func _build_pro_hud_widgets() -> void:
	# Sleek translucent dark glass styling on buttons matching reference mobile HUD
	_style_run_off = _make_circle_style(Color(0.07, 0.08, 0.11, 0.62), Color(0.92, 0.94, 0.96, 0.72), 44)
	_style_jump_off = _make_circle_style(Color(0.08, 0.14, 0.19, 0.66), Color(0.84, 0.94, 0.98, 0.80), 50)
	btn_run_visual.add_theme_stylebox_override("panel", _style_run_off)
	btn_jump_visual.add_theme_stylebox_override("panel", _style_jump_off)

	# 1. Analog circular speedometer (bottom-right above/beside driving controls)
	_speedometer = Control.new()
	_speedometer.name = "Speedometer"
	_speedometer.set_script(load("res://scripts/ui/speedometer.gd"))
	_speedometer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_speedometer.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_speedometer.offset_left = -156.0
	_speedometer.offset_top = -258.0
	_speedometer.offset_right = -24.0
	_speedometer.offset_bottom = -126.0
	_speedometer.visible = false
	root_control.add_child(_speedometer)

	# 2. 1P / 3P camera toggle pill (clearly above Brake/Rev pedal with zero overlap!)
	_btn_cam_mode = Button.new()
	_btn_cam_mode.name = "BtnCamMode"
	_btn_cam_mode.text = "CAM 3P"
	_btn_cam_mode.focus_mode = Control.FOCUS_NONE
	_btn_cam_mode.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_btn_cam_mode.offset_left = -282.0
	_btn_cam_mode.offset_top = -224.0
	_btn_cam_mode.offset_right = -182.0
	_btn_cam_mode.offset_bottom = -186.0
	var cam_sb: StyleBoxFlat = StyleBoxFlat.new()
	cam_sb.bg_color = Color(0.08, 0.10, 0.14, 0.78)
	cam_sb.border_color = Color(0.90, 0.92, 0.96, 0.70)
	cam_sb.set_border_width_all(2)
	cam_sb.set_corner_radius_all(18)
	_btn_cam_mode.add_theme_stylebox_override("normal", cam_sb)
	_btn_cam_mode.add_theme_font_size_override("font_size", 14)
	_btn_cam_mode.visible = false
	_btn_cam_mode.pressed.connect(func() -> void:
		if _active_vehicle != null and is_instance_valid(_active_vehicle) and _active_vehicle.has_method("toggle_camera_mode"):
			_active_vehicle.call("toggle_camera_mode")
			_btn_cam_mode.text = "CAM 1P" if bool(_active_vehicle.call("is_first_person")) else "CAM 3P"
	)
	root_control.add_child(_btn_cam_mode)

	# 3. Navigation indicator pill (top-center-left)
	var nav_bg: PanelContainer = PanelContainer.new()
	var nsb: StyleBoxFlat = StyleBoxFlat.new()
	nsb.bg_color = Color(0.06, 0.08, 0.11, 0.72)
	nsb.border_color = Color(0.98, 0.80, 0.24, 0.75)
	nsb.set_border_width_all(1)
	nsb.set_corner_radius_all(12)
	nsb.content_margin_left = 12; nsb.content_margin_right = 12
	nsb.content_margin_top = 4; nsb.content_margin_bottom = 4
	nav_bg.add_theme_stylebox_override("panel", nsb)
	nav_bg.position = Vector2(18.0, 122.0)
	nav_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_nav_label = Label.new()
	_nav_label.text = "● Go to Temple · -- m"
	_nav_label.add_theme_font_size_override("font_size", 13)
	_nav_label.add_theme_color_override("font_color", Color(1.0, 0.90, 0.56, 1.0))
	nav_bg.add_child(_nav_label)
	root_control.add_child(nav_bg)

	# 4. Money display pill + circular Pause button (clear of wider TopRightPanel "Swimming · South Tanks"!)
	_money_panel = PanelContainer.new()
	var msb: StyleBoxFlat = StyleBoxFlat.new()
	msb.bg_color = Color(0.06, 0.08, 0.10, 0.76)
	msb.border_color = Color(0.32, 0.82, 0.44, 0.75)
	msb.set_border_width_all(2)
	msb.set_corner_radius_all(14)
	msb.content_margin_left = 12; msb.content_margin_right = 12
	msb.content_margin_top = 4; msb.content_margin_bottom = 4
	_money_panel.add_theme_stylebox_override("panel", msb)
	_money_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_money_panel.offset_left = -362.0
	_money_panel.offset_top = 18.0
	_money_panel.offset_right = -256.0
	_money_panel.offset_bottom = 52.0
	_money_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ml: Label = Label.new()
	ml.text = "$ 12,500"
	ml.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ml.add_theme_font_size_override("font_size", 16)
	ml.add_theme_color_override("font_color", Color(0.46, 0.96, 0.54, 1.0))
	_money_label = ml
	_money_panel.add_child(ml)
	root_control.add_child(_money_panel)

	_btn_pause = Button.new()
	_btn_pause.name = "BtnPause"
	_btn_pause.text = "||"
	_btn_pause.focus_mode = Control.FOCUS_NONE
	_btn_pause.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_btn_pause.offset_left = -244.0
	_btn_pause.offset_top = 15.0
	_btn_pause.offset_right = -202.0
	_btn_pause.offset_bottom = 57.0
	_btn_pause.add_theme_stylebox_override("normal", _make_circle_style(Color(0.06, 0.08, 0.11, 0.78), Color(0.94, 0.94, 0.96, 0.85), 22))
	_btn_pause.add_theme_font_size_override("font_size", 15)
	_btn_pause.pressed.connect(func() -> void:
		if _pause_overlay != null:
			_set_paused_state(not _pause_overlay.visible)
	)
	root_control.add_child(_btn_pause)

	# 5. Clean Pause modal overlay
	_pause_overlay = ColorRect.new()
	_pause_overlay.name = "PauseOverlay"
	_pause_overlay.color = Color(0.02, 0.03, 0.05, 0.72)
	_pause_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause_overlay.visible = false
	var pc: CenterContainer = CenterContainer.new()
	pc.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause_overlay.add_child(pc)
	var box: PanelContainer = PanelContainer.new()
	var bsb: StyleBoxFlat = StyleBoxFlat.new()
	bsb.bg_color = Color(0.09, 0.11, 0.14, 0.95)
	bsb.border_color = Color(0.96, 0.80, 0.36, 0.80)
	bsb.set_border_width_all(2)
	bsb.set_corner_radius_all(16)
	bsb.content_margin_left = 28; bsb.content_margin_right = 28
	bsb.content_margin_top = 20; bsb.content_margin_bottom = 20
	box.add_theme_stylebox_override("panel", bsb)
	pc.add_child(box)
	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	box.add_child(vb)
	var title_l: Label = Label.new()
	title_l.text = "PAUSED · MARUDHAM"
	title_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_l.add_theme_font_size_override("font_size", 20)
	vb.add_child(title_l)
	var b_res: Button = Button.new(); b_res.text = "Resume"; b_res.custom_minimum_size = Vector2(180, 38)
	b_res.pressed.connect(func() -> void: _set_paused_state(false))
	vb.add_child(b_res)
	var b_map: Button = Button.new(); b_map.text = "Open Map"; b_map.custom_minimum_size = Vector2(180, 38)
	b_map.pressed.connect(func() -> void:
		_set_paused_state(false)
		set_map_open(true)
	)
	vb.add_child(b_map)
	var b_rnd: Button = Button.new(); b_rnd.text = "Restart Round"; b_rnd.custom_minimum_size = Vector2(180, 38)
	b_rnd.pressed.connect(func() -> void:
		_set_paused_state(false)
		if _round_overlay != null:
			_round_overlay.visible = false
		if _restart_cb.is_valid():
			_restart_cb.call()
	)
	vb.add_child(b_rnd)
	var b_rst: Button = Button.new(); b_rst.text = "Restart Scene"; b_rst.custom_minimum_size = Vector2(180, 38)
	b_rst.pressed.connect(func() -> void: get_tree().reload_current_scene())
	vb.add_child(b_rst)

	# 5b. Round Complete / Time's Up Summary Modal with Play Again & Free Roam
	_round_overlay = ColorRect.new()
	_round_overlay.name = "RoundOverlay"
	_round_overlay.color = Color(0.02, 0.03, 0.05, 0.78)
	_round_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_round_overlay.visible = false
	var rpc: CenterContainer = CenterContainer.new()
	rpc.set_anchors_preset(Control.PRESET_FULL_RECT)
	_round_overlay.add_child(rpc)
	var rbox: PanelContainer = PanelContainer.new()
	var rsb: StyleBoxFlat = StyleBoxFlat.new()
	rsb.bg_color = Color(0.08, 0.11, 0.15, 0.96)
	rsb.border_color = Color(0.98, 0.80, 0.24, 0.92)
	rsb.set_border_width_all(3)
	rsb.set_corner_radius_all(18)
	rsb.content_margin_left = 34; rsb.content_margin_right = 34
	rsb.content_margin_top = 24; rsb.content_margin_bottom = 24
	rbox.add_theme_stylebox_override("panel", rsb)
	rpc.add_child(rbox)
	var rvb: VBoxContainer = VBoxContainer.new()
	rvb.add_theme_constant_override("separation", 14)
	rbox.add_child(rvb)
	_round_title = Label.new()
	_round_title.text = "ROUND COMPLETE!"
	_round_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_round_title.add_theme_font_size_override("font_size", 26)
	rvb.add_child(_round_title)
	_round_stats = Label.new()
	_round_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_round_stats.add_theme_font_size_override("font_size", 16)
	rvb.add_child(_round_stats)
	var b_again: Button = Button.new()
	b_again.name = "BtnPlayAgain"
	b_again.text = "PLAY AGAIN"
	b_again.custom_minimum_size = Vector2(220, 44)
	b_again.add_theme_font_size_override("font_size", 17)
	b_again.pressed.connect(func() -> void:
		_round_overlay.visible = false
		_set_paused_state(false)
		if _restart_cb.is_valid():
			_restart_cb.call()
	)
	rvb.add_child(b_again)
	var b_roam: Button = Button.new()
	b_roam.name = "BtnFreeRoam"
	b_roam.text = "FREE ROAM"
	b_roam.custom_minimum_size = Vector2(220, 40)
	b_roam.pressed.connect(func() -> void:
		_round_overlay.visible = false
		_set_paused_state(false)
		if _round_mgr != null:
			_round_mgr.enter_free_roam()
	)
	rvb.add_child(b_roam)
	root_control.add_child(_round_overlay)
	var sens_lbl: Label = Label.new()
	sens_lbl.text = "Camera Sensitivity: 1.0x"
	sens_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sens_lbl.add_theme_font_size_override("font_size", 13)
	vb.add_child(sens_lbl)
	var sens_slider: HSlider = HSlider.new()
	sens_slider.min_value = 0.0025
	sens_slider.max_value = 0.0110
	sens_slider.step = 0.0005
	sens_slider.value = look_sensitivity
	sens_slider.custom_minimum_size = Vector2(180, 22)
	sens_slider.value_changed.connect(func(v: float) -> void:
		look_sensitivity = v
		sens_lbl.text = "Camera Sensitivity: %.1fx" % (v / 0.0055)
		if _camera_rig != null and _camera_rig.has_method("set_touch_sensitivity"):
			_camera_rig.call("set_touch_sensitivity", v)
	)
	vb.add_child(sens_slider)

	var gfx_lbl: Label = Label.new()
	gfx_lbl.text = "Graphics Quality"
	gfx_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	gfx_lbl.add_theme_font_size_override("font_size", 13)
	vb.add_child(gfx_lbl)
	_opt_quality = OptionButton.new()
	_opt_quality.custom_minimum_size = Vector2(180, 32)
	for qn: String in ["Low", "Medium", "High", "Ultra"]:
		_opt_quality.add_item(qn)
	_opt_quality.selected = 2
	_opt_quality.item_selected.connect(func(idx: int) -> void:
		if _gfx_manager != null and _gfx_manager.has_method("set_quality"):
			_gfx_manager.call("set_quality", idx)
	)
	vb.add_child(_opt_quality)

	var atm_lbl: Label = Label.new()
	atm_lbl.text = "Atmosphere / Time"
	atm_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	atm_lbl.add_theme_font_size_override("font_size", 13)
	vb.add_child(atm_lbl)
	_opt_atmos = OptionButton.new()
	_opt_atmos.custom_minimum_size = Vector2(180, 32)
	for an: String in ["Daytime", "Sunset", "Night", "Rainy"]:
		_opt_atmos.add_item(an)
	_opt_atmos.selected = 0
	_opt_atmos.item_selected.connect(func(idx: int) -> void:
		if _gfx_manager != null and _gfx_manager.has_method("set_atmosphere"):
			_gfx_manager.call("set_atmosphere", idx)
	)
	vb.add_child(_opt_atmos)
	root_control.add_child(_pause_overlay)

	# 6. Modern translucent circular joystick styling (fixed home, crisp glowing ring & thumb indicator)
	var j_base_sb: StyleBoxFlat = StyleBoxFlat.new()
	j_base_sb.bg_color = Color(0.05, 0.07, 0.10, 0.42)
	j_base_sb.border_color = Color(0.92, 0.95, 0.98, 0.56)
	j_base_sb.set_border_width_all(3)
	j_base_sb.set_corner_radius_all(90)
	joystick_base.add_theme_stylebox_override("panel", j_base_sb)
	var j_knob_sb: StyleBoxFlat = StyleBoxFlat.new()
	j_knob_sb.bg_color = Color(0.94, 0.96, 1.0, 0.78)
	j_knob_sb.border_color = Color(0.24, 0.76, 0.98, 0.92)
	j_knob_sb.set_border_width_all(3)
	j_knob_sb.set_corner_radius_all(48)
	joystick_knob.add_theme_stylebox_override("panel", j_knob_sb)

	# 7. Fictional Weapon HUD (Weapon cycle pill, AIM/FIRE/R buttons, Crosshair, Toast banner)
	_btn_weapon = Button.new()
	_btn_weapon.name = "BtnWeaponSelect"
	_btn_weapon.text = "[2] Dart Pistol  12/60"
	_btn_weapon.focus_mode = Control.FOCUS_NONE
	_btn_weapon.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_btn_weapon.offset_left = -418.0
	_btn_weapon.offset_top = 60.0
	_btn_weapon.offset_right = -202.0
	_btn_weapon.offset_bottom = 92.0
	_btn_weapon.add_theme_font_size_override("font_size", 12)
	_btn_weapon.add_theme_stylebox_override("normal", _make_circle_style(Color(0.06, 0.09, 0.14, 0.80), Color(0.28, 0.88, 1.0, 0.80), 12))
	_btn_weapon.pressed.connect(func() -> void:
		if _weapon_sys != null:
			_weapon_sys.cycle_weapon(1)
	)
	root_control.add_child(_btn_weapon)

	_btn_fire = Button.new()
	_btn_fire.name = "BtnFire"
	_btn_fire.text = "FIRE"
	_btn_fire.focus_mode = Control.FOCUS_NONE
	_btn_fire.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_btn_fire.offset_left = -316.0
	_btn_fire.offset_top = -172.0
	_btn_fire.offset_right = -236.0
	_btn_fire.offset_bottom = -92.0
	_btn_fire.add_theme_font_size_override("font_size", 15)
	_btn_fire.add_theme_stylebox_override("normal", _make_circle_style(Color(0.76, 0.18, 0.14, 0.82), Color(1.0, 0.72, 0.42, 0.92), 40))
	_btn_fire.button_down.connect(func() -> void:
		if _weapon_sys != null: _weapon_sys.set_touch_fire(true)
	)
	_btn_fire.button_up.connect(func() -> void:
		if _weapon_sys != null: _weapon_sys.set_touch_fire(false)
	)
	root_control.add_child(_btn_fire)

	_btn_aim = Button.new()
	_btn_aim.name = "BtnAim"
	_btn_aim.text = "AIM"
	_btn_aim.focus_mode = Control.FOCUS_NONE
	_btn_aim.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_btn_aim.offset_left = -222.0
	_btn_aim.offset_top = -238.0
	_btn_aim.offset_right = -156.0
	_btn_aim.offset_bottom = -172.0
	_btn_aim.add_theme_font_size_override("font_size", 13)
	_btn_aim.add_theme_stylebox_override("normal", _make_circle_style(Color(0.08, 0.14, 0.22, 0.78), Color(0.32, 0.90, 1.0, 0.85), 34))
	_btn_aim.pressed.connect(func() -> void:
		if _weapon_sys != null: _weapon_sys.toggle_aim()
	)
	root_control.add_child(_btn_aim)

	_btn_reload = Button.new()
	_btn_reload.name = "BtnReload"
	_btn_reload.text = "R"
	_btn_reload.focus_mode = Control.FOCUS_NONE
	_btn_reload.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_btn_reload.offset_left = -132.0
	_btn_reload.offset_top = -256.0
	_btn_reload.offset_right = -78.0
	_btn_reload.offset_bottom = -202.0
	_btn_reload.add_theme_font_size_override("font_size", 15)
	_btn_reload.add_theme_stylebox_override("normal", _make_circle_style(Color(0.08, 0.10, 0.14, 0.76), Color(0.92, 0.94, 0.98, 0.78), 28))
	_btn_reload.pressed.connect(func() -> void:
		if _weapon_sys != null: _weapon_sys.request_reload()
	)
	root_control.add_child(_btn_reload)

	# 8. Driving Handbrake (HB) button + Vehicle Health Bar
	_btn_handbrake = Button.new()
	_btn_handbrake.name = "BtnHandbrake"
	_btn_handbrake.text = "HB"
	_btn_handbrake.focus_mode = Control.FOCUS_NONE
	_btn_handbrake.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_btn_handbrake.offset_left = -356.0
	_btn_handbrake.offset_top = -124.0
	_btn_handbrake.offset_right = -292.0
	_btn_handbrake.offset_bottom = -60.0
	_btn_handbrake.visible = false
	_btn_handbrake.add_theme_font_size_override("font_size", 14)
	_btn_handbrake.add_theme_stylebox_override("normal", _make_circle_style(Color(0.32, 0.10, 0.10, 0.80), Color(1.0, 0.52, 0.24, 0.90), 32))
	_btn_handbrake.button_down.connect(func() -> void:
		if _active_vehicle != null and _active_vehicle.has_method("set_handbrake_held"):
			_active_vehicle.call("set_handbrake_held", true)
	)
	_btn_handbrake.button_up.connect(func() -> void:
		if _active_vehicle != null and _active_vehicle.has_method("set_handbrake_held"):
			_active_vehicle.call("set_handbrake_held", false)
	)
	root_control.add_child(_btn_handbrake)

	_veh_hp_bar = ProgressBar.new()
	_veh_hp_bar.name = "VehicleHPBar"
	_veh_hp_bar.min_value = 0.0; _veh_hp_bar.max_value = 100.0; _veh_hp_bar.value = 100.0
	_veh_hp_bar.show_percentage = false
	_veh_hp_bar.visible = false
	_veh_hp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_veh_hp_bar.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_veh_hp_bar.offset_left = -152.0
	_veh_hp_bar.offset_top = -278.0
	_veh_hp_bar.offset_right = -24.0
	_veh_hp_bar.offset_bottom = -268.0
	var hp_bg: StyleBoxFlat = StyleBoxFlat.new(); hp_bg.bg_color = Color(0.06, 0.08, 0.10, 0.72); hp_bg.set_corner_radius_all(6)
	var hp_fill: StyleBoxFlat = StyleBoxFlat.new(); hp_fill.bg_color = Color(0.28, 0.92, 0.44, 0.92); hp_fill.set_corner_radius_all(6)
	_veh_hp_bar.add_theme_stylebox_override("background", hp_bg)
	_veh_hp_bar.add_theme_stylebox_override("fill", hp_fill)
	root_control.add_child(_veh_hp_bar)
	if look_hint != null:
		look_hint.offset_top = -286.0
		look_hint.offset_bottom = -262.0

	# 9. Crisp Dynamic Center Crosshair + Toast Feedback Label
	_crosshair = Control.new()
	_crosshair.name = "Crosshair"
	_crosshair.set_anchors_preset(Control.PRESET_CENTER)
	_crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_crosshair_dot = ColorRect.new()
	_crosshair_dot.size = Vector2(6, 6); _crosshair_dot.position = Vector2(-3, -3)
	_crosshair_dot.color = Color(0.45, 0.96, 1.0, 0.85)
	_crosshair_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_crosshair.add_child(_crosshair_dot)
	for tick: Vector2 in [Vector2(-14, -1), Vector2(6, -1), Vector2(-1, -14), Vector2(-1, 6)]:
		var tr: ColorRect = ColorRect.new()
		tr.size = Vector2(8, 2) if absf(tick.x) > 2.0 else Vector2(2, 8)
		tr.position = tick
		tr.color = Color(0.95, 0.98, 1.0, 0.76)
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_crosshair.add_child(tr)
	root_control.add_child(_crosshair)

	_toast_label = Label.new()
	_toast_label.name = "ToastNotice"
	_toast_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toast_label.offset_left = -220.0; _toast_label.offset_right = 220.0
	_toast_label.offset_top = 104.0; _toast_label.offset_bottom = 132.0
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.add_theme_font_size_override("font_size", 15)
	_toast_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	_toast_label.add_theme_constant_override("shadow_offset_y", 2)
	_toast_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_label.visible = false
	root_control.add_child(_toast_label)


func _build_landmark_buttons() -> void:
	for lm: Dictionary in MarudhamMapData.LANDMARKS:
		var b: Button = Button.new()
		b.text = str(lm["name"])
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", 13)
		var pos: Vector3 = lm["pos"] as Vector3
		var yaw: float = float(lm["yaw"])
		b.pressed.connect(func() -> void:
			landmark_selected.emit(pos, yaw)
			set_map_open(false)
		)
		landmark_row.add_child(b)


func bind_targets(player_node: Node, sun_node: DirectionalLight3D) -> void:
	_player = player_node
	if _player != null and _player.has_method("get_camera_rig"):
		_camera_rig = _player.call("get_camera_rig") as Node3D
	_sun_light = sun_node
	_update_fps_buttons()


func _enter_label_for(kind: String) -> String:
	match kind:
		"bike": return "RIDE BIKE"
		"bus": return "ENTER BUS"
		"auto": return "ENTER AUTO"
		"truck": return "ENTER TRUCK"
		"van": return "ENTER VAN"
		_: return "ENTER CAR"


func _exit_label_for(kind: String) -> String:
	match kind:
		"bike": return "EXIT BIKE"
		"bus": return "EXIT BUS"
		"auto": return "EXIT AUTO"
		"truck": return "EXIT TRUCK"
		"van": return "EXIT VAN"
		_: return "EXIT CAR"


func set_nearby_vehicle(veh: Node3D, kind_hint: String = "") -> void:
	_nearby_vehicle = veh if (veh != null and is_instance_valid(veh)) else null
	if _active_vehicle == null and not _map_open and _nearby_vehicle != null:
		var vkind: String = kind_hint if kind_hint != "" else str(_nearby_vehicle.get("vehicle_kind"))
		btn_enter_vehicle.text = _enter_label_for(vkind)
		btn_enter_vehicle.visible = true
	else:
		btn_enter_vehicle.visible = false


func set_active_vehicle(veh: Node3D) -> void:
	_active_vehicle = veh if (veh != null and is_instance_valid(veh)) else null
	_clear_all_touch_states()
	if _active_vehicle != null:
		var vkind: String = str(_active_vehicle.get("vehicle_kind"))
		btn_exit_vehicle.text = _exit_label_for(vkind)
	_apply_mode_ui()


func set_map_open(open: bool) -> void:
	_map_open = open
	_clear_all_touch_states()
	_apply_mode_ui()
	map_mode_changed.emit(_map_open)


func is_map_open() -> bool:
	return _map_open


func get_debug_state() -> Dictionary:
	return {
		"move_vec": _move_vec,
		"run_toggled": _run_toggled,
		"map_open": _map_open,
		"driving": _active_vehicle != null,
		"enter_visible": btn_enter_vehicle.visible,
		"enter_text": btn_enter_vehicle.text,
		"exit_visible": btn_exit_vehicle.visible,
		"exit_text": btn_exit_vehicle.text,
		"district": district_label.text,
		"credit_text": credit_label.text,
	}


func _clear_all_touch_states() -> void:
	_move_finger_id = -1; _look_finger_id = -1; _run_finger_id = -1; _jump_finger_id = -1
	_steer_l_id = -1; _steer_r_id = -1; _gas_id = -1; _brake_id = -1
	_fire_finger_id = -1; _hb_finger_id = -1
	_mouse_move_active = false; _mouse_look_active = false; _mouse_drive_action = ""
	if _weapon_sys != null:
		_weapon_sys.set_touch_fire(false)
	if _active_vehicle != null and is_instance_valid(_active_vehicle) and _active_vehicle.has_method("set_handbrake_held"):
		_active_vehicle.call("set_handbrake_held", false)
	_reset_joystick()
	_push_drive_inputs()


func _apply_mode_ui() -> void:
	var driving: bool = _active_vehicle != null
	joystick_base.visible = not _map_open and not driving
	btn_run_visual.visible = not _map_open and not driving
	btn_jump_visual.visible = not _map_open and not driving
	look_hint.visible = not _map_open and not driving
	drive_controls.visible = not _map_open and driving
	btn_exit_vehicle.visible = not _map_open and driving
	btn_enter_vehicle.visible = not _map_open and not driving and _nearby_vehicle != null
	speed_label.visible = not _map_open and driving
	if _speedometer != null:
		_speedometer.visible = not _map_open and driving
	if _btn_handbrake != null:
		_btn_handbrake.visible = not _map_open and driving
	if _veh_hp_bar != null:
		_veh_hp_bar.visible = not _map_open and driving
	if _btn_weapon != null:
		_btn_weapon.visible = not _map_open and not driving
	if _btn_fire != null:
		_btn_fire.visible = not _map_open and not driving
		if not _btn_fire.visible and _weapon_sys != null:
			_weapon_sys.set_touch_fire(false)
	if _btn_aim != null:
		_btn_aim.visible = not _map_open and not driving
	if _btn_reload != null:
		_btn_reload.visible = not _map_open and not driving
	if _crosshair != null:
		_crosshair.visible = not _map_open and not driving
	if _btn_cam_mode != null:
		_btn_cam_mode.visible = not _map_open and driving
		if driving and _active_vehicle.has_method("is_first_person"):
			_btn_cam_mode.text = "CAM 1P" if bool(_active_vehicle.call("is_first_person")) else "CAM 3P"
	landmark_bar.visible = _map_open
	btn_map.text = "PLAY" if _map_open else "MAP"


func _process(delta: float) -> void:
	_fps_accum += delta
	if _fps_accum >= 0.35:
		var fps: int = int(round(Engine.get_frames_per_second()))
		var cap_txt: String = "30" if _cap_30 else "Max"
		fps_label.text = "MARUDHAM  |  FPS: %d / %s" % [fps, cap_txt]
		_fps_accum = 0.0

	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0 and _toast_label != null:
			_toast_label.visible = false
	if _hit_flash_timer > 0.0:
		_hit_flash_timer = maxf(0.0, _hit_flash_timer - delta)

	var ref_pos: Vector3 = Vector3.ZERO
	var has_pos: bool = false
	if _active_vehicle != null and is_instance_valid(_active_vehicle):
		var vpos: Vector3 = _active_vehicle.global_position
		var vyaw: float = _active_vehicle.rotation.y
		ref_pos = vpos; has_pos = true
		minimap.call("update_player", vpos, vyaw)
		district_label.text = MarudhamMapData.get_district_name(vpos)
		var kmh: int = int(_active_vehicle.call("get_speed_kmh"))
		var kind_lbl: String = str(_active_vehicle.get("vehicle_kind")).to_upper()
		speed_label.text = "%d km/h · %s" % [kmh, kind_lbl]
		if _speedometer != null:
			var gear_s: String = str(_active_vehicle.call("get_gear_label")) if _active_vehicle.has_method("get_gear_label") else "1"
			var rpm_v: float = float(_active_vehicle.call("get_rpm_norm")) if _active_vehicle.has_method("get_rpm_norm") else 0.2
			_speedometer.call("update_telemetry", kmh, rpm_v, gear_s)
		if _veh_hp_bar != null and _active_vehicle.has_method("get_health_norm"):
			var hp_n: float = float(_active_vehicle.call("get_health_norm"))
			_veh_hp_bar.value = hp_n * 100.0
			_veh_hp_bar.modulate = Color(0.32, 1.0, 0.44) if hp_n > 0.55 else (Color(1.0, 0.80, 0.24) if hp_n > 0.28 else Color(1.0, 0.28, 0.22))
	elif _player != null and is_instance_valid(_player):
		var ppos: Vector3 = (_player as Node3D).global_position
		ref_pos = ppos; has_pos = true
		var yaw: float = _camera_rig.rotation.y if _camera_rig != null else 0.0
		minimap.call("update_player", ppos, yaw)
		var dname: String = MarudhamMapData.get_district_name(ppos)
		var swim_on: bool = _player.has_method("is_swimming") and bool(_player.call("is_swimming"))
		district_label.text = ("Swimming · " + dname) if swim_on else dname
		var j_lbl: Label = btn_jump_visual.get_node_or_null("Label") as Label
		if j_lbl != null:
			j_lbl.text = "OUT" if swim_on else "JUMP"
		if _crosshair != null and _crosshair_dot != null and _weapon_sys != null:
			var hov: bool = _weapon_sys.is_hovering_target()
			if _hit_flash_timer > 0.0:
				_crosshair_dot.color = Color(1.0, 0.86, 0.18, 1.0)
				_crosshair.scale = Vector2(1.32, 1.32)
			elif hov:
				_crosshair_dot.color = Color(1.0, 0.34, 0.24, 1.0)
				_crosshair.scale = Vector2(1.12, 1.12)
			else:
				_crosshair_dot.color = Color(0.45, 0.96, 1.0, 0.85)
				_crosshair.scale = Vector2.ONE if not _weapon_sys.is_aiming() else Vector2(0.84, 0.84)

	if has_pos and _nav_label != null:
		if _round_mgr != null:
			_nav_label.text = _round_mgr.get_hud_text(ref_pos)
		else:
			var t_dist: int = int(round(Vector2(ref_pos.x, ref_pos.z).distance_to(Vector2(-48.0, -14.0))))
			if t_dist < 16:
				_nav_label.text = "● At Temple Gate"
			else:
				_nav_label.text = "● Go to Temple · %d m" % t_dist

	if _active_vehicle == null:
		if _run_finger_id == -1 and Input.is_action_pressed("sprint") and not _run_toggled:
			btn_run_visual.add_theme_stylebox_override("panel", _style_run_on)
		elif not _run_toggled:
			btn_run_visual.add_theme_stylebox_override("panel", _style_run_off)


func _refresh_joystick_home() -> void:
	_joystick_center = joystick_base.get_global_rect().get_center()
	_place_knob(Vector2.ZERO)


func _push_drive_inputs() -> void:
	if _active_vehicle == null:
		return
	var gas_on: bool = _gas_id != -1 or _mouse_drive_action == "gas"
	var brk_on: bool = _brake_id != -1 or _mouse_drive_action == "brake"
	var sl_on: bool = _steer_l_id != -1 or _mouse_drive_action == "left"
	var sr_on: bool = _steer_r_id != -1 or _mouse_drive_action == "right"
	var throttle: float = (1.0 if gas_on else 0.0) - (1.0 if brk_on else 0.0)
	var steer: float = (1.0 if sr_on else 0.0) - (1.0 if sl_on else 0.0)
	_active_vehicle.call("set_touch_controls", throttle, steer)
	btn_gas.modulate = Color(1.15, 1.15, 1.15, 1.0) if gas_on else Color(1, 1, 1, 0.88)
	btn_brake.modulate = Color(1.15, 1.15, 1.15, 1.0) if brk_on else Color(1, 1, 1, 0.88)
	btn_steer_left.modulate = Color(1.15, 1.15, 1.15, 1.0) if sl_on else Color(1, 1, 1, 0.88)
	btn_steer_right.modulate = Color(1.15, 1.15, 1.15, 1.0) if sr_on else Color(1, 1, 1, 0.88)


func _input(event: InputEvent) -> void:
	if _map_open:
		return
	if event is InputEventScreenTouch:
		_handle_screen_touch(event as InputEventScreenTouch)
	elif event is InputEventScreenDrag:
		_handle_screen_drag(event as InputEventScreenDrag)
	elif event.device != InputEvent.DEVICE_ID_EMULATION:
		if event is InputEventMouseButton:
			_handle_desktop_mouse_button(event as InputEventMouseButton)
		elif event is InputEventMouseMotion:
			_handle_desktop_mouse_motion(event as InputEventMouseMotion)


func _to_canvas(screen_pos: Vector2) -> Vector2:
	return root_control.get_canvas_transform().affine_inverse() * screen_pos


func _hit_control(ctrl: Control, canvas_pos: Vector2, pad: float = 14.0) -> bool:
	return ctrl != null and ctrl.visible and ctrl.get_global_rect().grow(pad).has_point(canvas_pos)


func _is_blocked_by_hud(pos: Vector2) -> bool:
	if _pause_overlay != null and _pause_overlay.visible:
		return true
	if _round_overlay != null and _round_overlay.visible:
		return true
	if _hit_control(_btn_pause, pos, 8.0) or _hit_control(_money_panel, pos, 6.0) or _hit_control(_btn_cam_mode, pos, 6.0):
		return true
	if _hit_control(btn_shadows, pos, 6.0) or _hit_control(btn_cap, pos, 6.0) or _hit_control(btn_map, pos, 8.0):
		return true
	if _hit_control(btn_enter_vehicle, pos, 10.0) or _hit_control(btn_exit_vehicle, pos, 10.0):
		return true
	if _hit_control(_btn_weapon, pos, 8.0) or _hit_control(_btn_fire, pos, 12.0) or _hit_control(_btn_aim, pos, 10.0) or _hit_control(_btn_reload, pos, 10.0) or _hit_control(_btn_handbrake, pos, 12.0):
		return true
	var tl: Control = root_control.get_node_or_null("TopLeftBar") as Control
	var tr: Control = root_control.get_node_or_null("TopRightPanel") as Control
	if _hit_control(tl, pos, 6.0) or _hit_control(tr, pos, 6.0):
		return true
	return false


func is_hud_blocking_point(screen_pos: Vector2) -> bool:
	if _map_open:
		return true
	return _is_blocked_by_hud(_to_canvas(screen_pos))


func _handle_screen_touch(ev: InputEventScreenTouch) -> void:
	var pos: Vector2 = _to_canvas(ev.position)
	if ev.pressed:
		if _is_blocked_by_hud(pos):
			return
		if _active_vehicle != null:
			if _gas_id == -1 and _hit_control(btn_gas, pos, 18.0):
				_gas_id = ev.index; _push_drive_inputs(); return
			if _brake_id == -1 and _hit_control(btn_brake, pos, 18.0):
				_brake_id = ev.index; _push_drive_inputs(); return
			if _steer_l_id == -1 and _hit_control(btn_steer_left, pos, 18.0):
				_steer_l_id = ev.index; _push_drive_inputs(); return
			if _steer_r_id == -1 and _hit_control(btn_steer_right, pos, 18.0):
				_steer_r_id = ev.index; _push_drive_inputs(); return
			return
		# On-foot simultaneous multitouch (buttons always take priority over camera!)
		if _jump_finger_id == -1 and _hit_control(btn_jump_visual, pos, 18.0):
			_jump_finger_id = ev.index
			btn_jump_visual.add_theme_stylebox_override("panel", _style_jump_on)
			if _player != null:
				_player.call("request_jump")
			return
		if _run_finger_id == -1 and _hit_control(btn_run_visual, pos, 18.0):
			_run_finger_id = ev.index
			_set_run_toggled(not _run_toggled)
			return
		# Fixed comfortable bottom-left joystick hit circle (never hijacks mid-screen or top buttons!)
		if _move_finger_id == -1 and _hit_control(joystick_base, pos, 44.0):
			_move_finger_id = ev.index
			_joystick_center = joystick_base.get_global_rect().get_center()
			_update_joystick(pos)
			return
		# Right half reserved cleanly for smooth horizontal & vertical camera rotation
		var vp_size: Vector2 = get_viewport().get_visible_rect().size
		if _look_finger_id == -1 and pos.x >= vp_size.x * 0.48:
			_look_finger_id = ev.index
			look_hint.modulate.a = 0.2
			return
	else:
		if ev.index == _gas_id:
			_gas_id = -1; _push_drive_inputs()
		elif ev.index == _brake_id:
			_brake_id = -1; _push_drive_inputs()
		elif ev.index == _steer_l_id:
			_steer_l_id = -1; _push_drive_inputs()
		elif ev.index == _steer_r_id:
			_steer_r_id = -1; _push_drive_inputs()
		elif ev.index == _move_finger_id:
			_move_finger_id = -1; _reset_joystick()
		elif ev.index == _look_finger_id:
			_look_finger_id = -1; look_hint.modulate.a = 0.55
		elif ev.index == _run_finger_id:
			_run_finger_id = -1
		elif ev.index == _jump_finger_id:
			_jump_finger_id = -1
			btn_jump_visual.add_theme_stylebox_override("panel", _style_jump_off)


func _handle_screen_drag(ev: InputEventScreenDrag) -> void:
	if _active_vehicle != null or (_pause_overlay != null and _pause_overlay.visible):
		return
	if ev.index == _move_finger_id:
		_update_joystick(_to_canvas(ev.position))
	elif ev.index == _look_finger_id and _camera_rig != null:
		_camera_rig.call("apply_look_delta", ev.relative, look_sensitivity)


func _handle_desktop_mouse_button(ev: InputEventMouseButton) -> void:
	if ev.button_index != MOUSE_BUTTON_LEFT:
		return
	var pos: Vector2 = _to_canvas(ev.position)
	var vp: Viewport = get_viewport()
	if ev.pressed:
		if _is_blocked_by_hud(pos):
			return
		if _active_vehicle != null:
			if _hit_control(btn_gas, pos, 6.0): _mouse_drive_action = "gas"; _push_drive_inputs(); vp.set_input_as_handled(); return
			if _hit_control(btn_brake, pos, 6.0): _mouse_drive_action = "brake"; _push_drive_inputs(); vp.set_input_as_handled(); return
			if _hit_control(btn_steer_left, pos, 6.0): _mouse_drive_action = "left"; _push_drive_inputs(); vp.set_input_as_handled(); return
			if _hit_control(btn_steer_right, pos, 6.0): _mouse_drive_action = "right"; _push_drive_inputs(); vp.set_input_as_handled(); return
			return
		if _hit_control(btn_jump_visual, pos, 6.0):
			btn_jump_visual.add_theme_stylebox_override("panel", _style_jump_on)
			if _player != null:
				_player.call("request_jump")
			vp.set_input_as_handled()
			return
		if _hit_control(btn_run_visual, pos, 6.0):
			_set_run_toggled(not _run_toggled)
			vp.set_input_as_handled()
			return
		if _hit_control(joystick_base, pos, 28.0):
			_mouse_move_active = true
			_joystick_center = joystick_base.get_global_rect().get_center()
			_update_joystick(pos)
			vp.set_input_as_handled()
			return
		var vp_size: Vector2 = vp.get_visible_rect().size
		if pos.x >= vp_size.x * 0.48:
			_mouse_look_active = true
			vp.set_input_as_handled()
	else:
		if _mouse_drive_action != "":
			_mouse_drive_action = ""
			_push_drive_inputs()
		if _mouse_move_active:
			_mouse_move_active = false
			_reset_joystick()
		_mouse_look_active = false
		btn_jump_visual.add_theme_stylebox_override("panel", _style_jump_off)


func _handle_desktop_mouse_motion(ev: InputEventMouseMotion) -> void:
	if _active_vehicle != null or (_pause_overlay != null and _pause_overlay.visible):
		return
	if _mouse_move_active:
		_update_joystick(_to_canvas(ev.position))
	elif _mouse_look_active and _camera_rig != null:
		_camera_rig.call("apply_look_delta", ev.relative, look_sensitivity)


func _update_joystick(canvas_pos: Vector2) -> void:
	var offset: Vector2 = canvas_pos - _joystick_center
	var clamped: Vector2 = offset.limit_length(joystick_radius)
	_place_knob(clamped)
	var raw: Vector2 = clamped / joystick_radius
	var mag: float = raw.length()
	if mag < joystick_deadzone:
		_move_vec = Vector2.ZERO
	else:
		# Remap [deadzone..1] -> [0..1] smoothly with gentle exponential curve for natural walk/run control
		var remapped: float = clampf((mag - joystick_deadzone) / (1.0 - joystick_deadzone), 0.0, 1.0)
		var curved: float = pow(remapped, 1.32)
		_move_vec = raw.normalized() * curved
	if _player != null:
		_player.call("set_move_input", _move_vec)


func _reset_joystick() -> void:
	_move_vec = Vector2.ZERO
	_place_knob(Vector2.ZERO)
	if _player != null:
		_player.call("set_move_input", Vector2.ZERO)


func _place_knob(offset: Vector2) -> void:
	joystick_knob.position = joystick_base.size * 0.5 - joystick_knob.size * 0.5 + offset


func _set_run_toggled(active: bool) -> void:
	_run_toggled = active
	btn_run_label.text = "RUN\nON" if active else "RUN"
	btn_run_visual.add_theme_stylebox_override("panel", _style_run_on if active else _style_run_off)
	if _player != null:
		_player.call("set_sprint_held", active)


func _on_toggle_shadows() -> void:
	if _sun_light != null:
		_sun_light.shadow_enabled = not _sun_light.shadow_enabled
	_update_fps_buttons()


func _on_toggle_cap() -> void:
	_cap_30 = not _cap_30
	Engine.max_fps = 30 if _cap_30 else 0
	_update_fps_buttons()


func _on_toggle_map() -> void:
	set_map_open(not _map_open)


func _update_fps_buttons() -> void:
	var sh_on: bool = _sun_light != null and _sun_light.shadow_enabled
	btn_shadows.text = "Shadows: ON" if sh_on else "Shadows: OFF"
	btn_cap.text = "Cap: 30" if _cap_30 else "Cap: Max"


func _make_circle_style(bg: Color, border: Color, radius: int) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(radius)
	return sb
