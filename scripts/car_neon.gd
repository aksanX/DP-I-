@tool
extends Node3D
# Neon light under the car (underglow): thin tubes under the edges that light up the road

@export var neon_color := Color(0.1, 0.45, 1.0)   # change it in the Inspector
@export var brightness := 0.8

const SIDE := 0.72     # tubes: distance from the middle to the sides
const FRONT := -1.45
const BACK := 1.5
const HEIGHT := -0.13  # just above the road


func _ready() -> void:
	var tube := StandardMaterial3D.new()
	tube.albedo_color = neon_color
	tube.emission_enabled = true
	tube.emission = neon_color
	tube.emission_energy_multiplier = 1.6

	add_tube(Vector3(0.025, 0.025, 2.3), Vector3(-SIDE, HEIGHT, 0), tube)
	add_tube(Vector3(0.025, 0.025, 2.3), Vector3(SIDE, HEIGHT, 0), tube)
	add_tube(Vector3(1.1, 0.025, 0.025), Vector3(0, HEIGHT, BACK), tube)

	# The light itself. It is soft and only reaches the road around the car.
	for place in [Vector3(-SIDE, 0, -0.9), Vector3(SIDE, 0, -0.9), Vector3(-SIDE, 0, 0.8), Vector3(SIDE, 0, 0.8), Vector3(0, 0, BACK + 0.25), Vector3(0, 0, FRONT - 0.2)]:
		var light := OmniLight3D.new()
		light.position = place + Vector3(0, 0.02, 0)
		light.light_color = neon_color
		light.light_energy = brightness
		light.light_specular = 0.15
		light.omni_range = 1.9
		light.omni_attenuation = 1.3
		light.light_cull_mask = 1
		add_child(light)


func add_tube(size: Vector3, place: Vector3, material: Material) -> void:
	var box := MeshInstance3D.new()
	box.mesh = BoxMesh.new()
	box.mesh.size = size
	box.mesh.material = material
	box.position = place
	box.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(box)
