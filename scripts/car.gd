extends CharacterBody3D

const Tools = preload("res://scripts/build_tools.gd")
const MAX_SPEED := 56.0          # top speed in metres per second: about 200 km/h
const MAX_REVERSE_SPEED := 6.0   # top speed going backward
const REVERSE_PUSH := 9.0        # how fast the car gains speed backward
const BRAKE_POWER := 25.0        # how fast the brake stops the car
const ROLL_SLOWDOWN := 4.0       # how fast it slows when no key is pressed
const TURN_SPEED := 1.0          # how fast the car turns (radians per second)
const SLOW_TURN_ANGLE := 45.0    # how far the car can turn from the road direction at low speed
const FAST_TURN_ANGLE := 8.0     # the same, at top speed
const SELF_STRAIGHTEN := 0.5     # how fast the car straightens when you let go of the steering
const GRAVITY := 20.0
const SLIPSTREAM_SPEED := 4.0    # extra top speed right behind another car
const SLIPSTREAM_LENGTH := 28.0  # how close you must be, in metres
const CLOSE_PASS := 2.8          # overtaking closer than this fills the nitro
const ROCKET_SECONDS := 2.0      # how long a perfect start pushes you
const NITRO_SPEED := 10.0        # extra top speed while nitro is on
const NITRO_SECONDS := 2.5       # how long a full tank lasts
const NITRO_REFILL := 15.0       # seconds to fill the tank again
const CRASH_SLOWDOWN := 120.0    # how fast the car stops when it hits something head-on
const SCRAPE_SLOWDOWN := 10.0    # speed lost while rubbing a guard rail
const STRAIGHTEN_SPEED := 2.5    # how fast a rail turns the car back along the road

signal message(text: String)     # hud.gd shows this on the screen

@export var paint_color := Color(0.66, 0.01, 0.018)   # change it in the Inspector

var speed := 0.0                 # current speed: + is forward, - is backward
var nitro := 1.0                 # nitro tank: 0 = empty, 1 = full
var nitro_button := false        # hud.gd sets this while the screen button is held
var boosting := false
var slipstream := 0.0            # 0 to 1: how strong the pull is right now
var rocket := 0.0                # seconds left of the perfect start push
var was_in_front := {}           # remembers which bots were in front, to notice overtaking
var last_touch := 99.0           # seconds since we touched another car
var can_drive := true            # race.gd turns this off before the start and after the finish


func _ready() -> void:
	# Layer 2 as well, so CarLight shines on this car only
	Tools.paint_car($Model, paint_color, 1 | 2)


func _physics_process(delta: float) -> void:
	update_nitro(delta)
	watch_other_cars(delta)
	update_speed(delta)
	turn(delta)
	move(delta)


# Hold Shift or the nitro button. It needs a little fuel to start, so it does not stutter when empty.
func update_nitro(delta: float) -> void:
	var wanted := nitro_button or Input.is_physical_key_pressed(KEY_SHIFT)
	boosting = wanted and can_drive and speed > 5.0 and nitro > (0.0 if boosting else 0.15)
	if boosting:
		nitro = maxf(nitro - delta / NITRO_SECONDS, 0.0)
	else:
		# The tank fills three times faster in a slipstream
		nitro = minf(nitro + delta / NITRO_REFILL * (1.0 + slipstream * 2.0), 1.0)


# Slipstream: the car in front pushes the air away, so you go faster right behind it.
# Close pass: overtake another car very closely without touching it, and you get nitro.
func watch_other_cars(delta: float) -> void:
	last_touch += delta
	rocket = maxf(rocket - delta, 0.0)
	var behind_someone := false
	for bot in get_tree().get_nodes_in_group("bot_car"):
		var ahead: float = position.z - bot.position.z   # + means the bot is in front of us
		var side: float = absf(position.x - bot.position.x)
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


func update_speed(delta: float) -> void:
	var throttle: float = InputManager.throttle if can_drive else 0.0
	var brake: float = InputManager.brake if can_drive else 0.4

	var top := MAX_SPEED + SLIPSTREAM_SPEED * slipstream
	if boosting and brake == 0.0:
		speed = move_toward(speed, top + NITRO_SPEED, 14.0 * delta)
	elif brake > 0.0:
		speed = move_toward(speed, 0.0, BRAKE_POWER * brake * delta)
	elif throttle == 0.0:
		speed = move_toward(speed, 0.0, ROLL_SLOWDOWN * delta)
	elif throttle * speed < 0.0:
		# Pressing the opposite way to where the car is moving: brake first
		speed = move_toward(speed, 0.0, BRAKE_POWER * absf(throttle) * delta)
	elif throttle > 0.0:
		# After nitro the car slows down gently to its normal top speed
		var push := Tools.engine_push(speed, top) * (1.7 if rocket > 0.0 else 1.0)
		speed = move_toward(speed, top * throttle, (push if speed < top * throttle else ROLL_SLOWDOWN) * delta)
	else:
		speed = move_toward(speed, MAX_REVERSE_SPEED * throttle, REVERSE_PUSH * delta)


func turn(delta: float) -> void:
	# A parked car cannot turn. Steering reaches full strength at speed 5,
	# and flips when reversing, like a real car.
	var turn_amount := clampf(speed / 5.0, -1.0, 1.0)
	var steer: float = InputManager.steer if can_drive else 0.0
	var calm := lerpf(1.0, 0.45, clampf(speed / MAX_SPEED, 0.0, 1.0))   # softer steering at high speed
	rotate_y(steer * TURN_SPEED * calm * turn_amount * delta)
	if steer == 0.0:
		rotation.y = move_toward(rotation.y, 0.0, SELF_STRAIGHTEN * absf(turn_amount) * delta)

	# Stop the car from driving the wrong way. At high speed it can turn less, so it stays stable.
	var limit := lerpf(SLOW_TURN_ANGLE, FAST_TURN_ANGLE, clampf(speed / MAX_SPEED, 0.0, 1.0))
	var wanted := clampf(rotation_degrees.y, -limit, limit)
	rotation_degrees.y = move_toward(rotation_degrees.y, wanted, 90.0 * delta)


func move(delta: float) -> void:
	var forward := -global_transform.basis.z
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
		last_touch = 0.0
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
	var forward := -global_transform.basis.z
	var along_rail := forward.slide(get_wall_normal())
	along_rail.y = 0.0

	if along_rail.length() < 0.5:
		# Hit it almost straight on: stop
		speed = move_toward(speed, 0.0, CRASH_SLOWDOWN * delta)
	else:
		# Scraped it from the side: lose a little speed and straighten up
		speed = move_toward(speed, 0.0, SCRAPE_SLOWDOWN * delta)
		var angle := forward.signed_angle_to(along_rail, Vector3.UP)
		rotate_y(clampf(angle, -STRAIGHTEN_SPEED * delta, STRAIGHTEN_SPEED * delta))
