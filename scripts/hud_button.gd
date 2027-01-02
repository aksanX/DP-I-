extends Control
# One round or pedal-shaped button on the screen. It draws its own picture.

signal pressed

enum Icon { LEFT, RIGHT, GAS, BRAKE, NITRO, PAUSE, CAMERA, LIGHTS, DRIFT }

@export var icon := Icon.GAS
@export var action := ""      # input action to hold down, for example "accelerate"

var held := false             # the mouse or a finger is on it
var amount := 0.0             # 0 to 1: how much it glows. hud.gd sets this.
var fill := -1.0              # 0 to 1: how full it is (nitro). -1 = not used


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_NONE


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		hold(event.pressed)
	elif event is InputEventScreenTouch:
		hold(event.pressed)


func hold(down: bool) -> void:
	if down == held:
		return
	held = down
	if action != "":
		if down:
			Input.action_press(action)
		else:
			Input.action_release(action)
	if down:
		pressed.emit()


# Let go of the button if it disappears, so the car never gets stuck driving
func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and held and not is_visible_in_tree():
		hold(false)


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var glow := maxf(amount, 1.0 if held else 0.0)
	var back := Color(0.03, 0.04, 0.05, 0.5).lerp(Color(0.1, 0.42, 0.85, 0.75), glow)
	var line := Color(1, 1, 1, 0.55).lerp(Color.WHITE, glow)
	var middle := size / 2.0
	var r := minf(size.x, size.y) / 2.0 - 2.0

	if icon == Icon.GAS or icon == Icon.BRAKE:
		draw_pedal(back, line, glow)
		return

	draw_circle(middle, r, back)
	draw_arc(middle, r, 0, TAU, 48, line, 2.5, true)
	if fill >= 0.0:
		draw_arc(middle, r - 5.0, -PI / 2.0, -PI / 2.0 + TAU * fill, 48, Color(0.2, 0.75, 1.0), 5.0, true)

	var s := r * 0.42
	match icon:
		Icon.LEFT, Icon.RIGHT:
			var d := -1.0 if icon == Icon.LEFT else 1.0
			draw_polyline([middle + Vector2(-s * 0.5 * d, -s), middle + Vector2(s * 0.6 * d, 0), middle + Vector2(-s * 0.5 * d, s)], line, 7.0, true)
		Icon.PAUSE:
			for x in [-0.45, 0.45]:
				draw_rect(Rect2(middle + Vector2(x * s - 2.5, -s * 0.8), Vector2(5, s * 1.6)), line)
		Icon.CAMERA:
			draw_rect(Rect2(middle + Vector2(-s, -s * 0.6), Vector2(s * 1.4, s * 1.2)), line, false, 2.5)
			draw_colored_polygon([middle + Vector2(s * 0.5, 0), middle + Vector2(s * 1.1, -s * 0.5), middle + Vector2(s * 1.1, s * 0.5)], line)
		Icon.LIGHTS:
			draw_arc(middle + Vector2(s * 0.1, 0), s * 0.75, -PI / 2.0, PI / 2.0, 20, line, 3.0, true)
			draw_line(middle + Vector2(s * 0.1, -s * 0.75), middle + Vector2(s * 0.1, s * 0.75), line, 3.0, true)
			for y in [-0.5, 0.0, 0.5]:
				draw_line(middle + Vector2(-s * 0.2, y * s), middle + Vector2(-s * 1.1, y * s + 2.0), line, 2.5, true)
		Icon.DRIFT:   # two curved tyre marks
			for x in [-0.55, 0.35]:
				var marks := PackedVector2Array()
				for i in 9:
					var y := lerpf(1.0, -1.0, i / 8.0)
					marks.append(middle + Vector2(x + sin(y * 2.6) * 0.38 + 0.1, y) * s)
				draw_polyline(marks, line, 5.0, true)
		Icon.NITRO:
			var bolt := [Vector2(0.25, -1.1), Vector2(-0.6, 0.15), Vector2(-0.05, 0.15), Vector2(-0.25, 1.1), Vector2(0.6, -0.2), Vector2(0.05, -0.2)]
			var points := PackedVector2Array()
			for p: Vector2 in bolt:
				points.append(middle + p * s)
			draw_colored_polygon(points, line)


func draw_pedal(back: Color, line: Color, glow: float) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.03, 0.04, 0.05, 0.5)
	box.border_color = line
	box.set_border_width_all(2)
	box.set_corner_radius_all(12)
	draw_style_box(box, Rect2(Vector2.ZERO, size))

	# The pedal fills up from the bottom. Half gas = half full.
	if glow > 0.02:
		var full := StyleBoxFlat.new()
		full.bg_color = Color(0.15, 0.7, 0.35, 0.75) if icon == Icon.GAS else Color(0.85, 0.15, 0.1, 0.75)
		full.set_corner_radius_all(9)
		var height := (size.y - 8.0) * glow
		draw_style_box(full, Rect2(Vector2(4, size.y - 4.0 - height), Vector2(size.x - 8.0, height)))

	# Arrows: up for gas, down for brake
	var d := -1.0 if icon == Icon.GAS else 1.0
	for i in 3 if icon == Icon.GAS else 2:
		var y := size.y * 0.5 + (i - 1) * 17.0 - 8.0
		draw_polyline([Vector2(size.x * 0.28, y - 7.0 * d), Vector2(size.x * 0.5, y + 7.0 * d), Vector2(size.x * 0.72, y - 7.0 * d)], line, 4.5, true)
