extends "res://scripts/car.gd"
# Procheta's car (car.gd), ready for city streets. Speed, brakes, slipstream and crashes
# all stay hers. Three things change, because the highway only ever goes one way:
#   take_corner()        a smooth curve into the next street. On a street it steers as on the highway.
#   watch_other_cars()   "in front" means in front of the car's nose, not further along -Z
#   hit_car()            the same

const City = preload("res://scripts/city/city_layout.gd")
const CURVE := 26.0              # the size of the curve through a corner, in metres. Bigger = softer.
const SMALLEST_CURVE := 8.0      # when you press the key late
const BIGGEST_CURVE := 34.0
const EXIT_LANE := 1.0           # the curve ends a little past the middle of the new street
const SOFTNESS := 5.0            # how softly the curve starts and ends. Lower = softer.
const CORNER_GRIP := 17.0        # how fast the car may go through a curve
const CORNER_BRAKE := 24.0       # the car slows down this much by itself for a corner
const LOOK_AHEAD := 50.0         # hold the key this far before a crossing to get ready for the corner
const TOO_FAST := 40.0           # above this speed (144 km/h) the car goes straight on
const SLOW := 24.0               # below this speed you can turn anywhere, above it only where the GPS says
const U_TURN_TIME := 1.2         # hold the steering this long at low speed to turn around
const U_TURN_SPEED := 1.5        # radians per second

var cornering := false
var corner_side := 0.0    # 1 = left, -1 = right
var corner_end := 0.0     # the direction of the new street, as an angle
var curve := CURVE
var turning := 0.0        # how fast the car turns right now
var hold_time := 0.0
var exit_line := Vector3.ZERO   # the curve ends on this line in the new street
var street_forward := Vector3.FORWARD
var wait_release := 0.0         # the key that made the last corner. It does nothing until you let go.


# Hold A or D before a crossing, and the car follows a smooth curve into the new street.
# It also slows down by itself. Press the other way to cancel.
func take_corner(wanted: float, delta: float) -> bool:
	if cornering:
		follow_curve(wanted, delta)
		return true

	# Still holding the key after a corner? Then just drive straight.
	if wait_release != 0.0:
		if wanted * wait_release > 0.0:
			steering = 0.0
			line_up(road_angle(), 1.0, delta)
			return true
		wait_release = 0.0

	# Turning around after a wrong turn: hold the steering at low speed
	hold_time = hold_time + delta if absf(steering) > 0.9 and absf(speed) < 9.0 else 0.0
	if hold_time > U_TURN_TIME:
		heading += steering * U_TURN_SPEED * clampf(speed / 5.0, -1.0, 1.0) * delta
		return true

	if absf(steering) > 0.3 and speed > 4.0 and speed < TOO_FAST:
		return get_ready(signf(steering), delta)
	return false


# Is there a corner here? Then slow down, and start the curve at the right moment.
func get_ready(side: float, delta: float) -> bool:
	var street := road_angle()
	if absf(angle_difference(heading, street)) > deg_to_rad(35.0):
		return false
	var forward := Vector3(roundf(-sin(street)), 0.0, roundf(-cos(street)))
	var new_street := Vector3(roundf(-sin(street + side * PI / 2.0)), 0.0, roundf(-cos(street + side * PI / 2.0)))

	# The next crossing in front of us, and how far it is
	var cell := Vector2i(roundi(global_position.x / City.STEP), roundi(-global_position.z / City.STEP))
	var distance := (City.crossing(cell) - global_position).dot(forward)
	if distance < SMALLEST_CURVE - EXIT_LANE - 2.0 or distance > LOOK_AHEAD:
		return false
	if distance + EXIT_LANE < speed * 0.3:
		return false   # too late for this speed. Going straight on is better than hitting the rail.
	var next := cell + Vector2i(roundi(new_street.x), roundi(-new_street.z))
	if not City.inside(next) or City.is_closed(cell, next):
		return false
	if speed > SLOW and not gps_turns(new_street):
		return false   # at high speed this is probably just a lane change

	var good_speed := sqrt(CORNER_GRIP * CURVE)
	if speed > good_speed:
		speed = move_toward(speed, good_speed, CORNER_BRAKE * delta)
	line_up(street, 1.0, delta)   # stay straight until the curve starts
	# The curve starts softly, so it has to start a little earlier
	if distance <= CURVE - EXIT_LANE + speed / SOFTNESS:
		cornering = true
		corner_side = side
		corner_end = street + side * PI / 2.0
		street_forward = forward
		exit_line = City.crossing(cell) + forward * EXIT_LANE
		turning = 0.0
	return true


