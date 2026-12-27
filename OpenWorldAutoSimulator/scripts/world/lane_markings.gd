extends Node3D

@export var dash_material: Material
@export var road_half_extent: float = 40.0
@export var dash_length: float = 3.5
@export var dash_width: float = 0.28
@export var dash_spacing: float = 8.0
@export var mark_height: float = 0.03


func _ready() -> void:
	_build_dashes()


func _build_dashes() -> void:
	var transforms: Array[Transform3D] = []
	var start: float = -road_half_extent + 8.0
	var end: float = road_half_extent - 8.0
	var pos: float = start

	while pos <= end:
		# North and South road dashes (running along X axis)
		var north_basis: Basis = Basis.IDENTITY
		transforms.append(Transform3D(north_basis, Vector3(pos, mark_height, -road_half_extent)))
		transforms.append(Transform3D(north_basis, Vector3(pos, mark_height, road_half_extent)))

		# West and East road dashes (running along Z axis)
		var side_basis: Basis = Basis(Vector3.UP, PI * 0.5)
		transforms.append(Transform3D(side_basis, Vector3(-road_half_extent, mark_height, pos)))
		transforms.append(Transform3D(side_basis, Vector3(road_half_extent, mark_height, pos)))
		pos += dash_spacing

	var box_mesh: BoxMesh = BoxMesh.new()
	box_mesh.size = Vector3(dash_length, 0.01, dash_width)
	box_mesh.material = dash_material

	var multi_mesh: MultiMesh = MultiMesh.new()
	multi_mesh.transform_format = MultiMesh.TRANSFORM_3D
	multi_mesh.mesh = box_mesh
	multi_mesh.instance_count = transforms.size()

	for i: int in range(transforms.size()):
		multi_mesh.set_instance_transform(i, transforms[i])

	var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mmi.name = "CenterlineDashes"
	mmi.multimesh = multi_mesh
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)
