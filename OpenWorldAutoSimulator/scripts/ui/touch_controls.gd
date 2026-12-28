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
	_update_fps_buttons()
	_apply_mode_ui()
	call_deferred("_refresh_joystick_home")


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
		_: return "ENTER CAR"


func _exit_label_for(kind: String) -> String:
	match kind:
		"bike": return "EXIT BIKE"
		"bus": return "EXIT BUS"
		"auto": return "EXIT AUTO"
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
	_mouse_move_active = false; _mouse_look_active = false; _mouse_drive_action = ""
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
	landmark_bar.visible = _map_open
	btn_map.text = "PLAY" if _map_open else "MAP"


func _process(delta: float) -> void:
	_fps_accum += delta
	if _fps_accum >= 0.35:
		var fps: int = int(round(Engine.get_frames_per_second()))
		var cap_txt: String = "30" if _cap_30 else "Max"
		fps_label.text = "MARUDHAM  |  FPS: %d / %s" % [fps, cap_txt]
		_fps_accum = 0.0

	if _active_vehicle != null and is_instance_valid(_active_vehicle):
		var vpos: Vector3 = _active_vehicle.global_position
		var vyaw: float = _active_vehicle.rotation.y
		minimap.call("update_player", vpos, vyaw)
		district_label.text = MarudhamMapData.get_district_name(vpos)
		var kmh: int = int(_active_vehicle.call("get_speed_kmh"))
		var kind_lbl: String = str(_active_vehicle.get("vehicle_kind")).to_upper()
		speed_label.text = "%d km/h · %s" % [kmh, kind_lbl]
	elif _player != null and is_instance_valid(_player):
		var ppos: Vector3 = (_player as Node3D).global_position
		var yaw: float = _camera_rig.rotation.y if _camera_rig != null else 0.0
		minimap.call("update_player", ppos, yaw)
		var dname: String = MarudhamMapData.get_district_name(ppos)
		if _player.has_method("is_swimming") and bool(_player.call("is_swimming")):
			district_label.text = "Swimming · " + dname
		else:
			district_label.text = dname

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
	return ctrl.visible and ctrl.get_global_rect().grow(pad).has_point(canvas_pos)


func _handle_screen_touch(ev: InputEventScreenTouch) -> void:
	var pos: Vector2 = _to_canvas(ev.position)
	if ev.pressed:
		if _hit_control(btn_shadows, pos, 4.0) or _hit_control(btn_cap, pos, 4.0) or _hit_control(btn_map, pos, 6.0):
			return
		if _hit_control(btn_enter_vehicle, pos, 8.0) or _hit_control(btn_exit_vehicle, pos, 8.0):
			return
		if _active_vehicle != null:
			if _gas_id == -1 and _hit_control(btn_gas, pos, 16.0):
				_gas_id = ev.index; _push_drive_inputs(); return
			if _brake_id == -1 and _hit_control(btn_brake, pos, 16.0):
				_brake_id = ev.index; _push_drive_inputs(); return
			if _steer_l_id == -1 and _hit_control(btn_steer_left, pos, 16.0):
				_steer_l_id = ev.index; _push_drive_inputs(); return
			if _steer_r_id == -1 and _hit_control(btn_steer_right, pos, 16.0):
				_steer_r_id = ev.index; _push_drive_inputs(); return
			return
		# On-foot simultaneous multitouch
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
		var vp_size: Vector2 = get_viewport().get_visible_rect().size
		if _move_finger_id == -1 and pos.x < vp_size.x * 0.45 and pos.y > vp_size.y * 0.24:
			_move_finger_id = ev.index
			_refresh_joystick_home()
			_update_joystick(pos)
			return
		if _look_finger_id == -1 and pos.x >= vp_size.x * 0.45:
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
	if _active_vehicle != null:
		return
	if ev.index == _move_finger_id:
		_update_joystick(_to_canvas(ev.position))
	elif ev.index == _look_finger_id and _camera_rig != null:
		_camera_rig.call("apply_look_delta", ev.relative, look_sensitivity)


func _handle_desktop_mouse_button(ev: InputEventMouseButton) -> void:
	if ev.button_index != MOUSE_BUTTON_LEFT:
		return
	var pos: Vector2 = _to_canvas(ev.position)
	if ev.pressed:
		if _hit_control(btn_shadows, pos, 2.0) or _hit_control(btn_cap, pos, 2.0) or _hit_control(btn_map, pos, 4.0):
			return
		if _hit_control(btn_enter_vehicle, pos, 4.0) or _hit_control(btn_exit_vehicle, pos, 4.0):
			return
		if _active_vehicle != null:
			if _hit_control(btn_gas, pos, 6.0): _mouse_drive_action = "gas"; _push_drive_inputs(); return
			if _hit_control(btn_brake, pos, 6.0): _mouse_drive_action = "brake"; _push_drive_inputs(); return
			if _hit_control(btn_steer_left, pos, 6.0): _mouse_drive_action = "left"; _push_drive_inputs(); return
			if _hit_control(btn_steer_right, pos, 6.0): _mouse_drive_action = "right"; _push_drive_inputs(); return
			return
		if _hit_control(btn_jump_visual, pos, 6.0):
			btn_jump_visual.add_theme_stylebox_override("panel", _style_jump_on)
			if _player != null:
				_player.call("request_jump")
			return
		if _hit_control(btn_run_visual, pos, 6.0):
			_set_run_toggled(not _run_toggled)
			return
		if _hit_control(joystick_base, pos, 20.0):
			_mouse_move_active = true
			_refresh_joystick_home()
			_update_joystick(pos)
			return
		_mouse_look_active = true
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
	if _active_vehicle != null:
		return
	if _mouse_move_active:
		_update_joystick(_to_canvas(ev.position))
	elif _mouse_look_active and _camera_rig != null:
		_camera_rig.call("apply_look_delta", ev.relative, look_sensitivity)


func _update_joystick(canvas_pos: Vector2) -> void:
	var offset: Vector2 = canvas_pos - _joystick_center
	var clamped: Vector2 = offset.limit_length(joystick_radius)
	_place_knob(clamped)
	var norm: Vector2 = clamped / joystick_radius
	_move_vec = Vector2.ZERO if norm.length() < joystick_deadzone else norm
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
