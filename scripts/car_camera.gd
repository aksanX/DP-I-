extends Camera3D
# Three views (button or C key). The view gets wider at high speed and during nitro, which feels faster.

# Each view: position, tilt in degrees, field of view
const VIEWS := [
	[Vector3(0, 1.2, 4.1), -8.2, 42.0],    # close
	[Vector3(0, 2.0, 6.6), -9.0, 50.0],    # far
	[Vector3(0, 0.42, -1.95), 0.0, 62.0],  # front bumper
]

var view := 0


func next_view() -> void:
	view = (view + 1) % VIEWS.size()
	position = VIEWS[view][0]
	rotation_degrees.x = VIEWS[view][1]
	fov = VIEWS[view][2]


func _process(delta: float) -> void:
	var car := get_parent()
	var fast := clampf(car.speed / car.MAX_SPEED, 0.0, 1.0)
	var extra := 6.0 * fast * fast + (7.0 if car.boosting else 0.0)
	fov = lerpf(fov, VIEWS[view][2] + extra, 1.0 - exp(-4.0 * delta))

	# A very small shake at high speed
	h_offset = randf_range(-1.0, 1.0) * 0.006 * fast * fast
	v_offset = randf_range(-1.0, 1.0) * 0.006 * fast * fast
