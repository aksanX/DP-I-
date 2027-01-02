extends Node3D
# Tyre smoke and dark tyre marks on the road while the car drifts

const WHEELS: Array[Vector3] = [Vector3(-0.62, -0.2, 1.15), Vector3(0.62, -0.2, 1.15)]   # back wheels
const MARKS := 300          # the oldest marks are used again, so this never gets slow
const MARK_LENGTH := 0.7    # metres
const ROAD_HEIGHT := 0.045

var smoke: Array[CPUParticles3D] = []
var marks := MultiMesh.new()
var next_mark := 0
var last: Array[Vector3] = [Vector3.INF, Vector3.INF]

@onready var car: CharacterBody3D = get_parent()


func _ready() -> void:
	for wheel in WHEELS:
		var cloud := make_smoke()
		cloud.position = wheel + Vector3(0, 0.35, 0.2)
		add_child(cloud)
		smoke.append(cloud)
	make_marks()


func _physics_process(_delta: float) -> void:
	var sliding: bool = car.drift > 0.35 and car.is_on_floor()
	for i in 2:
		smoke[i].emitting = sliding
		var wheel := car.global_transform * WHEELS[i]
		wheel.y = ROAD_HEIGHT
		if not sliding:
			last[i] = Vector3.INF
		elif last[i] == Vector3.INF:
			last[i] = wheel
		elif wheel.distance_to(last[i]) > MARK_LENGTH:
			add_mark(last[i], wheel)
			last[i] = wheel


func add_mark(from: Vector3, to: Vector3) -> void:
	var length := from.distance_to(to)
	var turn := Basis.looking_at(to - from, Vector3.UP) * Basis.from_scale(Vector3(1, 1, length * 1.1))
	marks.set_instance_transform(next_mark, Transform3D(turn, (from + to) / 2.0))
	next_mark = (next_mark + 1) % MARKS


func make_marks() -> void:
	var rubber := StandardMaterial3D.new()
	rubber.albedo_color = Color(0.01, 0.01, 0.01, 0.6)
	rubber.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rubber.roughness = 0.8
	var strip := PlaneMesh.new()
	strip.size = Vector2(0.2, 1.0)
	strip.material = rubber
	marks.transform_format = MultiMesh.TRANSFORM_3D
	marks.mesh = strip
	marks.instance_count = MARKS
	for i in MARKS:
		marks.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3(0, -50, 0)))
	var node := MultiMeshInstance3D.new()
	node.multimesh = marks
	node.top_level = true   # the marks stay on the road
	node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3(-5000, -60, -5000), Vector3(10000, 70, 10000))
	add_child(node)


func make_smoke() -> CPUParticles3D:
	var soft := Gradient.new()   # solid in the middle, see-through at the edge
	soft.set_color(0, Color.WHITE)
	soft.set_color(1, Color(1, 1, 1, 0))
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
	material.albedo_color = Color(0.55, 0.56, 0.6, 0.35)
	material.albedo_texture = picture
	material.proximity_fade_enabled = true
	material.proximity_fade_distance = 1.2

	var cloud := CPUParticles3D.new()
	cloud.mesh = QuadMesh.new()
	cloud.mesh.size = Vector2(1.3, 1.3)
	cloud.mesh.material = material
	cloud.emitting = false
	cloud.amount = 60
	cloud.lifetime = 0.9
	cloud.direction = Vector3(0, 0.6, 1)
	cloud.spread = 35.0
	cloud.gravity = Vector3(0, 0.6, 0)
	cloud.initial_velocity_min = 0.5
	cloud.initial_velocity_max = 2.0
	cloud.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	cloud.emission_sphere_radius = 0.25
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.3))
	grow.add_point(Vector2(1, 1))
	cloud.scale_amount_curve = grow
	cloud.scale_amount_min = 1.0
	cloud.scale_amount_max = 2.0
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0.9))
	fade.set_color(1, Color(1, 1, 1, 0))
	cloud.color_ramp = fade
	return cloud
