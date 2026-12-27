extends Node3D

@export var mouse_sensitivity: float = 0.004
@export var touch_sensitivity: float = 0.006
@export var min_pitch_deg: float = -65.0
@export var max_pitch_deg: float = 25.0
@export var camera_active: bool = true

@onready var spring_arm: SpringArm3D = $SpringArm3D
@onready var camera: Camera3D = $SpringArm3D/Camera3D

var _is_mouse_rotating: bool = false


func _ready() -> void:
	var parent_body: Node = get_parent()
	if parent_body is CollisionObject3D:
		spring_arm.add_excluded_object((parent_body as CollisionObject3D).get_rid())
	camera.current = camera_active


func _unhandled_input(event: InputEvent) -> void:
	if not camera_active:
		return
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			_is_mouse_rotating = mb.pressed
	elif event is InputEventMouseMotion:
		var mm: InputEventMouseMotion = event as InputEventMouseMotion
		if _is_mouse_rotating or Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			apply_look_delta(mm.relative, mouse_sensitivity)


func apply_look_delta(relative: Vector2, sensitivity: float = -1.0) -> void:
	var sens: float = touch_sensitivity if sensitivity < 0.0 else sensitivity
	rotation.y -= relative.x * sens
	var next_pitch: float = spring_arm.rotation.x - relative.y * sens
	spring_arm.rotation.x = clampf(
		next_pitch,
		deg_to_rad(min_pitch_deg),
		deg_to_rad(max_pitch_deg)
	)


func get_yaw_basis() -> Basis:
	return Basis(Vector3.UP, rotation.y)


func set_camera_active(active: bool) -> void:
	camera_active = active
	if camera != null:
		camera.current = active
