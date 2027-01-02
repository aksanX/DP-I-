@tool   # also shows the scenery inside the Godot editor
extends Node3D
# Steel guard rails, street lamps and dry grass beside the road

const Tools = preload("res://scripts/build_tools.gd")
const LAMP_GAP := 50.0       # metres between street lamps
# The side view of a real highway rail: a wavy steel sheet. x = depth, y = height.
const RAIL_WAVE: Array[Vector2] = [
	Vector2(0.0, 0.42), Vector2(0.06, 0.46), Vector2(0.06, 0.52), Vector2(0.0, 0.57),
	Vector2(0.0, 0.6), Vector2(0.06, 0.65), Vector2(0.06, 0.71), Vector2(0.0, 0.75),
]
const GRASS_PER_METRE := 12  # tufts of grass for each metre of road

var random := RandomNumberGenerator.new()
var broken_lamp: SpotLight3D
var with_rails := true          # the city builds its own rails, with curved corners
var no_grass := Callable()      # the city keeps its wide corners free of grass


func _ready() -> void:
	random.seed = 29 + Tools.piece_number(self)   # same seed = same road every time
	if with_rails:
		add_guard_rails()
	add_street_lamps()
	add_grass()


func _process(_delta: float) -> void:
	# One broken lamp blinks now and then
	if broken_lamp and randf() < 0.05:
		broken_lamp.visible = randf() < 0.75


static func rail_steel() -> StandardMaterial3D:
	var steel := Tools.make_material(Color(0.42, 0.43, 0.44))
	steel.metallic = 0.75
	steel.roughness = 0.5
	steel.cull_mode = BaseMaterial3D.CULL_DISABLED
	return steel


static func rail_post(steel: Material) -> Mesh:
	var post := BoxMesh.new()
	post.size = Vector3(0.1, 0.75, 0.14)
	post.material = steel
	return post


static func rail_reflector() -> Mesh:
	var reflector := BoxMesh.new()
	reflector.size = Vector3(0.02, 0.07, 0.07)
	reflector.material = Tools.make_material(Color(0.9, 0.35, 0.05))
	reflector.material.emission_enabled = true
	reflector.material.emission = Color(1.0, 0.35, 0.05)
	reflector.material.emission_energy_multiplier = 0.9
	return reflector


func add_guard_rails() -> void:
	var steel := rail_steel()
	var post := rail_post(steel)
	var reflector := rail_reflector()
	var wave := RAIL_WAVE
	var posts: Array[Transform3D] = []
	var reflectors: Array[Transform3D] = []
	for side in [-1.0, 1.0]:
		var half := Tools.PIECE_LENGTH / 2.0
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in wave.size() - 1:
			var a := Vector3(side * (Tools.HALF_WIDTH + 0.16 - wave[i].x), wave[i].y, 0)
			var b := Vector3(side * (Tools.HALF_WIDTH + 0.16 - wave[i + 1].x), wave[i + 1].y, 0)
			var near := Vector3(0, 0, half)
			for corner: Vector3 in [a + near, b + near, b - near, a + near, b - near, a - near]:
				tool.add_vertex(corner)
		tool.generate_normals()
		tool.set_material(steel)
		var rail := MeshInstance3D.new()
		rail.mesh = tool.commit()
		add_child(rail)

		for z in Tools.positions_in_piece(4.0):
			posts.append(Transform3D(Basis(), Vector3(side * (Tools.HALF_WIDTH + 0.23), 0.36, z)))
		for z in Tools.positions_in_piece(10.0):
			reflectors.append(Transform3D(Basis(), Vector3(side * (Tools.HALF_WIDTH + 0.14), 0.585, z)))
	Tools.add_copies(self, post, posts)
	Tools.add_copies(self, reflector, reflectors)


