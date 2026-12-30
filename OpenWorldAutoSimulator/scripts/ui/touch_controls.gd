extends CanvasLayer
## Simultaneous multi-touch HUD for both on-foot exploration and vehicle driving.
## Features: left joystick, right look drag, Run/Jump, BIG contextual Enter/Exit buttons,
## dedicated multi-touch steering + Gas/Brake pedals, live speedometer, circular minimap, and MAP overview.

signal map_mode_changed(is_map_open: bool)
signal landmark_selected(pos: Vector3, yaw_deg: float)
signal enter_vehicle_requested(vehicle: Node3D)
signal exit_vehicle_requested()
signal garage_requested()
signal settings_requested()
signal main_menu_requested()
signal context_action_requested()
signal bag_requested()

@export var joystick_radius: float = 68.0
@export var joystick_deadzone: float = 0.14
@export var look_sensitivity: float = 0.0055

@onready var root_control: Control = $Root
@onready var top_left_bar: PanelContainer = $Root/TopLeftBar
@onready var top_right_panel: PanelContainer = $Root/TopRightPanel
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
var _menu_open: bool = false
var _hud_full: bool = true
var _show_fps: bool = false
var _fps_accum: float = 0.0
var _cap_30: bool = true

var _style_run_off: StyleBoxFlat
var _style_run_on: StyleBoxFlat
var _style_jump_off: StyleBoxFlat
var _style_jump_on: StyleBoxFlat


func _ready() -> void:
	_style_run_off = UITheme.make_circle(Color(0.04, 0.06, 0.09, 0.50), Color(1, 1, 1, 0.34), 44, 2)
	_style_run_on = UITheme.make_circle(Color(0.957, 0.725, 0.259, 0.85), Color(1, 0.94, 0.78, 0.96), 44, 2)
	_style_jump_off = UITheme.make_circle(Color(0.05, 0.11, 0.15, 0.54), Color(0.184, 0.831, 0.784, 0.62), 50, 2)
	_style_jump_on = UITheme.make_circle(Color(0.184, 0.831, 0.784, 0.88), Color(1, 1, 1, 0.96), 50, 2)
	btn_run_visual.add_theme_stylebox_override("panel", _style_run_off)
	btn_jump_visual.add_theme_stylebox_override("panel", _style_jump_off)

	# Hide heavy developer readout panel during normal gameplay
	if top_left_bar != null:
		top_left_bar.visible = false
	if credit_label != null:
		credit_label.add_theme_font_size_override("font_size", 10)
		credit_label.add_theme_color_override("font_color", Color(0.90, 0.93, 0.96, 0.52))

	btn_shadows.pressed.connect(_on_toggle_shadows)
	btn_cap.pressed.connect(_on_toggle_cap)
	btn_map.pressed.connect(_on_toggle_map)
	if minimap != null and minimap.has_signal("map_tapped"):
		minimap.connect("map_tapped", _on_toggle_map)
	btn_enter_vehicle.pressed.connect(func() -> void:
		if _nearby_vehicle != null:
			enter_vehicle_requested.emit(_nearby_vehicle)
	)
	btn_exit_vehicle.pressed.connect(func() -> void:
		exit_vehicle_requested.emit()
	)
	_apply_scene_glass_styles()
	_build_landmark_buttons()
	_build_pro_hud_widgets()
	_update_fps_buttons()
	_apply_mode_ui()
	call_deferred("_refresh_joystick_home")


var _speedometer: Control = null
var _btn_cam_mode: Button = null
var _nav_bg: PanelContainer = null
var _nav_label: Label = null
var _fps_pill: PanelContainer = null
var _fps_pill_label: Label = null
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
var _shop_open: bool = false
var _context_visible: bool = false
var _btn_context: Button = null
var _btn_bag: Button = null
var _hp_pill: PanelContainer = null
var _hp_bar: ProgressBar = null
var _hp_label: Label = null


func apply_settings(s: GameSettings) -> void:
	if s == null:
		return
	look_sensitivity = s.camera_sensitivity
	if _camera_rig != null and _camera_rig.has_method("set_touch_sensitivity"):
		_camera_rig.call("set_touch_sensitivity", s.camera_sensitivity)
	_hud_full = s.hud_visible
	_show_fps = s.show_fps
	_apply_mode_ui()


