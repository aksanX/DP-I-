extends Node3D
# Builds the city out of Procheta's pieces.
#   Each street:   road, her guard rails, street lamps and grass (scenery.gd) and her mist (horror.gd)
#   Each block:    her apartment buildings (city_buildings.gd uses her buildings.gd)
#   Each crossing: her asphalt without lines
#   Closed streets and the edge of the city: concrete barricades with blinking lamps

const Tools = preload("res://scripts/build_tools.gd")
const City = preload("res://scripts/city/city_layout.gd")
const SCENERY = preload("res://scripts/scenery.gd")
const HORROR = preload("res://scripts/horror.gd")
const BUILDINGS = preload("res://scripts/city/city_buildings.gd")
const FAR_VIEW = preload("res://scripts/city/city_far_view.gd")
const Rails = preload("res://scripts/city/city_rails.gd")
const ROAD_SHADER = preload("res://assets/city_road.gdshader")

# How far away things are still drawn. The fog hides them before that.
const SCENERY_RANGE := 240.0
const MIST_RANGE := 200.0
const BUILDING_RANGE := 480.0

var barrier_lamps: Array[Node3D] = []
var time := 0.0
var concrete: StandardMaterial3D
var stripes: StandardMaterial3D
var lamp_glass: StandardMaterial3D
var steel: StandardMaterial3D
var post: Mesh
var reflector: Mesh
var dirt: StandardMaterial3D    # the dusty ground
var paint: StandardMaterial3D   # the white line along the curves


func _ready() -> void:
	make_barrier_materials()
	steel = SCENERY.rail_steel()
	post = SCENERY.rail_post(steel)
	reflector = SCENERY.rail_reflector()
	paint = Tools.make_material(Color(0.4, 0.39, 0.36))
	var street_road := make_road_material(true)
	var crossing_road := make_road_material(false)
	add_ground()

	var number := 0
	for street in City.streets():
		add_street(street[0], street[1], number, street_road)
		number += 1

	for row in City.SIZE:
		for column in City.SIZE:
			add_crossing(Vector2i(column, row), crossing_road)

	for row in City.SIZE - 1:
		for column in City.SIZE - 1:
			add_block(Vector2i(column, row), row * City.SIZE + column)

	var far := Node3D.new()
	far.set_script(FAR_VIEW)
	add_child(far)


func _process(delta: float) -> void:
	# The barricade lamps blink, half of them at a time
	time += delta
	var on := fmod(time, 1.0) < 0.5
	for i in barrier_lamps.size():
		barrier_lamps[i].visible = on == (i % 2 == 0)


# ---------- Ground and roads ----------

func add_ground() -> void:
	var size := City.STEP * (City.SIZE - 1) + 3000.0
	var middle := City.middle()
	var ground := StaticBody3D.new()
	ground.position = Vector3(middle.x, -0.5, middle.z)
	add_child(ground)
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(size, 1.0, size)
	ground.add_child(shape)

	# The same dusty ground as the highway (track.tscn)
	dirt = StandardMaterial3D.new()
	dirt.albedo_color = Color(0.5, 0.42, 0.32)
	dirt.albedo_texture = preload("res://assets/textures/asphalt_color.jpg")
	dirt.normal_enabled = true
	dirt.normal_scale = 2.0
	dirt.normal_texture = preload("res://assets/textures/asphalt_normal.jpg")
	dirt.uv1_scale = Vector3(0.37, 0.37, 0.37)
	dirt.uv1_triplanar = true
	dirt.uv1_world_triplanar = true
	var mesh := MeshInstance3D.new()
	mesh.mesh = BoxMesh.new()
	mesh.mesh.size = Vector3(size, 1.0, size)
	mesh.mesh.material = dirt
	ground.add_child(mesh)


