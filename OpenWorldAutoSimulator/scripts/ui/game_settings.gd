class_name GameSettings
extends RefCounted
## Persistent user settings stored in user://marudham_settings.json (works on Android & WebGL2).

const SAVE_PATH: String = "user://marudham_settings.json"

var graphics_quality: int = 2       # 0=Low, 1=Medium, 2=High, 3=Ultra
var atmosphere: int = 0             # 0=Daytime, 1=Sunset, 2=Night, 3=Rainy
var camera_sensitivity: float = 0.0055
var sound_volume: float = 0.85      # 0.0 .. 1.0
var motion_blur: bool = false       # Off by default for crisp road/town clarity
var hud_visible: bool = true        # Full vs. Minimal HUD
var preferred_cam_1p: bool = false  # False=3P Chase, True=1P Cockpit
var show_fps: bool = false          # Dev FPS hidden during normal gameplay


func load_settings() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		if OS.has_feature("web"):
			graphics_quality = 1
		return
	var f: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return
	var txt: String = f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(txt)
	if not (parsed is Dictionary):
		return
	var d: Dictionary = parsed as Dictionary
	graphics_quality = clampi(int(d.get("graphics_quality", graphics_quality)), 0, 3)
	atmosphere = clampi(int(d.get("atmosphere", atmosphere)), 0, 3)
	camera_sensitivity = clampf(float(d.get("camera_sensitivity", camera_sensitivity)), 0.0025, 0.0110)
	sound_volume = clampf(float(d.get("sound_volume", sound_volume)), 0.0, 1.0)
	motion_blur = bool(d.get("motion_blur", motion_blur))
	hud_visible = bool(d.get("hud_visible", hud_visible))
	preferred_cam_1p = bool(d.get("preferred_cam_1p", preferred_cam_1p))
	show_fps = bool(d.get("show_fps", show_fps))


func save_settings() -> void:
	var d: Dictionary = {
		"graphics_quality": graphics_quality,
		"atmosphere": atmosphere,
		"camera_sensitivity": camera_sensitivity,
		"sound_volume": sound_volume,
		"motion_blur": motion_blur,
		"hud_visible": hud_visible,
		"preferred_cam_1p": preferred_cam_1p,
		"show_fps": show_fps,
	}
	var f: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(d))
	f.close()


func apply_audio() -> void:
	var bus: int = AudioServer.get_bus_index("Master")
	if bus < 0:
		return
	var muted: bool = sound_volume <= 0.005
	AudioServer.set_bus_mute(bus, muted)
	if not muted:
		AudioServer.set_bus_volume_db(bus, linear_to_db(clampf(sound_volume, 0.001, 1.0)))