func set_menu_mode(open: bool) -> void:
	_menu_open = open
	if open:
		_clear_all_touch_states()
		if _pause_overlay != null:
			_pause_overlay.visible = false
	if root_control != null:
		root_control.visible = not open
	_apply_mode_ui()


func update_radar_overlay(has_target: bool, target_pos: Vector3, traffic_pos: Array[Vector3]) -> void:
	if minimap != null and minimap.has_method("update_overlay"):
		minimap.call("update_overlay", has_target, target_pos, traffic_pos)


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


func _apply_scene_glass_styles() -> void:
	if top_right_panel != null:
		top_right_panel.add_theme_stylebox_override("panel", UITheme.make_panel(Color(0.039, 0.055, 0.078, 0.72), Color(1, 1, 1, 0.14), 16, 1, 10.0, 8.0))
	if district_label != null:
		district_label.add_theme_color_override("font_color", UITheme.GOLD)
		district_label.add_theme_font_size_override("font_size", 11)
	if btn_map != null:
		UITheme.style_ghost_button(btn_map, 11, 8)
		btn_map.custom_minimum_size = Vector2(0, 26)
	if landmark_bar != null:
		landmark_bar.add_theme_stylebox_override("panel", UITheme.make_panel(UITheme.BG_PANEL, Color(UITheme.GOLD.r, UITheme.GOLD.g, UITheme.GOLD.b, 0.35), 14, 1, 14.0, 10.0))
	if btn_enter_vehicle != null:
		UITheme.style_primary_button(btn_enter_vehicle, 16, 14)
	if btn_exit_vehicle != null:
		btn_exit_vehicle.focus_mode = Control.FOCUS_NONE
		btn_exit_vehicle.add_theme_stylebox_override("normal", UITheme.make_panel(Color(0.76, 0.22, 0.18, 0.88), Color(1.0, 0.84, 0.78, 0.72), 14, 1, 18.0, 10.0))
		btn_exit_vehicle.add_theme_stylebox_override("hover", UITheme.make_panel(Color(0.88, 0.29, 0.24, 0.96), Color.WHITE, 14, 1, 18.0, 10.0))
		btn_exit_vehicle.add_theme_font_size_override("font_size", 16)
	# Sleek translucent driving pedals
	if btn_steer_left != null:
		btn_steer_left.add_theme_stylebox_override("panel", UITheme.make_panel(Color(0.04, 0.06, 0.09, 0.48), Color(1, 1, 1, 0.34), 22, 2, 0, 0))
	if btn_steer_right != null:
		btn_steer_right.add_theme_stylebox_override("panel", UITheme.make_panel(Color(0.04, 0.06, 0.09, 0.48), Color(1, 1, 1, 0.34), 22, 2, 0, 0))
	if btn_brake != null:
		btn_brake.add_theme_stylebox_override("panel", UITheme.make_panel(Color(0.68, 0.16, 0.14, 0.62), Color(1.0, 0.56, 0.50, 0.72), 20, 2, 0, 0))
	if btn_gas != null:
		btn_gas.add_theme_stylebox_override("panel", UITheme.make_panel(Color(0.11, 0.50, 0.28, 0.66), Color(0.46, 0.96, 0.66, 0.78), 20, 2, 0, 0))


