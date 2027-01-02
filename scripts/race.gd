extends Node3D
# Runs the race: 3-2-1-GO, the timer, your position, the finish line and the result

signal race_started
signal race_finished(place: int, seconds: float)
signal time_is_up
signal race_over   # the end screen appears. Everything else on the screen hides.

const Tools = preload("res://scripts/build_tools.gd")
const RACE_TIME := 60.0          # seconds you have to reach the finish line
const FINISH_DISTANCE := 2700.0  # metres from the start to the finish
const END_SCREEN = preload("res://scenes/end_screen.tscn")
const ROCKET_WINDOW := 0.6       # press gas this many seconds before GO for a perfect start

enum State { COUNTDOWN, RACING, FINISHED, TIME_UP, WRECKED }

@export var player: CharacterBody3D

var state := State.COUNTDOWN
var countdown := 3.99
var time_left := RACE_TIME
var start_z := 0.0
var top_speed := 0.0        # the fastest the player drove, in metres per second
var gas_time := 99.0   # seconds since the gas was pressed down
var bots: Array[Node] = []
var finished_bots: Array[Node] = []

@onready var timer_label: Label = $Screen/Timer
@onready var big_label: Label = $Screen/Big
@onready var small_label: Label = $Screen/Small


func _ready() -> void:
	start_z = player.position.z
	bots = get_tree().get_nodes_in_group("bot_car")
	for bot in bots:
		bot.player = player
		bot.finish_z = start_z - FINISH_DISTANCE
		bot.can_drive = false
	player.can_drive = false
	small_label.text = ""
	add_line_on_road(start_z - 2.6, 1)   # just in front of all the cars
	add_line_on_road(start_z - FINISH_DISTANCE, 4)
	add_finish_gate(start_z - FINISH_DISTANCE)
	show_numbers()


func _physics_process(delta: float) -> void:
	match state:
		State.COUNTDOWN:
			countdown -= delta
			gas_time = gas_time + delta if InputManager.throttle > 0.3 else 0.0
			big_label.text = str(int(countdown)) if countdown >= 1.0 else "GO!"
			if countdown < 1.0:
				start_race()
		State.RACING:
			time_left = maxf(time_left - delta, 0.0)
			top_speed = maxf(top_speed, player.speed)
			if time_left < RACE_TIME - 1.0:
				big_label.text = ""   # hide "GO!" after one second
			check_finish()
	show_numbers()


func start_race() -> void:
	state = State.RACING
	player.can_drive = true
	for bot in bots:
		bot.can_drive = true
	if gas_time > 0.0 and gas_time < ROCKET_WINDOW:
		player.rocket = player.ROCKET_SECONDS
		player.message.emit("PERFECT START!")
	# When the health is gone, the race is over too
	var health := get_parent().get_node_or_null("CarHealth")
	if health:
		health.use_end_screen = true
		GameState.car_destroyed.connect(car_wrecked)
	race_started.emit()


func car_wrecked() -> void:
	if state != State.RACING:
		return
	state = State.WRECKED
	player.can_drive = false
	await get_tree().create_timer(1.2).timeout   # first the car rolls for a moment
	end_race(State.WRECKED, "CAR WRECKED", "%d m left to the finish" % metres_to_finish())


func metres_to_finish() -> int:
	return maxi(int(FINISH_DISTANCE - distance_of(player)), 0)


func check_finish() -> void:
	# The player is checked first, so a bot just behind us cannot steal the place
	if distance_of(player) >= FINISH_DISTANCE:
		var place := player_place()
		end_race(State.FINISHED, "YOU WIN" if place == 1 else "FINISHED %s" % place_name(place), "Time: %.1f s" % (RACE_TIME - time_left))
		race_finished.emit(place, RACE_TIME - time_left)
		return

	for bot in bots:
		if distance_of(bot) >= FINISH_DISTANCE and not finished_bots.has(bot):
			finished_bots.append(bot)

	if time_left <= 0.0:
		end_race(State.TIME_UP, "TIME'S UP", "%d m left to the finish" % int(FINISH_DISTANCE - distance_of(player)))
		time_is_up.emit()


func end_race(new_state: State, title: String, details: String) -> void:
	state = new_state
	player.can_drive = false   # the car brakes by itself
	for bot in bots:
		bot.can_drive = false
	show_end_screen(title, details)


