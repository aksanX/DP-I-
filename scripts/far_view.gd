@tool
extends Node3D
# Things far away: hills on the horizon and a radio tower behind the finish line

const Tools = preload("res://scripts/build_tools.gd")
const TOWER_PLACE := Vector3(70, 0, -3080)

var hills: MeshInstance3D
var tower_light: OmniLight3D
var tower_bulb: MeshInstance3D
var time := 0.0


func _ready() -> void:
	add_hills()
	add_radio_tower(TOWER_PLACE)
	hills.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF   # we move them every frame


func _process(delta: float) -> void:
	# The red light on the tower turns on and off slowly
	time += delta
	var on := fmod(time, 2.4) < 1.2
	tower_light.visible = on
	tower_bulb.visible = on

	# The hills stay just as far away while you drive, like real mountains
	var camera := get_viewport().get_camera_3d()
	if camera and not Engine.is_editor_hint():
		hills.global_position.z = camera.get_global_transform_interpolated().origin.z


# Real 3D hills: a ring of ground around the car, pushed up by noise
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

	for row in rows:
		var far := row / float(rows - 1)
		var distance := lerpf(240.0, 620.0, far)
		for i in around:
			var angle := i * TAU / around
			var x := cos(angle) * distance
			var z := sin(angle) * distance
			var ridge := shape.get_noise_2d(x, z) * 0.5 + 0.5
			var height := smoothstep(0.0, 0.75, far) * (5.0 + 78.0 * pow(ridge, 1.7))
			points.append(Vector3(x, height - 0.6, z))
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
	hills = MeshInstance3D.new()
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