func _build_pro_hud_widgets() -> void:
	# Sleek translucent obsidian glass touch styling
	_style_run_off = UITheme.make_circle(Color(0.04, 0.06, 0.09, 0.50), Color(1, 1, 1, 0.34), 44, 2)
	_style_jump_off = UITheme.make_circle(Color(0.05, 0.11, 0.15, 0.54), Color(0.184, 0.831, 0.784, 0.62), 50, 2)
	btn_run_visual.add_theme_stylebox_override("panel", _style_run_off)
	btn_jump_visual.add_theme_stylebox_override("panel", _style_jump_off)

	# 1. Modern translucent arc speedometer (clear above GAS/BRAKE pedals)
	_speedometer = Control.new()
	_speedometer.name = "Speedometer"
	_speedometer.set_script(load("res://scripts/ui/speedometer.gd"))
	_speedometer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_speedometer.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_speedometer.offset_left = -168.0
	_speedometer.offset_top = -334.0
	_speedometer.offset_right = -24.0
	_speedometer.offset_bottom = -190.0
	_speedometer.visible = false
	root_control.add_child(_speedometer)

	# 2. 1P / 3P camera toggle pill (cleanly above BRAKE pedal, zero overlap)
	_btn_cam_mode = Button.new()
	_btn_cam_mode.name = "BtnCamMode"
	_btn_cam_mode.text = "CAM 3P"
	_btn_cam_mode.focus_mode = Control.FOCUS_NONE
	_btn_cam_mode.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_btn_cam_mode.offset_left = -282.0
	_btn_cam_mode.offset_top = -208.0
	_btn_cam_mode.offset_right = -180.0
	_btn_cam_mode.offset_bottom = -170.0
	UITheme.style_secondary_button(_btn_cam_mode, 12, 18)
	_btn_cam_mode.visible = false
	_btn_cam_mode.pressed.connect(func() -> void:
		if _active_vehicle != null and is_instance_valid(_active_vehicle) and _active_vehicle.has_method("toggle_camera_mode"):
			_active_vehicle.call("toggle_camera_mode")
			_btn_cam_mode.text = "CAM 1P" if bool(_active_vehicle.call("is_first_person")) else "CAM 3P"
	)
	root_control.add_child(_btn_cam_mode)

	# 3. Clean top-left objective / navigation pill (replaces heavy dev panel!)
	_nav_bg = PanelContainer.new()
	_nav_bg.name = "ObjectivePill"
	_nav_bg.add_theme_stylebox_override("panel", UITheme.make_pill(UITheme.BG_OBSIDIAN, Color(UITheme.GOLD.r, UITheme.GOLD.g, UITheme.GOLD.b, 0.56), 999, 1, 16.0, 7.0))
	_nav_bg.position = Vector2(20.0, 18.0)
	_nav_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_nav_label = Label.new()
	_nav_label.text = "● 1/5 Temple Gate · -- m"
	_nav_label.add_theme_font_size_override("font_size", 13)
	_nav_label.add_theme_color_override("font_color", UITheme.TEXT_PRIMARY)
	_nav_bg.add_child(_nav_label)
	root_control.add_child(_nav_bg)

	# 3b. Optional compact FPS pill (HIDDEN during normal gameplay; toggle in Settings!)
	_fps_pill = PanelContainer.new()
	_fps_pill.name = "FpsPill"
	_fps_pill.add_theme_stylebox_override("panel", UITheme.make_pill(Color(0.04, 0.06, 0.09, 0.65), UITheme.BORDER_SUBTLE, 999, 1, 10.0, 3.0))
	_fps_pill.position = Vector2(20.0, 56.0)
	_fps_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fps_pill.visible = false
	_fps_pill_label = Label.new()
	_fps_pill_label.text = "FPS --"
	_fps_pill_label.add_theme_font_size_override("font_size", 11)
	_fps_pill_label.add_theme_color_override("font_color", UITheme.TEAL)
	_fps_pill.add_child(_fps_pill_label)
	root_control.add_child(_fps_pill)

	# 4. Sleek Money display pill + circular Pause button
	_money_panel = PanelContainer.new()
	_money_panel.name = "MoneyPill"
	_money_panel.add_theme_stylebox_override("panel", UITheme.make_pill(UITheme.BG_OBSIDIAN, Color(UITheme.GREEN.r, UITheme.GREEN.g, UITheme.GREEN.b, 0.62), 999, 1, 14.0, 6.0))
	_money_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_money_panel.offset_left = -356.0
	_money_panel.offset_top = 18.0
	_money_panel.offset_right = -242.0
	_money_panel.offset_bottom = 52.0
	_money_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ml: Label = Label.new()
	ml.text = "$ 12,500"
	ml.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ml.add_theme_font_size_override("font_size", 15)
	ml.add_theme_color_override("font_color", Color(0.46, 0.96, 0.60, 1.0))
	_money_label = ml
	_money_panel.add_child(ml)
	root_control.add_child(_money_panel)

	_btn_pause = Button.new()
	_btn_pause.name = "BtnPause"
	_btn_pause.text = "||"
	_btn_pause.focus_mode = Control.FOCUS_NONE
	_btn_pause.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_btn_pause.offset_left = -228.0
	_btn_pause.offset_top = 14.0
	_btn_pause.offset_right = -184.0
	_btn_pause.offset_bottom = 58.0
	_btn_pause.add_theme_stylebox_override("normal", UITheme.make_circle(UITheme.BG_OBSIDIAN, UITheme.BORDER_BRIGHT, 22, 1))
	_btn_pause.add_theme_stylebox_override("hover", UITheme.make_circle(Color(0.14, 0.19, 0.25, 0.92), UITheme.GOLD, 22, 1))
	_btn_pause.add_theme_color_override("font_color", UITheme.TEXT_PRIMARY)
	_btn_pause.add_theme_font_size_override("font_size", 14)
	_btn_pause.pressed.connect(func() -> void:
		if _pause_overlay != null:
			_set_paused_state(not _pause_overlay.visible)
	)
	root_control.add_child(_btn_pause)

	# 5. Clean Pause Sheet (Resume, Garage, Map, Settings, Restart Round, Main Menu)
	_pause_overlay = ColorRect.new()
	_pause_overlay.name = "PauseOverlay"
	_pause_overlay.color = Color(0.02, 0.03, 0.05, 0.72)
	_pause_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause_overlay.visible = false
	var pc: CenterContainer = CenterContainer.new()
	pc.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause_overlay.add_child(pc)
	var box: PanelContainer = PanelContainer.new()
	box.add_theme_stylebox_override("panel", UITheme.make_panel(UITheme.BG_PANEL, Color(UITheme.GOLD.r, UITheme.GOLD.g, UITheme.GOLD.b, 0.50), 18, 1, 28.0, 22.0))
	pc.add_child(box)
	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	box.add_child(vb)
	var title_l: Label = Label.new()
	title_l.text = "PAUSED"
	title_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_l.add_theme_color_override("font_color", UITheme.GOLD)
	title_l.add_theme_font_size_override("font_size", 22)
	vb.add_child(title_l)

	var b_res: Button = Button.new(); b_res.text = "RESUME"; b_res.custom_minimum_size = Vector2(236, 44)
	UITheme.style_primary_button(b_res, 15, 12)
	b_res.pressed.connect(func() -> void: _set_paused_state(false))
	vb.add_child(b_res)

	var b_gar: Button = Button.new(); b_gar.text = "GARAGE"; b_gar.custom_minimum_size = Vector2(236, 42)
	UITheme.style_secondary_button(b_gar, 14, 12)
	b_gar.pressed.connect(func() -> void:
		_pause_overlay.visible = false
		garage_requested.emit()
	)
	vb.add_child(b_gar)

	var b_map: Button = Button.new(); b_map.text = "MAP"; b_map.custom_minimum_size = Vector2(236, 42)
	UITheme.style_secondary_button(b_map, 14, 12)
	b_map.pressed.connect(func() -> void:
		_set_paused_state(false)
		set_map_open(true)
	)
	vb.add_child(b_map)

	var b_set: Button = Button.new(); b_set.text = "SETTINGS"; b_set.custom_minimum_size = Vector2(236, 42)
	UITheme.style_secondary_button(b_set, 14, 12)
	b_set.pressed.connect(func() -> void:
		_pause_overlay.visible = false
		settings_requested.emit()
	)
	vb.add_child(b_set)

	var b_rnd: Button = Button.new(); b_rnd.text = "RESTART ROUND"; b_rnd.custom_minimum_size = Vector2(236, 40)
	UITheme.style_ghost_button(b_rnd, 13, 10)
	b_rnd.pressed.connect(func() -> void:
		_set_paused_state(false)
		if _round_overlay != null:
			_round_overlay.visible = false
		if _restart_cb.is_valid():
			_restart_cb.call()
	)
	vb.add_child(b_rnd)

	var b_menu: Button = Button.new(); b_menu.text = "MAIN MENU"; b_menu.custom_minimum_size = Vector2(236, 40)
	UITheme.style_ghost_button(b_menu, 13, 10)
	b_menu.pressed.connect(func() -> void:
		_pause_overlay.visible = false
		main_menu_requested.emit()
	)
	vb.add_child(b_menu)
	root_control.add_child(_pause_overlay)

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
	rbox.add_theme_stylebox_override("panel", UITheme.make_panel(UITheme.BG_PANEL, UITheme.GOLD, 18, 2, 34.0, 26.0))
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
	_round_stats.add_theme_color_override("font_color", UITheme.TEXT_PRIMARY)
	_round_stats.add_theme_font_size_override("font_size", 16)
	rvb.add_child(_round_stats)
	var b_again: Button = Button.new()
	b_again.name = "BtnPlayAgain"
	b_again.text = "PLAY AGAIN"
	b_again.custom_minimum_size = Vector2(236, 46)
	UITheme.style_primary_button(b_again, 16, 12)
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
	b_roam.custom_minimum_size = Vector2(236, 42)
	UITheme.style_secondary_button(b_roam, 14, 12)
	b_roam.pressed.connect(func() -> void:
		_round_overlay.visible = false
		_set_paused_state(false)
		if _round_mgr != null:
			_round_mgr.enter_free_roam()
	)
	rvb.add_child(b_roam)
	root_control.add_child(_round_overlay)

	# 6. Modern translucent circular joystick styling
	joystick_base.add_theme_stylebox_override("panel", UITheme.make_circle(Color(0.04, 0.06, 0.09, 0.36), Color(1, 1, 1, 0.38), 90, 2))
	joystick_knob.add_theme_stylebox_override("panel", UITheme.make_circle(Color(0.95, 0.97, 1.0, 0.72), UITheme.TEAL, 48, 2))

	# 7. Fictional Weapon HUD (Weapon cycle pill, AIM/FIRE/R buttons, Crosshair, Toast)
	_btn_weapon = Button.new()
	_btn_weapon.name = "BtnWeaponSelect"
	_btn_weapon.text = "[2] Dart Pistol  12/60"
	_btn_weapon.focus_mode = Control.FOCUS_NONE
	_btn_weapon.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_btn_weapon.offset_left = -396.0
	_btn_weapon.offset_top = 60.0
	_btn_weapon.offset_right = -184.0
	_btn_weapon.offset_bottom = 92.0
	_btn_weapon.add_theme_font_size_override("font_size", 11)
	_btn_weapon.add_theme_stylebox_override("normal", UITheme.make_pill(UITheme.BG_OBSIDIAN, Color(UITheme.TEAL.r, UITheme.TEAL.g, UITheme.TEAL.b, 0.60), 999, 1, 12.0, 4.0))
	_btn_weapon.add_theme_color_override("font_color", UITheme.TEXT_PRIMARY)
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
	_btn_fire.add_theme_font_size_override("font_size", 14)
	_btn_fire.add_theme_stylebox_override("normal", UITheme.make_circle(Color(0.76, 0.18, 0.14, 0.72), Color(1.0, 0.72, 0.42, 0.88), 40, 2))
	_btn_fire.add_theme_color_override("font_color", Color.WHITE)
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
	_btn_aim.add_theme_stylebox_override("normal", UITheme.make_circle(Color(0.05, 0.10, 0.16, 0.58), Color(UITheme.TEAL.r, UITheme.TEAL.g, UITheme.TEAL.b, 0.76), 34, 2))
	_btn_aim.add_theme_color_override("font_color", UITheme.TEXT_PRIMARY)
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
	_btn_reload.add_theme_font_size_override("font_size", 14)
	_btn_reload.add_theme_stylebox_override("normal", UITheme.make_circle(Color(0.04, 0.06, 0.09, 0.54), Color(1, 1, 1, 0.48), 28, 2))
	_btn_reload.add_theme_color_override("font_color", UITheme.TEXT_PRIMARY)
	_btn_reload.pressed.connect(func() -> void:
		if _weapon_sys != null: _weapon_sys.request_reload()
	)
	root_control.add_child(_btn_reload)

	# 8. Driving Handbrake (HB) button (health arc now lives cleanly inside Speedometer!)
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
	_btn_handbrake.add_theme_font_size_override("font_size", 13)
	_btn_handbrake.add_theme_stylebox_override("normal", UITheme.make_circle(Color(0.28, 0.10, 0.09, 0.64), Color(UITheme.AMBER.r, UITheme.AMBER.g, UITheme.AMBER.b, 0.85), 32, 2))
	_btn_handbrake.add_theme_color_override("font_color", UITheme.TEXT_PRIMARY)
	_btn_handbrake.button_down.connect(func() -> void:
		if _active_vehicle != null and _active_vehicle.has_method("set_handbrake_held"):
			_active_vehicle.call("set_handbrake_held", true)
	)
	_btn_handbrake.button_up.connect(func() -> void:
		if _active_vehicle != null and _active_vehicle.has_method("set_handbrake_held"):
			_active_vehicle.call("set_handbrake_held", false)
	)
	root_control.add_child(_btn_handbrake)

	if look_hint != null:
		look_hint.offset_top = -286.0
		look_hint.offset_bottom = -262.0
		look_hint.add_theme_font_size_override("font_size", 11)
		look_hint.modulate.a = 0.42

	# 9. Crisp Dynamic Center Crosshair + Toast Feedback Label
	_crosshair = Control.new()
	_crosshair.name = "Crosshair"
	_crosshair.set_anchors_preset(Control.PRESET_CENTER)
	_crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_crosshair_dot = ColorRect.new()
	_crosshair_dot.size = Vector2(5, 5); _crosshair_dot.position = Vector2(-2.5, -2.5)
	_crosshair_dot.color = Color(UITheme.TEAL.r, UITheme.TEAL.g, UITheme.TEAL.b, 0.88)
	_crosshair_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_crosshair.add_child(_crosshair_dot)
	for tick: Vector2 in [Vector2(-13, -1), Vector2(5, -1), Vector2(-1, -13), Vector2(-1, 5)]:
		var tr: ColorRect = ColorRect.new()
		tr.size = Vector2(8, 2) if absf(tick.x) > 2.0 else Vector2(2, 8)
		tr.position = tick
		tr.color = Color(0.95, 0.98, 1.0, 0.72)
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_crosshair.add_child(tr)
	root_control.add_child(_crosshair)

	_toast_label = Label.new()
	_toast_label.name = "ToastNotice"
	_toast_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toast_label.offset_left = -220.0; _toast_label.offset_right = 220.0
	_toast_label.offset_top = 82.0; _toast_label.offset_bottom = 112.0
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.add_theme_font_size_override("font_size", 15)
	_toast_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	_toast_label.add_theme_constant_override("shadow_offset_y", 2)
	_toast_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_label.visible = false
	root_control.add_child(_toast_label)

	# 10. Player Health Pill (top-left, right beneath ObjectivePill)
	_hp_pill = PanelContainer.new()
	_hp_pill.name = "PlayerHpPill"
	_hp_pill.add_theme_stylebox_override("panel", UITheme.make_pill(UITheme.BG_OBSIDIAN, Color(UITheme.GREEN.r, UITheme.GREEN.g, UITheme.GREEN.b, 0.56), 999, 1, 12.0, 5.0))
	_hp_pill.position = Vector2(20.0, 54.0)
	_hp_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hp_hb: HBoxContainer = HBoxContainer.new()
	hp_hb.add_theme_constant_override("separation", 8)
	_hp_pill.add_child(hp_hb)
	_hp_label = Label.new()
	_hp_label.text = "HP 78"
	_hp_label.add_theme_font_size_override("font_size", 11)
	_hp_label.add_theme_color_override("font_color", Color(0.56, 0.96, 0.68, 1.0))
	hp_hb.add_child(_hp_label)
	_hp_bar = ProgressBar.new()
	_hp_bar.min_value = 0.0
	_hp_bar.max_value = 100.0
	_hp_bar.value = 78.0
	_hp_bar.show_percentage = false
	_hp_bar.custom_minimum_size = Vector2(88, 8)
	_hp_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var h_bg: StyleBoxFlat = StyleBoxFlat.new(); h_bg.bg_color = Color(0.08, 0.12, 0.14, 0.95); h_bg.set_corner_radius_all(5)
	var h_fg: StyleBoxFlat = StyleBoxFlat.new(); h_fg.bg_color = UITheme.GREEN; h_fg.set_corner_radius_all(5)
	_hp_bar.add_theme_stylebox_override("background", h_bg)
	_hp_bar.add_theme_stylebox_override("fill", h_fg)
	hp_hb.add_child(_hp_bar)
	root_control.add_child(_hp_pill)

	# 11. Compact BAG button beside weapon selector pill
	_btn_bag = Button.new()
	_btn_bag.name = "BtnBag"
	_btn_bag.text = "BAG"
	_btn_bag.focus_mode = Control.FOCUS_NONE
	_btn_bag.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_btn_bag.offset_left = -478.0
	_btn_bag.offset_top = 60.0
	_btn_bag.offset_right = -404.0
	_btn_bag.offset_bottom = 92.0
	_btn_bag.add_theme_font_size_override("font_size", 11)
	_btn_bag.add_theme_stylebox_override("normal", UITheme.make_pill(UITheme.BG_OBSIDIAN, Color(UITheme.GOLD.r, UITheme.GOLD.g, UITheme.GOLD.b, 0.68), 999, 1, 10.0, 4.0))
	_btn_bag.add_theme_color_override("font_color", UITheme.GOLD)
	_btn_bag.pressed.connect(func() -> void: bag_requested.emit())
	root_control.add_child(_btn_bag)

	# 12. BIG contextual action button (ENTER HOUSE / OPEN GUN SHOP / BUY FOOD / EXIT DOOR)
	_btn_context = Button.new()
	_btn_context.name = "BtnContextAction"
	_btn_context.text = "ENTER"
	_btn_context.focus_mode = Control.FOCUS_NONE
	_btn_context.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_btn_context.offset_left = -128.0
	_btn_context.offset_right = 128.0
	_btn_context.offset_top = -142.0
	_btn_context.offset_bottom = -88.0
	UITheme.style_primary_button(_btn_context, 16, 14)
	_btn_context.visible = false
	_btn_context.pressed.connect(func() -> void: context_action_requested.emit())
	root_control.add_child(_btn_context)


