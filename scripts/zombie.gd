extends Area3D
## A zombie on the road. It sways while it waits, shambles toward the player's car when the car
## gets close, and is thrown through the air when the car hits it. A hit calls GameState.damage().

const SKIN_SHADER := preload("res://assets/zombie/zombie_skin.gdshader")
const GRAVITY := 20.0
const DIFFICULTY_DAMAGE := {"easy": 0.5, "normal": 1.0, "hard": 1.5}

@export var damage := 20              ## health the car loses on a hit (Normal difficulty)
@export var notice_distance := 30.0   ## how close the car must be before the zombie walks at it
@export var walk_speed := 0.9         ## metres per second: a slow shamble
@export var turn_speed := 1.5         ## how fast it turns to face the car (radians per second)
@export var remove_after := 6.0       ## seconds a hit zombie stays on the road before it disappears
## The body model came with a simple can-shaped head, so we hide it and build a better one.
## Turn this off if you swap in a model that already has a good head.
@export var replace_head := true
@export var head_bone := "Skeleton_neck_joint_2"   ## the model's bone for the old head (hidden)
@export var neck_bone := "Skeleton_neck_joint_1"   ## the new head is attached here

enum State { WAITING, WALKING, HIT }

var state := State.WAITING
var player: Node3D
var fly_velocity := Vector3.ZERO
var spin := Vector3.ZERO
var ground_y := 0.0
var landed := false
var time_since_hit := 0.0

@onready var body: Node3D = $Body
@onready var model: Node3D = $Body/Model
@onready var blood: GPUParticles3D = $Blood
@onready var anim: AnimationPlayer = model.find_children("*", "AnimationPlayer", true, false)[0]


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	var look_seed := randf() * 100.0
	look_different(look_seed)
	if replace_head:
		build_head(look_seed)
	start_animation()


# Plays the walk animation on a loop. Any model works: it picks an animation called "walk",
# or the first one it finds.
func start_animation() -> void:
	var chosen: String = anim.get_animation_list()[0]
	for anim_name in anim.get_animation_list():
		if "walk" in anim_name.to_lower():
			chosen = anim_name
	anim.get_animation(chosen).loop_mode = Animation.LOOP_LINEAR
	anim.play(chosen)
	anim.seek(randf() * anim.current_animation_length, true)   # not all in step, like robots
	anim.speed_scale = randf_range(0.25, 0.35)                   # a slow sway while waiting


# Every zombie gets its own colours, stains and size
func look_different(look_seed: float) -> void:
	var material := make_skin(look_seed, false)
	material.set_shader_parameter("shirt_color",
			Color.from_hsv(randf(), randf_range(0.1, 0.35), randf_range(0.14, 0.32)))
	for mesh in model.find_children("*", "MeshInstance3D", true, false):
		mesh.material_override = material
	body.scale = Vector3.ONE * randf_range(0.95, 1.1)
	rotation.y = randf() * TAU


func make_skin(look_seed: float, head: bool) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = SKIN_SHADER
	material.set_shader_parameter("seed", look_seed)
	material.set_shader_parameter("head_mode", head)
	return material


# Hides the model's own head and builds a skull, jaw and sunken eyes on the neck instead.
# On this skeleton, the neck bone's -X points up and +Z points forward.
func build_head(look_seed: float) -> void:
	var skeleton: Skeleton3D = model.find_children("*", "Skeleton3D", true, false)[0]
	skeleton.set_bone_pose_scale(skeleton.find_bone(head_bone), Vector3.ONE * 0.01)
	var attach := BoneAttachment3D.new()
	attach.bone_name = neck_bone
	skeleton.add_child(attach)

	var head := Node3D.new()
	head.position = Vector3(-0.14, 0.0, 0.01)
	# Turn the head so "up" is up, then let it hang forward and to one side
	head.rotation = Vector3(0.0, 0.0, PI / 2.0)
	head.rotate_object_local(Vector3.RIGHT, randf_range(0.25, 0.45))
	head.rotate_object_local(Vector3.FORWARD, randf_range(-0.3, 0.3))
	attach.add_child(head)

	var skin := make_skin(look_seed, true)
	add_head_part(head, skin, 0.095, 0.24, Vector3.ZERO, Vector3(1.0, 1.0, 1.05))      # skull
	add_head_part(head, skin, 0.07, 0.11, Vector3(0, -0.075, 0.025), Vector3(0.9, 1, 1))  # jaw
	add_head_part(head, skin, 0.012, 0.03, Vector3(0, -0.01, 0.1), Vector3(1, 1, 1.4))   # nose
	var socket := StandardMaterial3D.new()
	socket.albedo_color = Color(0.03, 0.02, 0.02)
	socket.roughness = 0.9
	var eye := StandardMaterial3D.new()
	eye.albedo_color = Color(0.75, 0.72, 0.55)
	eye.emission_enabled = true
	eye.emission = Color(0.55, 0.5, 0.3)
	eye.emission_energy_multiplier = 0.6   # a faint dead glow, visible in the dark
	for side in [-0.035, 0.035]:
		add_head_part(head, socket, 0.024, 0.036, Vector3(side, 0.02, 0.078), Vector3.ONE)
		add_head_part(head, eye, 0.011, 0.022, Vector3(side, 0.02, 0.092), Vector3.ONE)


