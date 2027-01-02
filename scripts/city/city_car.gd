extends "res://scripts/car.gd"
# Procheta's car (car.gd), ready for city streets. Speed, brakes, nitro, slipstream and crashes
# all stay hers. Three things change, because the highway only ever goes one way:
#   can_turn_freely()    at a crossing the car can turn 90 degrees. On a street it steers as on the highway.
#   watch_other_cars()   "in front" means in front of the car's nose, not further along -Z
#   hit_car()            the same

const City = preload("res://scripts/city/city_layout.gd")
const CITY_TURN_SPEED := 1.9     # radians per second in a corner at low speed
const CITY_FAST_TURN := 0.55     # steering left at top speed, so it stays stable
const CORNER_MAX_SPEED := 38.0   # faster than this (137 km/h) the car cannot take a corner
const U_TURN_TIME := 1.2         # hold the steering this long at low speed to turn around

var hold_time := 0.0


func turn(delta: float) -> void:
	hold_time = hold_time + delta if absf(steering) > 0.9 and absf(speed) < 9.0 else 0.0
	super(delta)


# On a street the car steers softly, as on the highway. Only at a crossing it can turn 90 degrees.
func can_turn_freely() -> bool:
	if hold_time > U_TURN_TIME:
		return true   # turning around after a wrong turn
	var before := clampf(speed * 0.3, 4.0, 11.0)   # start to turn a little before the crossing
	return speed < CORNER_MAX_SPEED and distance_to_crossing() < City.ROAD / 2.0 + before


func corner_turn_speed() -> float:
	return CITY_TURN_SPEED * lerpf(1.0, CITY_FAST_TURN, clampf(speed / MAX_SPEED, 0.0, 1.0))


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
	last_touch += delta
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
		if was_in_front.get(bot, false) and ahead < -1.0:
			if side < CLOSE_PASS and last_touch > 1.0 and can_drive and speed > 20.0:
				nitro = minf(nitro + 0.3, 1.0)
				message.emit("CLOSE PASS  + NITRO")
		if ahead > 1.0:
			was_in_front[bot] = true
		elif ahead < -1.0:
			was_in_front[bot] = false
	slipstream = move_toward(slipstream, 1.0 if behind_someone else 0.0, delta * 1.5)


# The same as car.gd, measured along the car's nose instead of along -Z
func hit_car(delta: float) -> bool:
	var forward := -global_transform.basis.z
	var right := global_transform.basis.x
	for i in get_slide_collision_count():
		var other := get_slide_collision(i).get_collider()
		if not (other is Node and other.is_in_group("bot_car")):
			continue
		last_touch = 0.0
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
