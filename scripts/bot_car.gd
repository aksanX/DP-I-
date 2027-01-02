extends CharacterBody3D
# A computer car. It stays in a lane, looks ahead, and changes lanes to overtake.
# Each bot has its own style:
#   CALM     drives fast and steady
#   BLOCKER  moves in front of you when you come close from behind
#   WILD     changes lanes a lot and sometimes speeds up for a moment

const Tools = preload("res://scripts/build_tools.gd")

enum Style { CALM, BLOCKER, WILD }

const BRAKE_POWER := 22.0
const SIDE_SPEED := 4.5        # how fast it moves into another lane
const LOOK_AHEAD := 30.0       # starts to overtake at this distance
const SAFE_DISTANCE := 7.0     # brakes if a car in front is closer than this
const GRAVITY := 20.0
const CATCH_UP := 4.0          # the most extra speed a bot can use, the same as your slipstream
const FINAL_PART := 550.0      # metres before the finish where the bots stop planning

@export var racer_name := "Bot"
@export var paint_color := Color(0.05, 0.05, 0.06)
@export var style := Style.CALM
@export var top_speed := 55.0                    # metres per second
@export_range(0, 2) var lane := 1                # 0 = left, 1 = middle, 2 = right

var speed := 0.0
var can_drive := false    # race.gd turns this on at GO
var player: Node3D        # race.gd fills this in
var wait := 0.0           # seconds until it may change lanes again
var push := 0.0           # sideways push after a bump
var time := 0.0
var burst_time := 0.0     # WILD: seconds left of its burst of speed
var next_burst := 8.0
var next_block := 4.0
var plan := 10.0          # how far in front of the player it wants to be (- = behind)
var next_plan := 0.0
var finish_z := -INF      # race.gd fills this in
var hold_x := 0.0         # drives straight here until its lane is free
var in_lane := false
var mood := 0.0           # makes each bot speed up and slow down at different moments


func _ready() -> void:
	add_to_group("bot_car")
	Tools.paint_car($Model, paint_color, 1)
	wait = randf_range(1.5, 3.0)
	hold_x = position.x
	mood = randf_range(0.0, TAU)


func _physics_process(delta: float) -> void:
	wait -= delta
	time += delta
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
		# Still behind it? Then slow down, more when it is closer.
		var gap := position.z - car_ahead.position.z
		if gap < LOOK_AHEAD * 0.6:
			wanted = minf(wanted, car_ahead.speed + (gap - SAFE_DISTANCE) * 1.2)

	wanted = maxf(wanted, 0.0)
	speed = move_toward(speed, wanted, (Tools.engine_push(speed, top_speed) + burst_time * 2.0 if wanted > speed else BRAKE_POWER) * delta)
	drive(delta)


# During the race each bot has a plan, for example "be 20 m in front of the player".
# The plan changes every few seconds, so the places keep changing.
# In the last part of the race there is no plan: everyone just drives as fast as they can.
func choose_speed() -> float:
	var honest := top_speed + sin(time * 0.55 + mood) * 1.5 + (3.0 if burst_time > 0.0 else 0.0)
	if player == null or position.z < finish_z + FINAL_PART:
		return honest
	var in_front := player.position.z - position.z   # + means this bot is in front of the player
	var wanted: float = player.speed + (plan - in_front) * 0.4
	return clampf(wanted, top_speed * 0.84, top_speed + CATCH_UP)


func change_plan(delta: float) -> void:
	next_plan -= delta
	if next_plan > 0.0:
		return
	next_plan = randf_range(5.0, 9.0)
	match style:
		Style.CALM: plan = randf_range(-12.0, 30.0)
		Style.BLOCKER: plan = randf_range(4.0, 26.0)
		Style.WILD: plan = randf_range(-25.0, 38.0)


# Moves into your lane when you are close behind. Waits a while, so you can still get past.
func block_player(delta: float) -> void:
	next_block -= delta
	if player == null or next_block > 0.0:
		return
	var behind := position.z - player.position.z   # - means the player is behind us
	if behind > -6.0 or behind < -26.0:
		return
	var player_lane := 0
	for i in 3:
		if absf(player.position.x - Tools.LANES[i]) < absf(player.position.x - Tools.LANES[player_lane]):
			player_lane = i
	var step := lane + signi(player_lane - lane)
	if step != lane and lane_is_free(step, 5.0):
		lane = step
		in_lane = true
		next_block = randf_range(4.0, 7.0)


func be_wild(delta: float) -> void:
	burst_time = maxf(burst_time - delta, 0.0)
	next_burst -= delta
	if next_burst <= 0.0:
		burst_time = 2.2
		next_burst = randf_range(11.0, 16.0)
	if wait <= -2.0 and randf() < delta * 0.4:   # changes lane just for fun
		change_lane()


func drive(delta: float) -> void:
	# After the start all cars are side by side, so first wait until the lane is free
	if not in_lane and can_drive and speed > 8.0 and no_car_beside():
		in_lane = true
	var target: float = Tools.LANES[lane] if in_lane else hold_x

	# Move smoothly to the target. A parked car cannot move sideways.
	var side := clampf((target - position.x) * 1.6, -SIDE_SPEED, SIDE_SPEED) * clampf(speed / 10.0, 0.0, 1.0)
	push = move_toward(push, 0.0, 8.0 * delta)
	velocity.x = move_toward(velocity.x, side + push, 9.0 * delta)
	velocity.z = -speed
	velocity.y = 0.0 if is_on_floor() else velocity.y - GRAVITY * delta

	# Turn the nose a little in the direction it moves
	rotation.y = lerp_angle(rotation.y, atan2(-velocity.x, maxf(speed, 6.0)), 6.0 * delta)
	move_and_slide()

	for i in get_slide_collision_count():
		var other := get_slide_collision(i).get_collider()
		if other is CharacterBody3D and other.position.z < position.z - 2.0:
			speed = minf(speed, maxf(other.speed - 2.0, 0.0))   # bumped into the car in front


# Called when the player rubs against this car
func push_sideways(direction: float) -> void:
	push = direction * 2.5


func change_lane() -> void:
	var choices: Array[int] = []
	for other_lane in [lane - 1, lane + 1]:
		if other_lane >= 0 and other_lane <= 2 and lane_is_free(other_lane):
			choices.append(other_lane)
	if choices.is_empty():
		return
	lane = choices.pick_random()
	in_lane = true
	wait = randf_range(1.5, 3.5)


func no_car_beside() -> bool:
	for car in other_cars():
		if absf(car.position.z - position.z) < 5.5 and absf(car.position.x - Tools.LANES[lane]) < 2.8:
			return false
	return true


func lane_is_free(other_lane: int, space_behind := 9.0) -> bool:
	for car in other_cars():
		var forward: float = position.z - car.position.z   # + means the car is in front of us
		if absf(car.position.x - Tools.LANES[other_lane]) < 2.3 and forward > -space_behind and forward < 24.0:
			return false
	return true


func closest_car_in_lane(which: int, distance: float) -> Node3D:
	var closest: Node3D = null
	for car in other_cars():
		var forward: float = position.z - car.position.z
		var same_path := absf(car.position.x - position.x) < 1.9 or absf(car.position.x - Tools.LANES[which]) < 1.9
		if same_path and forward > 1.0 and forward < distance:
			closest = car
			distance = forward
	return closest


func other_cars() -> Array[Node]:
	var cars := get_tree().get_nodes_in_group("bot_car") + get_tree().get_nodes_in_group("player_car")
	cars.erase(self)
	return cars