# The result in the same style as the opening screen (end_screen.gd)
func show_end_screen(title: String, details: String) -> void:
	$Screen.hide()
	# No more zombies now: the car just rolls out
	var zombies := get_parent().get_node_or_null("ZombieSpawner")
	if zombies:
		zombies.queue_free()
	var health := get_parent().get_node_or_null("CarHealth")
	if health:
		health.hide()
	race_over.emit()

	var end: CanvasLayer = END_SCREEN.instantiate()
	end.player = player
	end.result = title.to_upper()
	end.info = "%s RACE" % GameState.difficulty.to_upper()
	end.numbers = [
		["POSITION", ("%s OF %d" % [place_name(player_place()), bots.size() + 1]).to_upper()],
		["TIME", details.trim_prefix("Time: ").to_upper()] if state == State.FINISHED else ["METRES LEFT", str(details.to_int())],
		["TOP SPEED", "%d KM/H" % roundi(top_speed * 3.6)],
		["ZOMBIES HIT", str(GameState.zombies_hit)],
	]
	add_child(end)


func distance_of(car: Node3D) -> float:
	return start_z - car.position.z


# 1 = first. Counts how many bots are in front of the player.
func player_place() -> int:
	var place := 1
	for bot in bots:
		if finished_bots.has(bot) or bot.position.z < player.position.z:
			place += 1
	return place


func place_name(place: int) -> String:
	return ["1st", "2nd", "3rd"][place - 1] if place <= 3 else "%dth" % place


func show_numbers() -> void:
	timer_label.text = "%04.1f" % time_left
	timer_label.modulate = Color(1, 0.25, 0.2) if time_left <= 10.0 else Color.WHITE


# ---------- Start line and finish gate ----------

# A painted line. With more rows it becomes a black and white checkered line.
func add_line_on_road(z: float, rows: int) -> void:
	var size := 0.5
	var columns := int((Tools.HALF_WIDTH - 0.7) * 2.0 / size)
	var white := Tools.make_material(Color(0.6, 0.6, 0.57))
	var black := Tools.make_material(Color(0.02, 0.02, 0.02))
	var places := [[] as Array[Transform3D], [] as Array[Transform3D]]
	for row in rows:
		for column in columns:
			var place := Vector3((column - (columns - 1) / 2.0) * size, 0.03, z + row * size)
			places[(row + column) % 2 if rows > 1 else 0].append(Transform3D(Basis(), place))
	for i in 2:
		if not places[i].is_empty():
			var tile := PlaneMesh.new()
			tile.size = Vector2(size, size)
			tile.material = white if i == 0 else black
			Tools.add_copies(self, tile, places[i])


# A steel gate over the road, with a checkered board and bright lamps
func add_finish_gate(z: float) -> void:
	var steel := Tools.make_material(Color(0.25, 0.26, 0.27))
	steel.metallic = 0.7
	steel.roughness = 0.45
	var half := Tools.HALF_WIDTH + 0.9
	for side in [-1.0, 1.0]:
		for depth in [-0.35, 0.35]:
			Tools.add_box(self, Vector3(0.14, 7.0, 0.14), Vector3(side * half, 3.5, z + depth), steel)
		for i in 7:
			var bar := Tools.add_box(self, Vector3(0.06, 1.2, 0.06), Vector3(side * half, 0.5 + i, z), steel)
			bar.rotation.x = 0.62 if i % 2 == 0 else -0.62
	for y in [5.9, 7.0]:
		for depth in [-0.35, 0.35]:
			Tools.add_box(self, Vector3(half * 2.0 + 0.14, 0.12, 0.12), Vector3(0, y, z + depth), steel)

	var picture := Image.create(32, 2, false, Image.FORMAT_RGB8)
	for x in 32:
		for y in 2:
			picture.set_pixel(x, y, Color(0.85, 0.85, 0.82) if (x + y) % 2 == 0 else Color(0.02, 0.02, 0.02))
	var board := Tools.make_material(Color.WHITE)
	board.albedo_texture = ImageTexture.create_from_image(picture)
	board.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	board.emission_enabled = true
	board.emission_texture = board.albedo_texture
	board.emission_energy_multiplier = 0.5
	var sheet := MeshInstance3D.new()
	sheet.mesh = QuadMesh.new()
	sheet.mesh.size = Vector2(half * 2.0, 0.95)
	sheet.mesh.material = board
	sheet.position = Vector3(0, 6.45, z + 0.43)
	add_child(sheet)

	for x in [-4.0, 4.0]:
		var light := SpotLight3D.new()
		light.position = Vector3(x, 5.7, z)
		light.rotation_degrees.x = -90
		light.light_energy = 25.0
		light.spot_range = 10.0
		light.spot_angle = 60.0
		light.distance_fade_enabled = true
		light.distance_fade_begin = 250.0
		add_child(light)
