extends Control
# "How to play" with the ESP32. The opening screen shows it once, and again from the menu.

signal closed

const Style = preload("res://scripts/menu_style.gd")
const CONNECTED := Color(0.35, 0.95, 0.5)
const MISSING := Color(1.0, 0.75, 0.25)

var tilt_works := false   # the tilt sensor has sent something, so it is connected
var tilt_text := ""

@onready var title: Control = $Title
@onready var status: Label = $Status
@onready var next: Button = $Next
@onready var tilt_card: Control = $Tilt


func _ready() -> void:
	hide()
	tilt_text = tilt_card.details
	Style.style_button(next)
	next.pressed.connect(close)


func open() -> void:
	show()
	title.start()
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.3)
	next.grab_focus()


func close() -> void:
	hide()
	closed.emit()


func _process(_delta: float) -> void:
	if not visible:
		return
	var ready_to_play: bool = InputManager.connected
	status.text = "CONTROLLER CONNECTED. TRY IT NOW!" if ready_to_play else "CONTROLLER NOT FOUND. TURN IT ON AND JOIN ITS WI-FI: BLITZ29"
	status.add_theme_color_override("font_color", CONNECTED if ready_to_play else MISSING)
	next.text = "PRESS THE BUTTON" if ready_to_play else "CONTINUE"

	# Without the tilt sensor the keyboard steers, so the card has to say that
	tilt_works = tilt_works or (ready_to_play and InputManager.roll != 0.0)
	tilt_card.details = tilt_text if tilt_works or not ready_to_play else "The tilt sensor is not connected yet. Use the A and D keys."
