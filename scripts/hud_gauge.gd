extends Control
# The round speedometer: needle, km/h and gear

const MAX_KMH := 280.0
const START := PI * 0.75      # where the scale begins (bottom left)
const TURN := PI * 1.5        # how far it goes around

var kmh := 0.0
var gear := "N"
var boosting := false


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var middle := size / 2.0
	var r := size.x / 2.0 - 3.0
	var font := ThemeDB.fallback_font
	draw_circle(middle, r, Color(0.03, 0.04, 0.05, 0.6))
	draw_arc(middle, r, START, START + TURN, 64, Color(1, 1, 1, 0.5), 2.5, true)
	draw_arc(middle, r, START + TURN * 0.8, START + TURN, 24, Color(1, 0.2, 0.15), 4.0, true)   # red area

	# Small lines and numbers
	for value in range(0, int(MAX_KMH) + 1, 20):
		var direction := Vector2.from_angle(START + TURN * value / MAX_KMH)
		var big := value % 40 == 0
		draw_line(middle + direction * (r - 4.0), middle + direction * (r - (13.0 if big else 8.0)), Color.WHITE if big else Color(1, 1, 1, 0.5), 2.0, true)
		if big:
			draw_text(font, middle + direction * (r - 24.0) + Vector2(0, 4), str(value), 11, Color(1, 1, 1, 0.8))

	# Coloured arc up to the speed, and the needle
	var part := clampf(kmh / MAX_KMH, 0.0, 1.0)
	var color := Color(0.25, 0.8, 1.0) if boosting else Color(1.0, 0.35, 0.2)
	if part > 0.005:
		draw_arc(middle, r - 2.0, START, START + TURN * part, 64, color, 5.0, true)
	var needle := Vector2.from_angle(START + TURN * part)
	draw_line(middle + needle * r * 0.42, middle + needle * (r - 10.0), color, 3.5, true)

	draw_text(font, middle + Vector2(0, 9), str(int(round(kmh))), 34, Color.WHITE)
	draw_text(font, middle + Vector2(0, 25), "km/h", 12, Color(1, 1, 1, 0.7))
	draw_text(font, middle + Vector2(0, r - 12.0), gear, 22, color)


# Writes text with its middle at the given point
func draw_text(font: Font, place: Vector2, text: String, font_size: int, color: Color) -> void:
	draw_string(font, place - Vector2(50, 0), text, HORIZONTAL_ALIGNMENT_CENTER, 100, font_size, color)
