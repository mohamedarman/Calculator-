extends Node3D
## Smooth damped third-person camera rig with sphere-swept SpringArm3D collision,
## soft distance recovery, adjustable touch sensitivity, and sudden-jump spike clamping.

@export var mouse_sensitivity: float = 0.0038
@export var touch_sensitivity: float = 0.0052
@export var min_pitch_deg: float = -52.0
@export var max_pitch_deg: float = 22.0
@export var smooth_speed: float = 14.0
@export var default_arm_length: float = 4.4
@export var camera_active: bool = true

@onready var spring_arm: SpringArm3D = $SpringArm3D
@onready var camera: Camera3D = $SpringArm3D/Camera3D

var _target_yaw: float = 0.0
var _target_pitch: float = -0.14
var _is_mouse_rotating: bool = false


func _ready() -> void:
	_target_yaw = rotation.y
	if spring_arm != null:
		_target_pitch = clampf(spring_arm.rotation.x, deg_to_rad(min_pitch_deg), deg_to_rad(max_pitch_deg))
		spring_arm.spring_length = default_arm_length
		spring_arm.margin = 0.32
		# Use a SphereShape3D so the camera slides smoothly off walls/pillars/trees instead of ray-clipping!
		var sphere: SphereShape3D = SphereShape3D.new()
		sphere.radius = 0.28
		spring_arm.shape = sphere
		var parent_body: Node = get_parent()
		if parent_body is CollisionObject3D:
			spring_arm.add_excluded_object((parent_body as CollisionObject3D).get_rid())
	if camera != null:
		camera.near = 0.2
		camera.far = 900.0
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
	# Guard against occasional multi-touch Android pointer-index jumps
	var clamped: Vector2 = relative.limit_length(85.0)
	var sens: float = touch_sensitivity if sensitivity < 0.0 else sensitivity
	_target_yaw -= clamped.x * sens
	_target_pitch = clampf(
		_target_pitch - clamped.y * sens,
		deg_to_rad(min_pitch_deg),
		deg_to_rad(max_pitch_deg)
	)


func snap_yaw(yaw_rad: float) -> void:
	_target_yaw = yaw_rad
	rotation.y = yaw_rad


func set_touch_sensitivity(sens: float) -> void:
	touch_sensitivity = clampf(sens, 0.002, 0.014)


func get_yaw_basis() -> Basis:
	return Basis(Vector3.UP, rotation.y)


func set_camera_active(active: bool) -> void:
	camera_active = active
	if camera != null:
		camera.current = active


func _process(delta: float) -> void:
	if not camera_active:
		return
	var w: float = 1.0 - exp(-smooth_speed * delta)
	rotation.y = lerp_angle(rotation.y, _target_yaw, w)
	if spring_arm != null:
		spring_arm.rotation.x = lerpf(spring_arm.rotation.x, _target_pitch, w)
