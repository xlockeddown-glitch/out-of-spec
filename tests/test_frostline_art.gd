extends RefCounted
## Frostline Base's own props (slice 500): in the right hub only, over the same solids, clear of signs and of every way to walk,
## with goods that differ to the eye and stand where they are clicked.

const Look: GDScript = preload("res://tests/helpers/look.gd")
const FROSTLINE: String = "res://scenes/moon_hub.tscn"
const OTHERS: Array[String] = [
	"res://scenes/phobos_hub.tscn", "res://scenes/deimos_hub.tscn", "res://scenes/belt_hub.tscn", "res://scenes/hullabaloo_hub.tscn", "res://scenes/own_moon_hub.tscn",
]
const NODES: Array[String] = ["IceShopLook", "IceHatchLook", "ShelterLook", "BoardLook"]
## A sign's painted line needs this much clear air under its middle.
const SIGN_CLEAR_M: float = 0.2
## Two goods look different when the mean of their paint is this far apart.
const COLOUR_APART: float = 0.12

## The solids the new props stand over: name -> [middle, size].
const SOLIDS: Dictionary = {
	"ShopCounter": [Vector3(3.0, 0.5, -6.0), Vector3(5.4, 1.0, 1.2)], "DepthHatch": [Vector3(6.0, 1.0, 4.0), Vector3(2.6, 2.0, 1.4)],
	"ShelterBack": [Vector3(10.0, 1.5, -14.2), Vector3(5.6, 3.0, 0.4)], "ShelterWest": [Vector3(7.3, 1.5, -12.0), Vector3(0.4, 3.0, 4.4)],
	"ShelterEast": [Vector3(12.7, 1.5, -12.0), Vector3(0.4, 3.0, 4.4)],
}
## The loose rocks round the deck's edge: where each lies (x, z), with how wide it is as y.
const ROCKS: Array[Vector3] = [
	Vector3(-13.851, 1.54, -15.383), Vector3(10.278, 0.7, 18.542), Vector3(23.143, 1.82, 1.618), Vector3(-2.122, 0.98, -20.189), Vector3(-10.566, 1.54, 16.270),
	Vector3(22.386, 0.7, -0.782), Vector3(12.638, 0.98, 18.736), Vector3(-5.125, 0.7, -19.125), Vector3(21.631, 1.26, 4.994), Vector3(3.369, 0.98, 19.105),
	Vector3(-13.824, 2.1, -14.315), Vector3(-0.363, 1.26, 20.797), Vector3(-12.406, 1.26, -14.785), Vector3(19.604, 0.7, 5.994), Vector3(-16.606, 1.54, -10.784),
	Vector3(6.489, 1.26, -19.972), Vector3(7.658, 1.26, 18.042), Vector3(-6.395, 2.1, 22.301), Vector3(22.186, 0.98, 0.775), Vector3(22.693, 1.82, 4.824),
	Vector3(-3.082, 2.1, -19.457), Vector3(14.283, 0.98, 18.282), Vector3(-9.950, 1.54, 17.234), Vector3(-7.812, 0.7, 20.352), Vector3(21.725, 1.82, -6.229),
	Vector3(21.817, 0.98, 1.909),
]


func _root() -> Window:
	return (Engine.get_main_loop() as SceneTree).root


func _open(path: String) -> PhobosHub:
	var hub := (load(path) as PackedScene).instantiate() as PhobosHub
	_root().add_child(hub)
	return hub


func _drop(node: Node) -> void:
	_root().remove_child(node)
	node.free()


## Every drawn corner of a look node in the hub's frame, with its paint. Leaves out corners no triangle uses.
func _corners(hub: Node3D, node_name: String) -> Array:
	var out: Array = []
	var node := hub.get_node(node_name) as MeshInstance3D
	for surface: int in range(node.mesh.get_surface_count()):
		var arrays: Array = node.mesh.surface_get_arrays(surface)
		# A lit surface has no paint of its own: it counts as the warm light it gives.
		var paint: Variant = arrays[Mesh.ARRAY_COLOR]
		var seen: Dictionary = {}
		for index: int in (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array):
			if not seen.has(index):
				seen[index] = true
				out.append([node.transform * (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array)[index], (paint as PackedColorArray)[index] if paint != null else FrostlineProps.WARM])
	return out


