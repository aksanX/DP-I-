extends Control
# Start menu: pick Easy, Normal or Hard, then the race starts.
# The choice is saved in GameState.difficulty (Aksan's autoload) as "easy", "normal" or "hard".

const GAME_SCENE := "res://scenes/city/city.tscn"

@onready var easy: Button = $Center/Box/Easy
@onready var normal: Button = $Center/Box/Normal
@onready var hard: Button = $Center/Box/Hard
@onready var quit: Button = $Center/Box/Quit


func _ready() -> void:
	get_tree().paused = false   # in case we came here from a paused game
	easy.pressed.connect(start_game.bind("easy"))
	normal.pressed.connect(start_game.bind("normal"))
	hard.pressed.connect(start_game.bind("hard"))
	quit.pressed.connect(get_tree().quit)
	for button in [easy, normal, hard, quit]:
		style_button(button)
	# Going down from Quit comes back to Easy, because bending the flex sensor only moves down
	quit.focus_neighbor_bottom = quit.get_path_to(easy)
	easy.focus_neighbor_top = easy.get_path_to(quit)
	normal.grab_focus()   # Normal is the default, so Enter starts a Normal game


func start_game(difficulty: String) -> void:
	# GameState may not exist yet, so the game still starts without it
	var game_state := get_node_or_null("/root/GameState")
	if game_state and "difficulty" in game_state:
		game_state.set("difficulty", difficulty)
	else:
		push_warning("No GameState.difficulty yet, so the choice '%s' was not saved" % difficulty)
	get_tree().change_scene_to_file(GAME_SCENE)


# ---------- Look of the buttons ----------

func style_button(button: Button) -> void:
	button.add_theme_stylebox_override("normal", make_box(Color(0.09, 0.1, 0.1, 0.9), Color(0.25, 0.27, 0.27)))
	button.add_theme_stylebox_override("hover", make_box(Color(0.22, 0.05, 0.04, 0.95), Color(0.85, 0.15, 0.1)))
	button.add_theme_stylebox_override("pressed", make_box(Color(0.45, 0.06, 0.04), Color(1.0, 0.25, 0.2)))
	# The focus box is drawn on top of the others: it marks the button Enter will press
	button.add_theme_stylebox_override("focus", make_box(Color(0.8, 0.1, 0.08, 0.25), Color(0.95, 0.2, 0.15)))
	button.mouse_entered.connect(button.grab_focus)   # mouse and keyboard highlight the same button


func make_box(fill: Color, border: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(2)
	box.set_corner_radius_all(6)
	return box
