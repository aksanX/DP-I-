@tool
extends Node3D
# Thin mist that drifts slowly over the road

const Tools = preload("res://scripts/build_tools.gd")


func _ready() -> void:
	add_mist()


func add_mist() -> void:
	var soft := Gradient.new()   # solid in the middle, see-through at the edge
	soft.set_color(0, Color.WHITE)
	soft.set_color(1, Color(1, 1, 1, 0))
	soft.add_point(0.4, Color(1, 1, 1, 0.35))
	var picture := GradientTexture2D.new()
	picture.gradient = soft
	picture.fill = GradientTexture2D.FILL_RADIAL
	picture.fill_from = Vector2(0.5, 0.5)
	picture.fill_to = Vector2(1.0, 0.5)

	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.billboard_keep_scale = true
	material.vertex_color_use_as_albedo = true
	material.albedo_color = Color(0.5, 0.5, 0.5, 0.07)
	material.albedo_texture = picture
	material.proximity_fade_enabled = true        # no hard line where mist meets the road
	material.proximity_fade_distance = 1.5
	material.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	material.distance_fade_min_distance = 12.0    # no mist close to the camera
	material.distance_fade_max_distance = 35.0

	var mist := CPUParticles3D.new()
	mist.mesh = QuadMesh.new()
	mist.mesh.size = Vector2(12.0, 1.8)
	mist.mesh.material = material
	mist.amount = int(Tools.PIECE_LENGTH * 0.2)
	mist.local_coords = true      # the mist moves together with its road piece
	mist.lifetime = 14.0
	mist.preprocess = 14.0        # the mist is already there when the game starts
	mist.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	mist.emission_box_extents = Vector3(18.0, 0.3, Tools.PIECE_LENGTH / 2.0)
	mist.position.y = 0.6
	mist.direction = Vector3.RIGHT
	mist.spread = 30.0
	mist.gravity = Vector3.ZERO
	mist.initial_velocity_min = 0.2
	mist.initial_velocity_max = 0.6
	mist.scale_amount_min = 0.7
	mist.scale_amount_max = 1.6
	var fade := Gradient.new()    # fade in, then fade out
	fade.set_color(0, Color(1, 1, 1, 0))
	fade.set_color(1, Color(1, 1, 1, 0))
	fade.add_point(0.5, Color.WHITE)
	mist.color_ramp = fade
	add_child(mist)
