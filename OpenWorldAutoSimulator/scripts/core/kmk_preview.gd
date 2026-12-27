extends Node3D

enum ViewMode { GOPURAM, BUS_STAND, STREET, ORBIT, TOP_DOWN }

@onready var kmk: Node3D = $KattumannarkoilTest
@onready var preview_camera: Camera3D = $PreviewCamera
@onready var info_label: Label = $HUD/MarginContainer/InfoLabel
@onready var credit_label: Label = $HUD/CreditLabel
@onready var view_button: Button = $HUD/Buttons/ViewButton
@onready var shadow_button: Button = $HUD/Buttons/ShadowButton
@onready var sun_light: DirectionalLight3D = $KattumannarkoilTest/SunLight

var _view_mode: ViewMode = ViewMode.GOPURAM
var _orbit_angle: float = 0.6
var _fps_timer: float = 0.0
var _renderer_name: String = ""
var _driver_name: String = ""
var _gpu_name: String = ""


func _ready() -> void:
	_renderer_name = RenderingServer.get_current_rendering_method()
	_driver_name = RenderingServer.get_current_rendering_driver_name()
	_gpu_name = RenderingServer.get_video_adapter_name()
	credit_label.text = "Map data © OpenStreetMap contributors (ODbL 1.0) | Fictional shop names | Artistic fill added"
	view_button.pressed.connect(_on_view_button_pressed)
	shadow_button.pressed.connect(_on_shadow_button_pressed)
	_apply_camera()
	_update_shadow_text()
	_update_info()


func _process(delta: float) -> void:
	if _view_mode == ViewMode.ORBIT:
		_orbit_angle += delta * 0.14
		_apply_camera()

	_fps_timer += delta
	if _fps_timer >= 0.25:
		_fps_timer = 0.0
		_update_info()


func _on_view_button_pressed() -> void:
	match _view_mode:
		ViewMode.GOPURAM:
			_view_mode = ViewMode.BUS_STAND
		ViewMode.BUS_STAND:
			_view_mode = ViewMode.STREET
		ViewMode.STREET:
			_view_mode = ViewMode.ORBIT
		ViewMode.ORBIT:
			_view_mode = ViewMode.TOP_DOWN
		ViewMode.TOP_DOWN:
			_view_mode = ViewMode.GOPURAM
	_apply_camera()
	_update_info()


func _on_shadow_button_pressed() -> void:
	sun_light.shadow_enabled = not sun_light.shadow_enabled
	_update_shadow_text()
	_update_info()


func _update_shadow_text() -> void:
	shadow_button.text = "Shadows: ON" if sun_light.shadow_enabled else "Shadows: OFF"


func _apply_camera() -> void:
	var gop: Vector3 = kmk.get("gopuram_world_pos") as Vector3
	var bus: Vector3 = kmk.get("bus_stand_center") as Vector3
	match _view_mode:
		ViewMode.GOPURAM:
			preview_camera.global_position = gop + Vector3(44.0, 9.5, 22.0)
			preview_camera.look_at(gop + Vector3(0.0, 10.0, 0.0), Vector3.UP)
			view_button.text = "View: Gopuram"
		ViewMode.BUS_STAND:
			preview_camera.global_position = bus + Vector3(-56.0, 16.0, 52.0)
			preview_camera.look_at(bus + Vector3(6.0, 3.0, -4.0), Vector3.UP)
			view_button.text = "View: Bus Stand"
		ViewMode.STREET:
			preview_camera.global_position = Vector3(46.0, 3.8, 34.0)
			preview_camera.look_at(gop + Vector3(0.0, 8.0, 0.0), Vector3.UP)
			view_button.text = "View: Street"
		ViewMode.ORBIT:
			var radius: float = 210.0
			preview_camera.global_position = Vector3(cos(_orbit_angle) * radius, 105.0, sin(_orbit_angle) * radius)
			preview_camera.look_at(Vector3(10.0, 4.0, -15.0), Vector3.UP)
			view_button.text = "View: Orbit"
		ViewMode.TOP_DOWN:
			preview_camera.global_position = Vector3(0.0, 440.0, 0.5)
			preview_camera.look_at(Vector3.ZERO, Vector3.UP)
			view_button.text = "View: Top"


func _update_info() -> void:
	info_label.text = "Kattumannarkoil 500x500m (OSM)\nFPS: %d / %d | %s (%s)\nGPU: %s\nOSM: %d rds, %d bldgs, %d water | Palms: %d" % [
		Engine.get_frames_per_second(),
		Engine.max_fps,
		_renderer_name,
		_driver_name,
		_gpu_name,
		int(kmk.get("stats_roads")),
		int(kmk.get("stats_buildings")),
		int(kmk.get("stats_water")),
		int(kmk.get("stats_palms")),
	]
