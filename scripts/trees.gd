@tool
extends Node3D
# Dead trees beside the road, and a few small groups far behind them.
# Each branch splits into smaller branches, like a real tree.

const Tools = preload("res://scripts/build_tools.gd")
const TREE_GAP := 100.0      # metres between trees
const DIFFERENT_TREES := 4  # we grow 4 trees and reuse them, which is faster

var random := RandomNumberGenerator.new()
static var near_shapes: Array[Mesh] = []
static var far_shapes: Array[Mesh] = []
var sides := 6   # corners around each branch. Far trees use 3, which is faster.


func _ready() -> void:
	# Growing trees takes time, so we do it once and every road piece uses the same ones
	if near_shapes.is_empty():
		random.seed = 66
		var bark := make_bark()
		for i in DIFFERENT_TREES:
			near_shapes.append(grow_tree(bark, 6, 6))
			far_shapes.append(grow_tree(bark, 4, 3))
	random.seed = 66 + Tools.piece_number(self)

	for side in [-1.0, 1.0]:
		for z in Tools.positions_in_piece(TREE_GAP):
			var tree := MeshInstance3D.new()
			tree.mesh = near_shapes[random.randi_range(0, DIFFERENT_TREES - 1)]
			tree.position = Vector3(side * random.randf_range(12.0, 21.0), 0.0, z + random.randf_range(-12.0, 12.0))
			tree.rotation.y = random.randf_range(0.0, TAU)
			tree.scale = Vector3.ONE * random.randf_range(1.0, 1.5)
			add_child(tree)

	add_forest()


# A few small groups of simple trees, far away, with open space between them
func add_forest() -> void:
	var half := Tools.PIECE_LENGTH / 2.0
	for group in 2:
		var shape := far_shapes[group % DIFFERENT_TREES]
		var side := 1.0 if group % 2 == 0 else -1.0
		var middle := Vector3(side * random.randf_range(50.0, 110.0), 0, lerpf(-half, half, (group + 0.5) / 2.0))
		var places: Array[Transform3D] = []
		for n in random.randi_range(3, 6):
			var place := middle + Vector3(random.randf_range(-14.0, 14.0), 0, random.randf_range(-14.0, 14.0))
			var turn := Basis(Vector3.UP, random.randf_range(0.0, TAU)).scaled(Vector3.ONE * random.randf_range(1.1, 2.0))
			places.append(Transform3D(turn, place))
		Tools.add_copies(self, shape, places)


func grow_tree(bark: Material, levels: int, corners: int) -> Mesh:
	sides = corners
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_material(bark)
	grow_branch(tool, Vector3.ZERO, Vector3(random.randf_range(-0.15, 0.15), 1, 0).normalized(), 2.0, 0.24, levels)
	# Roots
	for i in 5:
		var angle := i * TAU / 5.0 + random.randf_range(-0.3, 0.3)
		add_piece(tool, Vector3(0, 0.45, 0), Vector3(cos(angle) * 0.6, -0.1, sin(angle) * 0.6), 0.16, 0.05)
	tool.generate_normals()
	return tool.commit()


# Draws one crooked branch, then calls itself to grow smaller ones at the end
func grow_branch(tool: SurfaceTool, start: Vector3, direction: Vector3, length: float, thickness: float, level: int) -> void:
	var thin := thickness * 0.68
	for i in 3:   # three short pieces with small bends look crooked
		var end := start + direction * length / 3.0
		var next := lerpf(thickness, thin, (i + 1) / 3.0)
		# Each piece is a bit too long on purpose, so there are no gaps at the bends
		add_piece(tool, start - direction * next * 0.35, end + direction * next * 0.35, lerpf(thickness, thin, i / 3.0), next)
		start = end
		direction = (direction + random_direction() * 0.22).normalized()

	if level == 0:
		return
	var children := 3 if random.randf() < 0.35 else 2
	for i in children:
		var new_direction := (direction + random_direction() * 0.75 + Vector3.UP * 0.1).normalized()
		grow_branch(tool, start, new_direction, length * random.randf_range(0.62, 0.85), thin * random.randf_range(0.7, 0.95), level - 1)


# A tube from start to end
func add_piece(tool: SurfaceTool, start: Vector3, end: Vector3, radius_start: float, radius_end: float) -> void:
	var direction := (end - start).normalized()
	var across := direction.cross(Vector3(0.31, 0.2, 0.93)).normalized()
	var other := direction.cross(across)
	for i in sides:
		var a := i * TAU / sides
		var b := (i + 1) * TAU / sides
		var side_a := across * cos(a) + other * sin(a)
		var side_b := across * cos(b) + other * sin(b)
		var points := [
			[start + side_a * radius_start, Vector2(float(i) / sides, start.y)],
			[end + side_b * radius_end, Vector2(float(i + 1) / sides, end.y)],
			[end + side_a * radius_end, Vector2(float(i) / sides, end.y)],
			[start + side_a * radius_start, Vector2(float(i) / sides, start.y)],
			[start + side_b * radius_start, Vector2(float(i + 1) / sides, start.y)],
			[end + side_b * radius_end, Vector2(float(i + 1) / sides, end.y)],
		]
		for point in points:
			tool.set_uv(point[1])
			tool.add_vertex(point[0])


func random_direction() -> Vector3:
	return Vector3(random.randf_range(-1, 1), random.randf_range(-1, 1), random.randf_range(-1, 1))


func make_bark() -> StandardMaterial3D:
	var noise := FastNoiseLite.new()
	noise.frequency = 0.04
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.035, 0.03, 0.028))
	ramp.set_color(1, Color(0.19, 0.165, 0.145))
	var texture := NoiseTexture2D.new()
	texture.width = 256
	texture.height = 256
	texture.seamless = true
	texture.noise = noise
	texture.color_ramp = ramp
	var material := Tools.make_material(Color.WHITE)
	material.albedo_texture = texture
	material.uv1_scale = Vector3(2.0, 0.4, 1.0)   # stretched upward, like bark
	return material
