extends Node3D
## Entry runner connecting the whole Marudham town, reused Step 3 Player/CameraRig,
## aerial whole-map OverviewCamera, and live minimap/multitouch HUD.

@onready var world: Node3D = $MarudhamWorld
@onready var player: CharacterBody3D = $Player
@onready var hud: CanvasLayer = $TouchControls
@onready var overview_cam: Camera3D = $OverviewCamera

var _cam_rig: Node3D = null


func _ready() -> void:
	Engine.max_fps = 30
	_cam_rig = player.call("get_camera_rig") as Node3D
	_teleport_player(world.call("get_spawn_position") as Vector3, float(world.call("get_spawn_yaw_deg")))

	var sun: DirectionalLight3D = world.get_node_or_null("SunLight") as DirectionalLight3D
	hud.call("bind_targets", player, sun)
	hud.connect("map_mode_changed", _on_map_mode_changed)
	hud.connect("landmark_selected", _teleport_player)
	overview_cam.look_at(Vector3(0.0, 0.0, -35.0), Vector3.UP)
	_on_map_mode_changed(false)


func _on_map_mode_changed(is_open: bool) -> void:
	overview_cam.current = is_open
	var we: WorldEnvironment = world.get_node_or_null("WorldEnvironment") as WorldEnvironment
	if we != null and we.environment != null:
		we.environment.fog_enabled = not is_open
	if _cam_rig != null:
		_cam_rig.call("set_camera_active", not is_open)
	player.call("set_controls_enabled", not is_open)


func _teleport_player(pos: Vector3, yaw_deg: float) -> void:
	player.global_position = pos
	player.velocity = Vector3.ZERO
	var yaw_rad: float = deg_to_rad(yaw_deg)
	if _cam_rig != null:
		_cam_rig.rotation.y = yaw_rad
	var visual: Node3D = player.get_node_or_null("Visual") as Node3D
	if visual != null:
		visual.rotation.y = yaw_rad
