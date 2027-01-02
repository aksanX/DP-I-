@tool
extends Node3D
# Keeps the roadside going for the whole race. There are only 4 pieces of roadside.
# When the car has passed one, it jumps to the front. This is much faster than one huge map.

const Tools = preload("res://scripts/build_tools.gd")
const PIECE = preload("res://scenes/road_piece.tscn")
const COUNT := 4
const KEEP_BEHIND := 140.0   # a piece moves when its middle is this far behind the camera

var pieces: Array[Node3D] = []


func _ready() -> void:
	for i in COUNT:
		var piece: Node3D = PIECE.instantiate()
		piece.set_meta("number", i)
		piece.position.z = -i * Tools.PIECE_LENGTH
		piece.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF   # pieces jump, they never slide
		add_child(piece)
		pieces.append(piece)


func _process(_delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null or Engine.is_editor_hint():
		return
	var all := COUNT * Tools.PIECE_LENGTH
	for piece in pieces:
		var behind := piece.global_position.z - camera.global_position.z
		if behind > KEEP_BEHIND:
			piece.position.z -= all
		elif behind < KEEP_BEHIND - all:   # also works when the car goes back
			piece.position.z += all
