extends "res://scripts/buildings.gd"
# Procheta's abandoned apartment blocks (buildings.gd), placed around one city block.
# Her add_building() draws each building exactly as on the highway. Only the places are new:
# two buildings face each of the four streets around the block, and the middle stays an empty lot.

const City = preload("res://scripts/city/city_layout.gd")
const FROM_STREET := 38.0   # metres from the middle of the street to the middle of a building
const SPREAD := 30.0        # the two buildings on one side stand this far left and right of the middle


func _ready() -> void:
	random.seed = 21 + get_meta("number", 0) * 7

	# The same materials as buildings.gd sets up in its own _ready()
	glass.roughness = 0.3
	curtain.emission_enabled = true
	curtain.emission = Color(1.0, 0.6, 0.28)
	curtain.emission_energy_multiplier = 0.4
	var noise := NoiseTexture2D.new()
	noise.width = 256
	noise.height = 256
	noise.seamless = true
	noise.noise = FastNoiseLite.new()
	noise.noise.frequency = 0.02
	concrete.shader = preload("res://assets/building.gdshader")
	concrete.set_shader_parameter("concrete_color", preload("res://assets/textures/concrete_color.jpg"))
	concrete.set_shader_parameter("patches", noise)

	var to_street := City.STEP / 2.0 - FROM_STREET
	for face: Vector3 in [Vector3.FORWARD, Vector3.RIGHT, Vector3.BACK, Vector3.LEFT]:
		var along := face.cross(Vector3.UP)
		for side: float in [-1.0, 1.0]:
			var spot := face * to_street + along * (side * SPREAD + random.randf_range(-6.0, 6.0))
			# The front of her buildings is their +Z side, so turn that towards the street
			var angle := atan2(face.x, face.z) + random.randf_range(-0.08, 0.08)
			add_building(Transform3D(Basis(Vector3.UP, angle), spot))
	draw_parts()

	# The city has many more buildings than the highway, so far lamps switch off to save work
	for lamp: OmniLight3D in find_children("*", "OmniLight3D", true, false):
		lamp.distance_fade_enabled = true
		lamp.distance_fade_begin = 100.0
		lamp.distance_fade_length = 25.0
