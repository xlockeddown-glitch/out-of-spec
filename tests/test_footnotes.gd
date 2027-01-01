extends RefCounted

const TownTest: GDScript = preload("res://tests/test_hullabaloo_town.gd")
const Rooms: GDScript = preload("res://tests/test_moon_rooms.gd")
const FIELD := Vector2(18.6, -39.9)
const MOON := Shuttle.HULLABALOO


func _inside(at: Vector2) -> bool:
	return at.length() <= 31.0001 or at.distance_to(FIELD) <= 17.0001


## Test both halves of the opening separately, with the other half fenced off.
func _flood(space: PhysicsDirectSpaceState3D, ask: PhysicsShapeQueryParameters3D, left: bool) -> Dictionary[Vector2, bool]:
	var start := Vector2(14, -22)
	var seen: Dictionary[Vector2, bool] = {start: true}
	var open: Array[Vector2] = [start]
	while not open.is_empty():
		var at: Vector2 = open.pop_back()
		for way: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
			var next := at + way * 0.5
			if next.y > -22 or not _inside(next) or seen.has(next):
				continue
			if next.y == -25.5 and ((next.x > 14) == left):
				continue
			ask.transform = Transform3D(Basis.IDENTITY, HullabalooTown.spot(next, 0.81))
			if space.intersect_shape(ask, 1).is_empty():
				seen[next] = true
				open.append(next)
	return seen


func test_both_ways_round_the_crag_and_through_the_dent() -> String:
	return await TownTest.new()._on(func(hub: HullabalooHub, _left: Array[String]) -> String:
		await hub.get_tree().physics_frame
		await hub.get_tree().physics_frame
		var ask := PhysicsShapeQueryParameters3D.new()
		ask.shape = Walker.capsule()
		ask.exclude = [hub.walker.get_rid()]
		var space := hub.get_world_3d().direct_space_state
		for left: bool in [true, false]:
			var cells := _flood(space, ask, left)
			for goal: Vector2 in Footnotes.SPOTS.values() + Footnotes.READ + [Footnotes.LAUNCH, Footnotes.BY_POLE]:
				if not cells.has(goal):
					return "Cannot reach %s on the %s side." % [goal, "left" if left else "right"]
			# Check a continuous lane across each mouth. A flood alone could enter by the other one.
			for way: Vector2 in [Vector2.LEFT, Vector2.UP]:
				for i: int in 13:
					var at := Footnotes.DENT + way * (i * 0.5)
					for offset: float in [-0.5, 0, 0.5]:
						if not cells.has(at + way.orthogonal() * offset):
							return "Dent gap blocked at %s." % at
			for i: int in 6:
				for y: int in range(24, 29):
					var x := 11.5 - i * 0.5 if left else 16.5 + i * 0.5
					if not cells.has(Vector2(x, -y)):
						return "No three-meter lane at %s." % Vector2(x, -y)
		return "")


func test_the_footprints_go_where_somebody_can_walk() -> String:
	return await TownTest.new()._on(func(hub: HullabalooHub, _left: Array[String]) -> String:
		await hub.get_tree().physics_frame
		await hub.get_tree().physics_frame
		var ask := PhysicsShapeQueryParameters3D.new()
		ask.shape = Walker.capsule()
		ask.exclude = [hub.walker.get_rid()]
		var space := hub.get_world_3d().direct_space_state
		var blocked: Array[String] = []
		for route: Array in Footnotes.trails():
			for i: int in range(1, route.size()):
				var from: Vector2 = route[i - 1]
				var to: Vector2 = route[i]
				for step: int in ceili(from.distance_to(to) / 0.1) + 1:
					var at := from.move_toward(to, step * 0.1)
					ask.transform = Transform3D(Basis.IDENTITY, HullabalooTown.spot(at, 0.81))
					if not space.intersect_shape(ask, 1).is_empty():
						blocked.append("%.1f, %.1f" % [at.x, at.y])
		return "" if blocked.is_empty() else "Footprints lead through something at %s." % "; ".join(blocked))


func _xz(at: Vector3) -> Vector2:
	return Vector2(at.x, at.z)


func _push(walker: PhobosWalker, center: Vector2, radius: float) -> String:
	var field := _xz(HullabalooTown.spot(FIELD))
	var here := walker.moon == MOON
	walker.set_physics_process(false)
	walker.collision_mask = 0  # Push through props to test just the edge.
	var speed := MoonGravity.speed_mps(walker.moon)
	for i: int in 72:
		var dir := Vector2.from_angle(i * TAU / 72)
		var heading := Vector3(dir.x, 0, dir.y)
		walker.position = Vector3(center.x, 0, center.y)
		for tick: int in 1200:
			var before := _xz(walker.position)
			walker.velocity = heading * speed
			walker.walk(heading, 1.0 / 60)
			var at := _xz(walker.position)
			var outside := at.length() - radius
			if here:
				outside = minf(at.length() - 31, at.distance_to(field) - 17)
			if outside > 0.0001 or walker.position.y < 0 or at.distance_to(before) > 2 * speed / 60 + 0.001:
				return "%s jumped from %s to %s." % [walker.moon, before, walker.position]
		var end := _xz(walker.position)
		if (end - center).dot(dir) < radius - 0.001:
			return "%s stuck at %s." % [walker.moon, end]
		if not here and end.distance_to(dir * 34) > 0.001:
			return "%s moved its edge." % walker.moon
	return ""