func test_only_frostline_gets_its_props() -> String:
	return Look.with_fresh_models(func() -> String:
		var problem: String = ""
		var own: Array[Mesh] = [FrostlineProps.shop(), FrostlineProps.hatch(), FrostlineProps.shelter(), FrostlineProps.board()]
		for kind: int in range(FrostlineProps.ROCK_KINDS):
			own.append(FrostlineProps.rock(kind))
		for path: String in OTHERS:
			var hub: PhobosHub = _open(path)
			for node: Node in hub.find_children("*", "MeshInstance3D", true, false):
				if own.has((node as MeshInstance3D).mesh):
					problem = "%s has Frostline's %s." % [path, node.name]
			_drop(hub)
		var home: PhobosHub = _open(FROSTLINE)
		for node_name: String in NODES:
			if home.get_node_or_null(node_name) == null:
				problem = "Frostline has no %s." % node_name
		_drop(home)
		return problem) as String


func test_the_goods_stand_where_they_are_clicked_and_differ() -> String:
	return Look.with_fresh_models(func() -> String:
		var problem: String = ""
		var hub: PhobosHub = _open(FROSTLINE)
		var corners: Array = _corners(hub, "IceShopLook")
		var paints: Array[Color] = []
		for child: Node in hub.get_children():
			if not String(child.name).begins_with("Shop_"):
				continue
			var spot: Vector3 = (child as Node3D).position
			var sum := Color(0.0, 0.0, 0.0, 0.0)
			var count: int = 0
			for corner: Array in corners:
				var off: Vector3 = (corner[0] as Vector3) - spot
				# From just over the mat up, inside the click area's 0.6 m each way, short of the snowman and the lamp.
				if off.y > -0.19 and absf(off.x) < 0.42 and off.z > -0.3 and off.z < 0.6:
					sum += corner[1] as Color
					count += 1
			if count < 100:
				problem = "nothing stands where %s is clicked." % child.name
			else:
				paints.append(sum / float(count))
		if problem == "" and paints.size() != 3:
			problem = "%d goods, not three." % paints.size()
		for i: int in range(paints.size()):
			for j: int in range(i):
				var apart: float = Vector3(paints[i].r - paints[j].r, paints[i].g - paints[j].g, paints[i].b - paints[j].b).length()
				if apart < COLOUR_APART:
					problem = "goods %d and %d look alike (%.2f apart)." % [j, i, apart]
		_drop(hub)
		return problem) as String


func test_no_sign_is_covered_and_no_way_is_blocked() -> String:
	return Look.with_fresh_models(func() -> String:
		var problem: String = ""
		var hub: PhobosHub = _open(FROSTLINE)
		for node_name: String in NODES:
			var at: Vector3 = (hub.get_node(node_name) as Node3D).position
			var corners: Array = _corners(hub, node_name)
			for child: Node in hub.get_children():
				var sign_label := child as Label3D
				if sign_label == null or Vector2(sign_label.position.x - at.x, sign_label.position.z - at.z).length() > 2.5:
					continue
				for corner: Array in corners:
					var off: Vector3 = (corner[0] as Vector3) - sign_label.position
					# In front of the sign, or level with it, at its own height.
					if off.y > -SIGN_CLEAR_M and off.z > -0.05 and absf(off.x) < 1.35:
						problem = "%s reaches into the sign %s." % [node_name, sign_label.text]
					# Nothing of the board's frame stands before its painted words.
					if node_name == "BoardLook" and sign_label.position.y < 2.0 and off.z > -0.05 and absf(off.x) < 1.3 and off.y > -1.1:
						problem = "the board's frame covers its words."
			if node_name == "ShelterLook":
				for corner: Array in corners:
					var inside: Vector3 = (corner[0] as Vector3) - at
					if inside.y > MoonProps.STEP_M and inside.y < 1.9 and absf(inside.x) < 2.05 and inside.z > -1.65:
						problem = "something stands in the shelter's room or its way in, at %s." % inside
		_drop(hub)
		return problem) as String


