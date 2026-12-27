extends Node3D

enum ViewMode { ORBIT, STREET, TOP_DOWN }

@onready var preview_camera: Camera3D = $PreviewCamera
@onready var info_label: Label = $HUD/MarginContainer/VBoxContainer/InfoLabel
@onready var view_button: Button = $HUD/ViewButton

var _view_mode: ViewMode = ViewMode.ORBIT
var _orbit_angle: float = 0.7
var _fps_timer: float = 0.0
var _renderer_name: String = ""


func _ready() -> void:
	_renderer_name = RenderingServer.get_current_rendering_method()
	view_button.pressed.connect(_on_view_button_pressed)
	_apply_camera(0.0)
	_update_info()


func _process(delta: float) -> void:
	if _view_mode == ViewMode.ORBIT:
		_orbit_angle += delta * 0.18
		_apply_camera(delta)

	_fps_timer += delta
	if _fps_timer >= 0.25:
		_fps_timer = 0.0
		_update_info()


func _on_view_button_pressed() -> void:
	match _view_mode:
		ViewMode.ORBIT:
			_view_mode = ViewMode.STREET
		ViewMode.STREET:
			_view_mode = ViewMode.TOP_DOWN
		ViewMode.TOP_DOWN:
			_view_mode = ViewMode.ORBIT
	_apply_camera(0.0)
	_update_info()


func _apply_camera(_delta: float) -> void:
	match _view_mode:
		ViewMode.ORBIT:
			var radius: float = 82.0
			var height: float = 48.0
			preview_camera.global_position = Vector3(
				cos(_orbit_angle) * radius,
				height,
				sin(_orbit_angle) * radius
			)
			preview_camera.look_at(Vector3(0.0, 4.0, 0.0), Vector3.UP)
			view_button.text = "View: Orbit"
		ViewMode.STREET:
			preview_camera.global_position = Vector3(-34.0, 4.2, 43.5)
			preview_camera.look_at(Vector3(30.0, 3.0, 38.0), Vector3.UP)
			view_button.text = "View: Street"
		ViewMode.TOP_DOWN:
			preview_camera.global_position = Vector3(0.0, 138.0, 0.1)
			preview_camera.look_at(Vector3.ZERO, Vector3.UP)
			view_button.text = "View: Top"


func _update_info() -> void:
	info_label.text = "OAS Step 2 - Test Area\nFPS: %d  |  Renderer: %s" % [
		Engine.get_frames_per_second(),
		_renderer_name,
	]
