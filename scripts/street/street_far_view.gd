extends "res://scripts/far_view.gd"
# The hills and the radio tower of the highway. This road goes in every direction,
# so the hills follow the camera in every direction, and the tower stands behind the end.

const Street = preload("res://scripts/street/street_layout.gd")


func _ready() -> void:
	super()
	tower_light.get_parent().position = Street.route_point(Street.full_length() + 60.0, 45.0)


func _process(delta: float) -> void:
	super(delta)
	var camera := get_viewport().get_camera_3d()
	if camera:
		var place := camera.get_global_transform_interpolated().origin
		hills.global_position = Vector3(place.x, 0.0, place.z)
