extends Control
# The round mini map. It shows the road and the cars near you. Your car is the white arrow.

const RANGE := 160.0   # metres you can see in front on the map

var player: Node3D
var bots: Array[Node] = []
var finish_z := 0.0


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if player == null:
		return
	var middle := size / 2.0
	var r := size.x / 2.0 - 3.0
	draw_circle(middle, r, Color(0.03, 0.04, 0.05, 0.6))

	# The road and its lane lines
	var wide := 21.0
	draw_rect(Rect2(middle.x - wide, middle.y - r * 0.86, wide * 2.0, r * 1.72), Color(0.32, 0.35, 0.4, 0.9))
	for x in [-wide / 3.0, wide / 3.0]:
		for i in 8:
			var y := fposmod(i * 14.0 - player.position.z * to_pixels(1.0), 112.0)
			if y < r * 1.66:
				draw_line(middle + Vector2(x, y - r * 0.84), middle + Vector2(x, y - r * 0.84 + 6.0), Color(1, 1, 1, 0.45), 1.0)

	var you := Vector2(middle.x + player.position.x * wide / 7.0, middle.y + r * 0.35)
	var finish := you.y - to_pixels(player.position.z - finish_z)
	if finish > middle.y - r * 0.84:
		for i in 8:
			draw_rect(Rect2(middle.x - wide + i * wide / 4.0, finish - 3.0 + (i % 2) * 3.0, wide / 4.0, 3.0), Color.WHITE)

	for bot in bots:
		var place := Vector2(middle.x + bot.position.x * wide / 7.0, you.y - to_pixels(player.position.z - bot.position.z))
		if absf(place.y - middle.y) < r * 0.8:
			draw_circle(place, 4.5, Color(1.0, 0.45, 0.15))
	draw_colored_polygon([you + Vector2(0, -8), you + Vector2(6, 6), you + Vector2(0, 3), you + Vector2(-6, 6)], Color.WHITE)
	draw_arc(middle, r, 0, TAU, 64, Color(1, 1, 1, 0.55), 2.5, true)


func to_pixels(metres: float) -> float:
	return metres * size.y * 0.58 / RANGE
