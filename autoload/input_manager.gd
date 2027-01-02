extends Node


const PORT := 4210       
const TIMEOUT := 0.5      


const FLEX_FLAT := 2650.0
const FLEX_BENT := 1500.0

# The car reads these
var steer := 0.0      # -1 (right) .. 1 (left)
var throttle := 0.0   # -1 (reverse) .. 1 (forward)
var brake := 0.0      # 0 .. 1

# The HUD reads this
var connected := false

# Latest values from the ESP32
var flex := 0
var button := 0
var yaw := 0.0
var pitch := 0.0
var roll := 0.0

var _udp := PacketPeerUDP.new()
var _time_since_message := 99.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS   # keep listening while paused
	if _udp.bind(PORT) != OK:
		push_error("Could not listen on port %d. Is another copy of the game open?" % PORT)

func _physics_process(delta: float) -> void:
	_time_since_message += delta
	_read_messages()
	_update_connected()

	# The keyboard always works for steering and braking (no MPU yet)
	steer = Input.get_axis("steer_right", "steer_left")
	brake = Input.get_action_strength("brake")

	throttle = Input.get_axis("reverse", "accelerate")
	if connected and throttle == 0.0:
		throttle = maxf(_flex_to_throttle(flex), float(button))

func _read_messages() -> void:
	while _udp.get_available_packet_count() > 0:
		var text := _udp.get_packet().get_string_from_ascii().strip_edges()
		var parts := text.split(",")
		if parts.size() != 5:
			continue   
		flex = parts[0].to_int()
		button = parts[1].to_int()
		yaw = parts[2].to_float()
		pitch = parts[3].to_float()
		roll = parts[4].to_float()
		_time_since_message = 0.0

func _update_connected() -> void:
	var now_connected := _time_since_message < TIMEOUT
	if now_connected != connected:
		connected = now_connected
		print("ESP32 connected" if connected else "ESP32 disconnected")

func _flex_to_throttle(value: int) -> float:
	var amount := clampf(inverse_lerp(FLEX_FLAT, FLEX_BENT, float(value)), 0.0, 1.0)
	return amount if amount > 0.1 else 0.0   
