extends "res://scripts/hud.gd"
# Procheta's HUD (hud.gd) in the city: the same speedometer, buttons, nitro, racer list and
# pause menu. What changes:
#   - the racer list is sorted by metres left to the finish along the streets
#   - a GPS line under the timer tells you where to turn: "TURN RIGHT  120 m"
# The round map itself is drawn by city_map.gd.

const City = preload("res://scripts/city/city_layout.gd")
const TURN_SOON := 90.0   # metres: the instruction turns yellow this close to the turn

var gps := Label.new()
var gps_time := 0.0


func _ready() -> void:
	super()
	var look := LabelSettings.new()
	look.font_size = 30
	look.font_color = Color(0.4, 1.0, 0.5)
	look.outline_size = 10
	look.outline_color = Color(0, 0, 0, 0.8)
	gps.label_settings = look
	gps.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	gps.set_anchors_preset(Control.PRESET_CENTER_TOP)
	gps.offset_left = -300.0
	gps.offset_right = 300.0
	gps.offset_top = 104.0
	gps.offset_bottom = 146.0
	gps.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(gps)


func _process(delta: float) -> void:
	super(delta)
	gps_time -= delta
	if gps_time <= 0.0:
		gps_time = 0.1
		show_gps()


func show_gps() -> void:
	if race.state != race.State.RACING:
		gps.text = ""
		return
	var place := player.global_position
	var path := City.gps_path(place)
	if path.size() < 2:
		gps.text = ""
		return

	# Facing away from the way to go?
	var forward := -player.global_transform.basis.z
	var first := path[1] - path[0]
	if first.length() > 5.0 and Vector2(forward.x, forward.z).dot(Vector2(first.x, first.z).normalized()) < -0.5:
		show_instruction("TURN AROUND", 0.0, true)
		return

	# The first corner where the way goes left or right
	for i in range(1, path.size() - 1):
		var before := (path[i] - path[i - 1]).normalized()
		var after := (path[i + 1] - path[i]).normalized()
		var side := before.x * after.z - before.z * after.x   # + = right, - = left
		if absf(side) > 0.5:
			var metres := Vector2(place.x, place.z).distance_to(Vector2(path[i].x, path[i].z))
			show_instruction("TURN RIGHT  >>" if side > 0.0 else "<<  TURN LEFT", metres, metres < TURN_SOON)
			return
	show_instruction("FINISH", City.remaining(place), false)


func show_instruction(text: String, metres: float, soon: bool) -> void:
	gps.text = text if metres <= 0.0 else "%s   %d m" % [text, int(metres)]
	gps.label_settings.font_color = Color(1.0, 0.85, 0.2) if soon else Color(0.4, 1.0, 0.5)


# As in hud.gd, but sorted by metres left along the streets. + means that car is in front.
# Cars that already crossed the finish line stay on top, in the order they finished.
func show_racers() -> void:
	var cars: Array[Node] = map.bots.duplicate()
	cars.append(player)
	var metres := {}
	for car in cars:
		var finished: int = race.finished_bots.find(car)
		metres[car] = -1000.0 + finished if finished >= 0 else City.remaining(car.global_position)
	cars.sort_custom(func(a, b): return metres[a] < metres[b])
	for i in cars.size():
		var you := cars[i] == player
		var text := "  %d   %s" % [i + 1, "You" if you else cars[i].racer_name]
		if race.finished_bots.has(cars[i]):
			text += "   finished"
		elif not you:
			text += "   %+d m" % int(metres[player] - metres[cars[i]])
		rows[i].text = text
		rows[i].add_theme_stylebox_override("normal", you_box if you else bot_box)