func test_real_edges_and_the_two_corners() -> String:
	return await TownTest.new()._on(func(hub: HullabalooHub, _left: Array[String]) -> String:
		await hub.get_tree().physics_frame
		var middle := _xz(HullabalooTown.spot(FIELD))
		for center: Vector2 in [Vector2.ZERO, middle]:
			var problem := _push(hub.walker, center, 31 if center == Vector2.ZERO else 17)
			if problem != "":
				return problem
		var along := (31 * 31 - 17 * 17 + middle.length_squared()) / (2 * middle.length())
		for side: int in [-1, 1]:
			var corner := middle.normalized() * along + middle.orthogonal().normalized() * side * sqrt(961 - along * along)
			for i: int in 72:
				var at := corner + Vector2.from_angle(i * TAU / 72) * 0.05
				var nearest := maxf(0, minf(at.length() - 31, at.distance_to(middle) - 17))
				var held := HullabalooTown.hold(at)
				if absf(at.distance_to(held) - nearest) > 0.0001 or held.distance_to(corner) > 0.051:
					return "Jump at %s." % corner
			hub.walker.position = Vector3(corner.x, 0, corner.y)
			hub.walker.velocity = Vector3(middle.x, 0, middle.y).normalized() * 4
			hub.walker.walk(hub.walker.velocity.normalized(), 1.0 / 60)
			if _xz(hub.walker.position).distance_to(middle) >= 17:
				return "Could not walk out of %s." % corner
		for moon: String in [Shuttle.PHOBOS, Shuttle.DEIMOS]:
			var walker := PhobosWalker.new()
			hub.add_child(walker)
			walker.moon = moon
			var problem := _push(walker, Vector2.ZERO, 34)
			if problem != "":
				return problem
		return "")


func test_the_wire_from_the_pad_into_the_dent() -> String:
	var net: Rooms = Rooms.new()
	var all: Array[Node] = net._three(MOON)
	var host := all[0]
	var at := HullabalooHub.ARRIVE_FLAT
	for goal: Vector2 in [at, Vector2(18, -1), Vector2(17, -25), Vector2(17, -32), Footnotes.DENT]:
		var steps := maxi(1, ceili(at.distance_to(goal)))
		var from := at
		for i: int in steps:
			at = from.lerp(goal, (i + 1.0) / steps)
			var point := HullabalooTown.spot(at)
			all[1].moon_moved(MOON, point, 0, 5)
			if not net._until(func() -> bool: return host.on_moon.has(Rooms.GUEST) and CoopWalkers.spot(host.on_moon[Rooms.GUEST]["pose"]).is_equal_approx(point)):
				return net._end_with("Guest lost at %s." % at)
			if host.session._noted_at.has(Rooms.GUEST):
				return net._end_with("Refusal at %s." % at)
			OS.delay_msec(160)
	var outside := FIELD + Vector2.UP * 18
	for attempt: Array in [[MOON, outside], [Shuttle.PHOBOS, outside], [Shuttle.PHOBOS, Footnotes.DENT]]:
		var moon: String = attempt[0]
		var bad: Vector2 = attempt[1]
		net._put_in(host.farm, Rooms.GUEST, moon)
		host.on_moon.clear()
		host.session._noted_at.erase(Rooms.GUEST)
		all[1].moon_moved(moon, HullabalooTown.spot(bad), 0, 0)
		if not net._until(func() -> bool: return host.session._noted_at.has(Rooms.GUEST)) or host.on_moon.has(Rooms.GUEST):
			return net._end_with("Accepted %s on %s." % [bad, moon])
		OS.delay_msec(160)
	return net._end_with("")


func _paint(field: Footnotes, key: String) -> MultiMesh:
	return field.get_node(key + "/Paint").multimesh


func _bounds(shape: Shape3D) -> Vector3:
	if shape is BoxShape3D:
		return shape.size / 2
	return Vector3(shape.radius, shape.height / 2, shape.radius)


