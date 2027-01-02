extends Control
# The opening screen. First the title switches on over a moving scene, then "Press any key",
# then "How to play" (guide.gd, only the first time), then Easy, Normal or Hard, and the race starts.
# The choice is saved in GameState.difficulty (Aksan's autoload) as "easy", "normal" or "hard".
# Everything also works with the ESP32: it presses the button that has the focus (docs/protocol.md).

const GAME_SCENE := "res://scenes/street/street.tscn"
const Style = preload("res://scripts/menu_style.gd")

static var guide_seen := false   # stays true until the game is closed

var open := false        # the player has pressed a key
var slid_in := false     # the buttons have done their animation
var starting := false

@onready var show: Node3D = $Show
@onready var title: Control = $Title
@onready var tagline: Label = $Tagline
@onready var press: Button = $Press
@onready var choices: Control = $Choices
@onready var hint: Label = $Choices/Hint
@onready var easy: Button = $Choices/Easy
@onready var normal: Button = $Choices/Normal
@onready var hard: Button = $Choices/Hard
@onready var how_to_play: Button = $Choices/Guide
@onready var quit: Button = $Choices/Quit
@onready var guide: Control = $Guide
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
	how_to_play.pressed.connect(show_guide)
	guide.closed.connect(show_choices)
	show.cut.connect(camera_cut)
	for button: Button in [easy, normal, hard, how_to_play, quit]:
		Style.style_button(button)
	for state in ["normal", "hover", "pressed", "focus"]:
		press.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	Style.wrap_around([easy, normal, hard, how_to_play, quit])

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
	if guide_seen:
		show_choices()
	else:
		show_guide()


func show_guide() -> void:
	guide_seen = true
	title.hide()
	tagline.hide()
	choices.hide()
	guide.open()


func show_choices() -> void:
	title.show()
	tagline.show()
	choices.show()
	if not slid_in:
		slid_in = true
		Style.slide_in([easy, normal, hard, how_to_play, quit])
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
