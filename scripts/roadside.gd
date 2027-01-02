@tool
extends Node3D
# Power poles with wires, rocks and small road posts

const Tools = preload("res://scripts/build_tools.gd")
const POLE_GAP := 40.0      # metres between power poles (must fit evenly in one piece)
const POLE_X := -11.5        # power poles stand on the left side
const POLE_HEIGHT := 9.0

var random := RandomNumberGenerator.new()


func _ready() -> void:
	random.seed = 52 + Tools.piece_number(self)
	add_power_line()
	add_rocks()
	add_road_posts()


# ---------- Power line ----------

func add_power_line() -> void:
	var wood := Tools.make_concrete(Color(0.34, 0.25, 0.18), 3.0)
	var cable := Tools.make_material(Color(0.02, 0.02, 0.02))
	var white := Tools.make_material(Color(0.5, 0.5, 0.48))
	white.roughness = 0.3
	var wire_places := [Vector3(-1.05, POLE_HEIGHT - 0.35, 0), Vector3(0.0, POLE_HEIGHT + 0.25, 0), Vector3(1.05, POLE_HEIGHT - 0.35, 0)]

	for z in Tools.positions_in_piece(POLE_GAP):
		var pole := Node3D.new()
		pole.position = Vector3(POLE_X, 0, z)
		add_child(pole)
		var trunk := MeshInstance3D.new()
		trunk.mesh = CylinderMesh.new()
		trunk.mesh.top_radius = 0.1
		trunk.mesh.bottom_radius = 0.16
		trunk.mesh.height = POLE_HEIGHT
		trunk.mesh.radial_segments = 12
		trunk.mesh.material = wood
		trunk.position.y = POLE_HEIGHT / 2.0
		pole.add_child(trunk)
		Tools.add_box(pole, Vector3(2.5, 0.12, 0.1), Vector3(0, POLE_HEIGHT - 0.6, 0.12), wood)
		# Wires go to the next pole. The last ones reach the first pole of the next piece.
		for place: Vector3 in wire_places:
			Tools.add_box(pole, Vector3(0.07, 0.2, 0.07), place - Vector3(0, 0.1, 0), white)
			add_wire(pole.position + place, pole.position + place + Vector3(0, 0, -POLE_GAP), cable)


# A wire hangs lower in the middle, like a real one
func add_wire(start: Vector3, end: Vector3, material: Material) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_material(material)
	var parts := 12
	for i in parts:
		var a := wire_point(start, end, float(i) / parts)
		var b := wire_point(start, end, float(i + 1) / parts)
		for thick: Vector3 in [Vector3(0.02, 0, 0), Vector3(0, 0.02, 0)]:   # two crossed strips
			for corner: Vector3 in [a - thick, a + thick, b + thick, a - thick, b + thick, b - thick]:
				tool.set_normal(Vector3.UP)
				tool.add_vertex(corner)
	var wire := MeshInstance3D.new()
	wire.mesh = tool.commit()
	wire.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(wire)
	material.cull_mode = BaseMaterial3D.CULL_DISABLED


func wire_point(start: Vector3, end: Vector3, amount: float) -> Vector3:
	var drop := 4.0 * amount * (1.0 - amount) * 1.1   # 1.1 m lower in the middle
	return start.lerp(end, amount) + Vector3.DOWN * drop


# ---------- Close to the road ----------

func add_rocks() -> void:
	var stone := Tools.make_concrete(Color(0.5, 0.46, 0.4), 1.5)
	var noise := FastNoiseLite.new()
	noise.frequency = 0.9
	for shape in 3:
		# Push the points of a ball in and out to get a rough rock
		var ball := SphereMesh.new()
		ball.radial_segments = 14
		ball.rings = 8
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		var faces := ball.get_faces()
		for corner in faces:
			var push := 1.0 + noise.get_noise_3dv(corner * 1.8 + Vector3.ONE * shape * 9.0) * 0.55
			tool.add_vertex(corner * push * Vector3(1.0, 0.65, 0.85))
		tool.generate_normals()   # smooth, like a worn stone
		tool.set_material(stone)
		var places: Array[Transform3D] = []
		for i in int(Tools.PIECE_LENGTH * 0.12):
			var side := 1.0 if random.randf() < 0.5 else -1.0
			var place := Vector3(side * random.randf_range(Tools.HALF_WIDTH + 1.2, 24.0), 0.02, random.randf_range(-0.5, 0.5) * Tools.PIECE_LENGTH)
			var turn := Basis(Vector3.UP, random.randf_range(0.0, TAU)).scaled(Vector3.ONE * (0.25 + pow(random.randf(), 3.0) * 1.1))
			places.append(Transform3D(turn, place))
		Tools.add_copies(self, tool.commit(), places)


# White plastic posts with a dark band, like on real highways
func add_road_posts() -> void:
	var white := BoxMesh.new()
	white.size = Vector3(0.1, 1.0, 0.06)
	white.material = Tools.make_material(Color(0.6, 0.6, 0.57))
	var band := BoxMesh.new()
	band.size = Vector3(0.105, 0.2, 0.065)
	band.material = Tools.make_material(Color(0.03, 0.03, 0.03))
	var posts: Array[Transform3D] = []
	var bands: Array[Transform3D] = []
	for side in [-1.0, 1.0]:
		for z in Tools.positions_in_piece(25.0):
			posts.append(Transform3D(Basis(), Vector3(side * (Tools.HALF_WIDTH + 0.55), 0.5, z)))
			bands.append(Transform3D(Basis(), Vector3(side * (Tools.HALF_WIDTH + 0.55), 0.85, z)))
	Tools.add_copies(self, white, posts)
	Tools.add_copies(self, band, bands)