## Check every mesh against its own solids in their local axes, both ways.
func _match(field: Footnotes, key: String) -> String:
	var body: StaticBody3D = field.get_node(key)
	var mesh := _paint(field, key)
	var shapes := body.find_children("*", "CollisionShape3D", false, false)
	var many := mesh.instance_count
	if key in Footnotes.OUT_OF_REACH:
		for place: Transform3D in field.copies[key]:
			for p: Vector3 in place * mesh.mesh.get_faces():
				var at := Vector2(p.x, -p.z)
				if at.distance_to(FIELD) < 17.35 or at.length() < 31.35:
					return "Nothing stops you at %s." % at
		return ""
	if (body.collision_layer & 1) == 0 or many != field.copies[key].size() or shapes.size() % many != 0:
		return "Missing copies or walls."
	var count := shapes.size() / many
	var vertices: PackedVector3Array = mesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	for i: int in many:
		var points: PackedVector3Array = field.copies[key][i] * vertices
		if key.begins_with("Crags"):
			var rock: CollisionShape3D = shapes[i]
			if count != 1 or rock.disabled or rock.shape.get_faces() != mesh.mesh.get_faces() or not rock.transform.is_equal_approx(field.copies[key][i]):
				return "The rock's walls are not its own faces."
			continue
		var covered := PackedByteArray()
		covered.resize(points.size())
		for j: int in count:
			var hull: CollisionShape3D = shapes[i * count + j]
			var half := _bounds(hull.shape)
			var local := hull.transform.inverse() * points
			var low := Vector3.INF
			var high := -Vector3.INF
			for k: int in local.size():
				var p := local[k]
				var distance := (p.abs() - half).max(Vector3.ZERO).length()
				if hull.shape is CylinderShape3D:
					distance = maxf(_xz(p).length() - half.x, absf(p.y) - half.y)
				if distance <= 0.15001:
					covered[k] = 1
					low = low.min(p)
					high = high.max(p)
			var error := (low + half).abs().max((high - half).abs())
			if hull.disabled or error[error.max_axis_index()] > 0.15001:
				return "Solid at %s has half size %s, mesh spans %s to %s." % [hull.position, half, low, high]
		for k: int in points.size():
			if not covered[k] and points[k].y > 0.3:
				return "No body at %s." % points[k]
	return ""


func test_every_solid_sign_hat_and_triangle() -> String:
	return await TownTest.new()._on(func(hub: HullabalooHub, _left: Array[String]) -> String:
		var field: Footnotes = hub.get_node("Town/Footnotes")
		var triangles := 0
		for key: String in field.copies:
			var mesh := _paint(field, key)
			triangles += mesh.instance_count * MoonKit.triangles(mesh.mesh)
			var problem := _match(field, key)
			if problem != "":
				return "%s: %s" % [key, problem]
		var hats: Array[Vector2i] = []
		var rack := _paint(field, "Hats").mesh.get_faces()
		for peg: CollisionShape3D in field.get_node("Hats").find_children("*", "CollisionShape3D", false, false):
			var center: Vector3 = field.copies["Hats"][0].inverse() * peg.position
			var brim := 0.0
			var crown := 0.0
			for vertex: Vector3 in rack:
				var p := vertex - center
				if absf(p.x) < 0.5 and absf(p.y) < 0.32:
					brim = maxf(brim, absf(p.x))
					crown = maxf(crown, p.y)
			var style := Vector2i(roundi(brim * 100), roundi(crown * 100))
			if style in hats or brim < 0.25 or crown < 0.1:
				return "Missing or repeated hat at %s." % center
			hats.append(style)
		if hats.size() != 9:
			return "Nine different hats on pegs."
		if _paint(field, "Written").instance_count != 8 or _paint(field, "Scrawled").instance_count != 16:
			return "There must be 24 little signs."
		var drawn := field.find_children("*", "GeometryInstance3D", true, false)
		if drawn.size() != field.copies.size() + 9 or not field.find_children("*", "Light3D", true, false).is_empty():
			return "Uncounted geometry or a new light."
		var labels := field.find_children("*", "Label3D", true, false)
		var expected: Array[String] = Footnotes.NOTES.duplicate()
		expected.append("1200 TALL*")
		for label: Label3D in labels:
			if not label.text in expected or label.text.length() > 40:
				return "Unexpected footnote %s." % label.text
			expected.erase(label.text)
			triangles += label.text.length() * 2
		if not expected.is_empty() or labels.size() != 9:
			return "Missing words %s." % [expected]
		print("Footnotes triangles including label allowance: ", triangles)
		return "" if triangles < 40000 else "Too many triangles.")


func test_disc_and_slab_cover_the_whole_field() -> String:
	return await TownTest.new()._on(func(hub: HullabalooHub, _left: Array[String]) -> String:
		var town: HullabalooTown = hub.get_node("Town")
		var disc: MeshInstance3D = town.get_node("Ground")
		var ground := TriangleMesh.new()
		ground.create_from_faces(disc.transform * disc.mesh.get_faces())
		var slab: StaticBody3D
		for child: Node in town.get_children():
			if child is StaticBody3D and child.position == Vector3(0, -0.5, 0):
				slab = child
		var camera := hub.camera
		var corner := Vector2(camera.size * 2.4, camera.size / sin(deg_to_rad(-camera.pitch_deg))) / 2
		for i: int in 360:
			var at := FIELD + Vector2.from_angle(deg_to_rad(i)) * 17
			if slab == null or not (slab.get_child(0).shape as BoxShape3D).size.is_equal_approx(Vector3(130, 1, 130)) or at.abs().x > 65 or at.abs().y > 65:
				return "No slab at %s." % at
			for side: Vector2 in [Vector2.ONE, Vector2(-1, 1), Vector2(1, -1), -Vector2.ONE]:
				var p := HullabalooTown.spot_in(at + corner * side, 0)
				if ground.intersect_segment(p + Vector3.UP, p + Vector3.DOWN).is_empty():
					return "Ground runs out at %s from %s." % [p, at]
		return "")


