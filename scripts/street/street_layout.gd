extends RefCounted
# The line of the street race: one road through the city with long, wide bends. There are no
# crossings, so you can drive all of it at full speed.
# The other scripts ask this file: where is the road s metres after the start, and which way does it go?

# The road, piece by piece. Change these numbers to make a different road:
#   [metres]                      a straight part
#   [degrees, size in metres]     a bend. + = left, - = right. A bigger size = a softer bend.
const ROAD := [
	[260.0],
	[-62.0, 230.0],
	[70.0],
	[78.0, 210.0],
	[90.0],
	[-44.0, 200.0],
	[30.0],
	[-58.0, 220.0],
	[110.0],
	[84.0, 240.0],
	[500.0],
]
const SOFT := 70.0          # metres in which a bend slowly begins, and slowly ends
const AFTER_FINISH := 320.0  # road left behind the finish line, to slow down
const ROUTE_CURVE := 0.0    # the city bots ask for this. There are no sharp corners here.

static var _points: Array[Vector3] = []   # one point for every metre of the road
static var _angles: Array[float] = []     # the direction of the road there. 0 = -Z, + = left


static func _build() -> void:
	if not _points.is_empty():
		return
	var place := Vector3.ZERO
	var angle := 0.0
	for part: Array in ROAD:
		var bend := part.size() == 2
		var turn := deg_to_rad(part[0]) if bend else 0.0
		var length := int(absf(turn) * part[1] + SOFT) if bend else int(part[0])
		# How much the road turns at each metre: softly more, then the same, then softly less
		var turns: Array[float] = []
		var total := 0.0
		for i in length:
			var strength := smoothstep(0.0, SOFT, i + 0.5) * smoothstep(0.0, SOFT, length - i - 0.5) if bend else 0.0
			turns.append(strength)
			total += strength
		for i in length:
			_points.append(place)
			_angles.append(angle)
			var step := turn * turns[i] / total if bend else 0.0
			place += forward(angle + step / 2.0)
			angle += step


static func forward(angle: float) -> Vector3:
	return Vector3(-sin(angle), 0.0, -cos(angle))


# All the road there is, also behind the finish
static func full_length() -> float:
	_build()
	return _points.size() - 1.0


# From the start to the finish line
static func route_length() -> float:
	return full_length() - AFTER_FINISH


static func route_angle(s: float) -> float:
	_build()
	s = clampf(s, 0.0, full_length() - 0.01)
	return lerpf(_angles[int(s)], _angles[int(s) + 1], s - int(s))


static func route_direction(s: float) -> Vector3:
	return forward(route_angle(s))


static func route_right(s: float) -> Vector3:
	return route_direction(s).cross(Vector3.UP)


# A point on the road, s metres from the start, moved sideways by offset metres (+ = right)
static func route_point(s: float, offset := 0.0) -> Vector3:
	_build()
	var inside := clampf(s, 0.0, full_length() - 0.01)
	var point := _points[int(inside)].lerp(_points[int(inside) + 1], inside - int(inside))
	return point + route_direction(inside) * (s - inside) + route_right(inside) * offset


# A place on the road as a transform: -Z along the road, X to the right
static func route_frame(s: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, route_angle(s)), route_point(s))


# How many metres along the road a place is. First a quick look at every 20th point,
# then a precise look around the closest one.
static func route_progress(place: Vector3, _guess := -1.0) -> float:
	_build()
	place.y = 0.0
	var best := 0
	for i in range(0, _points.size(), 20):
		if place.distance_squared_to(_points[i]) < place.distance_squared_to(_points[best]):
			best = i
	var s := float(best)
	for i in 3:
		s += (place - route_point(s)).dot(route_direction(s))
		s = clampf(s, 0.0, full_length())
	return s


static func remaining(place: Vector3) -> float:
	return route_length() - route_progress(place)


static func distance_to_next_corner(_s: float) -> float:
	return INF


static func finish_point() -> Vector3:
	return route_point(route_length())


static func finish_direction() -> Vector3:
	return route_direction(route_length())


# The middle of the area the road goes through
static func middle() -> Vector3:
	_build()
	var box := AABB(_points[0], Vector3.ZERO)
	for point in _points:
		box = box.expand(point)
	return box.get_center()