func set_shop_open(open: bool) -> void:
	_shop_open = open
	if open:
		_clear_all_touch_states()
	_apply_mode_ui()


func set_context_action(show_btn: bool, label_text: String = "") -> void:
	_context_visible = show_btn
	if _btn_context != null:
		if label_text != "":
			_btn_context.text = label_text
		_btn_context.visible = show_btn and (not _map_open) and (not _menu_open) and (not _shop_open) and (_active_vehicle == null)


func update_player_health(hp: float, max_hp: float) -> void:
	if _hp_bar != null:
		_hp_bar.max_value = max_hp
		_hp_bar.value = hp
	if _hp_label != null:
		_hp_label.text = "HP %d" % int(round(hp))
	if _hp_pill != null:
		var frac: float = hp / maxf(1.0, max_hp)
		var border_col: Color = UITheme.GREEN if frac > 0.55 else (UITheme.GOLD if frac > 0.28 else Color(0.92, 0.30, 0.26, 1.0))
		_hp_pill.add_theme_stylebox_override("panel", UITheme.make_pill(UITheme.BG_OBSIDIAN, Color(border_col.r, border_col.g, border_col.b, 0.62), 999, 1, 12.0, 5.0))


func update_bag_count(cnt: int) -> void:
	if _btn_bag != null:
		_btn_bag.text = ("BAG (%d)" % cnt) if cnt > 0 else "BAG"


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
	var play_vis: bool = (not _map_open) and (not _menu_open) and (not _shop_open)
	if top_left_bar != null:
		top_left_bar.visible = false
	if _nav_bg != null:
		_nav_bg.visible = play_vis and _hud_full
	if _hp_pill != null:
		_hp_pill.visible = play_vis and _hud_full
	if _fps_pill != null:
		_fps_pill.visible = play_vis and _show_fps
	if _money_panel != null:
		_money_panel.visible = play_vis and _hud_full
	if _btn_bag != null:
		_btn_bag.visible = play_vis and _hud_full
	if _btn_context != null:
		_btn_context.visible = play_vis and (not driving) and _context_visible
	if top_right_panel != null:
		top_right_panel.visible = (not _menu_open) and (not _shop_open) and (_map_open or _hud_full)
	if _btn_pause != null:
		_btn_pause.visible = play_vis
	joystick_base.visible = play_vis and not driving
	btn_run_visual.visible = play_vis and not driving
	btn_jump_visual.visible = play_vis and not driving
	look_hint.visible = play_vis and not driving and _hud_full
	drive_controls.visible = play_vis and driving
	btn_exit_vehicle.visible = play_vis and driving
	btn_enter_vehicle.visible = play_vis and not driving and _nearby_vehicle != null
	speed_label.visible = false
	if _speedometer != null:
		_speedometer.visible = play_vis and driving
	if _btn_handbrake != null:
		_btn_handbrake.visible = play_vis and driving
	if _veh_hp_bar != null:
		_veh_hp_bar.visible = false
	if _btn_weapon != null:
		_btn_weapon.visible = play_vis and not driving and _hud_full
	if _btn_fire != null:
		_btn_fire.visible = play_vis and not driving
		if not _btn_fire.visible and _weapon_sys != null:
			_weapon_sys.set_touch_fire(false)
	if _btn_aim != null:
		_btn_aim.visible = play_vis and not driving
	if _btn_reload != null:
		_btn_reload.visible = play_vis and not driving
	if _crosshair != null:
		_crosshair.visible = play_vis and not driving
	if _btn_cam_mode != null:
		_btn_cam_mode.visible = play_vis and driving
		if driving and _active_vehicle.has_method("is_first_person"):
			_btn_cam_mode.text = "CAM 1P" if bool(_active_vehicle.call("is_first_person")) else "CAM 3P"
	if credit_label != null:
		credit_label.visible = play_vis and _hud_full
	landmark_bar.visible = _map_open and not _menu_open
	btn_map.text = "PLAY" if _map_open else "MAP"