func make_road_material(markings: bool) -> ShaderMaterial:
	var patches := NoiseTexture2D.new()
	patches.seamless = true
	patches.noise = FastNoiseLite.new()
	patches.noise.frequency = 0.012
	patches.noise.fractal_octaves = 5
	var material := ShaderMaterial.new()
	material.shader = ROAD_SHADER
	material.set_shader_parameter("asphalt_color", preload("res://assets/textures/asphalt_color.jpg"))
	material.set_shader_parameter("asphalt_normal", preload("res://assets/textures/asphalt_normal.jpg"))
	material.set_shader_parameter("asphalt_rough", preload("res://assets/textures/asphalt_rough.jpg"))
	material.set_shader_parameter("patches", patches)
	material.set_shader_parameter("wetness", 0.7)
	material.set_shader_parameter("markings", markings)
	return material


# One street between two crossings. Its own x goes across the street and z along it,
# exactly like one of Procheta's road pieces, so her scripts work on it as they are.
func add_street(a: Vector2i, b: Vector2i, number: int, material: Material) -> void:
	var start := City.crossing(a)
	var end := City.crossing(b)
	var street := Node3D.new()
	street.name = "Street%d" % number
	street.set_meta("number", number)   # her scripts use this, so each street looks a bit different
	street.transform = Transform3D(Basis.looking_at(end - start, Vector3.UP), (start + end) / 2.0)
	add_child(street)

	var road := MeshInstance3D.new()
	road.mesh = PlaneMesh.new()
	road.mesh.size = Vector2(City.ROAD, City.BLOCK)
	road.mesh.material = material
	road.position.y = 0.02
	street.add_child(road)

	# Rails on both sides keep the cars on the street. Where a corner is round, the rail stops
	# earlier, and add_crossing() continues it in a curve.
	var direction := b - a
	var half := City.BLOCK / 2.0
	var right_cell := Vector2i(direction.y, -direction.x)   # the grid direction on the right of this street
	var cut := Vector4(
		round_corner(b, direction, -right_cell), round_corner(b, direction, right_cell),
		round_corner(a, -direction, -right_cell), round_corner(a, -direction, right_cell))
	road.set_instance_shader_parameter("no_edge", cut)
	var rails := Node3D.new()
	street.add_child(rails)
	var left := Vector3(-Tools.HALF_WIDTH, 0.0, 0.0)
	var right := Vector3(Tools.HALF_WIDTH, 0.0, 0.0)
	# From the start (+z) to the end (-z) of the street
	Rails.add_rail(rails, [left + Vector3.BACK * (half - cut.z), left + Vector3.FORWARD * (half - cut.x)], -1.0, steel, reflector, post)
	Rails.add_rail(rails, [right + Vector3.BACK * (half - cut.w), right + Vector3.FORWARD * (half - cut.y)], 1.0, steel, reflector, post)
	limit_range(rails, SCENERY_RANGE)

	var scenery := Node3D.new()
	scenery.set_script(SCENERY)
	scenery.with_rails = false
	scenery.no_grass = func(side: float, x: float, z: float) -> bool:
		# Is this spot on the wide asphalt of a round corner?
		var gap := (cut.y if side > 0.0 else cut.x) if z < 0.0 else (cut.w if side > 0.0 else cut.z)
		var into := gap - (half - absf(z))   # metres past the point where the curve starts
		if into <= 0.0:
			return false
		return x < City.CORNER_START - sqrt(maxf(City.CORNER * City.CORNER - into * into, 0.0)) + 0.7
	street.add_child(scenery)
	limit_range(scenery, SCENERY_RANGE)

	var mist := Node3D.new()
	mist.set_script(HORROR)
	street.add_child(mist)
	limit_range(mist, MIST_RANGE)

	if City.is_closed(a, b):
		# The barricades stand just behind the round corners
		var along := (end - start).normalized()
		add_barrier(start + along * (City.CORNER_START + 2.0), along)
		add_barrier(end - along * (City.CORNER_START + 2.0), -along)


# How many metres before the crossing the rail has to stop, because the corner on that side is round.
# out is the direction of the street towards the crossing, side is the side of the street.
func round_corner(cell: Vector2i, out: Vector2i, side: Vector2i) -> float:
	var around_corner := City.inside(cell + side)                                 # a street goes off on that side
	var city_edge := not City.inside(cell + side) and not City.inside(cell + out)   # outside of a bend
	return City.CORNER_START - City.ROAD / 2.0 if around_corner or city_edge else 0.0


