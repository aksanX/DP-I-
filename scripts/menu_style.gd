extends RefCounted
# The look of all menus: slanted dark buttons, and a red one for the button that is chosen.
# Used by the opening screen, the end screen and the pause menu.

const RED := Color(0.85, 0.06, 0.04)


static func style_button(button: Button) -> void:
	var dark := make_box(Color(0.02, 0.025, 0.03, 0.72), Color(1, 1, 1, 0.35))
	button.add_theme_stylebox_override("normal", dark)
	button.add_theme_stylebox_override("hover", dark)
	button.add_theme_stylebox_override("pressed", make_box(Color(1.0, 0.25, 0.15), Color.WHITE))
	# The focus box is drawn on top of the others: it marks the button Enter will press
	button.add_theme_stylebox_override("focus", make_box(Color(RED, 0.55), Color.WHITE))
	button.mouse_entered.connect(button.grab_focus)   # mouse and keyboard highlight the same button


# A slanted box with a thick line on the left side
static func make_box(fill: Color, line: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = line
	box.border_width_left = 6
	box.skew = Vector2(0.22, 0.0)
	box.content_margin_left = 30.0
	return box


# The buttons slide in from the left, one after the other.
# After that, the chosen button always stands a little to the right.
static func slide_in(buttons: Array) -> void:
	var delay := 0.0
	for button: Button in buttons:
		var home := button.position.x
		button.modulate.a = 0.0
		button.position.x = home - 70.0
		var slide := button.create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		slide.tween_property(button, "position:x", home, 0.35).set_delay(delay)
		slide.tween_property(button, "modulate:a", 1.0, 0.25).set_delay(delay)
		delay += 0.07
		button.focus_entered.connect(move_button.bind(button, home + 16.0, slide))
		button.focus_exited.connect(move_button.bind(button, home, slide))


static func move_button(button: Button, x: float, slide: Tween) -> void:
	if slide.is_running():
		await slide.finished
		if not button.has_focus() and x > button.position.x:
			return   # another button was chosen in the meantime
	button.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT).tween_property(button, "position:x", x, 0.15)


# Going down from the last button comes back to the first one, because bending the
# flex sensor only moves down
static func wrap_around(buttons: Array) -> void:
	var first: Button = buttons[0]
	var last: Button = buttons[-1]
	last.focus_neighbor_bottom = last.get_path_to(first)
	first.focus_neighbor_top = first.get_path_to(last)