func _shadow(field: Footnotes, key: String, base: Vector2, height: float, width: float, ray: Vector2) -> String:
	var source := _paint(field, key)
	var bounds := source.mesh.get_aabb()
	var end := base + height * ray
	var length := base.distance_to(end)
	if absf(bounds.end.y - height) > 0.001 or absf(bounds.position.y) > 0.001 or absf(bounds.size.x - width) > 0.001:
		return "%s measures %s." % [key, bounds]
	if absf(length - (10.8 if key == "Tower" else 1.35)) > 0.1:
		return "Shadow ends at %s." % end
	var farthest := 0.0
	var roof := AABB()
	var top := 0
	for name: String in field.copies:
		var mesh := _paint(field, name)
		var points := mesh.mesh.get_faces()
		for place: Transform3D in field.copies[name]:
			for p: Vector3 in place * points:
				var at := Vector2(p.x, -p.z)
				if name == key:
					farthest = maxf(farthest, (at - base + p.y * ray).dot(ray.normalized()))
					if is_equal_approx(p.y, height):
						roof = AABB(p, Vector3.ZERO) if top == 0 else roof.expand(p)
						top += 1
				elif p.y > 0.05 and at.distance_to(Geometry2D.get_closest_point_to_segment(at, base, end)) < 0.5:
					return "%s in the %s shadow." % [name, key]
				if at.distance_to(Footnotes.LAUNCH) < 2:
					return "%s on the zip pad." % name
	if key == "Tower" and absf(farthest - width / 2 - 9.0) > 0.1:
		return "The shadow must reach nine meters from the wall."
	if top < 3 or (key == "Tower" and roof.size.x * roof.size.z < 4) or absf(farthest - length) > 0.1:
		return "%s has no level roof or casts to %f." % [key, farthest]
	return ""


## One step. The rounded stones may lift the walker, but gently.
func _edge_step(walker: PhobosWalker, way: Vector2, middle: Vector2, speed: float) -> String:
	var before := _xz(walker.position)
	var low := walker.position.y
	walker.velocity = Vector3(way.x, 0, way.y) * speed
	walker.walk(Vector3(way.x, 0, way.y), 1.0 / 60)
	var at := _xz(walker.position)
	if minf(at.length() - 31, at.distance_to(middle) - 17) > 0.0001 or absf(walker.position.y - low) > 0.1 or absf(walker.position.y) > 1.2 \
			or at.distance_to(before) > 2 * speed / 60 + 0.001:
		return "Jumped from %s to %s at the edge." % [before, walker.position]
	return ""


## The far crags stand across the field's edge, so here the solids stay on.
func test_the_edge_beside_the_crags_holds_and_lets_go() -> String:
	return await TownTest.new()._on(func(hub: HullabalooHub, _left: Array[String]) -> String:
		await hub.get_tree().physics_frame
		await hub.get_tree().physics_frame
		var walker := hub.walker
		walker.set_physics_process(false)
		var ask := PhysicsShapeQueryParameters3D.new()
		ask.shape = Walker.capsule()
		ask.exclude = [walker.get_rid()]
		var space := hub.get_world_3d().direct_space_state
		var middle := _xz(HullabalooTown.spot(FIELD))
		var speed := MoonGravity.speed_mps(walker.moon)
		var tried := 0
		var touched := 0
		for i: int in 180:
			var dir := Vector2.from_angle(i * TAU / 180)
			var start := middle + dir * 16
			ask.transform = Transform3D(Basis.IDENTITY, Vector3(start.x, 0.81, start.y))
			if (middle + dir * 17).length() < 31 or not space.intersect_shape(ask, 1).is_empty():
				continue
			tried += 1
			for side: float in [-0.7, 0.0, 0.7]:
				var way := dir.rotated(side)
				walker.position = Vector3(start.x, 0, start.y)
				for tick: int in 90:
					var problem := _edge_step(walker, way, middle, speed)
					if problem != "":
						return problem
					touched += int(walker.get_slide_collision_count() > 0)
				# From there at least one way must lead off again.
				var held := walker.position
				var got := 0.0
				for back: int in 8:
					walker.position = held
					for tick: int in 40:
						var problem := _edge_step(walker, (-dir).rotated(back * TAU / 8), middle, speed)
						if problem != "":
							return problem
					got = maxf(got, _xz(walker.position).distance_to(_xz(held)))
				if got < 1:
					return "Stuck at the edge at %s." % held
		return "" if tried > 60 and touched > 0 else "Only %d places tried, %d touches." % [tried, touched])


