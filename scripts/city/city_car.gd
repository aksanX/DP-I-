extends "res://scripts/car.gd"
# Procheta's car (car.gd), ready for city streets. Speed, brakes, nitro, slipstream and crashes
# all stay hers. Three things change, because the highway only ever goes one way:
#   turn()               sharper steering for 90 degree corners, and no "wrong way" limit
#   watch_other_cars()   "in front" means in front of the car's nose, not further along -Z
#   hit_car()            the same

const CITY_TURN_SPEED := 1.9     # radians per second at low speed (the highway uses 1.0)
const CITY_FAST_TURN := 0.55     # steering left at top speed, so it stays stable
const LINE_UP_SPEED := 0.35      # how fast the car lines up with the street when you let go
const LINE_UP_ANGLE := 20.0      # only when it is this close to the street direction, in degrees


func turn(delta: float) -> void:
	# As in car.gd: a parked car cannot turn, and steering flips when reversing
	var turn_amount := clampf(speed / 5.0, -1.0, 1.0)
	var steer: float = InputManager.steer if can_drive else 0.0
	var calm := lerpf(1.0, CITY_FAST_TURN, clampf(speed / MAX_SPEED, 0.0, 1.0))
	rotate_y(steer * CITY_TURN_SPEED * calm * turn_amount * delta)

	# Let go of the steering on a street, and the car lines up with it, like on the highway
	if steer == 0.0:
		var street := snappedf(rotation.y, PI / 2.0)
		if absf(angle_difference(rotation.y, street)) < deg_to_rad(LINE_UP_ANGLE):
			rotation.y = rotate_toward(rotation.y, street, LINE_UP_SPEED * absf(turn_amount) * delta)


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
