extends "res://scripts/city/city_race.gd"
# The race on the street with the wide bends: the same rules, measured along this road

const Street = preload("res://scripts/street/street_layout.gd")


func _ready() -> void:
	track = Street
	super()


func metres_left(car: Node3D) -> float:
	return Street.route_length() - car.progress
