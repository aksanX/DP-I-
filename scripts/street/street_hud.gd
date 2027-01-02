extends "res://scripts/city/city_hud.gd"
# The same screen as in the city. The line under the timer shows how far the finish is.


func show_gps() -> void:
	if race.state != race.State.RACING:
		gps.text = ""
	elif absf(angle_difference(player.heading, player.road_was)) > PI / 2.0:
		show_instruction("TURN AROUND", 0.0, true)
	else:
		show_instruction("FINISH", race.metres_left(player), false)