## The solids are the layout's boxes, and each loose rock is an ice rock that fills the box set out for it, at its own place.
func test_solids_and_ice_rocks_fill_the_boxes_set_out_for_them() -> String:
	return Look.with_fresh_models(func() -> String:
		var hub: PhobosHub = _open(FROSTLINE)
		var problem: String = _solids_problem(hub)
		if problem == "":
			problem = _rocks_problem(hub)
		_drop(hub)
		return problem) as String


func _solids_problem(hub: Node3D) -> String:
	for solid_name: String in SOLIDS:
		var row: Array = SOLIDS[solid_name]
		var holders: Array[Node] = hub.get_node(solid_name).find_children("*", "CollisionShape3D", true, false)
		if holders.size() != 1:
			return "%s has %d solids." % [solid_name, holders.size()]
		var holder := holders[0] as CollisionShape3D
		if not holder.global_transform.is_equal_approx(Transform3D(Basis.IDENTITY, row[0])) or not (holder.shape as BoxShape3D).size.is_equal_approx(row[1]):
			return "the solid %s changed." % solid_name
	for look_name: String in NODES:
		if not hub.get_node(look_name).find_children("*", "CollisionObject3D", true, false).is_empty():
			return "%s brings a solid of its own." % look_name
	return ""


func _rocks_problem(hub: PhobosHub) -> String:
	var ice: Array[Mesh] = []
	for kind: int in range(FrostlineProps.ROCK_KINDS):
		ice.append(FrostlineProps.rock(kind))
	var count: int = 0
	for child: Node in hub.get_node("DeckDressing").get_children():
		count += int(String(child.name).begins_with("DeckRock"))
	# The layout says how far each rock is turned; where it lies and how wide it is are written down here.
	var layout: Array[Dictionary] = BeltHub.deck_rocks(MoonPlans.craters(hub._moon(), GameState.world_seed))
	if count != ROCKS.size() or layout.size() != ROCKS.size():
		return "%d rocks for %d places, not %d." % [count, layout.size(), ROCKS.size()]
	for i: int in range(ROCKS.size()):
		var piece := hub.get_node_or_null("DeckDressing/DeckRock%d" % i) as MeshInstance3D
		if piece == null or not ice.has(piece.mesh) or not piece.is_visible_in_tree():
			return "rock %d is not a seen ice rock." % i
		var wide: float = ROCKS[i].y
		var at := Vector3(ROCKS[i].x, wide * 0.3, ROCKS[i].z)
		if piece.global_position.distance_to(at) > 0.002:
			return "rock %d lies at %s, not %s." % [i, piece.global_position, at]
		var size := Vector3(wide, wide * 0.6, wide * 0.85)
		var old: AABB = Transform3D(Basis(Vector3.UP, deg_to_rad(float(int(layout[i]["hash"]) % 90))), at) * AABB(-size * 0.5, size)
		var now: AABB = piece.global_transform * piece.mesh.get_aabb()
		if now.get_center().distance_to(old.get_center()) > old.size.length() * 0.15 or now.size.length() > old.size.length() * 1.2 or now.size.length() < old.size.length() * 0.7:
			return "rock %d is %s where its box is %s." % [i, now, old]
	return ""


func test_clock_stays_clear_of_every_prompt_and_approach() -> String:
	return Look.with_fresh_models(func() -> String:
		var hub := _open(FROSTLINE) as MoonHub
		var problem := _clock_clearance(hub)
		_drop(hub)
		return problem) as String


