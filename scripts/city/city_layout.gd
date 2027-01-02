extends RefCounted
# The city: a grid of streets, the race route through it, and the GPS that finds the way to the finish.
#
# Every street between two crossings is exactly one of Procheta's road pieces long (200 m),
# so her lamps, guard rails, grass and mist fit each street without any changes.
#
# Crossings are numbered (column, row). Column 0 is at x = 0 and grows towards +X (east).
# Row 0 is at z = 0 and grows towards -Z (north), the direction the cars face at the start.

const Tools = preload("res://scripts/build_tools.gd")

const SIZE := 5                                  # 5 x 5 crossings, so 4 x 4 blocks of buildings
const ROAD := Tools.HALF_WIDTH * 2.0 + 0.4       # 14.4 m wide, the same as the highway
const BLOCK := Tools.PIECE_LENGTH                # 200 m of street between two crossings
const STEP := BLOCK + ROAD                       # 214.4 m from the middle of one crossing to the next

# Crossings have round corners, like a real race track. The guard rail follows a circle of this size.
const CORNER := 22.0
const CORNER_START := Tools.HALF_WIDTH + CORNER   # the curve begins this far before the middle of a crossing
const ROUTE_CURVE := 26.0                         # the curve that the cars follow in the middle of the road

# The race route: start at the first crossing, turn at each of the next ones, finish on the last street
const ROUTE: Array[Vector2i] = [Vector2i(0, 0), Vector2i(0, 2), Vector2i(2, 2), Vector2i(2, 3), Vector2i(4, 3)]
const FINISH_BEFORE_END := 80.0   # the finish line is this far before the last crossing

# Streets closed with barricades, as pairs of crossings. None of them is on the route.
const CLOSED := [
	[Vector2i(1, 0), Vector2i(1, 1)],
	[Vector2i(0, 3), Vector2i(0, 4)],
	[Vector2i(3, 1), Vector2i(3, 2)],
	[Vector2i(1, 3), Vector2i(1, 4)],
]

const SIDES: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]

static var _cells: Array[Vector2i] = []        # every crossing the route passes, in order
static var _points: Array[Vector3] = []        # the route as a line: corners, then the finish
static var _lengths: Array[float] = []         # metres from the start to each point
static var _distance := {}                     # crossing -> metres to the finish along the streets


# ---------- The grid ----------

static func crossing(cell: Vector2i) -> Vector3:
	return Vector3(cell.x * STEP, 0.0, -cell.y * STEP)


static func middle() -> Vector3:
	return Vector3((SIZE - 1) * STEP / 2.0, 0.0, -(SIZE - 1) * STEP / 2.0)