func test_sun_from_the_live_hub() -> String:
	return await TownTest.new()._on(func(hub: HullabalooHub, _left: Array[String]) -> String:
		await hub.get_tree().physics_frame
		var sun: DirectionalLight3D = hub.get_node("Sun")
		var town: HullabalooTown = hub.get_node("Town")
		var field: Footnotes = town.get_node("Footnotes")
		var light := town.global_basis.inverse() * -sun.global_basis.z
		var ray := Vector2(light.x, -light.z) / -light.y
		if not sun.shadow_enabled or not sun.rotation_degrees.is_equal_approx(HullabalooHub.SUN_DEG) or sun.directional_shadow_max_distance < hub.camera.far:
			return "The sun cannot reach the ground."
		for key: String in ["Tower", "Pole"]:
			var at := Footnotes.TOWER if key == "Tower" else Footnotes.POLE
			var height := 12.0 if key == "Tower" else 1.5
			var width := 3.6 if key == "Tower" else 0.184
			var painted: MultiMeshInstance3D = field.get_node(key + "/Paint")
			if painted.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
				return "%s has no shadow." % key
			var problem := _shadow(field, key, at, height, width, ray)
			if problem != "":
				return problem
			var ask := PhysicsShapeQueryParameters3D.new()
			var drum := CylinderShape3D.new()
			drum.height = 14
			drum.radius = 0.5
			ask.shape = drum
			ask.exclude = [(field.get_node(key) as StaticBody3D).get_rid()]
			for i: int in 110:
				var point := at + height * ray * i / 109
				ask.transform = Transform3D(Basis.IDENTITY, HullabalooTown.spot(point, 7.05))
				if not hub.get_world_3d().direct_space_state.intersect_shape(ask, 1).is_empty():
					return "A solid cuts the shadow at %s." % point
		return "")


