@tool
extends Node3D
# A few abandoned apartment blocks, far from the road

const Tools = preload("res://scripts/build_tools.gd")
const BUILDING_GAP := 100.0   # metres between buildings
const FLOOR := 3.0           # height of one floor
const COLUMN := 3.4          # width of one window column
const DEPTH_COLUMNS := 4     # window columns on the short sides

var random := RandomNumberGenerator.new()
var concrete := ShaderMaterial.new()
var frame := Tools.make_material(Color(0.5, 0.48, 0.45))
var glass := Tools.make_material(Color(0.02, 0.024, 0.03))
var hole := Tools.make_material(Color(0.004, 0.004, 0.005))
var wood := Tools.make_material(Color(0.17, 0.12, 0.08))
var curtain := Tools.make_material(Color(0.5, 0.32, 0.16))
var rust := Tools.make_material(Color(0.15, 0.09, 0.06))

# Same-looking parts are collected here first, then drawn together. This is much faster.
var parts := {}


func _ready() -> void:
	random.seed = 21 + Tools.piece_number(self) * 7
	glass.roughness = 0.3   # dark glass that reflects the sky
	curtain.emission_enabled = true
	curtain.emission = Color(1.0, 0.6, 0.28)
	curtain.emission_energy_multiplier = 0.4
	var noise := NoiseTexture2D.new()
	noise.width = 256
	noise.height = 256
	noise.seamless = true
	noise.noise = FastNoiseLite.new()
	noise.noise.frequency = 0.02
	concrete.shader = preload("res://assets/building.gdshader")
	concrete.set_shader_parameter("concrete_color", preload("res://assets/textures/concrete_color.jpg"))
	concrete.set_shader_parameter("patches", noise)

	var side := -1.0
	for z in Tools.positions_in_piece(BUILDING_GAP):
		var turn := Basis(Vector3.UP, -side * PI / 2.0 + random.randf_range(-0.35, 0.35))
		add_building(Transform3D(turn, Vector3(side * random.randf_range(33.0, 48.0), 0, z + random.randf_range(-20.0, 20.0))))
		side = -side
	draw_parts()


func add_building(place: Transform3D) -> void:
	var columns := random.randi_range(5, 7)
	var floors := random.randi_range(4, 6)
	var width := columns * COLUMN
	var depth := DEPTH_COLUMNS * COLUMN
	var height := floors * FLOOR + 0.6

	# Main block, and a stair tower that is taller and stands out at the front
	var tower_x := -width / 2.0 - 1.6
	add_part(place, "core", concrete, Vector3(width, height, depth), Vector3(0, height / 2.0, 0))
	add_part(place, "core", concrete, Vector3(3.4, height + 2.6, 5.5), Vector3(tower_x, height / 2.0 + 1.3, 1.5))
	for i in floors:   # narrow stair windows
		add_part(place, "hole", hole, Vector3(0.9, 1.6, 0.1), Vector3(tower_x, i * FLOOR + 2.4, 4.24))

	# Low wall around the roof, a roof hut, a tank and thin antennas
	for z in [-depth / 2.0, depth / 2.0]:
		add_part(place, "core", concrete, Vector3(width + 0.3, 0.9, 0.25), Vector3(0, height + 0.4, z))
	for x in [-width / 2.0, width / 2.0]:
		add_part(place, "core", concrete, Vector3(0.25, 0.9, depth + 0.3), Vector3(x, height + 0.4, 0))
	add_part(place, "core", concrete, Vector3(4.0, 2.2, 3.2), Vector3(width * 0.2, height + 1.1, -1.5))
	add_part(place, "rust", rust, Vector3(1.8, 1.3, 1.4), Vector3(-width * 0.2, height + 0.9, 0.5))
	for i in 3:
		var tall := random.randf_range(2.0, 4.5)
		add_part(place, "rust", rust, Vector3(0.05, tall, 0.05), Vector3(random.randf_range(-0.4, 0.4) * width, height + tall / 2.0, random.randf_range(-3.0, 3.0)))

	# Windows on all four walls
	for wall in 4:
		var wide := wall % 2 == 0
		var count := columns if wide else DEPTH_COLUMNS
		var distance := depth / 2.0 if wide else width / 2.0
		var wall_place := place * Transform3D(Basis(Vector3.UP, wall * PI / 2.0), Vector3.ZERO).translated_local(Vector3(0, 0, distance))
		for row in floors:
			for column in count:
				add_window(wall_place, Vector3((column - (count - 1) / 2.0) * COLUMN, row * FLOOR + 1.9, 0), wall == 0 and row > 0 and column % 2 == 1)
		# A thin concrete edge at each floor breaks up the flat wall
		for row in range(1, floors + 1):
			add_part(wall_place, "core", concrete, Vector3(count * COLUMN + 0.16, 0.22, 0.16), Vector3(0, row * FLOOR + 0.1, 0.04))

	# An old lamp that still works lights the front of the building
	var lamp := OmniLight3D.new()
	lamp.position = place * Vector3(tower_x + 3.5, 4.2, depth / 2.0 + 3.5)
	lamp.light_color = Color(1.0, 0.78, 0.5)
	lamp.light_energy = 3.0
	lamp.omni_range = 17.0
	lamp.light_specular = 0.2
	add_child(lamp)

	# Front door with a small roof, and a pipe down the wall
	add_part(place, "hole", hole, Vector3(1.5, 2.3, 0.12), Vector3(tower_x, 1.15, 4.24))
	add_part(place, "core", concrete, Vector3(2.6, 0.18, 1.5), Vector3(tower_x, 2.6, 4.9))
	add_part(place, "rust", rust, Vector3(0.12, height, 0.12), Vector3(width / 2.0 - 0.25, height / 2.0, depth / 2.0 + 0.1))


