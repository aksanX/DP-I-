extends "res://scripts/bot_car.gd"
# Procheta's computer cars (bot_car.gd), racing through the city.
# Their racing brain stays hers: the same styles (CALM, BLOCKER, WILD), the same plans to stay
# close to the player, overtaking, lane changes and short bursts of speed. What changes:
#   - they follow the race route through the streets, and brake before each corner
#   - "in front" and "lane" are measured along the route instead of along -Z and x

const City = preload("res://scripts/city/city_layout.gd")
const CORNER_SPEED := 19.0      # metres per second through a corner
const CORNER_BRAKING := 13.0    # how hard they brake for a corner
const STEER_SPEED := 2.4        # radians per second

var track: GDScript = City   # the street race (street_bot.gd) uses another road here
var progress := 0.0   # metres along the route
var my_side := 0.0    # metres right (+) or left (-) of the middle of the route


func _physics_process(delta: float) -> void:
	wait -= delta
	time += delta
	progress = track.route_progress(global_position, progress)
	my_side = side_of(self)
	var wanted := choose_speed() if can_drive else 0.0

	change_plan(delta)
	if can_drive and style == Style.BLOCKER:
		block_player(delta)
	if can_drive and style == Style.WILD:
		be_wild(delta)

	var car_ahead := closest_car_in_lane(lane, LOOK_AHEAD)
	if car_ahead and can_drive:
		if wait <= 0.0:
			change_lane()
		var gap := progress_of(car_ahead) - progress
		if gap < LOOK_AHEAD * 0.6:
			wanted = minf(wanted, car_ahead.speed + (gap - SAFE_DISTANCE) * 1.2)

	wanted = clampf(wanted, 0.0, corner_limit())
	speed = move_toward(speed, wanted, (Tools.engine_push(speed, top_speed) + burst_time * 2.0 if wanted > speed else BRAKE_POWER) * delta)
	drive(delta)


# As in bot_car.gd, but "in front" is measured along the route. After the finish it stops.
func choose_speed() -> float:
	var left: float = track.route_length() - progress
	if left < 0.0:
		return 0.0
	var honest := top_speed + sin(time * 0.55 + mood) * 1.5 + (3.0 if burst_time > 0.0 else 0.0)
	if player == null or left < FINAL_PART:
		return honest
	var in_front := progress - progress_of(player)   # + means this bot is in front of the player
	var wanted: float = player.speed + (plan - in_front) * 0.4
	return clampf(wanted, top_speed * 0.84, top_speed + CATCH_UP)


# Slow enough to make the next corner: the closer it is, the slower
func corner_limit() -> float:
	var distance: float = track.distance_to_next_corner(progress)
	return sqrt(CORNER_SPEED * CORNER_SPEED + 2.0 * CORNER_BRAKING * maxf(distance - track.ROUTE_CURVE, 0.0))


# Follows a point a little further along the route, in its own lane (pure pursuit)
func drive(delta: float) -> void:
	# After the start all cars are side by side, so first wait until the lane is free
	if not in_lane and can_drive and speed > 8.0 and no_car_beside():
		in_lane = true
	var offset: float = Tools.LANES[lane] if in_lane else hold_x
	var target: Vector3 = track.route_point(progress + 7.0 + absf(speed) * 0.35, offset)
	var to_target := target - global_position
	var grip := clampf(speed / 6.0, 0.0, 1.0)   # a parked car cannot turn
	rotation.y = rotate_toward(rotation.y, atan2(-to_target.x, -to_target.z), STEER_SPEED * grip * delta)

	push = move_toward(push, 0.0, 8.0 * delta)
	var forward := -global_transform.basis.z
	var flat := forward * speed + global_transform.basis.x * push
	velocity.x = flat.x
	velocity.z = flat.z
	velocity.y = 0.0 if is_on_floor() else velocity.y - GRAVITY * delta
	move_and_slide()

	for i in get_slide_collision_count():
		var other := get_slide_collision(i).get_collider()
		if other is CharacterBody3D and (other.global_position - global_position).dot(forward) > 2.0:
			speed = minf(speed, maxf(other.speed - 2.0, 0.0))   # bumped into the car in front


# ---------- Measured along the route ----------

func progress_of(car: Node3D) -> float:
	if "progress" in car:
		return car.progress
	return track.route_length() - track.remaining(car.global_position)


func side_of(car: Node3D) -> float:
	var s := progress_of(car)
	return (car.global_position - track.route_point(s)).dot(track.route_right(s))


# The same as bot_car.gd, along the route
func block_player(delta: float) -> void:
	next_block -= delta
	if player == null or next_block > 0.0:
		return
	var behind := progress - progress_of(player)   # + means the player is behind us
	if behind < 6.0 or behind > 26.0:
		return
	var player_side := side_of(player)
	var player_lane := 0
	for i in 3:
		if absf(player_side - Tools.LANES[i]) < absf(player_side - Tools.LANES[player_lane]):
			player_lane = i
	var step := lane + signi(player_lane - lane)
	if step != lane and lane_is_free(step, 5.0):
		lane = step
		in_lane = true
		next_block = randf_range(4.0, 7.0)


func no_car_beside() -> bool:
	for car in other_cars():
		if absf(progress_of(car) - progress) < 5.5 and absf(side_of(car) - Tools.LANES[lane]) < 2.8:
			return false
	return true


func lane_is_free(other_lane: int, space_behind := 9.0) -> bool:
	for car in other_cars():
		var forward := progress_of(car) - progress   # + means the car is in front of us
		if absf(side_of(car) - Tools.LANES[other_lane]) < 2.3 and forward > -space_behind and forward < 24.0:
			return false
	return true


func closest_car_in_lane(which: int, distance: float) -> Node3D:
	var closest: Node3D = null
	for car in other_cars():
		var forward := progress_of(car) - progress
		var car_side := side_of(car)
		var same_path := absf(car_side - my_side) < 1.9 or absf(car_side - Tools.LANES[which]) < 1.9
		if same_path and forward > 1.0 and forward < distance:
			closest = car
			distance = forward
	return closest