func _process(delta: float) -> void:
	if _menu_open:
		return
	_fps_accum += delta
	if _fps_accum >= 0.35:
		var fps: int = int(round(Engine.get_frames_per_second()))
		if _fps_pill_label != null and _show_fps:
			_fps_pill_label.text = "%d FPS" % fps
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
		if _speedometer != null:
			var gear_s: String = str(_active_vehicle.call("get_gear_label")) if _active_vehicle.has_method("get_gear_label") else "1"
			var rpm_v: float = float(_active_vehicle.call("get_rpm_norm")) if _active_vehicle.has_method("get_rpm_norm") else 0.2
			var hp_n: float = float(_active_vehicle.call("get_health_norm")) if _active_vehicle.has_method("get_health_norm") else 1.0
			_speedometer.call("update_telemetry", kmh, rpm_v, gear_s, kind_lbl, hp_n)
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
				_crosshair_dot.color = Color(UITheme.TEAL.r, UITheme.TEAL.g, UITheme.TEAL.b, 0.88)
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
	btn_gas.modulate = Color(1.18, 1.18, 1.18, 1.0) if gas_on else Color(1, 1, 1, 0.90)
	btn_brake.modulate = Color(1.18, 1.18, 1.18, 1.0) if brk_on else Color(1, 1, 1, 0.90)
	btn_steer_left.modulate = Color(1.18, 1.18, 1.18, 1.0) if sl_on else Color(1, 1, 1, 0.90)
	btn_steer_right.modulate = Color(1.18, 1.18, 1.18, 1.0) if sr_on else Color(1, 1, 1, 0.90)


