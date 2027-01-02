extends "res://scripts/hud_map.gd"
# The round map in the corner, for the city. It uses the same round look as Procheta's
# hud_map.gd, but shows the streets around you, and it turns with the car: your car always
# points up. The GPS route to the finish is drawn in green, like a satnav.

const City = preload("res://scripts/city/city_layout.gd")
const SEE := 240.0   # metres from the middle of the map to its edge

const STREET := Color(0.36, 0.39, 0.44, 0.95)
const CLOSED_STREET := Color(0.2, 0.13, 0.13, 0.95)
const ROUTE := Color(0.3, 1.0, 0.45)
const BOT := Color(1.0, 0.45, 0.15)

var path := PackedVector3Array()
var path_time := 0.0

# Set at the start of each drawing
var middle := Vector2.ZERO
var radius := 0.0
var car := Vector3.ZERO
var right := Vector3.RIGHT
var back := Vector3.BACK
var pixels := 1.0


func _process(delta: float) -> void:
	path_time -= delta
	if player and path_time <= 0.0:
		path_time = 0.15
		path = City.gps_path(player.global_position)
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

	var inner := radius - 2.0
	var street_width := maxf(City.ROAD * pixels, 3.0)
	for street in City.streets():
		var closed := City.is_closed(street[0], street[1])
		draw_clipped(City.crossing(street[0]), City.crossing(street[1]), CLOSED_STREET if closed else STREET, street_width, inner)
	for row in City.SIZE:
		for column in City.SIZE:
			var spot := on_map(City.crossing(Vector2i(column, row)))
			if spot.distance_to(middle) < inner - street_width / 2.0:
				draw_circle(spot, street_width / 2.0, STREET)

	# The GPS route, starting at your car
	if path.size() >= 2:
		draw_clipped(car, path[1], ROUTE, 4.0, inner)
		for i in range(1, path.size() - 1):
			draw_clipped(path[i], path[i + 1], ROUTE, 4.0, inner)
			var corner := on_map(path[i])
			if corner.distance_to(middle) < inner - 2.0:
				draw_circle(corner, 2.0, ROUTE)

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


# From a place in the world to a spot on the map
func on_map(place: Vector3) -> Vector2:
	var offset := place - car
	return middle + Vector2(offset.dot(right), offset.dot(back)) * pixels


# Draws a street or a piece of the route, cut off at the edge of the round map
func draw_clipped(from: Vector3, to: Vector3, color: Color, width: float, edge: float) -> void:
	var a := on_map(from)
	var b := on_map(to)
	var along := b - a
	var start := a - middle
	var length := along.length_squared()
	if length < 0.01:
		return
	# Where the line enters and leaves the circle
	var half_b := start.dot(along)
	var c := start.length_squared() - edge * edge
	var inside := half_b * half_b - length * c
	if inside <= 0.0:
		return
	var root := sqrt(inside)
	var enter := maxf((-half_b - root) / length, 0.0)
	var leave := minf((-half_b + root) / length, 1.0)
	if enter < leave:
		draw_line(a + along * enter, a + along * leave, color, width)


# A small checkered flag at the finish. When it is off the map, it waits at the edge to show the way.
func draw_finish_flag(edge: float) -> void:
	var spot := on_map(finish_place())
	var away := spot - middle
	if away.length() > edge - 8.0:
		spot = middle + away.normalized() * (edge - 8.0)
	draw_rect(Rect2(spot - Vector2(7, 7), Vector2(14, 14)), Color.BLACK)
	for x in 3:
		for y in 3:
			if (x + y) % 2 == 0:
				draw_rect(Rect2(spot - Vector2(7, 7) + Vector2(x, y) * 14.0 / 3.0, Vector2.ONE * 14.0 / 3.0), Color.WHITE)
	draw_rect(Rect2(spot - Vector2(7, 7), Vector2(14, 14)), Color(1, 1, 1, 0.8), false, 1.0)


func finish_place() -> Vector3:
	return City.finish_point()


# A small "N" on the edge that shows where north is
func draw_north(edge: float) -> void:
	var north := Vector3.FORWARD
	var direction := Vector2(north.dot(right), north.dot(back)).normalized()
	var spot := middle + direction * (edge - 9.0)
	var font := get_theme_default_font()
	draw_string(font, spot + Vector2(-4.5, 5.0), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1, 1, 1, 0.8))
