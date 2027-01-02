extends Camera3D
# Follows the car smoothly. The camera turns later than the car, so you see the car lean into
# a turn or a drift, and the view never snaps sideways.
# Three views (button or C key). The view gets wider at high speed and during nitro, which feels faster.

# Each view: position behind the car, tilt in degrees, field of view
const VIEWS := [
	[Vector3(0, 1.2, 4.1), -8.2, 42.0],    # close
	[Vector3(0, 2.0, 6.6), -9.0, 50.0],    # far
	[Vector3(0, 0.42, -1.95), 0.0, 62.0],  # front bumper
]
const TURN_FOLLOW := 3.5   # how quickly the camera turns with the car. Lower = softer.
const SIDE_FOLLOW := 7.0   # how quickly it follows a lane change

var view := 0
var angle := 0.0           # the direction the camera looks
var late := Vector3.ZERO   # how far the camera is still behind the sideways movement

@onready var car: CharacterBody3D = get_parent()


func _ready() -> void:
	top_level = true   # do not turn together with the car
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF   # we move it every frame
	angle = car.rotation.y
	follow(0.0)


func next_view() -> void:
	view = (view + 1) % VIEWS.size()
	fov = VIEWS[view][2]
	follow(0.0)


func _process(delta: float) -> void:
	follow(delta)
	var fast := clampf(car.speed / car.MAX_SPEED, 0.0, 1.0)
	var extra := 6.0 * fast * fast + (7.0 if car.boosting else 0.0)
	fov = lerpf(fov, VIEWS[view][2] + extra, 1.0 - exp(-4.0 * delta))

	# A very small shake at high speed
	h_offset = randf_range(-1.0, 1.0) * 0.006 * fast * fast
	v_offset = randf_range(-1.0, 1.0) * 0.006 * fast * fast


func follow(delta: float) -> void:
	var place := car.get_global_transform_interpolated()
	if view == 2:
		angle = place.basis.get_euler().y   # on the bumper the camera is fixed to the car
		late = Vector3.ZERO
	else:
		angle = lerp_angle(angle, car.heading, 1.0 - exp(-TURN_FOLLOW * delta))
		# In a lane change the car moves first and the camera follows a moment later
		var right := Vector3(cos(angle), 0.0, -sin(angle))
		late -= right * car.velocity.dot(right) * delta * 0.6
		late *= exp(-SIDE_FOLLOW * delta)
	var turn := Basis(Vector3.UP, angle)
	global_position = place.origin + late + turn * VIEWS[view][0]
	global_basis = turn * Basis(Vector3.RIGHT, deg_to_rad(VIEWS[view][1]))
