extends Node3D

enum ViewMode { STREET, TEMPLE_ARCH, BUS_STAND, ORBIT, TOP_DOWN }

@onready var street: Node3D = $KMKStreetVisual
@onready var preview_camera: Camera3D = $PreviewCamera
@onready var info_label: Label = $HUD/MarginContainer/InfoLabel
@onready var credit_label: Label = $HUD/CreditLabel
@onready var view_button: Button = $HUD/Buttons/ViewButton
@onready var mode_button: Button = $HUD/Buttons/ModeButton
@onready var cap_button: Button = $HUD/Buttons/CapButton
@onready var shadow_button: Button = $HUD/Buttons/ShadowButton
@onready var sun_light: DirectionalLight3D = $KMKStreetVisual/SunLight

var _view_mode: ViewMode = ViewMode.STREET
var _orbit_angle: float = 0.75
var _fps_timer: float = 0.0
var _renderer_name: String = ""
var _driver_name: String = ""
var _gpu_name: String = ""


func _ready() -> void:
	_renderer_name = RenderingServer.get_current_rendering_method()
	_driver_name = RenderingServer.get_current_rendering_driver_name()
	_gpu_name = RenderingServer.get_video_adapter_name()
	credit_label.text = "Textures/models: original procedural (CC0-compat, <=1K) | Layout ref: OpenStreetMap © contributors"
	view_button.pressed.connect(_on_view_pressed)
	mode_button.pressed.connect(_on_mode_pressed)
	cap_button.pressed.connect(_on_cap_pressed)
	shadow_button.pressed.connect(_on_shadow_pressed)
	_apply_camera()
	_sync_buttons()
	_update_info()


func _process(delta: float) -> void:
	if _view_mode == ViewMode.ORBIT:
		_orbit_angle += delta * 0.16
		_apply_camera()

	_fps_timer += delta
	if _fps_timer >= 0.25:
		_fps_timer = 0.0
		_update_info()


func _on_view_pressed() -> void:
	match _view_mode:
		ViewMode.STREET:
			_view_mode = ViewMode.TEMPLE_ARCH
		ViewMode.TEMPLE_ARCH:
			_view_mode = ViewMode.BUS_STAND
		ViewMode.BUS_STAND:
			_view_mode = ViewMode.ORBIT
		ViewMode.ORBIT:
			_view_mode = ViewMode.TOP_DOWN
		ViewMode.TOP_DOWN:
			_view_mode = ViewMode.STREET
	_apply_camera()
	_update_info()


func _on_mode_pressed() -> void:
	var next_after: bool = not bool(street.call("is_after_mode"))
	street.call("set_after_mode", next_after)
	_sync_buttons()
	_update_info()


func _on_cap_pressed() -> void:
	Engine.max_fps = 0 if Engine.max_fps == 30 else 30
	_sync_buttons()
	_update_info()


func _on_shadow_pressed() -> void:
	sun_light.shadow_enabled = not sun_light.shadow_enabled
	_sync_buttons()
	_update_info()


func _sync_buttons() -> void:
	var is_after: bool = bool(street.call("is_after_mode"))
	mode_button.text = "AFTER: Upgraded" if is_after else "BEFORE: Blockout"
	cap_button.text = "Cap: 30 FPS" if Engine.max_fps == 30 else "Cap: Uncapped"
	shadow_button.text = "Shadows: ON" if sun_light.shadow_enabled else "Shadows: OFF"


func _apply_camera() -> void:
	match _view_mode:
		ViewMode.STREET:
			preview_camera.global_position = Vector3(1.8, 2.8, 42.0)
			preview_camera.look_at(Vector3(-3.5, 4.6, -24.0), Vector3.UP)
			view_button.text = "View: Street"
		ViewMode.TEMPLE_ARCH:
			preview_camera.global_position = Vector3(3.8, 2.6, -13.6)
			preview_camera.look_at(Vector3(-48.0, 10.5, -14.0), Vector3.UP)
			view_button.text = "View: Temple"
		ViewMode.BUS_STAND:
			preview_camera.global_position = Vector3(-4.0, 3.6, -22.0)
			preview_camera.look_at(Vector3(14.0, 3.2, 6.0), Vector3.UP)
			view_button.text = "View: Bus Stand"
		ViewMode.ORBIT:
			preview_camera.global_position = Vector3(cos(_orbit_angle) * 66.0, 34.0, sin(_orbit_angle) * 66.0)
			preview_camera.look_at(Vector3(-6.0, 4.0, -4.0), Vector3.UP)
			view_button.text = "View: Orbit"
		ViewMode.TOP_DOWN:
			preview_camera.global_position = Vector3(-6.0, 118.0, 0.2)
			preview_camera.look_at(Vector3(-6.0, 0.0, 0.0), Vector3.UP)
			view_button.text = "View: Top"


func _update_info() -> void:
	var mode_tag: String = "AFTER" if bool(street.call("is_after_mode")) else "BEFORE"
	var cap_tag: String = str(Engine.max_fps) if Engine.max_fps > 0 else "MAX"
	info_label.text = "KMK 100m Street Visual [%s]\nFPS: %d / %s | %s (%s)\nGPU: %s" % [
		mode_tag,
		Engine.get_frames_per_second(),
		cap_tag,
		_renderer_name,
		_driver_name,
		_gpu_name,
	]
