extends Node3D
## Entry runner connecting the Marudham playable town, reused Step 3 Player/CameraRig,
## and simultaneous multi-touch HUD.

@onready var world: Node3D = $MarudhamWorld
@onready var player: CharacterBody3D = $Player
@onready var hud: CanvasLayer = $TouchControls


func _ready() -> void:
	Engine.max_fps = 30
	var spawn_pos: Vector3 = world.call("get_spawn_position") as Vector3
	var spawn_yaw: float = deg_to_rad(float(world.call("get_spawn_yaw_deg")))
	player.global_position = spawn_pos

	var cam_rig: Node3D = player.call("get_camera_rig") as Node3D
	if cam_rig != null:
		cam_rig.rotation.y = spawn_yaw
	var visual: Node3D = player.get_node_or_null("Visual") as Node3D
	if visual != null:
		visual.rotation.y = spawn_yaw

	var sun: DirectionalLight3D = world.get_node_or_null("SunLight") as DirectionalLight3D
	hud.call("bind_targets", player, sun)
