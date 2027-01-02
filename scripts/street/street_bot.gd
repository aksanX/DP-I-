extends "res://scripts/city/city_bot.gd"
# The computer cars on the street with the wide bends. They think like the city bots
# (city_bot.gd), but they never have to brake for a corner.

const Street = preload("res://scripts/street/street_layout.gd")

var side_speed := 0.0   # metres per second to the right


func _ready() -> void:
	track = Street
	super()


# Follows the road, and moves softly to the middle of its lane
func drive(delta: float) -> void:
	# After the start all cars are side by side, so first wait until the lane is free
	if not in_lane and can_drive and speed > 8.0 and no_car_beside():
		in_lane = true
	var target: float = Tools.LANES[lane] if in_lane else hold_x
	var side := clampf((target - my_side) * 1.6, -SIDE_SPEED, SIDE_SPEED) * clampf(speed / 10.0, 0.0, 1.0)
	push = move_toward(push, 0.0, 8.0 * delta)
	side_speed = move_toward(side_speed, side + push, 9.0 * delta)

	var s := progress + speed * delta / 2.0
	velocity = Street.route_direction(s) * speed + Street.route_right(s) * side_speed + Vector3.UP * velocity.y
	velocity.y = 0.0 if is_on_floor() else velocity.y - GRAVITY * delta
	rotation.y = Street.route_angle(s) - atan2(side_speed, maxf(speed, 6.0))
	move_and_slide()

	for i in get_slide_collision_count():
		var other := get_slide_collision(i).get_collider()
		if other is CharacterBody3D and progress_of(other) > progress + 2.0:
			speed = minf(speed, maxf(other.speed - 2.0, 0.0))   # bumped into the car in front
