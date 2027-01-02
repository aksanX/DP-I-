extends CharacterBody3D

const Tools = preload("res://scripts/build_tools.gd")
const MAX_SPEED := 56.0          # top speed in metres per second: about 200 km/h
const MAX_REVERSE_SPEED := 6.0   # top speed going backward
const REVERSE_PUSH := 9.0        # how fast the car gains speed backward
const BRAKE_POWER := 25.0        # how fast the brake stops the car
const ROLL_SLOWDOWN := 4.0       # how fast it slows when no key is pressed
const DEVICE_SLOWDOWN := 15.0    # the same with the ESP32. It has no brake, so letting go slows the car more.
const SIDE_SPEED := 4.0          # how fast the car moves sideways when you steer (m/s). One lane is 4 m.
const MAX_ANGLE := 30.0          # the car never points further than this from the road, in degrees
const STEER_IN := 2.2            # how quickly the steering wheel turns. Lower = softer.
const STEER_OUT := 3.2           # how quickly it comes back when you let go
const SMOOTHNESS := 3.2          # how quickly the car follows the steering wheel. Lower = softer.
const GRAVITY := 20.0
const SLIPSTREAM_SPEED := 4.0    # extra top speed right behind another car
const SLIPSTREAM_LENGTH := 28.0  # how close you must be, in metres
const ROCKET_SECONDS := 2.0      # how long a perfect start pushes you
const CRASH_SLOWDOWN := 120.0    # how fast the car stops when it hits something head-on
const SCRAPE_SLOWDOWN := 10.0    # speed lost while rubbing a guard rail
const STRAIGHTEN_SPEED := 2.5    # how fast a rail turns the car back along the road

signal message(text: String)     # hud.gd shows this on the screen

@export var paint_color := Color(0.66, 0.01, 0.018)   # change it in the Inspector

var speed := 0.0                 # current speed: + is forward, - is backward
var heading := 0.0               # the direction the car travels, as an angle
var steering := 0.0              # the steering wheel: -1 = right, 1 = left
var slipstream := 0.0            # 0 to 1: how strong the pull is right now
var rocket := 0.0                # seconds left of the perfect start push
var can_drive := true            # race.gd turns this off before the start and after the finish


func _ready() -> void:
	# Layer 2 as well, so CarLight shines on this car only
	Tools.paint_car($Model, paint_color, 1 | 2)
	heading = rotation.y


func _physics_process(delta: float) -> void:
	watch_other_cars(delta)
	update_speed(delta)
	turn(delta)
	move(delta)
	GameState.speed = speed   # metres per second, for the other scripts


# Slipstream: the car in front pushes the air away, so you go faster right behind it.
func watch_other_cars(delta: float) -> void:
	rocket = maxf(rocket - delta, 0.0)
	var behind_someone := false
	for bot in get_tree().get_nodes_in_group("bot_car"):
		var ahead: float = position.z - bot.position.z   # + means the bot is in front of us
		var side: float = absf(position.x - bot.position.x)
		if ahead > 3.0 and ahead < SLIPSTREAM_LENGTH and side < 1.4 and speed > 20.0:
			behind_someone = true
	slipstream = move_toward(slipstream, 1.0 if behind_someone else 0.0, delta * 1.5)


func update_speed(delta: float) -> void:
	var throttle: float = InputManager.throttle if can_drive else 0.0
	var brake: float = InputManager.brake if can_drive else 0.4

	var top := MAX_SPEED + SLIPSTREAM_SPEED * slipstream
	if brake > 0.0:
		speed = move_toward(speed, 0.0, BRAKE_POWER * brake * delta)
	elif throttle == 0.0:
		speed = move_toward(speed, 0.0, (DEVICE_SLOWDOWN if InputManager.connected else ROLL_SLOWDOWN) * delta)
	elif throttle * speed < 0.0:
		# Pressing the opposite way to where the car is moving: brake first
		speed = move_toward(speed, 0.0, BRAKE_POWER * absf(throttle) * delta)
	elif throttle > 0.0:
		# After a slipstream the car slows down gently to its normal top speed
		var push := Tools.engine_push(speed, top) * (1.7 if rocket > 0.0 else 1.0)
		speed = move_toward(speed, top * throttle, (push if speed < top * throttle else ROLL_SLOWDOWN) * delta)
	else:
		speed = move_toward(speed, MAX_REVERSE_SPEED * throttle, REVERSE_PUSH * delta)


