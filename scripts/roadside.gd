@tool
extends Node3D
# Power poles with wires, distant hills, a radio tower, rocks and small road posts

const Tools = preload("res://scripts/build_tools.gd")
const POLE_GAP := 36.0      # metres between power poles
const POLE_X := -8.5        # power poles stand on the left side
const POLE_HEIGHT := 9.0

var random := RandomNumberGenerator.new()
var tower_light: OmniLight3D
var tower_bulb: MeshInstance3D
var time := 0.0


func _ready() -> void:
	random.seed = 52
	add_power_line()
	add_hills()
	add_radio_tower(Vector3(62, 0, -Tools.ROAD_LENGTH / 2.0 - 110.0))
	add_rocks()
	add_road_posts()


func _process(delta: float) -> void:
	# The red light on the tower turns on and off slowly
	time += delta
	var on := fmod(time, 2.4) < 1.2
	tower_light.visible = on
	tower_bulb.visible = on


# ---------- Power line ----------

func add_power_line() -> void:
	var wood := Tools.make_concrete(Color(0.34, 0.25, 0.18), 3.0)
	var cable := Tools.make_material(Color(0.02, 0.02, 0.02))
	var white := Tools.make_material(Color(0.5, 0.5, 0.48))
	white.roughness = 0.3
	var wire_places := [Vector3(-1.05, POLE_HEIGHT - 0.35, 0), Vector3(0.0, POLE_HEIGHT + 0.25, 0), Vector3(1.05, POLE_HEIGHT - 0.35, 0)]

	# The line starts and ends outside the road, so you never see it stop
	var z := -Tools.ROAD_LENGTH / 2.0 - POLE_GAP * 3.0
	var last_pole: Node3D = null
	while z < Tools.ROAD_LENGTH / 2.0 + POLE_GAP * 2.0:
		var pole := Node3D.new()
		pole.position = Vector3(POLE_X, 0, z)
		pole.rotation.z = random.randf_range(-0.035, 0.035)   # old poles lean a little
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
		for place: Vector3 in wire_places:
			Tools.add_box(pole, Vector3(0.07, 0.2, 0.07), place - Vector3(0, 0.1, 0), white)

		if last_pole:
			for place: Vector3 in wire_places:
				add_wire(last_pole.transform * place, pole.transform * place, cable)
		last_pole = pole
		z += POLE_GAP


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


# ---------- Far away ----------

# Real 3D hills: a ring of ground around the map, pushed up by noise
func add_hills() -> void:
	var around := 360   # points around the ring
	var rows := 16      # points from the near edge to the far edge
	var points := PackedVector3Array()
	var colors := PackedColorArray()
	var order := PackedInt32Array()

	var shape := FastNoiseLite.new()
	shape.seed = 11
	shape.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH   # soft, rounded hills
	shape.frequency = 0.0034
	shape.fractal_octaves = 4
	shape.fractal_gain = 0.36
	var stretch := (Tools.ROAD_LENGTH / 2.0 + 250.0) / 350.0   # follows a longer road

	for row in rows:
		var far := row / float(rows - 1)
		var distance := lerpf(240.0, 620.0, far)
		for i in around:
			var angle := i * TAU / around
			var x := cos(angle) * distance
			var z := sin(angle) * distance
			var ridge := shape.get_noise_2d(x, z) * 0.5 + 0.5
			var height := smoothstep(0.0, 0.75, far) * (5.0 + 78.0 * pow(ridge, 1.7))
			points.append(Vector3(x, height - 0.6, z * stretch))
			# Dry grass low down, bare dark stone on the ridges
			colors.append(Color(0.2, 0.18, 0.12).lerp(Color(0.13, 0.13, 0.135), ridge))
			if row < rows - 1:
				var here := row * around + i
				var next := row * around + (i + 1) % around
				order.append_array([here, here + around, next, next, here + around, next + around])

	# Work out which way the ground faces at every point, for soft shading
	var normals := PackedVector3Array()
	normals.resize(points.size())
	for i in range(0, order.size(), 3):
		var a := points[order[i]]
		var facing := (points[order[i + 2]] - a).cross(points[order[i + 1]] - a)
		if facing.y < 0.0:
			facing = -facing
		for k in 3:
			normals[order[i + k]] += facing
	for i in normals.size():
		normals[i] = normals[i].normalized()

	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = points
	data[Mesh.ARRAY_NORMAL] = normals
	data[Mesh.ARRAY_COLOR] = colors
	data[Mesh.ARRAY_INDEX] = order
	var ground := Tools.make_material(Color(1, 1, 1))
	ground.vertex_color_use_as_albedo = true
	ground.cull_mode = BaseMaterial3D.CULL_DISABLED
	var hills := MeshInstance3D.new()
	hills.mesh = ArrayMesh.new()
	hills.mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
	hills.mesh.surface_set_material(0, ground)
	hills.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(hills)


func add_radio_tower(place: Vector3) -> void:
	var steel := Tools.make_material(Color(0.1, 0.1, 0.11))
	var height := 48.0
	var pieces: Array[Transform3D] = []
	var corners := [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]
	var steps := 12
	for i in steps:
		var low := i * height / steps
		var high := (i + 1) * height / steps
		for c in 4:
			var a := tower_corner(corners[c], low, height)
			var b := tower_corner(corners[c], high, height)
			var next_low := tower_corner(corners[(c + 1) % 4], low, height)
			var next_high := tower_corner(corners[(c + 1) % 4], high, height)
			pieces.append(beam(a, b))            # leg
			pieces.append(beam(a, next_high))    # crossing beams
			pieces.append(beam(next_low, b))
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.16, 1, 0.16)
	mesh.material = steel
	var tower := Node3D.new()
	tower.position = place
	add_child(tower)
	Tools.add_copies(tower, mesh, pieces)

	var red := Tools.make_material(Color(1, 0, 0))
	red.emission_enabled = true
	red.emission = Color(1.0, 0.03, 0.02)
	red.emission_energy_multiplier = 6.0
	red.disable_fog = true
	tower_bulb = Tools.add_box(tower, Vector3(0.7, 0.7, 0.7), Vector3(0, height + 0.4, 0), red)
	tower_light = OmniLight3D.new()
	tower_light.light_color = Color(1, 0.05, 0.03)
	tower_light.light_energy = 6.0
	tower_light.omni_range = 14.0
	tower_light.position.y = height + 0.4
	tower.add_child(tower_light)


func tower_corner(corner: Vector2, y: float, height: float) -> Vector3:
	var width := lerpf(3.2, 0.35, y / height)
	return Vector3(corner.x * width, y, corner.y * width)


# Turns and stretches a 1 m box so it goes from start to end
func beam(start: Vector3, end: Vector3) -> Transform3D:
	var turn := Basis(Quaternion(Vector3.UP, (end - start).normalized()))
	return Transform3D(turn * Basis.from_scale(Vector3(1, start.distance_to(end), 1)), (start + end) / 2.0)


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
		for i in int(Tools.ROAD_LENGTH * 0.12):
			var side := 1.0 if random.randf() < 0.5 else -1.0
			var place := Vector3(side * random.randf_range(5.2, 20.0), 0.02, random.randf_range(-0.5, 0.5) * Tools.ROAD_LENGTH)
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
		for z in Tools.positions_along_road(25.0):
			posts.append(Transform3D(Basis(), Vector3(side * 4.55, 0.5, z)))
			bands.append(Transform3D(Basis(), Vector3(side * 4.55, 0.85, z)))
	Tools.add_copies(self, white, posts)
	Tools.add_copies(self, band, bands)
