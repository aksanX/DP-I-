extends CanvasLayer
# The screen after a race, in the same style as the opening screen: the result switches on like a
# broken neon sign, the camera goes slowly around your car, and then your numbers and the buttons come.
# race.gd adds this to the race when it ends. It works with the keyboard, the mouse and the ESP32.

const MENU := "res://scenes/menu.tscn"
const Style = preload("res://scripts/menu_style.gd")
const BUTTONS_AFTER := 2.4     # seconds. Long enough to let go of the gas button first.
const CIRCLE_SPEED := 0.16     # how fast the camera goes around the car (radians per second)
const DISTANCE := 5.6          # metres from the camera to the car

var result := "YOU WIN"        # race.gd fills these in
var info := ""
var numbers := []              # for example [["TIME", "43.0 S"], ["TOP SPEED", "216 KM/H"]]
var player: Node3D

var circle := 2.6              # where the camera is around the car
var leaving := false

@onready var camera: Camera3D = $Camera
@onready var title: Control = $Screen/Title
@onready var info_label: Label = $Screen/Info
@onready var table: VBoxContainer = $Screen/Numbers
@onready var choices: Control = $Screen/Choices
@onready var again: Button = $Screen/Choices/Again
@onready var menu: Button = $Screen/Choices/Menu
@onready var quit: Button = $Screen/Choices/Quit
@onready var hint: Label = $Screen/Choices/Hint
@onready var black: ColorRect = $Screen/Black
@onready var loading: Label = $Screen/Black/Loading


func _ready() -> void:
	title.text = result
	title.start()
	info_label.text = info
	info_label.modulate.a = 0.0
	for line: Array in numbers:
		add_number(line[0], line[1])
	var buttons := [again, menu, quit]
	for button: Button in buttons:
		Style.style_button(button)
	Style.wrap_around(buttons)
	again.pressed.connect(leave.bind(""))
	menu.pressed.connect(leave.bind(MENU))
	quit.pressed.connect(get_tree().quit)
	choices.hide()
	var lights := player.get_node_or_null("Headlights") as SpotLight3D
	if lights:
		lights.light_specular = 0.05   # from the front they would shine too brightly on the road
	move_camera(0.0)
	camera.make_current()

	# A short dark flash hides the jump to the new camera. Then everything comes one after the other.
	var film := create_tween()
	film.tween_property(black, "color:a", 0.0, 0.6)
	film.tween_interval(0.5)
	film.tween_property(info_label, "modulate:a", 1.0, 0.3)
	for row: Control in table.get_children():
		film.tween_property(row, "modulate:a", 1.0, 0.18)
	get_tree().create_timer(BUTTONS_AFTER).timeout.connect(show_buttons)


func show_buttons() -> void:
	if not is_inside_tree() or leaving:
		return
	choices.show()
	Style.slide_in([again, menu, quit])
	again.grab_focus()


func _process(delta: float) -> void:
	hint.text = "BEND: NEXT     BUTTON: SELECT" if InputManager.connected else "ARROWS: MOVE     ENTER: SELECT"
	move_camera(delta)


# Around the car, low above the road. It looks past the car, so the car is on the right side.
func move_camera(delta: float) -> void:
	circle += CIRCLE_SPEED * delta
	var car := player.get_global_transform_interpolated()
	var away := (car.basis * Vector3(sin(circle), 0.0, cos(circle))).normalized()
	var place := car.origin + away * DISTANCE + Vector3.UP * (1.05 + 0.25 * sin(circle * 2.0))
	var left := away.cross(Vector3.UP)   # the left side of the picture
	camera.look_at_from_position(place, car.origin + left * 1.55 + Vector3.UP * 0.45)
	# A bot that drives in front of the camera would hide your car
	for bot: Node3D in get_tree().get_nodes_in_group("bot_car"):
		bot.visible = bot.global_position.distance_to(place) > 5.0


# One line of the result: a grey name and a big white number
func add_number(label: String, number: String) -> void:
	var row := HBoxContainer.new()
	row.modulate.a = 0.0
	table.add_child(row)
	var left := Label.new()
	left.text = label
	left.custom_minimum_size.x = 210.0
	left.add_theme_font_size_override("font_size", 25)
	left.add_theme_color_override("font_color", Color(0.68, 0.7, 0.75))
	row.add_child(left)
	var right := Label.new()
	right.text = number
	right.add_theme_font_size_override("font_size", 31)
	row.add_child(right)


# R starts again, as before
func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_pressed() and event.physical_keycode == KEY_R:
		leave("")


# Fade to black, then race again ("") or go to another scene
func leave(scene: String) -> void:
	if leaving:
		return
	leaving = true
	loading.show()
	var fade := create_tween()
	fade.tween_property(black, "color:a", 1.0, 0.35)
	fade.tween_interval(0.1)
	await fade.finished
	if scene == "":
		get_tree().reload_current_scene()
	else:
		get_tree().change_scene_to_file(scene)
