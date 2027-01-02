extends Object
# Small helper functions shared by scenery.gd, buildings.gd, trees.gd and horror.gd

const ROAD_LENGTH := 200.0   # change this one number if the road gets longer


# Gives evenly spaced z positions from one end of the road to the other
static func positions_along_road(gap: float) -> Array[float]:
	var list: Array[float] = []
	var z := -ROAD_LENGTH / 2.0 + gap / 2.0
	while z < ROAD_LENGTH / 2.0:
		list.append(z)
		z += gap
	return list


static func make_material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.9
	return material


# Real concrete photo, wrapped around all sides. One photo covers size x size metres.
static func make_concrete(tint: Color, size: float) -> StandardMaterial3D:
	var material := make_material(tint)
	material.albedo_texture = preload("res://assets/textures/concrete_color.jpg")
	material.normal_enabled = true
	material.normal_texture = preload("res://assets/textures/concrete_normal.jpg")
	material.roughness = 1.0
	material.roughness_texture = preload("res://assets/textures/concrete_rough.jpg")
	material.uv1_triplanar = true
	material.uv1_world_triplanar = true
	material.uv1_scale = Vector3.ONE / size
	return material


static func add_box(parent: Node3D, size: Vector3, place: Vector3, material: Material) -> MeshInstance3D:
	var box := MeshInstance3D.new()
	box.mesh = BoxMesh.new()
	box.mesh.size = size
	box.mesh.material = material
	box.position = place
	parent.add_child(box)
	return box


# Draws the same mesh many times at once, which is much faster than many nodes
static func add_copies(parent: Node3D, mesh: Mesh, places: Array[Transform3D]) -> void:
	var copies := MultiMesh.new()
	copies.transform_format = MultiMesh.TRANSFORM_3D
	copies.mesh = mesh
	copies.instance_count = places.size()
	for i in places.size():
		copies.set_instance_transform(i, places[i])
	var node := MultiMeshInstance3D.new()
	node.multimesh = copies
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
