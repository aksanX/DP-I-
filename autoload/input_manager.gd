extends Node

var steer := 0.0      # -1 (right) .. 1 (left)
var throttle := 0.0   # -1 (reverse) .. 1 (forward)
var brake := 0.0      # 0 .. 1
var use_device := false

func _physics_process(_delta):
	if use_device:
		return  # later: the ESP32 reader fills these values
	steer = Input.get_axis("steer_right", "steer_left")
	throttle = Input.get_axis("reverse", "accelerate")
	brake = Input.get_action_strength("brake")
