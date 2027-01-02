extends "res://scripts/zombie_spawner.gd"
# The zombies (zombie_spawner.gd) on the street with the wide bends.
# They appear further along the road, not straight ahead, so they also stand on the road in a bend.

const Street = preload("res://scripts/street/street_layout.gd")
const ROAD_SIDE := 5.0   # never further than this from the middle of the road


func spawn_wave() -> bool:
	if count_alive() >= max_zombies:
		return true
	var s: float = player.progress + maxf(min_ahead, car_speed() * ahead_seconds)
	if s > Street.route_length() - 30.0:
		return true   # keep the finish line free
	var side := randf_range(-ROAD_SIDE, ROAD_SIDE)
	var count := randi_range(2, 4) if randf() < group_chance else 1
	for i in count:
		# Spread a group out a little, so they don't stand inside each other
		var along := randf_range(-2.5, 2.5) if i > 0 else 0.0
		var across := side + (randf_range(-1.5, 1.5) if i > 0 else 0.0)
		spawn_zombie(Street.route_point(s + along, clampf(across, -ROAD_SIDE, ROAD_SIDE)))
	return true
