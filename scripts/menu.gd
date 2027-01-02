extends Control
# The opening screen. First the title switches on over a moving scene, then "Press any key",
# then Easy, Normal or Hard, and the race starts.
# The choice is saved in GameState.difficulty (Aksan's autoload) as "easy", "normal" or "hard".
# Everything also works with the ESP32: it presses the button that has the focus (docs/protocol.md).

const GAME_SCENE := "res://scenes/street/street.tscn"
const RED := Color(0.85, 0.06, 0.04)

var open := false        # the difficulty buttons are showing
var starting := false
var home := {}           # where each button belongs, for the slide animation

@onready var show: Node3D = $Show
@onready var title: Control = $Title
@onready var tagline: Label = $Tagline
@onready var press: Button = $Press
@onready var choices: Control = $Choices
@onready var hint: Label = $Choices/Hint
@onready var easy: Button = $Choices/Easy
@onready var normal: Button = $Choices/Normal
@onready var hard: Button = $Choices/Hard
@onready var quit: Button = $Choices/Quit
@onready var black: ColorRect = $Black
@onready var loading: Label = $Black/Loading


func _ready() -> void:
	get_tree().paused = false   # in case we came here from a paused game
	ResourceLoader.load_threaded_request(GAME_SCENE)   # load the race while the player looks at the menu

	easy.pressed.connect(start_game.bind("easy"))
	normal.pressed.connect(start_game.bind("normal"))
	hard.pressed.connect(start_game.bind("hard"))
	quit.pressed.connect(get_tree().quit)
	press.pressed.connect(open_menu)
	show.cut.connect(camera_cut)
	for button: Button in [easy, normal, hard, quit]:
		home[button] = button.position
		style_button(button)
	for state in ["normal", "hover", "pressed", "focus"]:
		press.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	# Going down from Quit comes back to Easy, because bending the flex sensor only moves down
	quit.focus_neighbor_bottom = quit.get_path_to(easy)
	easy.focus_neighbor_top = easy.get_path_to(quit)

	choices.hide()
	tagline.modulate.a = 0.0
	press.modulate.a = 0.0
	press.grab_focus()
	play_opening()


# Black screen, the scene appears, the title switches on, then the rest
func play_opening() -> void:
	black.show()
	var film := create_tween()
	film.tween_interval(0.3)
	film.tween_property(black, "color:a", 0.0, 1.6)
	film.tween_property(tagline, "modulate:a", 1.0, 0.5)
	film.tween_property(press, "modulate:a", 1.0, 0.4)


func _process(_delta: float) -> void:
	# Tell the player how to use the thing in their hands
	press.text = "PRESS THE BUTTON" if InputManager.connected else "PRESS ANY KEY"
	hint.text = "BEND: NEXT     BUTTON: SELECT" if InputManager.connected else "ARROWS: MOVE     ENTER: SELECT"
	if not open and press.modulate.a >= 0.99:
		press.self_modulate.a = 0.6 + 0.4 * sin(Time.get_ticks_msec() * 0.004)   # slow blinking


# Any key, click or touch opens the menu, also during the opening
func _input(event: InputEvent) -> void:
	if open or starting:
		return
	var any_key: bool = (event is InputEventKey or event is InputEventMouseButton or event is InputEventScreenTouch or event is InputEventJoypadButton) and event.is_pressed() and not event.is_echo()
	if any_key or event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_down"):
		get_viewport().set_input_as_handled()   # this key must not also press a button
		open_menu()


func open_menu() -> void:
	if open:
		return
	open = true
	title.skip()
	title.flicker(0.25)
	tagline.modulate.a = 1.0
	press.hide()
	choices.show()
	# The buttons slide in from the left, one after the other
	var delay := 0.0
	for button: Button in [easy, normal, hard, quit]:
		button.modulate.a = 0.0
		button.position = home[button] + Vector2(-70, 0)
		var slide := create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		slide.tween_property(button, "position", home[button], 0.35).set_delay(delay)
		slide.tween_property(button, "modulate:a", 1.0, 0.25).set_delay(delay)
		delay += 0.07
	normal.grab_focus()   # Normal is the default, so Enter starts a Normal game


# The camera jumps to another shot: a very short dark flash, and the sign flickers
func camera_cut() -> void:
	if starting or black.color.a > 0.05:
		return
	title.flicker(0.3)
	black.color.a = 0.85
	create_tween().tween_property(black, "color:a", 0.0, 0.35)


func start_game(difficulty: String) -> void:
	if starting:
		return
	starting = true
	# GameState may not exist yet, so the game still starts without it
	var game_state := get_node_or_null("/root/GameState")
	if game_state and "difficulty" in game_state:
		game_state.set("difficulty", difficulty)
	else:
		push_warning("No GameState.difficulty yet, so the choice '%s' was not saved" % difficulty)

	# Fade to black, then change to the race
	loading.show()
	var fade := create_tween()
	fade.tween_property(black, "color:a", 1.0, 0.4)
	fade.tween_interval(0.1)
	await fade.finished
	var race: PackedScene = ResourceLoader.load_threaded_get(GAME_SCENE)
	get_tree().change_scene_to_packed(race)


# ---------- Look of the buttons ----------

func style_button(button: Button) -> void:
	button.add_theme_stylebox_override("normal", make_box(Color(0.02, 0.025, 0.03, 0.72), Color(1, 1, 1, 0.35)))
	button.add_theme_stylebox_override("hover", make_box(Color(0.02, 0.025, 0.03, 0.72), Color(1, 1, 1, 0.35)))
	button.add_theme_stylebox_override("pressed", make_box(Color(1.0, 0.25, 0.15), Color.WHITE))
	# The focus box is drawn on top of the others: it marks the button Enter will press
	button.add_theme_stylebox_override("focus", make_box(Color(RED, 0.55), Color.WHITE))
	button.mouse_entered.connect(button.grab_focus)   # mouse and keyboard highlight the same button
	button.focus_entered.connect(move_button.bind(button, 16.0))
	button.focus_exited.connect(move_button.bind(button, 0.0))


# The chosen button slides a little to the right
func move_button(button: Button, distance: float) -> void:
	if starting or not open:
		return
	create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT).tween_property(button, "position:x", home[button].x + distance, 0.15)


# A slanted box with a thick line on the left side
func make_box(fill: Color, line: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = line
	box.border_width_left = 6
	box.skew = Vector2(0.22, 0.0)
	box.content_margin_left = 30.0
	return box
