extends "res://scripts/race.gd"
# Procheta's race (race.gd) in the city: the same 3-2-1-GO, timer, perfect start, labels,
# start line and checkered finish gate. What changes:
#   - the finish gate stands on the last street of the city route, turned to face it
#   - "how far to the finish" is measured along the streets (the GPS), not straight along -Z

const City = preload("res://scripts/city/city_layout.gd")
const FINISH_RADIUS := 1.5   # metres: closer than this to the finish line counts as crossing it

var track: GDScript = City   # the street race (street_race.gd) uses another road here


func _ready() -> void:
	start_z = player.position.z
	bots = get_tree().get_nodes_in_group("bot_car")
	for bot in bots:
		bot.player = player
		bot.can_drive = false
	player.can_drive = false
	small_label.text = ""
	add_line_on_road(start_z - 2.6, 1)   # the start street goes along -Z, like the highway
	add_finish(track.finish_point(), track.finish_direction())
	show_numbers()


# race.gd draws its finish line and gate across x at a given z. We draw them at zero,
# then move them onto the city street, turned to face the way the cars come from.
func add_finish(place: Vector3, direction: Vector3) -> void:
	var first := get_child_count()
	add_line_on_road(0.0, 4)
	add_finish_gate(0.0)
	var parts: Array[Node] = []
	for i in range(first, get_child_count()):
		parts.append(get_child(i))
	var gate := Node3D.new()
	gate.name = "FinishGate"
	add_child(gate)
	gate.transform = Transform3D(Basis.looking_at(direction, Vector3.UP), place)
	for part in parts:
		part.reparent(gate, false)


func check_finish() -> void:
	# The player is checked first, so a bot just behind us cannot steal the place
	if metres_left(player) <= FINISH_RADIUS:
		var place := player_place()
		var seconds := RACE_TIME - time_left
		end_race(State.FINISHED, "YOU WIN" if place == 1 else "FINISHED %s" % place_name(place), "Time: %.1f s" % seconds)
		race_finished.emit(place, seconds)
		return

	for bot in bots:
		if metres_left(bot) <= FINISH_RADIUS and not finished_bots.has(bot):
			finished_bots.append(bot)

	if time_left <= 0.0:
		end_race(State.TIME_UP, "TIME'S UP", "%d m left to the finish" % int(metres_left(player)))
		time_is_up.emit()


func metres_to_finish() -> int:
	return maxi(int(metres_left(player)), 0)


func distance_of(car: Node3D) -> float:
	return track.route_length() - metres_left(car)


# 1 = first. Counts the bots that finished already or are closer to the finish.
func player_place() -> int:
	var mine := metres_left(player)
	var place := 1
	for bot in bots:
		if finished_bots.has(bot) or metres_left(bot) < mine:
			place += 1
	return place


func metres_left(car: Node3D) -> float:
	return City.remaining(car.global_position)