func _input(event: InputEvent) -> void:
	if _map_open or _menu_open or _shop_open:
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
	if _menu_open or _shop_open:
		return true
	if _pause_overlay != null and _pause_overlay.visible:
		return true
	if _round_overlay != null and _round_overlay.visible:
		return true
	if _hit_control(_btn_pause, pos, 8.0) or _hit_control(_money_panel, pos, 6.0) or _hit_control(_btn_cam_mode, pos, 6.0):
		return true
	if _hit_control(_nav_bg, pos, 6.0) or _hit_control(_hp_pill, pos, 6.0) or _hit_control(_fps_pill, pos, 6.0) or _hit_control(btn_map, pos, 8.0):
		return true
	if _hit_control(btn_enter_vehicle, pos, 10.0) or _hit_control(btn_exit_vehicle, pos, 10.0):
		return true
	if _hit_control(_btn_context, pos, 12.0) or _hit_control(_btn_bag, pos, 8.0):
		return true
	if _hit_control(_btn_weapon, pos, 8.0) or _hit_control(_btn_fire, pos, 12.0) or _hit_control(_btn_aim, pos, 10.0) or _hit_control(_btn_reload, pos, 10.0) or _hit_control(_btn_handbrake, pos, 12.0):
		return true
	if _hit_control(top_right_panel, pos, 6.0) or _hit_control(minimap, pos, 6.0):
		return true
	return false


func is_hud_blocking_point(screen_pos: Vector2) -> bool:
	if _map_open or _shop_open:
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
