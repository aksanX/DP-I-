extends Object
# Sizes and small helper functions shared by the other scripts

const PIECE_LENGTH := 200.0      # the roadside is built in pieces of this length
const HALF_WIDTH := 7.0          # middle of the road to the guard rail: 3 lanes of 4 m + edges
const LANES: Array[float] = [-4.0, 0.0, 4.0]   # middle of each lane


# Gives evenly spaced z positions from one end of a road piece to the other
static func positions_in_piece(gap: float) -> Array[float]:
	var list: Array[float] = []
	var z := -PIECE_LENGTH / 2.0 + gap / 2.0
	while z < PIECE_LENGTH / 2.0:
		list.append(z)
		z += gap
	return list


# How hard the engine pushes. Strong at low speed, weaker near the top speed, like a real car.
static func engine_push(speed: float, top_speed: float) -> float:
	return 12.0 * maxf(1.0 - pow(speed / (top_speed * 1.1), 2.0), 0.08)


# Each road piece has its own number, so the pieces do not all look the same
static func piece_number(node: Node) -> int:
	return node.get_parent().get_meta("number", 0)


# Gives the sports car a new colour and makes its tail lights glow
static func paint_car(model: Node3D, color: Color, light_layers: int) -> void:
	# Only the body gets the colour. Glass, tyres and lights stay the same.
	var body: MeshInstance3D = model.find_child("Body_Azura_Body*", true, false)
	var paint: StandardMaterial3D = body.get_active_material(0).duplicate()
	paint.albedo_color = color
	paint.metallic = 0.35
	paint.roughness = 0.35
	paint.clearcoat_enabled = true   # shiny top layer, like real car paint
	body.set_surface_override_material(0, paint)

	var tail_glass: MeshInstance3D = model.find_child("Glass_Azura_Glass_Red*", true, false)
	var glow: StandardMaterial3D = tail_glass.get_active_material(0).duplicate()
	glow.emission_enabled = true
	glow.emission = Color(1.0, 0.0, 0.0)
	glow.emission_energy_multiplier = 0.8
	tail_glass.set_surface_override_material(0, glow)

	for part in model.find_children("*", "MeshInstance3D", true, false):
		part.layers = light_layers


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