## From the unextended town at 4f3233bd. Right, away, the turned and scaled X axis (x,z), and height scale.
## Only the eight far rocks, the Dent pit and the loose pebbles on the landing are omitted.
## Also omitted: the Craterlet at (3.8, -5.0) and the Pebbles at (4.091, -5.7581), under the chime stand's reserved ground (slice 753),
## and the Pebbles at (11.536, -5.2817), where the left scale of Asterisk's plank stands (slice 1196).
const BEFORE: Dictionary[String, Array] = {
	"Craterlet": [
		[22.5, 13.0, -2.42, -0.0, 3.52], [-23.5, 9.0, -2.3594, -1.9798, 4.48], [-19.5, -13.5, 1.1, 1.9053, 3.2],
		[4.5, -25.0, -2.86, 0.0, 4.16], [17.5, -19.0, 1.6539, 0.6019, 2.56], [6.0, 25.0, -0.935, 1.6195, 2.72],
		[-34.0, -9.0, 0.7641, -4.3331, 6.4], [-12.0, -36.0, -2.475, 4.2868, 7.2], [43.0, 6.0, 0.7641, 4.3331, 6.4],
		[-42.0, 8.0, -1.87, -3.2389, 5.44], [4.8, -14.2, -1.1836, 0.2516, 1.0],
		[4.2431, 20.8365, 0.3848, 0.0, 1.0], [8.7099, 18.4565, 0.2746, -0.3273, 1.0], [-23.3746, 20.1565, -0.6505, -0.3755, 1.0],
		[-0.8631, 26.4038, -0.7919, 0.2882, 1.0], [-24.8249, 11.967, 0.4336, 0.7511, 1.0], [-27.1141, 2.6028, 0.0, -0.5467, 1.0],
		[-31.1197, 10.0688, -0.5187, -0.4353, 1.0], [17.084, -11.4543, -0.4217, 0.0744, 1.0], [-22.9768, -4.8497, -0.2378, 0.4119, 1.0],
		[-30.5277, -7.5415, 0.2848, 0.7824, 1.0], [9.5633, 20.2431, 0.5832, -0.3367, 1.0], [16.7655, -19.4981, 0.1056, -0.5988, 1.0],
		[4.6854, 20.3262, -0.544, -0.6483, 1.0], [4.0652, -24.3469, -0.4671, 0.5567, 1.0], [-23.5356, 16.326, 0.6036, 0.3485, 1.0],
		[-29.656, -3.0034, 0.6825, -0.2484, 1.0], [-3.3667, -32.5455, -0.3922, -0.6793, 1.0], [-32.5359, -4.412, -0.4079, -0.0719, 1.0],
	],
	"Pebbles": [
		[-21.5187, -5.6354, -0.5648, 0.5459, 0.7855], [9.0322, 6.9448, -0.2927, -0.7007, 0.7594], [4.4286, -13.1921, -0.7441, -0.5081, 0.901],
		[21.8558, 15.6578, -0.2895, -0.9557, 0.9986], [3.3337, -14.0471, -0.5021, -0.5973, 0.7803],
		[3.9996, -11.9664, -0.6379, -0.4393, 0.7745], [0.6176, -5.3122, -0.3242, -0.896, 0.9528],
		[5.9815, -22.7594, -0.5583, -0.5746, 0.8011], [-12.3697, 2.0249, -0.7408, -0.3921, 0.8382], [13.5297, 1.9265, 0.6442, -0.291, 0.7069],
		[13.9427, 19.9765, -0.9378, -0.2467, 0.9697], [-5.9601, -0.5713, -0.8645, 0.2549, 0.9012], [-16.5196, -12.2321, 0.2782, 0.7831, 0.831],
		[-1.5685, -22.0177, 0.1559, -0.7197, 0.7364], [-3.0854, 26.4795, 0.2818, 0.7769, 0.8264], [15.6395, 1.0987, 0.9447, -0.2018, 0.966],
		[1.3615, 24.9517, -0.1247, 0.7558, 0.766], [-0.6781, -7.2085, 0.207, -0.716, 0.7453], [12.9468, 9.307, -0.2402, -0.7792, 0.8153],
		[-20.3832, -14.134, 0.1948, 0.7688, 0.7931], [12.8447, 6.5713, 0.1246, -0.8125, 0.822], [-2.9787, -5.2013, 0.9561, -0.0101, 0.9562],
		[-16.5188, -15.4407, 0.5454, 0.6686, 0.8628], [12.8364, -9.1664, -0.2348, 0.7881, 0.8224], [11.1362, -2.8453, 0.6757, 0.63, 0.9238],
		[-7.764, 21.1667, 0.7122, 0.4041, 0.8188], [14.8412, 15.9384, -0.697, -0.5619, 0.8953], [5.748, 2.3008, 0.3332, -0.7294, 0.8019],
		[-8.3264, 19.461, 0.7647, 0.286, 0.8164], [-4.9699, -13.4298, 0.7741, -0.4305, 0.8858], [6.9401, 0.948, 0.8403, -0.3625, 0.9151],
		[-14.851, -19.2728, 0.8319, 0.3505, 0.9028], [21.0364, 4.2093, 0.7951, -0.5352, 0.9585], [-6.161, -15.0009, 0.7282, -0.3093, 0.7912],
		[11.9224, -4.0172, 0.5538, 0.8169, 0.9869], [5.1779, 2.2921, 0.2777, -0.8363, 0.8812], [-10.482, 5.5417, -0.091, -0.8108, 0.8159],
		[-21.9122, -10.2701, -0.2228, 0.8515, 0.8801], [5.9757, -2.3609, 0.4017, 0.8487, 0.939], [-18.003, -18.1814, 0.5764, 0.5596, 0.8034],
		[-11.1888, 1.6406, -0.7869, -0.3674, 0.8684], [-5.674, -14.3803, 0.694, -0.3296, 0.7683], [-20.8635, 16.4, 0.3165, -0.6942, 0.763],
		[-3.2572, -12.7197, 0.5076, -0.5426, 0.743], [-11.1951, -20.0966, 0.7823, -0.036, 0.7832],
	],
	"Tuft": [
		[16.1255, 5.4333, -0.5663, -0.7032, 0.9029], [18.577, 8.5946, 0.7555, 0.1392, 0.7682], [14.6304, 8.8028, 1.0281, -0.6076, 1.1943],
		[21.46, 16.3135, -0.1971, 0.8391, 0.862], [12.3305, 11.6801, 0.9719, 0.4857, 1.0865], [15.6323, 18.4038, -0.5217, -0.9637, 1.0959],
		[9.6375, 14.2143, -0.8207, 0.7819, 1.1335], [13.0407, 24.5973, -0.729, -0.5023, 0.8854], [6.7267, 24.2272, -0.466, -0.6687, 0.8151],
		[2.773, 16.9146, 0.8676, -0.1598, 0.8821], [1.4995, 27.6561, 0.6947, 0.3431, 0.7748], [-0.9286, 17.1273, -0.5385, 0.5896, 0.7985],
		[-3.5519, 21.6656, 0.7788, -0.0849, 0.7834], [-11.0502, 13.0093, 1.2068, -0.1445, 1.2155], [-21.5191, 20.3839, -0.5686, -0.9275, 1.0879],
		[-13.5277, 10.2835, -0.3735, 0.6906, 0.7851], [-21.8848, 13.1676, -0.9012, -0.3002, 0.9499], [-15.4829, 7.1632, 0.9433, -0.4506, 1.0454],
		[-28.0088, 9.4373, -0.8152, 0.2229, 0.8451], [-16.6557, 3.6662, -0.332, -0.8878, 0.9478], [-19.7555, 2.1486, 0.0929, 0.7721, 0.7777],
		[-16.8132, -0.0, -0.9194, -0.571, 1.0823], [-24.4185, -2.6557, 0.323, 1.1235, 1.169], [-22.4212, -7.5546, -0.2273, 1.2149, 1.236],
		[-23.2433, -13.985, 0.022, 0.7604, 0.7607], [-13.5884, -10.3296, -0.4963, -0.7247, 0.8784],
		[-14.1815, -13.4334, -0.6383, 0.6641, 0.9211], [-14.8293, -21.8715, -0.9368, 0.1158, 0.944], [-7.918, -14.9348, -0.1607, 0.8473, 0.8624],
		[-10.8365, -27.1975, 0.761, -0.3736, 0.8478], [-4.4878, -16.1636, -0.4503, 1.1411, 1.2268], [-4.5405, -27.6961, -1.1478, 0.4335, 1.2269],
		[-0.9198, -16.9644, 0.6497, 0.734, 0.9802], [1.0947, -20.1899, 1.1033, -0.2657, 1.1348], [2.7681, -16.8847, -0.4379, 0.7799, 0.8944],
		[5.3642, -19.32, -0.9657, -0.4106, 1.0494], [6.3177, -15.8562, -0.7195, -0.4533, 0.8504], [11.3935, -21.4905, -0.036, -1.0633, 1.0639],
		[16.5195, -19.4483, 0.0204, 1.151, 1.1511], [21.398, -16.2663, 0.0966, 0.8218, 0.8274], [14.3148, -8.6129, 0.9702, 0.6119, 1.147],
		[18.1078, -8.3776, 0.1255, 0.7458, 0.7562], [16.2448, -5.4735, 0.7478, 0.8057, 1.0993],
	],
	"CragMesa": [
		[-27.0, 3.0, -1.2704, -1.1296, 1.7], [-13.5, -21.5, 0.997, -1.4987, 1.8], [-26.5, -12.0, -1.7972, -0.1013, 1.8],
		[22.0, 17.5, 1.5553, -0.3758, 1.6],
	],
	"CragSpire": [
		[-20.5, 19.0, 0.6226, 1.7951, 1.9], [14.0, -25.5, -1.4721, -1.2012, 1.9], [-2.0, -21.5, -0.0735, 1.2979, 1.3],
	],
	"CragTwin": [
		[13.8, 24.5, 1.6949, 0.131, 1.7], [25.5, -12.5, 0.9298, -1.177, 1.5], [-10.5, 24.5, 0.9112, 1.0629, 1.4],
	],
	"Stone": [
		[21.8484, 5.2601, -0.2635, 0.8506, 0.8904], [21.0134, 16.4834, 0.0965, -0.7792, 0.7852], [20.0041, 15.5931, -0.6429, -0.8891, 1.0972],
		[-16.7981, 13.9644, -0.3392, 0.5625, 0.6569], [-21.3912, -3.5709, 0.5982, -0.2563, 0.6508], [25.2245, -11.91, -0.7864, -0.6885, 1.0452],
		[-24.2706, -10.5454, 0.5279, -0.8732, 1.0204], [-15.5046, 16.4852, -0.1896, 0.5753, 0.6057], [-9.8033, -21.3611, 0.8987, 0.4312, 0.9968],
		[-21.1349, 16.4063, 0.914, -0.0516, 0.9154], [24.6043, -11.465, 0.1919, 0.515, 0.5496], [-15.9592, -15.4151, -0.8628, 0.3781, 0.942],
		[-29.5957, 3.9068, -1.0831, -0.1116, 1.0888], [-23.1967, -15.8587, -0.7073, 0.5867, 0.919], [23.0738, 6.5547, -0.4806, -0.2697, 0.5511],
		[22.0616, -12.9622, -0.4526, -0.3183, 0.5533], [-26.0497, 7.1649, 0.1677, -0.6157, 0.6381], [6.5841, 25.9699, -0.503, 0.4702, 0.6885],
		[23.5675, -17.3111, -0.6854, 0.2776, 0.7395], [24.783, -10.2001, 0.5035, 0.4144, 0.6522], [-7.0627, -22.5124, -0.4072, 0.4343, 0.5954],
		[28.5664, 6.9237, 0.4604, -0.9808, 1.0835], [-10.6189, -24.7646, 0.8086, -0.1575, 0.8238], [17.803, -10.8563, 0.5585, 0.2003, 0.5933],
		[20.8955, 11.7077, -0.5277, 0.3355, 0.6253], [17.9605, 8.92, 0.5749, 0.5018, 0.7631], [-6.938, -20.4458, 0.064, 0.674, 0.6771],
		[-21.229, 4.8786, 0.7669, -0.4383, 0.8833], [-24.8581, -7.0213, 0.9502, -0.1245, 0.9583], [25.3597, -6.9157, 0.8393, 0.2574, 0.8779],
		[18.7837, -19.1449, 0.0723, 0.7497, 0.7531], [20.3749, 12.6355, -0.2671, 0.4874, 0.5558], [25.1928, 15.4172, -0.1978, -0.9589, 0.9791],
		[-12.7806, -21.2652, 0.9592, 0.2991, 1.0048], [-2.6694, 28.0571, 0.7508, -0.014, 0.751], [-17.8108, 14.6511, -0.2512, -0.7051, 0.7486],
		[21.9479, -21.6817, 0.1204, -0.9378, 0.9455], [-22.5983, 3.5607, 0.2858, 0.4503, 0.5333], [20.6872, -11.7021, -0.7154, -0.6514, 0.9676],
		[18.7796, -15.7744, 0.5674, -0.5016, 0.7573], [3.0593, 26.5334, 0.7679, -0.2452, 0.8061],
	],
	"FarMesa": [
		[-36.0, 18.8, 0.3763, -1.6223, 1.6654], [-29.2, 23.2153, 0.4787, -0.7742, 0.9102], [-22.4, 26.4618, 1.3587, 0.035, 1.3592],
		[-15.6, 28.7365, -0.3163, 0.9236, 0.9763], [1.4, 30.7837, -0.2696, 0.8179, 0.8612], [8.2, 30.237, -0.3464, -0.6338, 0.7222],
		[15.0, 28.8947, -0.6173, -0.6673, 0.909], [21.8, 26.6995, -1.3391, 0.5824, 1.4603], [28.6, 23.545, 1.4886, -0.3519, 1.5296],
		[35.4, 19.2442, 0.6297, 1.4447, 1.576], [-23.1591, -32.7691, 0.1588, 0.8158, 0.8311], [42.4556, -11.5614, -1.6699, 1.3017, 2.1174],
		[38.627, -14.1409, 0.02, 1.3861, 1.3863], [36.6549, 3.1488, 1.1721, -2.0345, 2.348], [-5.2596, -43.0327, -1.4622, 1.2641, 1.9328],
		[32.2255, -15.9268, -0.16, 2.0546, 2.0608], [-44.0014, 2.3909, 1.4328, 1.2492, 1.901], [38.42, 1.9404, 0.4345, -1.0035, 1.0935],
		[-34.3559, -20.6737, -0.7684, 0.3977, 0.8652], [-30.292, -29.6465, 1.2153, -0.8374, 1.4759], [-35.0373, -20.1679, -2.2642, 0.5423, 2.3283],
		[-9.4532, -43.4252, -1.2214, -0.3673, 1.2754],
	],
	"FarSpire": [
		[-32.6, 21.171, 0.9236, -0.7707, 1.2029], [-25.8, 24.9697, 0.4652, -0.8467, 0.966], [-19.0, 27.7122, 1.3032, -0.1586, 1.3129],
		[-12.2, 29.5466, 0.8516, 0.9751, 1.2947], [4.8, 30.6077, 1.1785, 0.3488, 1.229], [11.6, 29.668, -0.7917, 0.1758, 0.8109],
		[18.4, 27.909, -1.3948, -0.8195, 1.6177], [25.2, 25.2514, -0.1934, -1.492, 1.5045], [32.0, 21.5543, -0.688, 1.5349, 1.682],
		[42.2056, -2.653, -1.0156, 1.8438, 2.105], [-18.135, -31.2985, 0.9147, -0.0906, 0.9191], [-42.6087, -3.5992, -0.6497, -1.0618, 1.2448],
		[45.6815, -14.444, -2.0243, -0.2179, 2.036], [45.3745, 5.4993, -0.1009, 0.9417, 0.9471], [36.7017, -31.5204, -0.5368, 0.9151, 1.061],
	],
}


