extends MeshInstance3D

func _process(delta: float) -> void:
	if InputManager.connected:
		rotation_degrees = Vector3(InputManager.pitch, InputManager.yaw, InputManager.roll)
		return
	if Input.is_key_pressed(KEY_LEFT):
		rotation_degrees.y += 90 * delta
	if Input.is_key_pressed(KEY_RIGHT):
		rotation_degrees.y -= 90 * delta
	if Input.is_key_pressed(KEY_UP):
		rotation_degrees.x -= 90 * delta
	if Input.is_key_pressed(KEY_DOWN):
		rotation_degrees.x += 90 * delta