func _clock_clearance(hub: MoonHub) -> String:
	var clock := hub.get_node("FrostlineClock") as Node3D
	var spots := hub._spots().duplicate()
	spots["Camp"] = Camp.position(hub._moon())
	spots["Shelter"] = MoonHub.SHELTER_AT
	spots["Suit rail"] = SuitPatches.AT
	# Include the individual goods and controls, even when their prompt is disabled.
	for area: Area3D in hub.find_children("*", "Area3D", true, false):
		if area is Clickable and area != hub.clock_click:
			spots[str(area.get_path())] = hub.to_local(area.global_position)
	hub.walker.position = clock.position
	var click := hub.clock_click.position
	if not hub._clock_in_reach() or not clock.position.is_equal_approx(Vector3(click.x, 0, click.z)) \
			or not clock.position.is_equal_approx(FrostlineClock.AT):
		return "The clock and its prompt are in different places."
	var arrivals: Array[Vector3] = [BeltHub.DOCK_ARRIVE_AT, spots["Hatch"] + PhobosHub.HATCH_ARRIVE_OFFSET]
	for site: String in spots:
		var goal: Vector3 = spots[site]
		goal.y = 0.0
		spots[site] = goal
		hub.walker.position = goal
		if hub._clock_in_reach():
			return "The clock can be read from %s." % site
		for start: Vector3 in arrivals:
			var near := Geometry3D.get_closest_point_to_segment(clock.position, start, goal)
			if near.distance_to(clock.position) <= PhobosHub.REACH_M:
				return "The clock takes the prompt on the way to %s." % site
	# Test the actual silhouettes, including the sister and each pinned note, with room for a walker.
	for pick: String in ["", "ahead", "heard", "pair"]:
		FrostlineClock.show(clock, pick)
		if not clock.find_children("*", "CollisionObject3D", true, false).is_empty():
			return "The clock brings a solid of its own."
		for piece: MeshInstance3D in clock.find_children("*", "MeshInstance3D", true, false):
			var box: AABB = (hub.global_transform.affine_inverse() * piece.global_transform) * piece.get_aabb()
			var path := box.grow(ZoneTrailsOpen.BODY_M)
			path.position.y = -path.size.y * 0.5  # Project every piece onto the deck.
			for site: String in spots:
				for start: Vector3 in arrivals:
					if path.intersects_segment(start, spots[site]) != null:
						return "%s on the %s clock blocks the walk to %s." % [piece.name, pick, site]
	return ""


func test_each_ending_shows_its_time_and_note() -> String:
	var eleven_six: int = 11 * 60 + 6
	var ten_28: int = 10 * 60 + 28
	for case: Array in [["", ten_28, -1, ""], ["ahead", eleven_six, -1, "We added 38 minutes."],
			["heard", ten_28, -1, "Mars time as heard here"], ["pair", ten_28, eleven_six, "This is the right time."]]:
		var model := Node3D.new()
		FrostlineClock.show(model, case[0])
		var why: String = ""
		for clock: Array in [["Clock", case[1]], ["ClockB", case[2]]]:
			if clock[1] < 0:
				if model.has_node(clock[0]):
					why = "A second clock was not asked for."
				continue
			var hour := model.get_node_or_null(clock[0] + "/Dial/Hour") as Node3D
			var minute := model.get_node_or_null(clock[0] + "/Dial/Minute") as Node3D
			if hour == null or minute == null \
					or absf(angle_difference(hour.rotation.z, -TAU * (clock[1] % 720) / 720.0)) > 0.001 \
					or absf(angle_difference(minute.rotation.z, -TAU * (clock[1] % 60) / 60.0)) > 0.001:
				why = "%s shows the wrong time." % clock[0]
		var writing := model.get_node_or_null("Note/Writing") as Label3D
		if (writing.text if writing != null else "") != case[3]:
			why = "The note reads wrong."
		model.free()
		if why != "":
			return "%s: %s" % [case[0], why]
	return ""
