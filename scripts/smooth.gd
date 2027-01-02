extends CanvasLayer
# Keeps the game smooth. If the frame rate drops, it draws the 3D scene at a slightly lower
# resolution. When there is time to spare, it goes back up. Buttons and text always stay sharp.
# Press F3 to see the frame rate.

const LOWEST := 0.6        # never go below 60% resolution
const CHECK_EVERY := 1.0   # seconds

var scale_now := 1.0
var frames := 0
var passed := 0.0
var good_checks := 0
var label := Label.new()


func _ready() -> void:
	label.position = Vector2(330, 24)
	label.add_theme_font_size_override("font_size", 16)
	label.hide()
	add_child(label)
	passed = -3.0   # the first seconds are always slow, so do not count them


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_pressed() and event.physical_keycode == KEY_F3:
		label.visible = not label.visible


func _process(delta: float) -> void:
	passed += delta
	if passed <= 0.0:
		return
	frames += 1
	if passed < CHECK_EVERY:
		return
	var fps := frames / passed
	frames = 0
	passed = 0.0

	# Most screens show 60 pictures a second. Some laptops have faster screens, but 60 is smooth.
	if fps < 55.0:
		good_checks = 0
		change_scale(scale_now - (0.15 if fps < 40.0 else 0.08))
	elif fps > 58.0:
		good_checks += 1
		if good_checks >= 8:   # only go up after 8 good seconds, so it does not jump up and down
			good_checks = 0
			change_scale(scale_now + 0.05)
	label.text = "%d FPS   3D resolution %d%%" % [roundi(fps), roundi(scale_now * 100.0)]


func change_scale(wanted: float) -> void:
	scale_now = clampf(wanted, LOWEST, 1.0)
	get_viewport().scaling_3d_scale = scale_now


func _exit_tree() -> void:
	get_viewport().scaling_3d_scale = 1.0
