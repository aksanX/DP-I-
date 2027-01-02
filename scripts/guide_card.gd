extends Control
# One card of the "How to play" screen: a small moving drawing, and what it does in the game.
# With the ESP32 connected the drawing follows the real sensor. Without it, it shows the movement.

const TITLE_FONT = preload("res://assets/fonts/Kanit-BlackItalic.ttf")
const TEXT_FONT = preload("res://assets/fonts/BarlowCondensed-SemiBoldItalic.ttf")
const Style = preload("res://scripts/menu_style.gd")
const WHITE := Color(1.0, 0.95, 0.92)
const GREY := Color(0.72, 0.74, 0.78)
const RED := Color(1.0, 0.16, 0.1)
const GREEN := Color(0.35, 0.95, 0.5)

enum Kind { BEND, STRAIGHTEN, TILT, BUTTON }

@export var kind := Kind.BEND
@export var heading := ""      # what you do
@export var action := ""       # what the car does
@export_multiline var details := ""

var time := 0.0
var done := false              # the player tried it, so the card gets a green tick
var was_bent := false


func _process(delta: float) -> void:
	time += delta
	if InputManager.connected and is_visible_in_tree():
		match kind:
			Kind.BEND: done = done or bend() > 0.6
			Kind.STRAIGHTEN:
				was_bent = was_bent or bend() > 0.6
				done = done or (was_bent and bend() < 0.1)
			Kind.TILT: done = done or absf(InputManager.roll) > 15.0
	queue_redraw()


# How far the flex sensor is bent, from 0 to 1
func bend() -> float:
	if InputManager.connected:
		return clampf(inverse_lerp(InputManager.FLEX_FLAT, InputManager.FLEX_BENT, InputManager.flex), 0.0, 1.0)
	var wave := 0.5 - 0.5 * cos(time * 1.8)
	return smoothstep(0.1, 0.9, wave)


# How far the device is tilted, in degrees. + = right
func tilt() -> float:
	if InputManager.connected and InputManager.roll != 0.0:
		return InputManager.roll * InputManager.TILT_RIGHT
	return sin(time * 1.6) * 28.0


func _draw() -> void:
	draw_style_box(Style.make_box(Color(0.02, 0.025, 0.03, 0.8), GREEN if done else Color(1, 1, 1, 0.35)), Rect2(Vector2.ZERO, size))
	var middle := Vector2(size.x / 2.0, 72.0)
	match kind:
		Kind.BEND:
			draw_sensor(middle + Vector2(-72, 30), bend())
			draw_arrows(middle + Vector2(66, 0), -1.0, bend())
		Kind.STRAIGHTEN:
			draw_sensor(middle + Vector2(-72, 30), bend())
			draw_arrows(middle + Vector2(66, 0), 1.0, 1.0 - bend())
		Kind.TILT: draw_tilt(middle)
		Kind.BUTTON: draw_button(middle)

	draw_string(TITLE_FONT, Vector2(30, 172), heading, HORIZONTAL_ALIGNMENT_LEFT, -1, 31, WHITE)
	draw_string(TEXT_FONT, Vector2(30, 202), action, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, RED)
	draw_multiline_string(TEXT_FONT, Vector2(30, 230), details, HORIZONTAL_ALIGNMENT_LEFT, size.x - 48.0, 19, 3, GREY)
	if done:
		draw_polyline([Vector2(size.x - 44, 24), Vector2(size.x - 36, 33), Vector2(size.x - 20, 14)], GREEN, 5.0, true)


# The flex sensor: a thin strip that bends upwards
func draw_sensor(start: Vector2, amount: float) -> void:
	var points := PackedVector2Array([start])
	var parts := 16
	for i in parts:
		var angle := -amount * 2.1 * (i + 0.5) / parts
		points.append(points[-1] + Vector2.from_angle(angle) * 104.0 / parts)
	draw_polyline(points, Color(0.1, 0.11, 0.13), 17.0, true)
	draw_polyline(points, WHITE, 11.0, true)
	for i in range(2, parts, 2):   # the dark lines on a real flex sensor
		var across := (points[i + 1] - points[i - 1]).normalized().orthogonal() * 4.5
		draw_line(points[i] - across, points[i] + across, Color(0.25, 0.1, 0.09), 2.5)
	draw_rect(Rect2(start + Vector2(-16, -9), Vector2(18, 18)), RED)


# Three arrows that light up one after the other. direction -1 = up (faster), 1 = down (slower)
func draw_arrows(middle: Vector2, direction: float, amount: float) -> void:
	for i in 3:
		var y := (i - 1) * 20.0 * direction
		var on := clampf(amount * 3.0 - i, 0.0, 1.0)
		var color := Color(1, 1, 1, 0.16).lerp(GREEN if direction < 0.0 else RED, on)
		draw_polyline([middle + Vector2(-15, y - 6 * direction), middle + Vector2(0, y + 6 * direction), middle + Vector2(15, y - 6 * direction)], color, 6.0, true)


func draw_tilt(middle: Vector2) -> void:
	var angle := tilt()
	draw_set_transform(middle, deg_to_rad(angle))
	var board := StyleBoxFlat.new()
	board.bg_color = Color(0.12, 0.14, 0.17)
	board.border_color = WHITE
	board.set_border_width_all(3)
	board.set_corner_radius_all(7)
	draw_style_box(board, Rect2(-48, -19, 96, 38))
	draw_rect(Rect2(-17, -10, 34, 20), GREY)        # the chip
	draw_circle(Vector2(37, 0), 4.0, RED)
	draw_set_transform(Vector2.ZERO)
	for side: float in [-1.0, 1.0]:
		var on := clampf(angle * side / 25.0, 0.0, 1.0)
		var tip := middle + Vector2(side * 88.0, 0)
		draw_polyline([tip + Vector2(-side * 13, -17), tip, tip + Vector2(-side * 13, 17)], Color(1, 1, 1, 0.16).lerp(GREEN, on), 6.0, true)


func draw_button(middle: Vector2) -> void:
	var down: bool = InputManager.button == 1 if InputManager.connected else fmod(time, 1.6) < 0.5
	draw_circle(middle, 42.0, Color(0.12, 0.14, 0.17))
	draw_arc(middle, 42.0, 0, TAU, 48, WHITE, 3.0, true)
	draw_circle(middle, 24.0 if down else 28.0, RED if down else Color(0.5, 0.06, 0.04))
	if down:
		draw_arc(middle, 52.0, 0, TAU, 48, Color(RED, 0.6), 4.0, true)