# Steering. Your key does not turn the car directly: first the steering wheel turns (steering),
# then the car slowly follows it. That makes every lane change a soft curve.
func turn(delta: float) -> void:
	var wanted: float = InputManager.steer if can_drive else 0.0
	steering = move_toward(steering, wanted, (STEER_OUT if wanted == 0.0 else STEER_IN) * delta)
	var grip := clampf(speed / 5.0, -1.0, 1.0)   # a parked car cannot turn, and reversing flips the steering

	if not take_corner(wanted, delta):
		# On a road: the faster you drive, the smaller the angle, so the car always changes
		# lanes at the same calm speed. Let go of the key and it straightens by itself.
		var angle := minf(asin(SIDE_SPEED / maxf(absf(speed), SIDE_SPEED)), deg_to_rad(MAX_ANGLE))
		line_up(road_angle() + steering * angle * signf(grip), absf(grip), delta)

	rotation.y = heading


# Turns the car softly towards an angle
func line_up(angle: float, grip: float, delta: float) -> void:
	var step := angle_difference(heading, angle) * (1.0 - exp(-SMOOTHNESS * delta))
	heading += clampf(step, -1.5 * delta, 1.5 * delta) * grip


# The direction of the road, as an angle. The highway always goes straight ahead.
func road_angle() -> float:
	return 0.0


# The highway has no corners. city_car.gd fills this in. Returns true while the car takes a corner.
func take_corner(_wanted: float, _delta: float) -> bool:
	return false


# The direction the car travels
func travel_direction() -> Vector3:
	return Vector3(-sin(heading), 0.0, -cos(heading))


func move(delta: float) -> void:
	var forward := travel_direction()
	velocity.x = forward.x * speed
	velocity.z = forward.z * speed

	if is_on_floor():
		velocity.y = 0.0
	else:
		velocity.y -= GRAVITY * delta

	move_and_slide()

	if not hit_car(delta):
		hit_wall(delta)


# Returns true if the car touched one of the other racing cars
func hit_car(delta: float) -> bool:
	for i in get_slide_collision_count():
		var other := get_slide_collision(i).get_collider()
		if not (other is Node and other.is_in_group("bot_car")):
			continue
		var side: float = position.x - other.position.x
		if absf(side) > 1.3:
			# Side by side: both cars get pushed apart and lose a little speed
			speed = move_toward(speed, 0.0, SCRAPE_SLOWDOWN * delta)
			other.push_sideways(-signf(side))
		elif other.position.z < position.z:
			# We hit the car in front: we drop below its speed, and it gets a small push
			speed = minf(speed, maxf(other.speed - 3.0, 0.0))
			other.speed += 1.0
		return true
	return false


func hit_wall(delta: float) -> void:
	if not is_on_wall():
		return

	# Which way is the rail going, compared to where the car points?
	var forward := travel_direction()
	var along_rail := forward.slide(get_wall_normal())
	along_rail.y = 0.0

	if along_rail.length() < 0.5:
		# Hit it almost straight on: stop
		speed = move_toward(speed, 0.0, CRASH_SLOWDOWN * delta)
	else:
		# Scraped it from the side: lose a little speed and straighten up
		speed = move_toward(speed, 0.0, SCRAPE_SLOWDOWN * delta)
		var angle := forward.signed_angle_to(along_rail, Vector3.UP)
		# Softly: a small angle is corrected slowly, so touching the rail never jerks the car
		heading += clampf(angle * 8.0, -STRAIGHTEN_SPEED, STRAIGHTEN_SPEED) * delta