func follow_curve(wanted: float, delta: float) -> void:
	# The size of the curve that still ends in the right lane. It is worked out again all the
	# time, so every corner ends well, also when you started it early or late.
	var left := angle_difference(heading, corner_end) * corner_side
	if left > deg_to_rad(30.0):
		var to_exit := (exit_line - global_position).dot(street_forward)
		curve = clampf(to_exit / maxf(1.0 - cos(left), 0.1), SMALLEST_CURVE, BIGGEST_CURVE)

	var good_speed := sqrt(CORNER_GRIP * minf(curve, CURVE))
	if speed > good_speed:
		speed = move_toward(speed, good_speed, CORNER_BRAKE * delta)

	# Turn with the curve, and slow the turning down near the end, so it never snaps
	var turn_speed := minf(speed / curve, left * 3.5 + 0.05)
	turning = lerpf(turning, turn_speed, 1.0 - exp(-SOFTNESS * delta))
	heading += turning * corner_side * delta
	if left < deg_to_rad(3.0):
		cornering = false
		wait_release = corner_side
	elif wanted * corner_side < -0.5 or speed < 2.0:
		cornering = false   # you clearly steered the other way, or stopped (a shaking tilt does not count)


# Does the GPS want us to go into this street at the next corner?
func gps_turns(new_street: Vector3) -> bool:
	var path := City.gps_path(global_position)
	return path.size() > 2 and (path[2] - path[1]).normalized().dot(new_street) > 0.7


# The direction of the street we are on, the way the car is facing
func road_angle() -> float:
	if distance_to_crossing() < City.ROAD / 2.0:
		return snappedf(heading, PI / 2.0)
	var street := City.locate(global_position)
	var along_z: bool = street[0].x == street[1].x
	var angle := 0.0 if along_z else PI / 2.0
	return angle if absf(angle_difference(heading, angle)) <= PI / 2.0 else angle + PI


# Metres to the middle of the closest crossing
func distance_to_crossing() -> float:
	var x := absf(global_position.x - snappedf(global_position.x, City.STEP))
	var z := absf(global_position.z - snappedf(global_position.z, City.STEP))
	return maxf(x, z)


# The same as car.gd, measured along the car's nose instead of along -Z
func watch_other_cars(delta: float) -> void:
	rocket = maxf(rocket - delta, 0.0)
	var forward := -global_transform.basis.z
	var right := global_transform.basis.x
	var behind_someone := false
	for bot in get_tree().get_nodes_in_group("bot_car"):
		var offset: Vector3 = bot.global_position - global_position
		var ahead := offset.dot(forward)   # + means the bot is in front of us
		var side := absf(offset.dot(right))
		if ahead > 3.0 and ahead < SLIPSTREAM_LENGTH and side < 1.4 and speed > 20.0:
			behind_someone = true
	slipstream = move_toward(slipstream, 1.0 if behind_someone else 0.0, delta * 1.5)


# The same as car.gd, measured along the car's nose instead of along -Z
func hit_car(delta: float) -> bool:
	var forward := -global_transform.basis.z
	var right := global_transform.basis.x
	for i in get_slide_collision_count():
		var other := get_slide_collision(i).get_collider()
		if not (other is Node and other.is_in_group("bot_car")):
			continue
		var offset: Vector3 = global_position - other.global_position
		var side := offset.dot(right)
		if absf(side) > 1.3:
			# Side by side: both cars get pushed apart and lose a little speed
			speed = move_toward(speed, 0.0, SCRAPE_SLOWDOWN * delta)
			other.push_sideways(-signf(side))
		elif offset.dot(forward) < 0.0:
			# We hit the car in front: we drop below its speed, and it gets a small push
			speed = minf(speed, maxf(other.speed - 3.0, 0.0))
			other.speed += 1.0
		return true
	return false
