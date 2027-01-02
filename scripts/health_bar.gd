extends Control
## The car's health on the screen, drawn like a dashboard display: 20 segments that turn from
## green to red. It listens to GameState, so it changes by itself when a zombie hits the car.

const SEGMENTS := 20
const GOOD := Color(0.3, 0.9, 0.45)
const WARN := Color(1.0, 0.7, 0.15)
const BAD := Color(1.0, 0.2, 0.15)

var shown := 100.0      # the health the bar shows: slides quickly toward the real health
var trail := 100.0      # the pale "just lost" part, which drains away a moment after a hit
var trail_wait := 0.0   # seconds before the trail starts draining
var shake := 0.0        # 1 right after a hit, then fades to 0
var last_health := 100
var lost_text := ""     # "-20" after a hit
var lost_time := 0.0    # seconds the "-20" stays visible
var panel := StyleBoxFlat.new()


func _ready() -> void:
	GameState.health_changed.connect(_on_health_changed)
	last_health = GameState.health
	shown = GameState.health
	trail = shown
	panel.bg_color = Color(0.03, 0.04, 0.05, 0.6)   # the same dark glass as the speedometer
	panel.set_corner_radius_all(10)


func _on_health_changed(new_health: int) -> void:
	if new_health < last_health:
		shake = 1.0
		trail_wait = 0.5
		lost_text = "-%d" % (last_health - new_health)
		lost_time = 1.2
	else:
		shown = new_health   # repaired or reset: jump straight to the new value
		trail = shown
	last_health = new_health


func _process(delta: float) -> void:
	shown = move_toward(shown, GameState.health, 120.0 * delta)
	trail_wait -= delta
	if trail_wait <= 0.0:
		trail = move_toward(trail, shown, 40.0 * delta)
	shake = move_toward(shake, 0.0, 3.0 * delta)
	lost_time -= delta
	queue_redraw()


func _draw() -> void:
	var font := ThemeDB.fallback_font
	var part := shown / GameState.MAX_HEALTH
	var color := bar_color(part)
	if part <= 0.3:
		color.a = 0.55 + 0.45 * absf(sin(Time.get_ticks_msec() / 1000.0 * 5.0))   # blinks when low

	# Shake everything a little right after a hit
	draw_set_transform(Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * shake * 5.0)
	draw_style_box(panel, Rect2(Vector2.ZERO, size))
	draw_string(font, Vector2(12, 20), "CAR HEALTH", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1, 1, 1, 0.7))
	draw_string(font, Vector2(size.x - 92, 22), "%d%%" % roundi(shown), HORIZONTAL_ALIGNMENT_RIGHT, 80, 20, color)

	# The segments: lit, just lost (pale), or empty
	var gap := 2.0
	var width := (size.x - 24.0 - gap * (SEGMENTS - 1)) / SEGMENTS
	var per_segment := float(GameState.MAX_HEALTH) / SEGMENTS
	for i in SEGMENTS:
		var middle_value := (i + 0.5) * per_segment   # the health needed to light this segment
		var segment_color := Color(1, 1, 1, 0.08)
		if shown >= middle_value:
			segment_color = color
		elif trail >= middle_value:
			segment_color = Color(1, 1, 1, 0.6)
		draw_rect(Rect2(12.0 + i * (width + gap), 30.0, width, 12.0), segment_color)

	draw_string(font, Vector2(12, size.y - 8), "ZOMBIES HIT  %d" % GameState.zombies_hit, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1, 1, 1, 0.7))
	if lost_time > 0.0:
		draw_string(font, Vector2(size.x - 92, size.y - 7), lost_text, HORIZONTAL_ALIGNMENT_RIGHT, 80, 16, Color(BAD, minf(lost_time, 1.0)))
	draw_set_transform(Vector2.ZERO)


# Green when healthy, amber in the middle, red when low, blending smoothly in between
func bar_color(part: float) -> Color:
	if part > 0.5:
		return WARN.lerp(GOOD, (part - 0.5) / 0.5)
	return BAD.lerp(WARN, part / 0.5)
