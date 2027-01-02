extends CanvasLayer
## Everything about the car's health on screen: the health bar, red damage at the screen edges,
## and the WRECKED screen when health reaches 0. Drop one into a race scene.
## Every race (and every restart) begins at full health.

const MENU_SCENE := "res://scenes/menu.tscn"

var player: Node3D
var use_end_screen := false   # race.gd turns this on: then the race shows its own end screen (end_screen.gd)
var start_position := Vector3.ZERO
var edge_damage := 0.0   # the damage the screen edges show: follows the real damage smoothly

@onready var edges: ColorRect = $DamageEdges
@onready var wrecked: ColorRect = $Wrecked
@onready var info: Label = $Wrecked/Box/Info
@onready var try_again_button: Button = $Wrecked/Box/TryAgain


func _ready() -> void:
	GameState.reset()   # a new race begins at full health
	GameState.car_destroyed.connect(_on_car_destroyed)
	try_again_button.pressed.connect(try_again)
	$Wrecked/Box/Menu.pressed.connect(go_to_menu)
	wrecked.hide()
	player = get_tree().get_first_node_in_group("player_car") as Node3D
	if player:
		start_position = player.global_position


func _process(delta: float) -> void:
	var damage := 1.0 - float(GameState.health) / GameState.MAX_HEALTH
	edge_damage = move_toward(edge_damage, damage, delta)
	var beat := 0.0
	if GameState.health > 0 and GameState.health <= 30:
		beat = pow(absf(sin(Time.get_ticks_msec() / 1000.0 * 2.6)), 8.0)   # short pulses, like a heartbeat
	edges.material.set_shader_parameter("damage", edge_damage)
	edges.material.set_shader_parameter("beat", beat)


func _on_car_destroyed() -> void:
	if use_end_screen:
		return
	if player and "can_drive" in player:
		player.can_drive = false   # the engine is dead: the car rolls to a stop
	await get_tree().create_timer(1.2).timeout
	var metres := 0
	if player:
		metres = roundi(player.global_position.distance_to(start_position))
	info.text = "The zombies got you.\nZombies hit: %d     Distance: %d m" % [GameState.zombies_hit, metres]
	wrecked.show()   # no keyboard focus on purpose: Space (brake) would press the button by accident


func try_again() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()   # _ready runs again and resets the health


func go_to_menu() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file(MENU_SCENE)
