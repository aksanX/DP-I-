extends Node
## Shared game data. Any script can use it, e.g. GameState.damage(20)

signal health_changed(new_health: int)
signal car_destroyed

const MAX_HEALTH := 100

var health := MAX_HEALTH
var zombies_hit := 0
var speed := 0.0
var difficulty := "normal"


func damage(amount: int) -> void:
	if health == 0:
		return
	health = max(health - amount, 0)
	zombies_hit += 1
	health_changed.emit(health)
	if health == 0:
		car_destroyed.emit()


func repair(amount: int) -> void:
	health = min(health + amount, MAX_HEALTH)
	health_changed.emit(health)


func reset() -> void:
	health = MAX_HEALTH
	zombies_hit = 0
	speed = 0.0
	health_changed.emit(health)