func add_street_lamps() -> void:
	var steel := Tools.make_material(Color(0.2, 0.2, 0.21))
	steel.metallic = 0.6
	steel.roughness = 0.55
	var glass := Tools.make_material(Color(1.0, 0.8, 0.55))
	glass.emission_enabled = true
	glass.emission = Color(1.0, 0.72, 0.42)
	glass.emission_energy_multiplier = 5.0

	var count := 0
	var side := 1.0
	for z in Tools.positions_in_piece(LAMP_GAP):
		var pole := MeshInstance3D.new()
		pole.mesh = CylinderMesh.new()
		pole.mesh.top_radius = 0.06
		pole.mesh.bottom_radius = 0.11
		pole.mesh.height = 9.0
		pole.mesh.material = steel
		pole.position = Vector3(side * (Tools.HALF_WIDTH + 1.2), 4.5, z)
		add_child(pole)
		var arm := Tools.add_box(self, Vector3(3.6, 0.07, 0.07), Vector3(side * (Tools.HALF_WIDTH - 0.55), 9.2, z), steel)
		arm.rotation.z = -0.13 * side
		Tools.add_box(self, Vector3(0.75, 0.1, 0.28), Vector3(side * (Tools.HALF_WIDTH - 2.6), 9.45, z), steel)

		var light := SpotLight3D.new()
		light.position = Vector3(side * (Tools.HALF_WIDTH - 2.6), 9.35, z)
		light.rotation_degrees.x = -90   # point down
		light.light_color = Color(1.0, 0.74, 0.46)
		light.light_energy = 34.0
		light.spot_range = 20.0
		light.spot_angle = 62.0
		light.spot_angle_attenuation = 0.7
		light.shadow_enabled = true
		light.distance_fade_enabled = true   # far lamps get cheaper to draw
		light.distance_fade_begin = 130.0
		light.distance_fade_shadow = 45.0
		add_child(light)
		var bulb := Tools.add_box(light, Vector3(0.5, 0.2, 0.03), Vector3(0, 0, 0), glass)
		bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if count == 1 and Tools.piece_number(self) == 1:
			broken_lamp = light
		count += 1
		side = -side   # the next lamp stands on the other side


func add_grass() -> void:
	# One tuft: thin dry blades leaning in different directions
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 14:
		var direction := Vector3.RIGHT.rotated(Vector3.UP, random.randf_range(0.0, TAU))
		var start := direction * random.randf_range(0.0, 0.12)
		var width := direction.cross(Vector3.UP) * 0.008
		var height := random.randf_range(0.2, 0.5)
		var middle := start + direction * 0.05 + Vector3.UP * height * 0.6
		var tip := start + direction * random.randf_range(0.12, 0.3) + Vector3.UP * height
		for corner: Vector3 in [start - width, start + width, middle + width, start - width, middle + width, middle - width, middle - width, middle + width, tip]:
			tool.set_normal(Vector3.UP)
			tool.set_color(Color.WHITE * lerpf(0.35, 1.0, corner.y / 0.5))   # darker near the ground
			tool.add_vertex(corner)
	var dry := Tools.make_material(Color(0.3, 0.27, 0.17))
	dry.cull_mode = BaseMaterial3D.CULL_DISABLED
	dry.vertex_color_use_as_albedo = true
	tool.set_material(dry)
	var tuft := tool.commit()

	var places: Array[Transform3D] = []
	for i in int(Tools.PIECE_LENGTH * GRASS_PER_METRE):
		var side := 1.0 if random.randf() < 0.5 else -1.0
		var x := Tools.HALF_WIDTH + 0.7 + 9.0 * pow(random.randf(), 1.6)   # more grass close to the road
		var z := random.randf_range(-0.5, 0.5) * Tools.PIECE_LENGTH
		var turn := Basis(Vector3.UP, random.randf_range(0.0, TAU)).scaled(Vector3.ONE * random.randf_range(0.5, 1.3))
		if no_grass.is_valid() and no_grass.call(side, x, z):
			continue
		places.append(Transform3D(turn, Vector3(side * x, 0.0, z)))
	Tools.add_copies(self, tuft, places)