func add_crossing(cell: Vector2i, material: Material) -> void:
	var road := MeshInstance3D.new()
	road.mesh = PlaneMesh.new()
	road.mesh.size = Vector2(City.ROAD, City.ROAD)
	road.mesh.material = material
	road.position = City.crossing(cell) + Vector3(0.0, 0.02, 0.0)
	add_child(road)

	var corners := Node3D.new()
	corners.position = City.crossing(cell)
	add_child(corners)
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			# In the grid, row numbers grow towards -Z
			var x_open := City.inside(cell + Vector2i(int(x), 0))
			var z_open := City.inside(cell + Vector2i(0, -int(z)))
			if x_open and z_open:
				add_round_corner(corners, x, z, material)
			elif not x_open and not z_open:
				add_outer_bend(corners, -x, -z)

	# At the edge of the city, where a street ends in front of the edge road, the rail goes
	# straight on, and a barricade with lamps stands behind it
	for side in City.SIDES:
		var across := Vector2i(side.y, side.x)
		if not City.inside(cell + side) and City.inside(cell + across) and City.inside(cell - across):
			var direction := Vector3(side.x, 0.0, -side.y)
			var along := direction.cross(Vector3.UP) * City.ROAD / 2.0
			Rails.add_rail(corners, [direction * Tools.HALF_WIDTH - along, direction * Tools.HALF_WIDTH + along], -1.0, steel, reflector, post)
			Rails.add_line(corners, [direction * (Tools.HALF_WIDTH - 0.7) - along, direction * (Tools.HALF_WIDTH - 0.7) + along], paint)
			add_barrier(City.crossing(cell) + direction * (City.ROAD / 2.0 + 1.4), direction)
	limit_range(corners, SCENERY_RANGE)


# A soft corner between two streets: the rail goes around in a quarter circle, and the
# road gets wider there. x and z (+1 or -1) say which of the four corners it is.
func add_round_corner(parent: Node3D, x: float, z: float, material: Material) -> void:
	var middle := Vector3(x, 0.0, z) * City.CORNER_START
	# From the street along z to the street along x
	var from := atan2(0.0, -x)
	var to := from + angle_difference(from, atan2(-z, 0.0))
	var rail := Rails.curve(middle, City.CORNER, from, to)
	Rails.add_rail(parent, rail, curve_side(rail, middle), steel, reflector, post)
	Rails.add_line(parent, Rails.curve(middle, City.CORNER + 0.7, from, to), paint)

	# Asphalt between the crossing and the curve. It lies a tiny bit under the streets.
	add_fan(parent, Vector3(x, 0.0, z) * City.ROAD / 2.0, Rails.curve(middle, City.CORNER - 0.3, from, to), material, 0.015)


# A flat piece of ground between one point and a curve
func add_fan(parent: Node3D, tip: Vector3, edge: PackedVector3Array, material: Material, height: float) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_normal(Vector3.UP)
	tool.set_tangent(Plane(1.0, 0.0, 0.0, 1.0))
	for i in edge.size() - 1:
		var a := edge[i]
		var b := edge[i + 1]
		if (a - tip).cross(b - tip).y > 0.0:   # every triangle has to face up
			var swap := a
			a = b
			b = swap
		for corner: Vector3 in [tip, a, b]:
			tool.add_vertex(corner)
	tool.set_material(material)
	var piece := MeshInstance3D.new()
	piece.mesh = tool.commit()
	piece.position.y = height
	parent.add_child(piece)


# The outside of a bend at a corner of the city: one wide curve from street to street.
# x and z point to the two streets.
func add_outer_bend(parent: Node3D, x: float, z: float) -> void:
	var middle := Vector3(x, 0.0, z) * City.CORNER_START
	var from := atan2(0.0, -x)
	var to := from + angle_difference(from, atan2(-z, 0.0))
	var size := City.CORNER + Tools.HALF_WIDTH * 2.0
	var rail := Rails.curve(middle, size, from, to, 20)
	Rails.add_rail(parent, rail, -curve_side(rail, middle), steel, reflector, post)
	Rails.add_line(parent, Rails.curve(middle, size - 0.7, from, to, 20), paint)
	# Dusty ground covers the old square corner of the road behind the rail
	add_fan(parent, Vector3(x, 0.0, z) * -(Tools.HALF_WIDTH + 1.0), Rails.curve(middle, size + 0.3, from, to, 20), dirt, 0.04)