func test_the_town_keeps_its_places_and_rocks() -> String:
	var original := {
		"Bench": Vector2(-13, -2.4), "Junk": Vector2(-8.25, -10.25), "FieldHouse": Vector2(4.6, 13),
		"Gantry": Vector2.ZERO, "Goat": Vector2(9, -11), "Homes": Vector2(-7, 9.6),
		"FreeA": Vector2(9.4, -23), "FreeB": Vector2(-5.5, 26), "FreeC": Vector2(-23, 1.5),
	}
	if HullabalooHub.PLACES != original:
		return "The old places moved."
	return await TownTest.new()._on(func(hub: HullabalooHub, _left: Array[String]) -> String:
		var town: HullabalooTown = hub.get_node("Town")
		for key: String in BEFORE:
			var pieces: Array = town.crowds[key]
			if pieces.size() != BEFORE[key].size():
				return "%s has %d copies, expected %d." % [key, pieces.size(), BEFORE[key].size()]
			for i: int in pieces.size():
				var old: Array = BEFORE[key][i]
				var wanted := Basis(Vector3(old[2], 0, old[3]), Vector3.UP * old[4], Vector3(-old[3], 0, old[2]))
				var pose: Transform3D = pieces[i]
				if pose.origin.distance_to(Vector3(old[0], 0, -old[1])) > 0.0002:
					return "%s moved to %s." % [key, pose.origin]
				for axis: int in 3:
					if pose.basis[axis].distance_to(wanted[axis]) > 0.0002:
						return "%s at %s changed shape." % [key, pose.origin]
				if key.begins_with("Far") and Vector2(pose.origin.x, -pose.origin.z).distance_to(FIELD) < 17 + 1.9 * pose.basis.y.y:
					return "%s in the field." % key
		return "")


