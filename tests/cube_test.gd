extends MeshInstance3D
## Cube test for BLITZ29: rotates with yaw,pitch,roll sent by the ESP32 over Wi-Fi (UDP).
## With no ESP32 connected, the arrow keys rotate it instead (for testing the game side).

const PORT := 4210                 # must match PORT in the ESP32 firmware
var udp := PacketPeerUDP.new()
var yaw := 0.0
var pitch := 0.0
var roll := 0.0
var time_since_message := 99.0
var was_connected := false

func _ready() -> void:
	if udp.bind(PORT) != OK:       # start listening at "door" 4210
		push_error("Could not listen on port %d" % PORT)

func _process(delta: float) -> void:
	time_since_message += delta

	# 1. Read every message the ESP32 sent, e.g. "12.5,-8.1,20.3"
	while udp.get_available_packet_count() > 0:
		var parts := udp.get_packet().get_string_from_ascii().strip_edges().split(",")
		if parts.size() == 3:
			yaw = parts[0].to_float()
			pitch = parts[1].to_float()
			roll = parts[2].to_float()
			time_since_message = 0.0

	var connected := time_since_message < 0.5   # no message for 0.5 s = not connected
	if connected != was_connected:
		was_connected = connected
		print("ESP32 connected" if connected else "ESP32 disconnected")

	# 2. No ESP32? Use the arrow keys instead
	if not connected:
		if Input.is_key_pressed(KEY_LEFT):
			yaw += 90 * delta
		if Input.is_key_pressed(KEY_RIGHT):
			yaw -= 90 * delta
		if Input.is_key_pressed(KEY_UP):
			pitch -= 90 * delta
		if Input.is_key_pressed(KEY_DOWN):
			pitch += 90 * delta

	# 3. Apply the angles: X = pitch, Y = yaw, Z = roll
	rotation_degrees = Vector3(pitch, yaw, roll)
