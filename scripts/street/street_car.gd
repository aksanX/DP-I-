extends "res://scripts/city/city_car.gd"
# The player's car on the street with the wide bends. The car follows the bend by itself, at any
# speed, and you steer to change lanes, exactly as on the straight highway. So nothing is ever sharp,
# and it also works with the ESP32 before the tilt sensor is ready.

const Street = preload("res://scripts/street/street_layout.gd")

const EDGE_START := 3.4   # metres from the middle of the road: from here the steering towards the rail gets weaker
const EDGE_END := 5.1     # and here it stops, so the car glides along the rail instead of hitting it

var progress := 0.0     # metres along the road
var road_was := 0.0     # the direction of the road one moment ago


func _ready() -> void:
	super()
	progress = Street.route_progress(global_position)
	road_was = Street.route_angle(progress)


func turn(delta: float) -> void:
	progress = Street.route_progress(global_position)
	# Turn exactly as much as the road turns. Half a step ahead, so the car does not drift outward.
	var road_now := Street.route_angle(progress + speed * delta / 2.0)
	heading += road_now - road_was
	road_was = road_now
	super(delta)


# Steers softer towards a rail that is close. Steering away from it always works.
func line_up(angle: float, grip: float, delta: float) -> void:
	var turned := angle_difference(road_was, angle)   # + = to the left
	var side := (global_position - Street.route_point(progress)).dot(Street.route_right(progress))
	if absf(turned) < PI / 2.0 and turned * side < 0.0:
		angle = road_was + turned * clampf(inverse_lerp(EDGE_END, EDGE_START, absf(side)), 0.0, 1.0)
	super(angle, grip, delta)


# No crossings here, so there are no corners to take
func take_corner(_wanted: float, _delta: float) -> bool:
	return false


# The direction of the road, the way the car is facing
func road_angle() -> float:
	return road_was if absf(angle_difference(heading, road_was)) <= PI / 2.0 else road_was + PI