# +1 or -1 for add_rail(), for a rail with the road on the outside of the circle
func curve_side(points: PackedVector3Array, middle: Vector3) -> float:
	var away := (points[1] - points[0]).cross(Vector3.UP)
	return signf(away.dot(middle - points[0]))


func add_block(cell: Vector2i, number: int) -> void:
	var block := Node3D.new()
	block.name = "Block%d" % number
	block.set_meta("number", number)
	block.set_script(BUILDINGS)
	block.position = City.crossing(cell) + Vector3(City.STEP / 2.0, 0.0, -City.STEP / 2.0)
	add_child(block)
	limit_range(block, BUILDING_RANGE)


# Things further away than this are not drawn at all
func limit_range(node: Node, distance: float) -> void:
	for thing: GeometryInstance3D in node.find_children("*", "GeometryInstance3D", true, false):
		thing.visibility_range_end = distance
		thing.visibility_range_end_margin = 20.0


# ---------- Barricades ----------

func make_barrier_materials() -> void:
	concrete = Tools.make_concrete(Color(0.62, 0.6, 0.56), 2.0)

	# Red and white warning stripes, drawn like Procheta's checkered finish board
	var picture := Image.create(16, 1, false, Image.FORMAT_RGB8)
	for x in 16:
		picture.set_pixel(x, 0, Color(0.75, 0.05, 0.03) if x % 2 == 0 else Color(0.85, 0.85, 0.82))
	stripes = Tools.make_material(Color.WHITE)
	stripes.albedo_texture = ImageTexture.create_from_image(picture)
	stripes.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	stripes.emission_enabled = true
	stripes.emission_texture = stripes.albedo_texture
	stripes.emission_energy_multiplier = 0.25

	lamp_glass = Tools.make_material(Color(1.0, 0.55, 0.1))
	lamp_glass.emission_enabled = true
	lamp_glass.emission = Color(1.0, 0.5, 0.05)
	lamp_glass.emission_energy_multiplier = 4.0


# A row of concrete road blocks across the whole street, with a striped board and two lamps.
# direction points from the open road towards the barricade.
func add_barrier(place: Vector3, direction: Vector3) -> void:
	var barrier := Node3D.new()
	barrier.transform = Transform3D(Basis.looking_at(direction, Vector3.UP), place)
	add_child(barrier)

	var width := City.ROAD
	for i in 6:
		var x := (i - 2.5) * width / 6.0
		var block := Tools.add_box(barrier, Vector3(width / 6.0 - 0.1, 0.85, 0.6), Vector3(x, 0.425, 0.0), concrete)
		block.rotation.y = randf_range(-0.06, 0.06)   # not in a perfect line, pushed there in a hurry

	var board := MeshInstance3D.new()
	board.mesh = BoxMesh.new()
	board.mesh.size = Vector3(width - 1.0, 0.35, 0.06)
	board.mesh.material = stripes
	board.position = Vector3(0.0, 1.35, 0.1)
	barrier.add_child(board)
	for x in [-width / 2.0 + 0.9, width / 2.0 - 0.9]:
		Tools.add_box(barrier, Vector3(0.08, 0.6, 0.08), Vector3(x, 1.05, 0.1), concrete)

		var lamp := Node3D.new()
		lamp.position = Vector3(x, 1.7, 0.1)
		barrier.add_child(lamp)
		Tools.add_box(lamp, Vector3(0.22, 0.22, 0.12), Vector3.ZERO, lamp_glass)
		var light := OmniLight3D.new()
		light.light_color = Color(1.0, 0.5, 0.1)
		light.light_energy = 1.5
		light.omni_range = 6.0
		light.distance_fade_enabled = true
		light.distance_fade_begin = 90.0
		lamp.add_child(light)
		barrier_lamps.append(lamp)

	var body := StaticBody3D.new()
	barrier.add_child(body)
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(width + 1.0, 3.0, 1.0)
	shape.position.y = 1.5
	body.add_child(shape)
