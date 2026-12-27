extends Control

@onready var info_label: Label = $CenterContainer/VBoxContainer/InfoLabel
@onready var test_button: Button = $CenterContainer/VBoxContainer/TestButton

var _tap_count: int = 0
var _fps_timer: float = 0.0
var _renderer_name: String = ""
var _driver_name: String = ""
var _adapter_name: String = ""


func _ready() -> void:
	_renderer_name = RenderingServer.get_current_rendering_method()
	_driver_name = RenderingServer.get_current_rendering_driver_name()
	_adapter_name = RenderingServer.get_video_adapter_name()
	test_button.pressed.connect(_on_test_button_pressed)
	_update_info()


func _process(delta: float) -> void:
	_fps_timer += delta
	if _fps_timer >= 0.25:
		_fps_timer = 0.0
		_update_info()


func _on_test_button_pressed() -> void:
	_tap_count += 1
	_update_info()


func _update_info() -> void:
	var win_size: Vector2i = DisplayServer.window_get_size()
	var lines: PackedStringArray = PackedStringArray([
		"OAS Prototype - Step 1 OK",
		"FPS: %d" % Engine.get_frames_per_second(),
		"Renderer: %s (%s)" % [_renderer_name, _driver_name],
		"GPU: %s" % _adapter_name,
		"Screen: %dx%d" % [win_size.x, win_size.y],
		"Platform: %s" % OS.get_name(),
		"Taps: %d" % _tap_count,
	])
	info_label.text = "\n".join(lines)