func add_window(wall: Transform3D, spot: Vector3, balcony: bool) -> void:
	# Frame first, then something inside it
	for y in [-0.78, 0.78]:
		add_part(wall, "frame", frame, Vector3(1.9, 0.1, 0.16), spot + Vector3(0, y, 0.05))
	for x in [-0.9, 0.0, 0.9]:
		add_part(wall, "frame", frame, Vector3(0.08, 1.56, 0.12), spot + Vector3(x, 0, 0.05))
	add_part(wall, "core", concrete, Vector3(2.1, 0.1, 0.35), spot + Vector3(0, -0.88, 0.12))   # sill

	var chance := random.randf()
	for half in [-0.45, 0.45]:
		if chance < 0.03:
			add_part(wall, "curtain", curtain, Vector3(0.84, 1.5, 0.05), spot + Vector3(half, 0, 0.01))
		elif chance < 0.3 or random.randf() < 0.15:   # the glass is gone
			add_part(wall, "hole", hole, Vector3(0.84, 1.5, 0.05), spot + Vector3(half, 0, 0.01))
		else:
			add_part(wall, "glass", glass, Vector3(0.84, 1.5, 0.05), spot + Vector3(half, 0, 0.01))
	if chance > 0.88:   # boarded up
		for i in 3:
			var board := wall * Transform3D(Basis(Vector3.BACK, random.randf_range(-0.12, 0.12)), spot + Vector3(0, -0.45 + i * 0.45, 0.14))
			add_part(board, "wood", wood, Vector3(2.0, 0.24, 0.04), Vector3.ZERO)

	if balcony:
		add_part(wall, "core", concrete, Vector3(2.9, 0.16, 1.2), spot + Vector3(0, -1.3, 0.6))
		add_part(wall, "rust", rust, Vector3(2.9, 0.05, 0.05), spot + Vector3(0, -0.3, 1.17))
		for i in 11:
			add_part(wall, "rust", rust, Vector3(0.03, 0.95, 0.03), spot + Vector3(-1.4 + i * 0.28, -0.78, 1.17))


# Remembers one box: which building it is on, its material, its size and its place
func add_part(parent: Transform3D, kind: String, material: Material, size: Vector3, place: Vector3) -> void:
	if not parts.has(kind):
		parts[kind] = {"material": material, "places": [] as Array[Transform3D]}
	parts[kind].places.append(parent * Transform3D(Basis.from_scale(size), place))


func draw_parts() -> void:
	for kind: String in parts:
		var box := BoxMesh.new()   # 1 x 1 x 1 metre, stretched to each size
		box.material = parts[kind].material
		Tools.add_copies(self, box, parts[kind].places)
	parts.clear()
