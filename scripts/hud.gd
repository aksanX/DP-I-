extends CanvasLayer
# Everything on the screen while racing: buttons, speedometer, mini map, list of racers, pause menu

@export var race: Node3D
@export var player: CharacterBody3D

const Style = preload("res://scripts/menu_style.gd")

var rows: Array[Label] = []
var you_box := StyleBoxFlat.new()
var bot_box := StyleBoxFlat.new()
var message_time := 0.0
var list_time := 0.0

@onready var gauge: Control = $Gauge
@onready var map: Control = $Map
@onready var left: Control = $Left
@onready var right: Control = $Right
@onready var gas: Control = $Gas
@onready var brake: Control = $Brake
@onready var pause_button: Control = $Pause
@onready var camera_button: Control = $Camera
@onready var lights_button: Control = $Lights
@onready var racers: VBoxContainer = $Racers
@onready var pause_menu: Control = $PauseMenu
@onready var message_label: Label = $Message


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS   # the menu must work while the game is paused
	pause_menu.hide()
	pause_button.pressed.connect(toggle_pause)
	camera_button.pressed.connect(next_camera)
	lights_button.pressed.connect(toggle_lights)
	$PauseMenu/Box/Resume.pressed.connect(toggle_pause)
	$PauseMenu/Box/Restart.pressed.connect(restart)
	$PauseMenu/Box/Quit.pressed.connect(get_tree().quit)
	for button: Button in [$PauseMenu/Box/Resume, $PauseMenu/Box/Restart, $PauseMenu/Box/Quit]:
		Style.style_button(button)
	race.race_over.connect(hide)   # the end screen takes over

	you_box.bg_color = Color(0.1, 0.42, 0.85, 0.75)
	bot_box.bg_color = Color(0.03, 0.04, 0.05, 0.55)
	message_label.text = ""
	player.message.connect(show_message)

	map.player = player
	map.bots = get_tree().get_nodes_in_group("bot_car")
	map.finish_z = player.position.z - race.FINISH_DISTANCE
	for i in map.bots.size() + 1:
		var row := Label.new()
		row.add_theme_font_size_override("font_size", 18)
		row.custom_minimum_size = Vector2(168, 24)
		row.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		racers.add_child(row)
		rows.append(row)


func _unhandled_key_input(event: InputEvent) -> void:
	if not visible or not event.is_pressed() or event.is_echo():
		return
	match event.physical_keycode:
		KEY_P, KEY_ESCAPE: toggle_pause()
		KEY_C: next_camera()
		KEY_L: toggle_lights()


func _process(delta: float) -> void:
	# The buttons glow with the real input, so they also react to the keyboard and the ESP32
	left.amount = maxf(InputManager.steer, 0.0)
	right.amount = maxf(-InputManager.steer, 0.0)
	gas.amount = maxf(InputManager.throttle, 0.0)
	brake.amount = maxf(InputManager.brake, maxf(-InputManager.throttle, 0.0))
	lights_button.amount = 0.6 if player.get_node("Headlights").visible else 0.0

	gauge.kmh = absf(player.speed) * 3.6
	gauge.gear = gear_name()

	# The list only changes a few times a second, which saves work and is easier to read
	list_time -= delta
	if list_time <= 0.0:
		list_time = 0.15
		show_racers()

	message_time -= delta
	if message_time <= 0.0:
		message_label.text = "SLIPSTREAM" if player.slipstream > 0.5 else ""


func show_message(text: String) -> void:
	message_label.text = text
	message_time = 1.6


# The car has no real gears. This shows the gear that fits the speed.
func gear_name() -> String:
	if player.speed < -0.2:
		return "R"
	if player.speed < 0.3:
		return "N"
	return str(clampi(int(player.speed / player.MAX_SPEED * 6.0) + 1, 1, 6))


# First place on top. Shows how many metres each bot is in front (+) or behind (-).
func show_racers() -> void:
	var cars: Array[Node] = map.bots.duplicate()
	cars.append(player)
	cars.sort_custom(func(a, b): return a.position.z < b.position.z)
	for i in cars.size():
		var you := cars[i] == player
		var text := "  %d   %s" % [i + 1, "You" if you else cars[i].racer_name]
		if not you:
			text += "   %+d m" % int(player.position.z - cars[i].position.z)
		rows[i].text = text
		rows[i].add_theme_stylebox_override("normal", you_box if you else bot_box)


func toggle_pause() -> void:
	get_tree().paused = not get_tree().paused
	pause_menu.visible = get_tree().paused
	if get_tree().paused:
		$PauseMenu/Box/Resume.grab_focus()


func restart() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()


func next_camera() -> void:
	player.get_node("Camera3D").next_view()


func toggle_lights() -> void:
	var lights: SpotLight3D = player.get_node("Headlights")
	lights.visible = not lights.visible
