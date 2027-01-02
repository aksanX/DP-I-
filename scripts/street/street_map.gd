extends "res://scripts/city/city_map.gd"
# The round map from the city. It shows the bent road instead of the grid of streets.

const Street = preload("res://scripts/street/street_layout.gd")
const STEP := 12.0   # metres between the points of the line


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if player == null:
		return
	middle = size / 2.0
	radius = size.x / 2.0 - 3.0
	car = player.global_position
	right = player.global_transform.basis.x
	back = player.global_transform.basis.z
	pixels = radius / SEE
	draw_circle(middle, radius, Color(0.03, 0.04, 0.05, 0.75))

	# The road around you: behind you grey, in front of you green up to the finish
	var inner := radius - 2.0
	var s := maxf(player.progress - SEE * 1.5, 0.0)
	var end := minf(player.progress + SEE * 1.5, Street.full_length())
	while s < end:
		draw_clipped(Street.route_point(s), Street.route_point(s + STEP + 1.0), STREET, 7.0, inner)
		s += STEP
	s = player.progress
	while s < minf(end, Street.route_length()):
		draw_clipped(Street.route_point(s), Street.route_point(s + STEP + 1.0), ROUTE, 3.0, inner)
		s += STEP

	for bot in bots:
		var spot := on_map(bot.global_position)
		if spot.distance_to(middle) < inner - 4.0:
			draw_circle(spot, 4.5, BOT)
	draw_finish_flag(inner)

	# Your car, as in hud_map.gd
	var you := middle
	draw_colored_polygon([you + Vector2(0, -8), you + Vector2(6, 6), you + Vector2(0, 3), you + Vector2(-6, 6)], Color.WHITE)
	draw_arc(middle, radius, 0, TAU, 64, Color(1, 1, 1, 0.55), 2.5, true)
	draw_north(radius)


func finish_place() -> Vector3:
	return Street.finish_point()
