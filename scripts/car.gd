extends MeshInstance3D

var speed := 15.0

func _process(delta: float) -> void:
	print(position)
	if Input.is_action_pressed("accelerate"):
		position.z -= speed * delta
	if Input.is_action_pressed("reverse"):
		position.z += speed * delta
	if Input.is_action_pressed("steer_left"):
		position.x -= speed * delta
	if Input.is_action_pressed("steer_right"):
		position.x += speed * delta
			