func test_height_limits_and_slack_apply_to_the_whole_field() -> String:
	var room: Dictionary = CoopWalkers.moon_rooms()[MOON]
	if room["half"] != Vector2(34, 34):
		return "The main room changed."
	for height: float in [-0.51, -0.5, 8, 8.01]:
		for out: float in [17, 17.49, 17.51]:
			var at := HullabalooTown.spot(FIELD + Vector2.UP * out, height)
			if CoopWalkers._in_moon_walls(at, room) != (height >= -0.5 and height <= 8 and out <= 17.5):
				return "Wrong limits at %s." % at
	return ""


func test_level_terraces_and_free_landings() -> String:
	return await TownTest.new()._on(func(hub: HullabalooHub, _left: Array[String]) -> String:
		await hub.get_tree().physics_frame
		await hub.get_tree().physics_frame
		var space := hub.get_world_3d().direct_space_state
		var field: Footnotes = hub.get_node("Town/Footnotes")
		for pose: Transform3D in field.copies["Terraces"]:
			var at := field.to_global(pose.origin)
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 2, at + Vector3.DOWN))
			if hit.is_empty() or absf(hit["position"].y - 0.4) > 0.001 or not Vector3.UP.is_equal_approx(hit["normal"]):
				return "No level step at %s." % at
		var ask := PhysicsShapeQueryParameters3D.new()
		var drum := CylinderShape3D.new()
		drum.height = 3
		drum.radius = 2
		ask.shape = drum
		for at: Vector2 in [Footnotes.LANDING, Footnotes.LAUNCH]:
			ask.transform = Transform3D(Basis.IDENTITY, HullabalooTown.spot(at, 1.51))
			if not space.intersect_shape(ask, 1).is_empty():
				return "No room for the zip line at %s." % at
		return "")
