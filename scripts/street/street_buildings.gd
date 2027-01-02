extends "res://scripts/buildings.gd"
# The apartment blocks of the highway (buildings.gd), on both sides of the bent street

const Street = preload("res://scripts/street/street_layout.gd")
const FREE_SPACE := 24.0   # a building never stands closer to the road than this

var middle := 0.0          # street_track.gd fills these in
var to_piece := Transform3D()


func _ready() -> void:
	super()
	for lamp: OmniLight3D in find_children("*", "OmniLight3D", true, false):
		lamp.distance_fade_enabled = true   # far lamps switch off, which saves work
		lamp.distance_fade_begin = 100.0
		lamp.distance_fade_length = 25.0


# buildings.gd calls this for each place beside a straight road, one side at a time.
# We put one there and one across the street, and turn them to the bent road.
func add_building(place: Transform3D) -> void:
	var s := middle - place.origin.z
	for side: float in [1.0, -1.0]:
		var spot := place
		if side < 0.0:   # half a turn around the middle of the road
			spot = Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO) * Transform3D(place.basis, Vector3(place.origin.x, 0.0, 0.0))
		spot.origin.z = 0.0
		var world := Street.route_frame(s + (0.0 if side > 0.0 else 38.0)) * spot
		var beside := Street.route_progress(world.origin)
		if world.origin.distance_to(Street.route_point(beside)) > FREE_SPACE:
			super.add_building(to_piece * world)
