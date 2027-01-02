extends "res://scripts/far_view.gd"
# Procheta's hills on the horizon (far_view.gd), moved around the whole city.
# On the highway the hills follow the car forward. The city is big in every direction,
# so here they stay still: a wider ring around the middle of the city, just outside it.

const City = preload("res://scripts/city/city_layout.gd")


func _ready() -> void:
	super()
	var middle := City.middle()
	hills.position = Vector3(middle.x, 0.0, middle.z)
	hills.scale = Vector3(2.6, 1.6, 2.6)


func _process(delta: float) -> void:
	# Only the blinking tower light from far_view.gd. The hills do not move.
	time += delta
	var on := fmod(time, 2.4) < 1.2
	tower_light.visible = on
	tower_bulb.visible = on