func add_head_part(parent: Node3D, material: Material, radius: float, height: float,
		place: Vector3, stretch: Vector3) -> void:
	var sphere := SphereMesh.new()
	sphere.radius = radius
	sphere.height = height
	sphere.radial_segments = 24
	sphere.rings = 12
	var part := MeshInstance3D.new()
	part.mesh = sphere
	part.material_override = material
	part.position = place
	part.scale = stretch
	parent.add_child(part)


func _physics_process(delta: float) -> void:
	if state == State.HIT:
		fly(delta)
	else:
		follow_player(delta)


func follow_player(delta: float) -> void:
	if player == null or not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("player_car") as Node3D
		return
	var to_player := player.global_position - global_position
	to_player.y = 0.0
	if to_player.length() > notice_distance:
		if state == State.WALKING:
			state = State.WAITING
			anim.speed_scale = 0.3
		return
	if state == State.WAITING:
		state = State.WALKING
		# Legs move in step with the walking speed: slow for shamblers, fast for runners
		anim.speed_scale = walk_speed * randf_range(0.6, 0.75)
	# Turn slowly toward the car, then shuffle forward (the model faces its +Z direction)
	var wanted := atan2(to_player.x, to_player.z)
	rotation.y = rotate_toward(rotation.y, wanted, turn_speed * delta)
	global_position += global_transform.basis.z * walk_speed * delta


func _on_body_entered(hit_body: Node3D) -> void:
	if state == State.HIT or not hit_body.is_in_group("player_car"):
		return
	state = State.HIT
	set_deferred("monitoring", false)
	GameState.damage(roundi(damage * DIFFICULTY_DAMAGE.get(GameState.difficulty, 1.0)))

	# Throw the body away from the car: faster car, bigger throw
	var car_velocity := Vector3.ZERO
	if hit_body is CharacterBody3D:
		car_velocity = (hit_body as CharacterBody3D).velocity
	var away := global_position - hit_body.global_position
	away.y = 0.0
	var car_speed := car_velocity.length()
	fly_velocity = car_velocity * 0.8 + away.normalized() * 3.0 + Vector3.UP * (3.0 + car_speed * 0.12)
	spin = Vector3(randf_range(-9.0, -5.0), randf_range(-3.0, 3.0), randf_range(-5.0, 5.0))
	ground_y = global_position.y

	# The car loses some speed, as if it really hit something
	if "speed" in hit_body:
		hit_body.speed *= 0.8

	anim.speed_scale = 0.0   # freeze the pose, like a limp body
	blood.restart()
	flash_screen()


func fly(delta: float) -> void:
	time_since_hit += delta
	if not landed:
		fly_velocity.y -= GRAVITY * delta
		global_position += fly_velocity * delta
		body.rotation += spin * delta
		if global_position.y <= ground_y and fly_velocity.y < 0.0:
			land()
	elif time_since_hit > remove_after:
		# Sink into the road and disappear
		global_position.y -= 0.4 * delta
		if time_since_hit > remove_after + 2.0:
			queue_free()


func land() -> void:
	landed = true
	global_position.y = ground_y
	body.rotation = Vector3(-PI / 2.0, body.rotation.y, 0.0)   # lying on its back
	body.position.y = 0.15
	add_blood_pool()


func add_blood_pool() -> void:
	var gradient := Gradient.new()
	gradient.set_color(0, Color(0.25, 0.01, 0.01, 0.95))
	gradient.set_color(1, Color(0.15, 0.0, 0.0, 0.0))
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(0.5, 0.0)
	var pool := Decal.new()
	pool.texture_albedo = texture
	pool.size = Vector3(1.8, 1.0, 1.8)
	pool.modulate = Color(1, 1, 1, 0)
	add_child(pool)
	create_tween().tween_property(pool, "modulate:a", 1.0, 1.5)


# A quick red flash over the whole screen when the car hits a zombie
func flash_screen() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 50
	var rect := ColorRect.new()
	rect.color = Color(0.55, 0.0, 0.0, 0.35)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(rect)
	get_tree().root.add_child(layer)
	var tween := layer.create_tween()
	tween.tween_property(rect, "color:a", 0.0, 0.5)
	tween.tween_callback(layer.queue_free)
