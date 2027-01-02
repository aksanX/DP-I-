extends Node3D
## Keeps zombies coming for the whole race. Every few seconds it puts a zombie (sometimes a group)
## on the road ahead of the player's car, and removes the ones the car has left far behind.
## It gets harder the longer you drive, and on Hard difficulty. Drop one into any race scene.

const ZOMBIE := preload("res://scenes/zombie.tscn")
const DIFFICULTY_RATE := {"easy": 0.7, "normal": 1.0, "hard": 1.4}   # more zombies on Hard

@export var first_gap := 2.5          ## seconds between spawns at the start
@export var shortest_gap := 0.9       ## it never spawns faster than this
@export var harder_per_second := 0.02 ## the gap shrinks by this much every second you drive
@export var max_zombies := 25         ## never more than this many on the road at once
@export var ahead_seconds := 3.0      ## zombies appear where the car will be in about this many seconds
@export var min_ahead := 70.0         ## ...but never closer than this (metres)
@export var spread := 3.5             ## how far left or right of the car's path (metres)
@export var remove_behind := 40.0     ## zombies this far behind the car are removed
@export var group_chance := 0.25      ## chance that a spawn is a group of 2-4
@export var runner_chance := 0.15     ## chance that a zombie runs instead of shambling
@export var min_car_speed := 3.0      ## no spawning while the car stands still (the 3-2-1 countdown)

var player: Node3D
var zombies := []   # plain Array: it may hold zombies that were already freed
var next_spawn := 1.0   # seconds until the next spawn
var drive_time := 0.0   # seconds the car has been driving


func _physics_process(delta: float) -> void:
	if player == null or not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("player_car") as Node3D
		return
	remove_left_behind()

	# Only spawn while the car is driving forward
	if car_speed() < min_car_speed:
		return
	drive_time += delta
	next_spawn -= delta
	if next_spawn > 0.0:
		return
	if spawn_wave():
		next_spawn = current_gap()
	else:
		next_spawn = 0.3   # no good spot this time: try again very soon


# Seconds until the next spawn: shorter the longer you drive, and on Hard
func current_gap() -> float:
	var rate: float = DIFFICULTY_RATE.get(GameState.difficulty, 1.0)
	var gap := maxf(first_gap - drive_time * harder_per_second, shortest_gap)
	return gap / rate * randf_range(0.8, 1.2)


# The direction the car is travelling (while drifting, its nose points somewhere else)
func car_forward() -> Vector3:
	if player.has_method("travel_direction"):
		return player.travel_direction()
	return -player.global_transform.basis.z


# Forward speed in metres per second (negative while reversing)
func car_speed() -> float:
	if player is CharacterBody3D:
		return (player as CharacterBody3D).velocity.dot(car_forward())
	return 0.0


# Places one zombie, or sometimes a group. Returns false if no good spot was found.
func spawn_wave() -> bool:
	if count_alive() >= max_zombies:
		return true   # the road is full: just wait for the next turn
	var forward := car_forward()
	var right := forward.cross(Vector3.UP)
	var ahead := maxf(min_ahead, car_speed() * ahead_seconds)
	var centre := player.global_position + forward * ahead + right * randf_range(-spread, spread)
	var ground: Variant = find_ground(centre)
	if ground == null:
		return false

	var count := randi_range(2, 4) if randf() < group_chance else 1
	for i in count:
		# Spread a group out a little, so they don't stand inside each other
		var offset := right * randf_range(-1.5, 1.5) + forward * randf_range(-2.5, 2.5)
		if i == 0:
			offset = Vector3.ZERO
		spawn_zombie(ground + offset)
	return true


func spawn_zombie(place: Vector3) -> void:
	var zombie = ZOMBIE.instantiate()   # untyped, so we can set its zombie settings
	if randf() < runner_chance:
		zombie.walk_speed = randf_range(3.5, 5.0)
		zombie.turn_speed = 3.0
	add_child(zombie)
	zombie.global_position = place
	zombies.append(zombie)


# Checks that a spot is on open ground at road height. Returns the ground point, or null.
func find_ground(spot: Vector3) -> Variant:
	var space := get_world_3d().direct_space_state
	var exclude: Array[RID] = []
	if player is CollisionObject3D:
		exclude.append((player as CollisionObject3D).get_rid())

	# 1. Nothing (a wall, a building, a bot car) in the way between the car and the spot
	var eye := player.global_position + Vector3.UP
	var sight := PhysicsRayQueryParameters3D.create(eye, spot + Vector3.UP)
	sight.exclude = exclude
	if not space.intersect_ray(sight).is_empty():
		return null

	# 2. Ground under the spot, at about the same height as the car (not a roof, not a cliff)
	var down := PhysicsRayQueryParameters3D.create(spot + Vector3.UP * 4.0, spot + Vector3.DOWN * 6.0)
	down.exclude = exclude
	var hit := space.intersect_ray(down)
	if hit.is_empty() or hit.collider is CharacterBody3D:
		return null
	if absf(hit.position.y - player.global_position.y) > 1.5:
		return null
	return hit.position


# Removes zombies the car has left far behind, so the road doesn't fill up
func remove_left_behind() -> void:
	var forward := car_forward()
	for zombie in zombies.duplicate():
		if not is_instance_valid(zombie):
			zombies.erase(zombie)   # it was hit and has already removed itself
			continue
		var to_zombie: Vector3 = zombie.global_position - player.global_position
		if to_zombie.dot(forward) < -remove_behind or to_zombie.length() > 300.0:
			zombies.erase(zombie)
			zombie.queue_free()


func count_alive() -> int:
	var alive := 0
	for zombie in zombies:
		if is_instance_valid(zombie):
			alive += 1
	return alive
