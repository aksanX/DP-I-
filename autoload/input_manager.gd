extends Node


const PORT := 4210       
const TIMEOUT := 0.5      


const FLEX_FLAT := 2650.0
const FLEX_BENT := 1500.0

# Steering with the ESP32: tilt the device left or right (roll, in degrees).
# The roll is always 0.0 until the MPU is wired, so until then only the keyboard steers.
const STEER_START := 6.0    # a smaller tilt does nothing, so a shaking hand drives straight
const STEER_FULL := 30.0    # tilted this far = the steering wheel is fully turned
const TILT_RIGHT := 1.0     # roll is + when tilted right. If the car turns the wrong way, write -1.0

# Menus with the ESP32: bend = move down, button = select, tilt = move up or down
const BEND_ON := 0.6       # bent this far = one step down
const BEND_OFF := 0.3      # straighten below this before the next step
const TILT_ON := 20.0      # degrees of pitch = one step (once the MPU sends angles)
const TILT_REPEAT := 0.4   # seconds between steps while the tilt is held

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

var _menu_active := false    # a menu button has focus and the ESP32 is connected
var _accept_held := false    # we sent "ui_accept" pressed and not released yet
var _button_stale := false   # the button was already down when the menu opened
var _bent := false
var _tilt_time := 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS   # keep listening while paused
	if _udp.bind(PORT) != OK:
		push_error("Could not listen on port %d. Is another copy of the game open?" % PORT)

func _physics_process(delta: float) -> void:
	_time_since_message += delta
	_read_messages()
	_update_connected()

	# The keyboard always works for steering and braking. Without a key, the tilt steers.
	steer = Input.get_axis("steer_right", "steer_left")
	if connected and steer == 0.0:
		steer = _roll_to_steer(roll)
	brake = Input.get_action_strength("brake")

	throttle = Input.get_axis("reverse", "accelerate")
	if connected and throttle == 0.0:
		throttle = maxf(_flex_to_throttle(flex), float(button))

	_update_menu_input(delta)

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


func _roll_to_steer(degrees: float) -> float:
	var amount := clampf(inverse_lerp(STEER_START, STEER_FULL, absf(degrees)), 0.0, 1.0)
	return -signf(degrees) * TILT_RIGHT * amount


# ---------- Menus with the ESP32 ----------
# Sends the same "ui_up", "ui_down" and "ui_accept" actions as the arrow keys and Enter,
# so every Godot menu works with the device without any changes to its code.
# Only while a menu button has focus, so it never gets in the way of driving.

func _update_menu_input(delta: float) -> void:
	var active := connected and get_viewport().gui_get_focus_owner() != null
	if active and not _menu_active:
		# A button or bend that is already held when a menu opens doesn't count
		_button_stale = button == 1
		_bent = _flex_to_throttle(flex) > BEND_OFF
		_tilt_time = TILT_REPEAT
	elif not active and _menu_active and _accept_held:
		_send_action("ui_accept", false)
	_menu_active = active
	if not active:
		return

	# Button: select the highlighted button. Pressed and released like the Enter key.
	var down := button == 1
	if not down:
		_button_stale = false
	if down and not _accept_held and not _button_stale:
		_send_action("ui_accept", true)
	elif not down and _accept_held:
		_send_action("ui_accept", false)

	# Flex: each bend moves one step down
	var bend := _flex_to_throttle(flex)
	if not _bent and bend > BEND_ON:
		_bent = true
		_tap("ui_down")
	elif _bent and bend < BEND_OFF:
		_bent = false

	# Tilt (MPU): move up or down, and keep moving while held
	if absf(pitch) > TILT_ON:
		_tilt_time -= delta
		if _tilt_time <= 0.0:
			_tap("ui_down" if pitch > 0.0 else "ui_up")
			_tilt_time = TILT_REPEAT
	else:
		_tilt_time = 0.0


func _send_action(action: String, pressed: bool) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = pressed
	Input.parse_input_event(event)
	if action == "ui_accept":
		_accept_held = pressed


func _tap(action: String) -> void:
	_send_action(action, true)
	_send_action(action, false)
