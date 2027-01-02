extends Node3D
# The moving scene behind the menu: our cars race through the night, and the camera changes
# between three shots, like in a film. Nothing here can be driven, it is only for looks.

signal cut   # the camera jumps to the next shot. menu.gd lets the title flicker then.

const Tools = preload("res://scripts/build_tools.gd")
const CAR_MODEL = preload("res://assets/sports_car.glb")
const NEON = preload("res://scripts/car_neon.gd")
const SPEED := 34.0          # metres per second
const WHEEL_RADIUS := 0.283
const SHOT_SECONDS := 8.0
const LOOP_START := -250.0
const LOOP_LENGTH := 2400.0  # the roadside repeats, so jumping back this far cannot be seen

# Each shot, measured from the car: camera at the start, camera at the end, where it looks, field of view.
# It looks a little beside the car, so the car is on the right and the menu has space on the left.
const SHOTS := [
	[Vector3(-2.9, 1.0, 6.4), Vector3(-2.2, 0.8, 5.6), Vector3(-1.7, 0.6, -1.5), 42.0],   # from behind
	[Vector3(-6.4, 0.5, -2.6), Vector3(-6.2, 0.6, -0.6), Vector3(0.0, 0.6, -1.7), 42.0],   # from the side, low
	[Vector3(-2.4, 0.55, -6.4), Vector3(-1.3, 0.8, -5.4), Vector3(1.5, 0.5, 0.0), 42.0],    # from the front
]

var shot := 0
var shot_time := 0.0
var time := 0.0
var hero: Node3D
var others: Array[Node3D] = []
var wheels := []             # every turning part, with its normal place and the middle of its wheel

@onready var camera: Camera3D = $Camera


func _ready() -> void:
	# We move the cars every frame ourselves, so Godot must not smooth them a second time
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	hero = make_car(Color(0.66, 0.01, 0.018), true)
	hero.position = Vector3(0, 0.25, LOOP_START)
	others.append(make_car(Color(0.55, 0.56, 0.58), false))
	others.append(make_car(Color(0.02, 0.07, 0.22), false))
	move_everything(0.0)


func _process(delta: float) -> void:
	move_everything(delta)


func move_everything(delta: float) -> void:
	time += delta
	hero.position.z -= SPEED * delta
	if hero.position.z < LOOP_START - LOOP_LENGTH:
		hero.position.z += LOOP_LENGTH
	hero.position.x = sin(time * 0.5) * 0.5
	hero.rotation.y = -cos(time * 0.5) * 0.012

	# One car in front and one behind, slowly fighting for the lead
	others[0].position = hero.position + Vector3(4.0 - hero.position.x, 0, -13.0 + sin(time * 0.4) * 4.0)
	others[1].position = hero.position + Vector3(4.0 - hero.position.x, 0, 12.0 + sin(time * 0.33 + 2.0) * 4.0)

	# Spin the wheels. They turn around the axle in the middle of the tyre.
	var turned := Basis(Vector3.RIGHT, fposmod(time * SPEED / WHEEL_RADIUS, TAU))
	for wheel in wheels:
		var middle: Vector3 = wheel.middle
		wheel.part.transform = wheel.place * Transform3D(turned, middle - turned * middle)

	shot_time += delta
	if shot_time >= SHOT_SECONDS:
		shot_time = 0.0
		shot = (shot + 1) % SHOTS.size()
		cut.emit()

	var s: Array = SHOTS[shot]
	var moved := smoothstep(0.0, 1.0, shot_time / SHOT_SECONDS)
	var car_place := Vector3(0.0, hero.position.y, hero.position.z)
	var shake := Vector3(sin(time * 17.0), sin(time * 23.0), 0.0) * 0.006
	camera.fov = s[3]
	camera.look_at_from_position(car_place + s[0].lerp(s[1], moved) + shake, car_place + s[2])


func make_car(color: Color, with_neon: bool) -> Node3D:
	var car := Node3D.new()
	add_child(car)
	var model: Node3D = CAR_MODEL.instantiate()
	model.rotation.y = PI
	model.position.y = -0.08
	car.add_child(model)
	Tools.paint_car(model, color, 1)
	find_wheels(model)
	if with_neon:
		var neon := Node3D.new()
		neon.set_script(NEON)
		car.add_child(neon)
		# A soft lamp beside the camera, so the red paint shines
		var soft := OmniLight3D.new()
		soft.position = Vector3(-3.5, 2.2, 1.0)
		soft.light_energy = 2.2
		soft.omni_range = 8.0
		soft.light_specular = 0.4
		car.add_child(soft)

	for x in [-0.55, 0.55]:
		var lamp := SpotLight3D.new()
		lamp.position = Vector3(x, 0.25, -1.9)
		lamp.rotation_degrees.x = -5.0
		lamp.light_color = Color(1, 0.95, 0.8)
		lamp.light_energy = 7.0
		lamp.light_specular = 0.1   # no white glare on the road
		lamp.spot_range = 35.0
		lamp.spot_angle = 30.0
		car.add_child(lamp)
	return car


# In the car model the wheel parts are called WH_FL..., WH_RR... and so on.
# The "Textures" part is the brake behind the wheel, and that does not turn.
func find_wheels(model: Node3D) -> void:
	for part: MeshInstance3D in model.find_children("WH_*", "MeshInstance3D", true, false):
		if "Textures" in part.name:
			continue
		var tyre: MeshInstance3D = model.find_child(part.name.left(5) + "*Tire*", true, false)
		wheels.append({"part": part, "place": part.transform, "middle": tyre.get_aabb().get_center()})
