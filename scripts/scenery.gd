@tool   # also shows the scenery inside the Godot editor
extends Node3D

const ROAD_LENGTH := 200.0    # same as the road
const ROAD_HALF_WIDTH := 4.0
const LAMP_GAP := 25.0        # metres between street lamps
const BUILDING_GAP := 16.0    # metres between buildings
const TREE_GAP := 14.0        # metres between trees

var random := RandomNumberGenerator.new()


func _ready() -> void:
	random.seed = 29   # same seed = same city every time
	add_lane_lines()
	add_sidewalks()
	add_rail_posts()
	add_street_lamps()
	add_buildings()
	add_trees()


# ---------- Road ----------

func add_lane_lines() -> void:
	var white := make_material(Color(0.8, 0.8, 0.75))
	var yellow := make_material(Color(0.85, 0.65, 0.15))

	# Solid white line near each edge
	for side in [-1.0, 1.0]:
		add_box(Vector3(0.12, 0.02, ROAD_LENGTH), Vector3(side * 3.6, 0.03, 0), white)

	# Dashed yellow line in the middle: 3 m line, 5 m space
	for z in positions_along_road(8.0):
		add_box(Vector3(0.15, 0.02, 3.0), Vector3(0, 0.03, z), yellow)


func add_sidewalks() -> void:
	var concrete := make_material(Color(0.36, 0.36, 0.37))
	for side in [-1.0, 1.0]:
		add_box(Vector3(3.0, 0.15, ROAD_LENGTH), Vector3(side * 5.9, 0.075, 0), concrete)


func add_rail_posts() -> void:
	var metal := make_material(Color(0.4, 0.41, 0.44))
	for side in [-1.0, 1.0]:
		for z in positions_along_road(4.0):
			add_box(Vector3(0.12, 0.7, 0.12), Vector3(side * 4.3, 0.35, z), metal)


# ---------- Beside the road ----------

func add_street_lamps() -> void:
	var metal := make_material(Color(0.12, 0.12, 0.13))
	var bulb := make_material(Color(1.0, 0.8, 0.5))
	bulb.emission_enabled = true
	bulb.emission = Color(1.0, 0.72, 0.4)
	bulb.emission_energy_multiplier = 4.0

	var side := 1.0
	for z in positions_along_road(LAMP_GAP):
		add_box(Vector3(0.14, 6.0, 0.14), Vector3(side * 5.0, 3.0, z), metal)     # pole
		add_box(Vector3(2.0, 0.1, 0.1), Vector3(side * 4.0, 6.0, z), metal)       # arm
		add_box(Vector3(0.7, 0.08, 0.25), Vector3(side * 3.2, 5.92, z), bulb)     # bulb

		var light := SpotLight3D.new()
		light.position = Vector3(side * 3.2, 5.8, z)
		light.rotation_degrees.x = -90   # point down
		light.light_color = Color(1.0, 0.75, 0.45)
		light.light_energy = 8.0
		light.spot_range = 12.0
		light.spot_angle = 55.0
		light.distance_fade_enabled = true   # far lamps switch off to keep the game fast
		light.distance_fade_begin = 80.0
		add_child(light)

		side = -side   # next lamp goes on the other side


func add_buildings() -> void:
	# A few different walls, so the buildings do not all look the same
	var walls: Array[StandardMaterial3D] = []
	for color in [Color(0.2, 0.19, 0.2), Color(0.24, 0.18, 0.16), Color(0.15, 0.18, 0.21)]:
		walls.append(make_building_material(color))

	for side in [-1.0, 1.0]:
		for z in positions_along_road(BUILDING_GAP):
			var width := random.randf_range(9.0, 14.0)
			var height := 3.0 * random.randi_range(3, 8)   # each floor is 3 m
			var x: float = side * (16.0 + random.randf_range(0.0, 3.0))
			var wall: StandardMaterial3D = walls[random.randi_range(0, walls.size() - 1)]
			add_box(Vector3(10, height, width), Vector3(x, height / 2.0, z), wall)


func add_trees() -> void:
	var bark := make_material(Color(0.13, 0.1, 0.08))
	for side in [-1.0, 1.0]:
		for z in positions_along_road(TREE_GAP):
			var tree := Node3D.new()
			tree.position = Vector3(side * 8.6, 0, z + random.randf_range(-3.0, 3.0))
			tree.rotation.y = random.randf_range(0.0, TAU)
			tree.scale = Vector3.ONE * random.randf_range(0.8, 1.3)
			add_child(tree)

			add_branch(tree, Vector3.ZERO, Vector3(0.1, 3.0, 0), 0.14, bark)   # trunk
			for i in 6:
				var start := Vector3(0.07, random.randf_range(1.6, 3.0), 0)
				var angle := i * TAU / 6.0
				var end := start + Vector3(cos(angle) * 1.1, random.randf_range(0.7, 1.5), sin(angle) * 1.1)
				add_branch(tree, start, end, 0.05, bark)


# ---------- Helpers ----------

# Gives evenly spaced z positions from one end of the road to the other
func positions_along_road(gap: float) -> Array[float]:
	var list: Array[float] = []
	var z := -ROAD_LENGTH / 2.0 + gap / 2.0
	while z < ROAD_LENGTH / 2.0:
		list.append(z)
		z += gap
	return list


func add_box(size: Vector3, place: Vector3, material: Material) -> void:
	var box := MeshInstance3D.new()
	box.mesh = BoxMesh.new()
	box.mesh.size = size
	box.mesh.material = material
	box.position = place
	add_child(box)


# A thin cylinder going from start to end
func add_branch(tree: Node3D, start: Vector3, end: Vector3, thickness: float, material: Material) -> void:
	var branch := MeshInstance3D.new()
	branch.mesh = CylinderMesh.new()
	branch.mesh.height = start.distance_to(end)
	branch.mesh.bottom_radius = thickness
	branch.mesh.top_radius = thickness * 0.4
	branch.mesh.radial_segments = 6
	branch.mesh.material = material
	branch.position = (start + end) / 2.0
	branch.quaternion = Quaternion(Vector3.UP, (end - start).normalized())
	tree.add_child(branch)


func make_material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.9
	return material


# Draws a wall picture with 4 x 4 windows, some of them lit, and repeats it
func make_building_material(wall_color: Color) -> StandardMaterial3D:
	var wall := Image.create(64, 64, false, Image.FORMAT_RGB8)
	var glow := Image.create(64, 64, false, Image.FORMAT_RGB8)
	wall.fill(wall_color)
	glow.fill(Color.BLACK)
	for column in 4:
		for row in 4:
			var window := Rect2i(column * 16 + 4, row * 16 + 4, 8, 9)
			wall.fill_rect(window, Color(0.04, 0.05, 0.07))
			if random.randf() < 0.25:
				glow.fill_rect(window, Color(1.0, 0.7, 0.35))
	wall.generate_mipmaps()
	glow.generate_mipmaps()

	var material := make_material(Color.WHITE)
	material.albedo_texture = ImageTexture.create_from_image(wall)
	material.emission_enabled = true
	material.emission_texture = ImageTexture.create_from_image(glow)
	material.emission_energy_multiplier = 0.8
	material.uv1_triplanar = true                 # wrap the picture around all sides
	material.uv1_world_triplanar = true
	material.uv1_scale = Vector3.ONE / 12.0       # one picture covers 12 m
	return material