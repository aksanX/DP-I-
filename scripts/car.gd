extends CharacterBody3D
const MAX_TURN_ANGLE := 45.0     # the car cannot turn further than this from the road direction
const MAX_SPEED := 20.0          # top speed going forward (metres per second)
const MAX_REVERSE_SPEED := 6.0   # top speed going backward
const ACCELERATION := 8.0        # how fast the car gains speed
const BRAKE_POWER := 25.0        # how fast the brake stops the car
const ROLL_SLOWDOWN := 4.0       # how fast it slows when no key is pressed
const TURN_SPEED := 1.0          # how fast the car turns (radians per second)
const GRAVITY := 20.0
const CRASH_SLOWDOWN := 120.0    # how fast the car stops when it hits something head-on
const SCRAPE_SLOWDOWN := 10.0    # speed lost while rubbing a guard rail
const STRAIGHTEN_SPEED := 2.5    # how fast a rail turns the car back along the road

@export var paint_color := Color(0.66, 0.01, 0.018)   # change it in the Inspector

var speed := 0.0                 # current speed: + is forward, - is backward


func _ready() -> void:
	paint_car()


# Gives only the body of the car a new colour. Glass, tyres and lights stay the same.
func paint_car() -> void:
	var body: MeshInstance3D = $Model.find_child("Body_Azura_Body*", true, false)
	var paint: StandardMaterial3D = body.get_active_material(0).duplicate()
	paint.albedo_color = paint_color
	paint.metallic = 0.35
	paint.roughness = 0.35
	paint.clearcoat_enabled = true   # shiny top layer, like real car paint
	body.set_surface_override_material(0, paint)

	# Make the tail light glass glow
	var tail_glass: MeshInstance3D = $Model.find_child("Glass_Azura_Glass_Red*", true, false)
	var glow: StandardMaterial3D = tail_glass.get_active_material(0).duplicate()
	glow.emission_enabled = true
	glow.emission = Color(1.0, 0.0, 0.0)
	glow.emission_energy_multiplier = 0.8
	tail_glass.set_surface_override_material(0, glow)

	# Put the car on light layer 2 as well, so CarLight shines on the car only
	for part in $Model.find_children("*", "MeshInstance3D", true, false):
		part.layers = 1 | 2


func _physics_process(delta: float) -> void:
	update_speed(delta)
	turn(delta)
	move(delta)


func update_speed(delta: float) -> void:
	var throttle: float = InputManager.throttle

	if InputManager.brake > 0.0:
		speed = move_toward(speed, 0.0, BRAKE_POWER * InputManager.brake * delta)
	elif throttle == 0.0:
		speed = move_toward(speed, 0.0, ROLL_SLOWDOWN * delta)
	elif throttle * speed < 0.0:
		# Pressing the opposite way to where the car is moving: brake first
		speed = move_toward(speed, 0.0, BRAKE_POWER * absf(throttle) * delta)
	elif throttle > 0.0:
		speed = move_toward(speed, MAX_SPEED * throttle, ACCELERATION * delta)
	else:
		speed = move_toward(speed, MAX_REVERSE_SPEED * throttle, ACCELERATION * delta)


func turn(delta: float) -> void:
	# A parked car cannot turn. Steering reaches full strength at speed 5,
	# and flips when reversing, like a real car.
	var turn_amount := clampf(speed / 5.0, -1.0, 1.0)
	rotate_y(InputManager.steer * TURN_SPEED * turn_amount * delta)

	# Stop the car from turning around and driving the wrong way
	rotation_degrees.y = clampf(rotation_degrees.y, -MAX_TURN_ANGLE, MAX_TURN_ANGLE)


func move(delta: float) -> void:
	var forward := -global_transform.basis.z
	velocity.x = forward.x * speed
	velocity.z = forward.z * speed

	if is_on_floor():
		velocity.y = 0.0
	else:
		velocity.y -= GRAVITY * delta

	move_and_slide()

	hit_wall(delta)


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
