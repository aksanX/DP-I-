extends Control
# The big title: BLITZ 29 on the opening screen, and the result after a race. It looks like a neon sign that is not quite healthy: the letters switch on
# one after the other, and later one of them sometimes flickers.

const FONT = preload("res://assets/fonts/Kanit-BlackItalic.ttf")
const WHITE := Color(1.0, 0.95, 0.92)
const RED := Color(1.0, 0.07, 0.05)
const DARK := 0.18             # a letter that is off is still a little visible

@export var text := "BLITZ 29"   # the last word is red
@export var letter_size := 148

var light: Array[float] = []   # 0 = off, 1 = on, one number for each letter
var start_time: Array[float] = []
var time := 0.0
var shaking := 0.0             # seconds of flicker left for the whole sign
var bad_letter := 4            # this letter has a loose contact
var bad_time := 0.0


func _ready() -> void:
	start()


# Switches the letters on, one after the other
func start() -> void:
	time = 0.0
	light.clear()
	start_time.clear()
	for i in text.length():
		light.append(0.0)
		start_time.append(0.5 + i * 0.13 + randf_range(0.0, 0.15))


# Everything on at once, for when the player does not want to wait
func skip() -> void:
	time = maxf(time, 3.0)


func flicker(seconds: float) -> void:
	shaking = seconds


func _process(delta: float) -> void:
	time += delta
	shaking = maxf(shaking - delta, 0.0)
	bad_time -= delta
	if bad_time < -3.5:
		bad_time = randf_range(0.25, 0.7)   # every few seconds the bad letter flickers for a moment

	for i in light.size():
		var on := 1.0
		var age := time - start_time[i]
		if age < 0.0:
			on = 0.0
		elif age < 0.55:
			on = 1.0 if randf() < age * 1.6 else 0.1   # a neon tube needs a moment to start
		elif shaking > 0.0 or (i == bad_letter and bad_time > 0.0):
			on = [0.15, 0.5, 1.0].pick_random()
		light[i] = lerpf(light[i], on, 1.0 - exp(-45.0 * delta))
	queue_redraw()


func _draw() -> void:
	# First all the glows, then all the letters, so a glow never covers the letter next to it
	var x := 0.0
	for pass_number in 2:
		x = 0.0
		for i in text.length():
			var letter := text[i]
			if letter != " ":
				var color := RED if i > text.rfind(" ") else WHITE
				draw_letter(letter, Vector2(x, letter_size * 0.95), color, light[i], pass_number == 0)
			x += FONT.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, letter_size).x - 4.0

	# A slanted red line under the title. It grows when the sign is on.
	var width := (x - 20.0) * clampf((time - 1.7) / 0.5, 0.0, 1.0)
	if width > 0.0:
		var y := letter_size * 1.16
		draw_colored_polygon([Vector2(6, y), Vector2(6 + width, y), Vector2(4 + width, y + 7), Vector2(4, y + 7)], RED)


func draw_letter(letter: String, place: Vector2, color: Color, on: float, glow: bool) -> void:
	if glow:
		# A few wide, very soft outlines
		for ring in [[46, 0.035], [30, 0.06], [16, 0.12], [7, 0.25]]:
			draw_string_outline(FONT, place, letter, HORIZONTAL_ALIGNMENT_LEFT, -1, letter_size, ring[0], Color(RED, ring[1] * on))
	else:
		draw_string(FONT, place, letter, HORIZONTAL_ALIGNMENT_LEFT, -1, letter_size, Color(color * lerpf(DARK, 1.0, on), 1.0))
