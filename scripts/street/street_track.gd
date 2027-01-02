extends "res://scripts/city/city_track.gd"
# Builds the street with the wide bends. It uses the same parts as the city and the highway:
# the asphalt, guard rails, lamps, grass, mist, apartment buildings and barricades.
# The highway scripts build a straight piece of 200 m. Here every thing of it is moved onto the bent road.

const Street = preload("res://scripts/street/street_layout.gd")
const STREET_BUILDINGS = preload("res://scripts/street/street_buildings.gd")
const STREET_FAR_VIEW = preload("res://scripts/street/street_far_view.gd")
const PIECE := Tools.PIECE_LENGTH
const ROAD_STEP := 2.0    # the road is made of short strips of this length, so the bends look round
const RAIL_STEP := 4.0


func _ready() -> void:
	make_barrier_materials()
	steel = SCENERY.rail_steel()
	post = SCENERY.rail_post(steel)
	reflector = SCENERY.rail_reflector()
	var asphalt := make_road_material(true)
	asphalt.set_shader_parameter("follow_uv", true)
	add_ground()
	var ground := get_child(-1) as Node3D
	ground.position = Street.middle() + Vector3.DOWN * 0.5

	for number in ceili(Street.full_length() / PIECE):
		add_piece(number, asphalt)
	add_barrier(Street.route_point(1.0), -Street.route_direction(0.0))
	add_barrier(Street.route_point(Street.full_length() - 2.0), Street.route_direction(Street.full_length()))

	var far := Node3D.new()
	far.set_script(STREET_FAR_VIEW)
	add_child(far)


func add_piece(number: int, asphalt: Material) -> void:
	var from := number * PIECE
	var to := minf(from + PIECE, Street.full_length())
	var middle := from + PIECE / 2.0
	var piece := Node3D.new()
	piece.name = "Piece%d" % number
	piece.set_meta("number", number)
	piece.transform = Street.route_frame(middle)
	add_child(piece)
	var to_piece := piece.transform.affine_inverse()

	add_road(piece, from, to, asphalt)
	# The rails in parts of 50 m, so far parts do not have to be drawn
	var start := from
	while start < to - 1.0:
		var end := minf(start + 50.0, to)
		var rails := Node3D.new()
		piece.add_child(rails)
		for side: float in [-1.0, 1.0]:
			var line := PackedVector3Array()
			var s := start
			while s < end + 0.1:
				line.append(to_piece * Street.route_point(s, side * Tools.HALF_WIDTH))
				s += RAIL_STEP if end - s > RAIL_STEP * 1.5 or end - s < 0.1 else end - s
			Rails.add_rail(rails, line, side, steel, reflector, post)
		limit_range(rails, SCENERY_RANGE)
		start = end

	var scenery := Node3D.new()
	scenery.set_script(SCENERY)
	scenery.with_rails = false
	piece.add_child(scenery)
	bend(scenery, middle, to_piece)
	limit_range(scenery, SCENERY_RANGE)

	# Mist, in two parts that follow the bend
	for half: float in [-1.0, 1.0]:
		var mist := Node3D.new()
		mist.set_script(HORROR)
		mist.transform = to_piece * Street.route_frame(middle + half * PIECE / 4.0)
		piece.add_child(mist)
		var cloud: CPUParticles3D = mist.get_child(0)
		cloud.emission_box_extents.z = PIECE / 4.0
		cloud.amount = maxi(cloud.amount / 2, 1)
		limit_range(mist, MIST_RANGE)

	var buildings := Node3D.new()
	buildings.set_script(STREET_BUILDINGS)
	buildings.set_meta("number", number)
	buildings.middle = middle
	buildings.to_piece = to_piece
	piece.add_child(buildings)
	limit_range(buildings, BUILDING_RANGE)


# One smooth strip of asphalt. UV holds the place on the road: x = across, y = along. The shader
# draws the lane lines with it, so they follow the bends.
func add_road(piece: Node3D, from: float, to: float, asphalt: Material) -> void:
	var to_piece := piece.transform.affine_inverse()
	var wide := City.ROAD / 2.0
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_normal(Vector3.UP)
	tool.set_tangent(Plane(1.0, 0.0, 0.0, 1.0))
	var s := from
	while s < to - 0.01:
		var next := minf(s + ROAD_STEP, to)
		for corner: Vector2 in [Vector2(-wide, s), Vector2(-wide, next), Vector2(wide, next), Vector2(-wide, s), Vector2(wide, next), Vector2(wide, s)]:
			tool.set_uv(Vector2(corner.x, -corner.y))
			tool.add_vertex(to_piece * Street.route_point(corner.y, corner.x))
		s = next
	tool.set_material(asphalt)
	var road := MeshInstance3D.new()
	road.mesh = tool.commit()
	road.position.y = 0.02
	piece.add_child(road)


# Moves the lamps and the grass of a straight piece onto the bent road
func bend(scenery: Node3D, middle: float, to_piece: Transform3D) -> void:
	for thing: Node3D in scenery.get_children():
		if thing is MultiMeshInstance3D:
			var copies: MultiMesh = thing.multimesh
			for i in copies.instance_count:
				copies.set_instance_transform(i, to_piece * on_road(copies.get_instance_transform(i), middle))
		else:
			thing.transform = to_piece * on_road(thing.transform, middle)


# From a place beside a straight road to the same place beside the bent road
static func on_road(place: Transform3D, middle: float) -> Transform3D:
	var s := middle - place.origin.z
	place.origin.z = 0.0
	return Street.route_frame(s) * place
