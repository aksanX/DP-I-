extends RefCounted
# Builds a steel guard rail along any line: straight, or in a soft curve around a corner.
# It is the same rail as on the highway (scenery.gd), with posts, reflectors and something
# solid behind it, so the cars slide along it.

const Tools = preload("res://scripts/build_tools.gd")
const SCENERY = preload("res://scripts/scenery.gd")
const POST_GAP := 4.0
const REFLECTOR_GAP := 10.0


# Points on a circle around center, from one direction to another (both are angles)
static func curve(center: Vector3, radius: float, from: float, to: float, parts := 14) -> PackedVector3Array:
	var points := PackedVector3Array()
	for i in parts + 1:
		var angle := lerpf(from, to, i / float(parts))
		points.append(center + Vector3(cos(angle), 0.0, sin(angle)) * radius)
	return points


# points: the line of the rail on the ground. road_side: +1 if the road is on the left of the
# line when you walk along it, -1 if it is on the right.
static func add_rail(parent: Node3D, points: PackedVector3Array, road_side: float, steel: Material, reflector: Mesh, post: Mesh) -> void:
	# For every point, the direction away from the road
	var away: Array[Vector3] = []
	for i in points.size():
		var before := points[maxi(i - 1, 0)]
		var after := points[mini(i + 1, points.size() - 1)]
		away.append((after - before).normalized().cross(Vector3.UP) * road_side)

	# The wavy steel sheet
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var wave := SCENERY.RAIL_WAVE
	for i in points.size() - 1:
		for k in wave.size() - 1:
			var a := points[i] + away[i] * (0.16 - wave[k].x) + Vector3.UP * wave[k].y
			var b := points[i] + away[i] * (0.16 - wave[k + 1].x) + Vector3.UP * wave[k + 1].y
			var c := points[i + 1] + away[i + 1] * (0.16 - wave[k + 1].x) + Vector3.UP * wave[k + 1].y
			var d := points[i + 1] + away[i + 1] * (0.16 - wave[k].x) + Vector3.UP * wave[k].y
			for corner: Vector3 in [a, b, c, a, c, d]:
				tool.add_vertex(corner)
	tool.generate_normals()
	tool.set_material(steel)
	var sheet := MeshInstance3D.new()
	sheet.mesh = tool.commit()
	parent.add_child(sheet)

	# Posts and reflectors, evenly spaced along the line
	var posts: Array[Transform3D] = []
	var reflectors: Array[Transform3D] = []
	var body := StaticBody3D.new()
	parent.add_child(body)
	var walked := 0.0
	var next_post := 2.0
	var next_reflector := 5.0
	for i in points.size() - 1:
		var step := points[i + 1] - points[i]
		var length := step.length()
		var turn := Basis.looking_at(step, Vector3.UP)
		var out := step.normalized().cross(Vector3.UP) * road_side
		while next_post < walked + length:
			posts.append(Transform3D(turn, points[i] + step * ((next_post - walked) / length) + out * 0.23 + Vector3.UP * 0.36))
			next_post += POST_GAP
		while next_reflector < walked + length:
			reflectors.append(Transform3D(turn, points[i] + step * ((next_reflector - walked) / length) + out * 0.14 + Vector3.UP * 0.585))
			next_reflector += REFLECTOR_GAP
		walked += length

		# A solid wall behind this part. Many short walls in a row make a smooth curve.
		var shape := CollisionShape3D.new()
		shape.shape = BoxShape3D.new()
		shape.shape.size = Vector3(1.0, 3.0, length + 0.1)
		shape.transform = Transform3D(turn, (points[i] + points[i + 1]) / 2.0 + out * 0.5 + Vector3.UP * 1.5)
		body.add_child(shape)
	Tools.add_copies(parent, post, posts)
	Tools.add_copies(parent, reflector, reflectors)


# A painted line on the road that follows the same points
static func add_line(parent: Node3D, points: PackedVector3Array, paint: Material) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_normal(Vector3.UP)
	for i in points.size() - 1:
		var side_a := (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]).normalized().cross(Vector3.UP) * 0.08
		var side_b := (points[mini(i + 2, points.size() - 1)] - points[i]).normalized().cross(Vector3.UP) * 0.08
		var a := points[i]
		var b := points[i + 1]
		for corner: Vector3 in [a - side_a, b - side_b, b + side_b, a - side_a, b + side_b, a + side_a]:
			tool.add_vertex(corner + Vector3.UP * 0.03)
	tool.set_material(paint)
	var line := MeshInstance3D.new()
	line.mesh = tool.commit()
	line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(line)