static func inside(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < SIZE and cell.y < SIZE


# Every street as a pair of crossings
static func streets() -> Array:
	var list := []
	for row in SIZE:
		for column in SIZE:
			var cell := Vector2i(column, row)
			if column < SIZE - 1:
				list.append([cell, Vector2i(column + 1, row)])
			if row < SIZE - 1:
				list.append([cell, Vector2i(column, row + 1)])
	return list


static func neighbours(cell: Vector2i) -> Array[Vector2i]:
	var list: Array[Vector2i] = []
	for side in SIDES:
		if inside(cell + side):
			list.append(cell + side)
	return list


static func is_closed(a: Vector2i, b: Vector2i) -> bool:
	for pair in CLOSED:
		if (pair[0] == a and pair[1] == b) or (pair[0] == b and pair[1] == a):
			return true
	return false


# ---------- The route ----------

static func route_cells() -> Array[Vector2i]:
	if _cells.is_empty():
		_cells.append(ROUTE[0])
		for i in ROUTE.size() - 1:
			var step := (ROUTE[i + 1] - ROUTE[i]).sign()
			var cell := ROUTE[i]
			while cell != ROUTE[i + 1]:
				cell += step
				_cells.append(cell)
	return _cells


static func is_route_street(a: Vector2i, b: Vector2i) -> bool:
	var cells := route_cells()
	for i in cells.size() - 1:
		if (cells[i] == a and cells[i + 1] == b) or (cells[i] == b and cells[i + 1] == a):
			return true
	return false


static func finish_direction() -> Vector3:
	var cells := route_cells()
	return (crossing(cells[-1]) - crossing(cells[-2])).normalized()


static func finish_point() -> Vector3:
	return crossing(route_cells()[-1]) - finish_direction() * FINISH_BEFORE_END


static func _build_route() -> void:
	if not _points.is_empty():
		return
	for i in ROUTE.size() - 1:
		_points.append(crossing(ROUTE[i]))
	_points.append(finish_point())
	_lengths.append(0.0)
	for i in range(1, _points.size()):
		_lengths.append(_lengths[i - 1] + _points[i - 1].distance_to(_points[i]))


static func route_length() -> float:
	_build_route()
	return _lengths[-1]


# Which part of the route line a distance is on
static func _part(s: float) -> int:
	_build_route()
	for i in _points.size() - 1:
		if s < _lengths[i + 1]:
			return i
	return _points.size() - 2


# The corner of the route that s is in, or -1. A corner begins and ends ROUTE_CURVE metres around a point.
static func _corner_at(s: float) -> int:
	_build_route()
	for i in range(1, _points.size() - 1):
		if absf(s - _lengths[i]) < ROUTE_CURVE:
			return i
	return -1


# The middle of the circle that corner i follows, and the directions into and out of the corner
static func _corner_circle(i: int) -> Array[Vector3]:
	var before := (_points[i] - _points[i - 1]).normalized()
	var after := (_points[i + 1] - _points[i]).normalized()
	return [_points[i] - before * ROUTE_CURVE + after * ROUTE_CURVE, before, after]


static func route_direction(s: float) -> Vector3:
	var corner := _corner_at(s)
	if corner >= 0:
		# In a corner the direction turns evenly from the old street to the new one
		var circle := _corner_circle(corner)
		var turn := (s - _lengths[corner] + ROUTE_CURVE) / (2.0 * ROUTE_CURVE) * PI / 2.0
		return circle[1] * cos(turn) + circle[2] * sin(turn)
	var i := _part(s)
	return (_points[i + 1] - _points[i]).normalized()


static func route_right(s: float) -> Vector3:
	return route_direction(s).cross(Vector3.UP)


# A point on the route, s metres from the start, moved sideways by offset metres (+ = right).
# Past the finish the line just keeps going straight.
static func route_point(s: float, offset := 0.0) -> Vector3:
	var corner := _corner_at(s)
	if corner >= 0:
		var circle := _corner_circle(corner)
		var turn := (s - _lengths[corner] + ROUTE_CURVE) / (2.0 * ROUTE_CURVE) * PI / 2.0
		var on_circle := circle[0] + (circle[1] * sin(turn) - circle[2] * cos(turn)) * ROUTE_CURVE
		return on_circle + route_right(s) * offset
	var i := _part(maxf(s, 0.0))
	var direction := (_points[i + 1] - _points[i]).normalized()
	return _points[i] + direction * (s - _lengths[i]) + direction.cross(Vector3.UP) * offset


# If a position is in a corner of the route: how far along the route it is. Otherwise -1.
static func _corner_progress(place: Vector3) -> float:
	_build_route()
	for i in range(1, _points.size() - 1):
		if place.distance_to(_points[i]) > ROUTE_CURVE * 1.5:
			continue
		var circle := _corner_circle(i)
		var from_middle := Vector3(place.x - circle[0].x, 0.0, place.z - circle[0].z)
		var turn := atan2(from_middle.dot(circle[1]), from_middle.dot(-circle[2]))
		if turn > 0.0 and turn < PI / 2.0 and absf(from_middle.length() - ROUTE_CURVE) < 8.5:
			return _lengths[i] - ROUTE_CURVE + turn / (PI / 2.0) * 2.0 * ROUTE_CURVE
	return -1.0


# How far along the route a position is. guess is the last answer, so a car near a corner
# does not jump between the street it is leaving and the street it is turning into.
static func route_progress(place: Vector3, guess := -1.0) -> float:
	var in_corner := _corner_progress(place)
	if in_corner >= 0.0 and (guess < 0.0 or absf(in_corner - guess) < 60.0):
		return in_corner
	var best := 0.0
	var best_cost := INF
	for i in _points.size() - 1:
		var a := _points[i]
		var along := (_points[i + 1] - a).normalized()
		var length := _lengths[i + 1] - _lengths[i]
		var t := clampf((place - a).dot(along), 0.0, length if i < _points.size() - 2 else INF)
		var s := _lengths[i] + t
		var cost := Vector2(place.x, place.z).distance_to(Vector2(a.x + along.x * t, a.z + along.z * t))
		if guess >= 0.0:
			cost += absf(s - guess) * 0.05
		if cost < best_cost:
			best_cost = cost
			best = s
	return best


# Metres from s to the next corner of the route. INF when there are no more corners.
static func distance_to_next_corner(s: float) -> float:
	_build_route()
	for i in range(1, _points.size() - 1):
		if _lengths[i] > s:
			return _lengths[i] - s
	return INF


# ---------- GPS ----------

# Route streets cost a tiny bit less, so when two ways are equally long the GPS shows the race route
static func street_cost(a: Vector2i, b: Vector2i) -> float:
	return STEP - (0.1 if is_route_street(a, b) else 0.0)


# Metres from every crossing to the finish, along open streets (Dijkstra's shortest path)
static func _distances() -> Dictionary:
	if not _distance.is_empty():
		return _distance
	var cells := route_cells()
	for row in SIZE:
		for column in SIZE:
			_distance[Vector2i(column, row)] = INF
	_distance[cells[-2]] = STEP - FINISH_BEFORE_END
	_distance[cells[-1]] = FINISH_BEFORE_END
	var done := {}
	while done.size() < SIZE * SIZE:
		var closest := Vector2i(-1, -1)
		for cell: Vector2i in _distance:
			if not done.has(cell) and (closest.x < 0 or _distance[cell] < _distance[closest]):
				closest = cell
		done[closest] = true
		for other in neighbours(closest):
			if not is_closed(closest, other):
				_distance[other] = minf(_distance[other], _distance[closest] + street_cost(closest, other))
	return _distance


# The street a position is on: [crossing a, crossing b, metres from a towards b]
static func locate(place: Vector3) -> Array:
	var u := place.x / STEP
	var v := -place.z / STEP
	var column := clampi(roundi(u), 0, SIZE - 1)
	var row := clampi(roundi(v), 0, SIZE - 1)
	if absf(place.x - column * STEP) <= absf(place.z + row * STEP):
		var first_row := clampi(floori(v), 0, SIZE - 2)
		return [Vector2i(column, first_row), Vector2i(column, first_row + 1), clampf((v - first_row) * STEP, 0.0, STEP)]
	var first_column := clampi(floori(u), 0, SIZE - 2)
	return [Vector2i(first_column, row), Vector2i(first_column + 1, row), clampf((u - first_column) * STEP, 0.0, STEP)]


# Metres to the finish when on the last street itself, or INF
static func _direct(a: Vector2i, b: Vector2i, t: float) -> float:
	var cells := route_cells()
	if a == cells[-2] and b == cells[-1]:
		return absf(t - (STEP - FINISH_BEFORE_END))
	if a == cells[-1] and b == cells[-2]:
		return absf(STEP - t - (STEP - FINISH_BEFORE_END))
	return INF


# Metres left to the finish from anywhere in the city, along the shortest open way
static func remaining(place: Vector3) -> float:
	var in_corner := _corner_progress(place)
	if in_corner >= 0.0:
		return route_length() - in_corner
	var where := locate(place)
	var d := _distances()
	var t: float = where[2]
	return minf(_direct(where[0], where[1], t), minf(t + d[where[0]], STEP - t + d[where[1]]))


# The GPS route from a position to the finish, as a line of points along the middle of the streets
static func gps_path(place: Vector3) -> PackedVector3Array:
	var where := locate(place)
	var a: Vector2i = where[0]
	var b: Vector2i = where[1]
	var t: float = where[2]
	var d := _distances()
	var cells := route_cells()
	var path := PackedVector3Array([crossing(a).lerp(crossing(b), t / STEP)])

	var via_a: float = t + d[a]
	var via_b: float = STEP - t + d[b]
	if _direct(a, b, t) <= minf(via_a, via_b):
		path.append(finish_point())
		return path

	var cell := a if via_a <= via_b else b
	for i in SIZE * SIZE:
		path.append(crossing(cell))
		# From the two ends of the last street, the way goes straight to the finish line
		if (cell == cells[-2] and absf(d[cell] - (STEP - FINISH_BEFORE_END)) < 0.01) \
				or (cell == cells[-1] and absf(d[cell] - FINISH_BEFORE_END) < 0.01):
			path.append(finish_point())
			break
		var next := cell
		var best := INF
		for other in neighbours(cell):
			if not is_closed(cell, other) and street_cost(cell, other) + d[other] < best:
				best = street_cost(cell, other) + d[other]
				next = other
		cell = next
	return path
