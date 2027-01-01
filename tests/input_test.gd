extends Label

func _process(_delta: float) -> void:
	var status := "CONNECTED" if InputManager.connected else "keyboard mode"
	text = "ESP32: %s\n\n" % status
	text += "flex: %d\nbutton: %d\n" % [InputManager.flex, InputManager.button]
	text += "yaw: %.1f  pitch: %.1f  roll: %.1f\n\n" % [InputManager.yaw, InputManager.pitch, InputManager.roll]
	text += "throttle: %.2f\nsteer: %.2f\nbrake: %.2f" % [InputManager.throttle, InputManager.steer, InputManager.brake]
