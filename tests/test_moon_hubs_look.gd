extends RefCounted
## Phobos and Deimos hubs look (feat/moon-hubs-look): deterministic builds,
## preserved named nodes, zero new collision bodies, unchanged _spots(),
## light-budget cap (<= 2 new lights per hub), distinct Phobos vs Deimos
## palette constants, and clean node teardown.


func _root() -> Window:
	return (Engine.get_main_loop() as SceneTree).root


func _open(scene_path: String) -> PhobosHub:
	var hub: PhobosHub = (load(scene_path) as PackedScene).instantiate() as PhobosHub
	_root().add_child(hub)
	return hub


func _drop(node: Node) -> void:
	if node.get_parent() != null:
		node.get_parent().remove_child(node)
	node.free()


func _snapshot_meshes(node: Node) -> Array[String]:
	var lines: Array[String] = []
	for child: Node in node.get_children():
		if child.name == "Walker" or child.name == "UI" or child.name == "IsoCamera":
			continue
		var label: String = "" if child.name.begins_with("@") else String(child.name)
		if child is MeshInstance3D:
			var mi := child as MeshInstance3D
			var mat := mi.material_override as StandardMaterial3D
			var col: String = mat.albedo_color.to_html(true) if mat != null else ""
			lines.append("%s|%s|%s|%s" % [label, str(mi.position.snapped(Vector3(0.001, 0.001, 0.001))),
					str(mi.rotation_degrees.snapped(Vector3(0.01, 0.01, 0.01))), col])
		else:
			lines.append(label)
		lines.append_array(_snapshot_meshes(child))
	return lines


func _count_type(node: Node, type_name: String) -> int:
	var total: int = 1 if node.get_class() == type_name else 0
	for child: Node in node.get_children():
		if child.name == "Walker" or child.name == "UI":
			continue
		total += _count_type(child, type_name)
	return total


## The same for the animal of a deck, with the two targets that hang on the deck itself: one to begin, one to play.
func _animal_type(hub: PhobosHub, type_name: String) -> int:
	var targets: Array[Node] = [hub.animal.click, hub.animal.get("lamp_click" if hub.animal is WaterBear else "knock_click")]
	return _count_type(hub.animal, type_name) + _count_type(targets[0], type_name) + _count_type(targets[1], type_name)


## And for the deck without it.
func _deck_type(hub: PhobosHub, type_name: String) -> int:
	return _count_type(hub, type_name) - _animal_type(hub, type_name)


func _animal_problem(hub: PhobosHub) -> String:
	var has: Array[int] = [_animal_type(hub, "StaticBody3D"), _animal_type(hub, "Area3D"), _animal_type(hub, "CollisionShape3D")]
	return "" if has == [1, 2, 3] else "The animal has %s bodies, targets and shapes." % [has]


func test_phobos_and_deimos_hubs_build_deterministically() -> String:
	var problem: String = ""
	for path: String in [SceneSwitcher.PHOBOS_SCENE, SceneSwitcher.DEIMOS_SCENE]:
		var first: PhobosHub = _open(path)
		var second: PhobosHub = _open(path)
		var snap_a: Array[String] = _snapshot_meshes(first)
		var snap_b: Array[String] = _snapshot_meshes(second)
		if snap_a.is_empty():
			problem = "%s produced no meshes." % path
		elif snap_a != snap_b:
			problem = "%s differed across identical builds (%d vs %d entries)." % [path, snap_a.size(), snap_b.size()]
		_drop(first)
		_drop(second)
		if problem != "":
			break
	return problem


func test_named_nodes_exist_on_both_hubs() -> String:
	var problem: String = ""
	var phobos: PhobosHub = _open(SceneSwitcher.PHOBOS_SCENE)
	var phobos_names: Array[String] = [
		"Sky", "Sun", "Deck", "DeckPlate", "Crater", "OuterRocks", "Pad", "PadEdgeLights", "Mars",
		"Shuttle/ShuttleBody", "Shuttle/ShuttleCockpit", "Shuttle/ShuttleWingA", "Shuttle/ShuttleWingB", "Shuttle/Flyer",
		"Station", "StationDoor", "StationDome", "StationDetail",
		"ConsoleDesk", "ConsoleDesk/Desk", "ConsoleDesk/Screen", "Console",
		"BoardPanel", "BoardTrim", "Board", "Grille", "GrilleTear", "ShedSkin", "HookSign",
		"HatchPlate", "HatchLid", "Hatch",
	]
	for node_path: String in phobos_names:
		if phobos.get_node_or_null(node_path) == null:
			problem = "PhobosHub is missing node '%s'." % node_path
			break
	_drop(phobos)
	if problem != "":
		return problem

	var deimos: PhobosHub = _open(SceneSwitcher.DEIMOS_SCENE)
	var deimos_names: Array[String] = [
		"Sky", "Sun", "Deck", "DeckPlate", "Dust", "Crater", "OuterRocks", "Pad", "PadEdgeLights", "Mars",
		"Shuttle/ShuttleBody", "Shuttle/ShuttleCockpit", "Shuttle/ShuttleWingA", "Shuttle/ShuttleWingB", "Shuttle/Flyer",
		"HabSkirt", "HabBody", "HabRoof", "HabDish", "HabDoor", "HabPortA", "HabDetail",
		"ConsoleDesk", "ConsoleDesk/Desk", "ConsoleDesk/Screen", "Console",
		"BoardPanel", "BoardTrim", "Board",
		"CacheSwept", "CrateA", "CrateB", "CrateC", "CachePadlock", "CacheSign",
		"PodShell", "PodGlass", "PodWarmth", "PodSign",
	]
	for node_path: String in deimos_names:
		if deimos.get_node_or_null(node_path) == null:
			problem = "DeimosHub is missing node '%s'." % node_path
			break
	_drop(deimos)
	return problem


## The hubs with a landing pad: the farm's own moon has bare ground until part 3 builds one (OwnMoonHub).
func _padded() -> Array[String]:
	return SceneSwitcher.HUB_SCENES.filter(func(path: String) -> bool: return path != SceneSwitcher.OWN_MOON_SCENE)


## Every outpost has its trail of dashes. Only Hullabaloo has none, by design: Ta-Dah has a road instead.
func _trail_problem(hub: Node, path: String) -> String:
	var trail := hub.get_node_or_null("ZoneTrail") as MultiMeshInstance3D
	if path == SceneSwitcher.HULLABALOO_SCENE:
		return "" if trail == null and hub.has_node("Town/Road") else "%s: a road, and no trail." % path
	return "" if trail != null and not (trail.get_meta(ZoneTrail.PLACED_META, []) as Array).is_empty() else "%s has lost its trail." % path


## The pad is one model in the room the drum pad (its stand-in) has, and nobody can bump into it.
func test_the_cute_pad_is_flat_and_only_to_look_at() -> String:
	var problem: String = ""
	for path: String in _padded():
		var hub: PhobosHub = _open(path)
		var pad := hub.get_node("Pad") as Node3D
		if pad.position != Vector3(hub.shuttle.position.x, 0.0, hub.shuttle.position.z) or pad.scene_file_path != ShuttleModel.CUTE_PAD:
			problem = "%s: the pad model is not under the shuttle." % path
		elif hub.has_node("PadRim") or hub.has_node("PadDetail"):
			problem = "%s: the drum pad shows through the model." % path
		elif not pad.find_children("*", "CollisionObject3D", true, false).is_empty():
			problem = "%s: the pad has collision." % path
		elif pad.find_children("emit_*", "MeshInstance3D", true, false).is_empty():
			problem = "%s: the pad has no lamps." % path
		for node: Node in pad.find_children("*", "MeshInstance3D", true, false):
			var part := node as MeshInstance3D
			if pad.get_node("Drift").is_ancestor_of(part) or pad.get_node("Pips").is_ancestor_of(part):
				continue
			var box: AABB = part.transform * part.get_aabb()
			var wide: float = MoonLook.CUTE_PAD_RADIUS_M + 0.01
			if box.end.y > 0.37 or maxf(box.end.x, box.end.z) > wide or minf(box.position.x, box.position.z) < -wide:
				problem = "%s: the pad is no taller and no wider than the drum with its bollards was: %s" % [path, box]
			# Only the bumpers may stand up: all the rest is the flat floor the trail is told of.
			for surface: int in part.mesh.get_surface_count():
				for point: Vector3 in part.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX] as PackedVector3Array:
					var at: Vector3 = part.transform * point
					if at.y > MoonLook.CUTE_PAD_TOP_M + 0.001 and not MoonLook.CUTE_PAD_BUMPERS.any(func(bumper: Vector3) -> bool:
							return Vector2(at.x, at.z).distance_to(Vector2(bumper.x, bumper.y)) <= bumper.z):
						problem = "%s: something stands up on the pad's floor at %s." % [path, at]
		_drop(hub)
	return problem


## The drift on the pad's rim: the place's own colour, low, and only where nobody walks. The
## trail is not told of it, so it must keep clear of every dash.
func test_the_drift_lies_on_the_pads_rim_out_of_the_way() -> String:
	var problem: String = ""
	var colors: Array[Color] = []
	var shapes: Array[String] = []
	for path: String in _padded():
		var hub: PhobosHub = _open(path)
		var drift := hub.get_node_or_null("Pad/Drift") as Node3D
		if drift == null or drift.scene_file_path != ShuttleModel.CUTE_DRIFT or not drift.find_children("*", "CollisionObject3D", true, false).is_empty() \
				or not drift.find_children("*", "Light3D", true, false).is_empty():
			if problem == "":
				problem = "%s: no drift, or one you can bump into, or one that shines." % path
			_drop(hub)
			continue
		colors.append(hub.shuttle.dust_col)
		var lying: String = ""
		for node: Node in drift.find_children("*", "MeshInstance3D", true, false):
			var part := node as MeshInstance3D
			if String(part.name).begins_with("drift_"):
				lying += String(part.name).right(1)
			for surface: int in part.mesh.get_surface_count():
				if (part.get_active_material(surface) as BaseMaterial3D).albedo_color != hub.shuttle.dust_col:
					if problem == "":
						problem = "%s: the drift is what the shuttle blows up." % path
				for point: Vector3 in part.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX] as PackedVector3Array:
					var at: Vector3 = part.transform * point
					if at.y > 0.45 or not _in_drift(Vector2(at.x, at.z)):
						if problem == "":
							problem = "%s: the drift is in the way at %s." % [path, at]
		if lying == "" or shapes.has(lying):
			if problem == "":
				problem = "%s: no drift, or the same ones as another place: '%s'." % [path, lying]
		shapes.append(lying)
		var trail := hub.get_node_or_null("ZoneTrail") as MultiMeshInstance3D
		var trail_problem: String = _trail_problem(hub, path)
		if trail_problem != "":
			if problem == "":
				problem = trail_problem
		for dash: Transform3D in (trail.get_meta(ZoneTrail.PLACED_META, []) if trail != null else []):
			var off: Vector3 = dash.origin - drift.global_position
			if _in_drift(Vector2(off.x, off.z)):
				if problem == "":
					problem = "%s: the drift buries the trail at %s." % [path, dash.origin]
		_drop(hub)
	for i: int in colors.size():
		if colors.find(colors[i]) != i:
			if problem == "":
				problem = "Each place has its own dust: %s" % [colors]
	return problem


## Each stop's pad has its own paint and its own number of dots, flat on the floor and clear of
## the trail and the drift, so the stops are told apart from the pad alone.
func test_each_pad_has_its_own_paint_and_number() -> String:
	var problem: String = ""
	var plates: Array[Color] = []
	var marks: Array[Color] = []
	var numbers: Array[int] = []
	for path: String in _padded():
		var hub: PhobosHub = _open(path)
		var pad := hub.get_node("Pad") as Node3D
		plates.append(_paint_of(pad, "44646A"))
		marks.append(_paint_of(pad, "EE6941"))
		var pips: Array[Node] = pad.get_node("Pips").get_children()
		numbers.append(pips.size())
		var trail := hub.get_node_or_null("ZoneTrail") as MultiMeshInstance3D
		var trail_problem: String = _trail_problem(hub, path)
		if trail_problem != "":
			if problem == "":
				problem = trail_problem
		for node: Node in pips:
			var pip := node as MeshInstance3D
			var top: float = (pip.transform * pip.get_aabb()).end.y
			if top <= MoonLook.CUTE_PAD_TOP_M or top > MoonLook.CUTE_PAD_TOP_M + 0.02:
				if problem == "":
					problem = "%s: a dot is painted on the floor, not %s m up." % [path, top]
			var out := Vector2(pip.position.x, pip.position.z)
			if out.length() + MoonLook.PIP_RADIUS_M > MoonLook.CUTE_PAD_RADIUS_M or _in_drift(out):
				if problem == "":
					problem = "%s: a dot is off the pad, or under the drift, at %s." % [path, out]
			for dash: Transform3D in (trail.get_meta(ZoneTrail.PLACED_META, []) if trail != null else []):
				var off: Vector3 = dash.origin - pad.global_position
				if Vector2(off.x, off.z).distance_to(out) < MoonLook.PIP_RADIUS_M + 0.6:
					if problem == "":
						problem = "%s: a dot is under the trail at %s." % [path, out]
		_drop(hub)
	for i: int in numbers.size():
		if numbers.find(numbers[i]) != i or plates.find(plates[i]) != i or marks.find(marks[i]) != i:
			if problem == "":
				problem = "Each stop has its own number and paint: %s %s %s" % [numbers, plates, marks]
	return problem


## The colour the pad's `material` (named in the model by the colour it was made in) is seen in.
func _paint_of(pad: Node3D, material: String) -> Color:
	for node: Node in pad.find_children("*", "MeshInstance3D", true, false):
		var part := node as MeshInstance3D
		for surface: int in part.mesh.get_surface_count():
			if part.mesh.surface_get_material(surface) != null and part.mesh.surface_get_material(surface).resource_name == material:
				return (part.get_active_material(surface) as BaseMaterial3D).albedo_color
	return Color.BLACK


## True where the drift's three crescents may lie, seen from the pad's middle: past the door's step
## at the nearest, and off the side the paths leave by.
func _in_drift(at: Vector2) -> bool:
	var angle: float = fposmod(rad_to_deg(at.angle()), 360.0)
	var there: bool = [Vector2(92.0, 118.0), Vector2(150.0, 222.0), Vector2(254.0, 300.0)].any(func(arc: Vector2) -> bool:
		return angle >= arc.x - 3.0 and angle <= arc.y + 3.0)
	return there and at.length() >= 6.8 and at.length() <= 10.1


## The ship's boxes at Phobos and Deimos, where they have been since the hubs were made.
const HULL_BOXES: Dictionary[String, Array] = {
	"ShuttleBody": [Vector3(-14.0, 1.6, 1.0), Vector3(9.0, 3.2, 3.6)],
	"ShuttleCockpit": [Vector3(-19.2, 1.9, 1.0), Vector3(2.0, 2.0, 2.6)],
	"ShuttleWingA": [Vector3(-13.0, 0.5, -2.6), Vector3(4.0, 0.3, 3.0)],
	"ShuttleWingB": [Vector3(-13.0, 0.5, 4.6), Vector3(4.0, 0.3, 3.0)],
}


## Runs `check` as if the shuttle's model files were missing.
func _without_models(check: Callable) -> Variant:
	var was: String = ShuttleModel.folder
	ShuttleModel.folder = "res://nowhere/"
	var result: Variant = check.call()
	ShuttleModel.folder = was
	return result


## Where a stop's ship stands.
func _ship_place(hub: PhobosHub, path: String) -> Vector3:
	match path:
		SceneSwitcher.HULLABALOO_SCENE:
			return HullabalooTown.spot(HullabalooHub.PAD_AT)
		SceneSwitcher.OWN_MOON_SCENE:
			return hub._spots()["Ship"]
	return Vector3(-14.0, 0.0, 1.0)


## What is wrong with the hull's collision at Phobos or Deimos, or "".
func _hull_problem(hub: PhobosHub) -> String:
	for part: String in HULL_BOXES:
		var body := hub.get_node("Shuttle/" + part) as StaticBody3D
		var shape := (body.get_child(0) as CollisionShape3D).shape as BoxShape3D
		if not body.global_position.is_equal_approx(HULL_BOXES[part][0]) or shape.size != HULL_BOXES[part][1] or body.collision_layer != 1:
			return "%s's collision is not where it was." % part
	return ""


## Every stop has one ship, the real one, parked in its place, with nothing else in the Flyer but
## its hat. The hull's collision is where it has been since the hubs were made.
func test_one_real_ship_stands_at_every_stop_on_its_old_boxes() -> String:
	var problem: String = ""
	for path: String in SceneSwitcher.HUB_SCENES:
		var hub: PhobosHub = _open(path)
		var ships: Array[Node] = hub.find_children("*", "Node3D", true, false).filter(func(node: Node) -> bool:
			return node is ShuttleModel or node.scene_file_path == ShuttleModel.CUTE_SHIP)
		var real := hub.get_node_or_null("Shuttle/Flyer/Ship") as Node3D
		var beside: Array = hub.shuttle.flyer.get_children().map(func(node: Node) -> String: return String(node.name))
		beside.erase("Ship")
		beside.erase("Hat")
		if real == null or ships != [hub.shuttle, real]:
			problem = "%s: one real ship and no other: %s" % [path, ships]
		elif not real.global_transform.is_equal_approx(Transform3D(Basis.IDENTITY, _ship_place(hub, path))) or not real.is_visible_in_tree():
			problem = "%s: the ship is not in its place: %s" % [path, real.global_transform]
		elif not beside.is_empty():
			problem = "%s: %s stand in the real ship." % [path, beside]
		elif path in [SceneSwitcher.PHOBOS_SCENE, SceneSwitcher.DEIMOS_SCENE] and _hull_problem(hub) != "":
			problem = "%s: %s" % [path, _hull_problem(hub)]
		_drop(hub)
	return problem


## The middle of the stand-in pad, and where its lamps stand from there (x, z): the amber and teal
## ones along the edge, in turn, and the beacons on the bollards.
const PAD_MIDDLE := Vector3(-14.0, 0.0, 1.0)
const EDGE_LAMPS: Dictionary[int, Array] = {
	8: [Vector2(7.3448, 3.0423), Vector2(3.0423, 7.3448), Vector2(-3.0423, 7.3448), Vector2(-7.3448, 3.0423), Vector2(-7.3448, -3.0423), Vector2(-3.0423, -7.3448), Vector2(3.0423, -7.3448), Vector2(7.3448, -3.0423)],
	6: [Vector2(6.8849, 3.975), Vector2(0.0, 7.95), Vector2(-6.8849, 3.975), Vector2(-6.8849, -3.975), Vector2(0.0, -7.95), Vector2(6.8849, -3.975)],
}
const BEACONS: Dictionary[int, Array] = {
	8: [Vector2(7.2, 0.0), Vector2(5.0912, 5.0912), Vector2(0.0, 7.2), Vector2(-5.0912, 5.0912), Vector2(-7.2, 0.0), Vector2(-5.0912, -5.0912), Vector2(0.0, -7.2), Vector2(5.0912, -5.0912)],
	6: [Vector2(7.2, 0.0), Vector2(3.6, 6.2354), Vector2(-3.6, 6.2354), Vector2(-7.2, 0.0), Vector2(-3.6, -6.2354), Vector2(3.6, -6.2354)],
}


## What is wrong with a lamp of the stand-in pad, or "": `foot` stands at `at` (x, z) from the
## pad's middle, `foot_y` up, and `lamp` right over it at `lamp_y`, shining in `color`.
func _lamp_problem(foot: MeshInstance3D, lamp: MeshInstance3D, at: Vector2, foot_y: float, lamp_y: float, color: Color, energy: float) -> String:
	var over: Vector3 = PAD_MIDDLE + Vector3(at.x, 0.0, at.y)
	if foot.global_position.distance_to(over + Vector3.UP * foot_y) > 0.001 or lamp.global_position.distance_to(over + Vector3.UP * lamp_y) > 0.001:
		return "a lamp stands at %s on %s, not at %s." % [lamp.global_position, foot.global_position, over]
	var glow := lamp.material_override as StandardMaterial3D
	if not lamp.is_visible_in_tree() or glow == null or not glow.emission_enabled or glow.emission != color or not is_equal_approx(glow.emission_energy_multiplier, energy):
		return "the lamp at %s does not glow as it should." % at
	return ""


## What is wrong with where the stand-in pad's drum, rim and lamps are, or "".
func _drum_problem(hub: PhobosHub, sides: int) -> String:
	var drums: Dictionary[String, Array] = { "Pad": [0.05, 8.0, 0.1], "PadRim": [0.02, 8.6, 0.06] }
	for part: String in drums:
		var seen := hub.get_node(part) as MeshInstance3D
		var drum := seen.mesh as CylinderMesh
		if not seen.is_visible_in_tree() or not seen.global_transform.is_equal_approx(Transform3D(Basis.IDENTITY, PAD_MIDDLE + Vector3.UP * drums[part][0])):
			return "%s is not in its place: %s" % [part, seen.global_transform]
		if drum == null or drum.radial_segments != sides or not is_equal_approx(drum.top_radius, drums[part][1]) or not is_equal_approx(drum.bottom_radius, drums[part][1]) or not is_equal_approx(drum.height, drums[part][2]):
			return "%s has lost its shape." % part
	var edge: Array[Node] = hub.get_node("PadEdgeLights").get_children()
	var bollards: Array[Node] = hub.get_node("PadDetail").get_children().slice(2)  # after the cross
	for i: int in sides:
		var at: Vector2 = EDGE_LAMPS[sides][i]
		var wrong: String = _lamp_problem(edge[2 * i], edge[2 * i + 1], at, 0.09, 0.145, [ScopeTheme.AMBER, ScopeTheme.TEAL][i % 2], 0.85)
		var along: Vector3 = (edge[2 * i + 1] as Node3D).global_basis.x
		if wrong == "" and absf(along.dot(Vector3(at.x, 0.0, at.y).normalized())) > 0.001:
			wrong = "the lamp at %s does not lie along the edge." % at
		if wrong == "":
			wrong = _lamp_problem(bollards[2 * i], bollards[2 * i + 1], BEACONS[sides][i], 0.2, 0.34, ScopeTheme.TEAL, 0.55)
		if wrong != "":
			return wrong
	return ""


## With its model files missing the ship is still there: its boxes drawn right where the hull
## collides, with their detail (in the ship's own frame, under the Flyer), on a flat drum pad with
## its lamps. No half of the real ship is left beside them.
func test_boxes_and_a_drum_pad_stand_in_for_missing_models() -> String:
	return _without_models(func() -> String:
		var problem: String = ""
		for path: String in [SceneSwitcher.PHOBOS_SCENE, SceneSwitcher.DEIMOS_SCENE]:
			var hub: PhobosHub = _open(path)
			if _hull_problem(hub) != "":
				problem = "%s: %s" % [path, _hull_problem(hub)]
			for part: String in HULL_BOXES:
				var seen := hub.get_node_or_null("Shuttle/Flyer/" + part) as MeshInstance3D
				if seen == null or not seen.is_visible_in_tree():
					problem = "%s: nothing stands in for %s." % [path, part]
				elif not seen.global_position.is_equal_approx(HULL_BOXES[part][0]) or (seen.mesh as BoxMesh).size != HULL_BOXES[part][1]:
					problem = "%s: %s is not drawn where it was." % [path, part]
			var detail: Node = hub.get_node_or_null("Shuttle/Flyer/ShuttleDetail")
			if detail == null or detail.get_child_count() != 14:
				problem = "%s: the detail on the boxes changed." % path
			for gone: String in ["Shuttle/Flyer/Ship", "Shuttle/Flyer/Hat", "Shuttle/ShuttleDock"]:
				if hub.has_node(gone):
					problem = "%s: %s is there without its model." % [path, gone]
			var sides: int = 6 if path == SceneSwitcher.DEIMOS_SCENE else 8
			if not hub.get_node("Pad") is MeshInstance3D or not hub.has_node("PadRim") or hub.get_node("PadDetail").get_child_count() != 2 + 2 * sides:
				problem = "%s: the drum pad changed." % path
			elif hub.get_node("PadEdgeLights").get_child_count() != 2 * sides:
				problem = "%s: the drum pad has lost its lamps." % path
			elif _drum_problem(hub, sides) != "":
				problem = "%s: %s" % [path, _drum_problem(hub, sides)]
			_drop(hub)
		return problem) as String


func test_collision_counts_lights_and_spots_are_unchanged() -> String:
	var problem: String = ""
	var phobos: PhobosHub = _open(SceneSwitcher.PHOBOS_SCENE)
	var p_static: int = _deck_type(phobos, "StaticBody3D")
	var p_area: int = _deck_type(phobos, "Area3D")
	var p_lights: int = _count_type(phobos, "OmniLight3D")
	if p_static != 10 + 1 + 1:
		problem = "PhobosHub StaticBody3D count changed: expected 12 (one is the practice slab, one the finds' rack, one the hamster), got %d." % p_static
	elif p_area != 5 + 1 + 1 + 5 + 1 + 4 or phobos.lab_click == null or phobos.slab_click == null or phobos.rope_click == null or phobos.get_node_or_null("LedgeRope") != phobos.rope_click:
		problem = "PhobosHub needs the five deck targets, the ledge rope, the practice slab, the finds' rack, four finds, the instrument room's door and the hamster with its three cards, got %d." % p_area
	elif p_lights > 2:
		problem = "PhobosHub added too many lights: %d (max 2)." % p_lights
	elif phobos._spots() != {
		"Console": Vector3(-6.0, 0.0, 3.0),
		"Board": Vector3(-3.0, 0.0, -8.6),
		"HookSign": Vector3(9.5, 0.0, -8.6),
		"Hatch": Vector3(14.0, 0.0, -2.0),
		"Desk": Vector3(5.0, 0.0, -4.5),
	}:
		problem = "PhobosHub _spots() changed."
	if problem == "":
		problem = _animal_problem(phobos)
	_drop(phobos)
	if problem != "":
		return problem

	var deimos: PhobosHub = _open(SceneSwitcher.DEIMOS_SCENE)
	var d_static: int = _deck_type(deimos, "StaticBody3D")
	var d_area: int = _deck_type(deimos, "Area3D")
	var d_lights: int = _count_type(deimos, "OmniLight3D")
	if d_static != 13 + 1 + 1:
		problem = "DeimosHub StaticBody3D count changed: expected 15 (one is the finds' rack, one the raccoon), got %d." % d_static
	elif d_area != 7 + 7 + 1 + 4:
		problem = "DeimosHub Area3D count changed: expected 19 (camp, deep stores hatch, stray cases, the long jump's sign, the finds' rack, six finds and the raccoon with its three lamps among them), got %d." % d_area
	elif d_lights > 3:
		problem = "DeimosHub added too many lights: %d (max 3: two of its own and the camp's lantern)." % d_lights
	elif deimos._spots() != {
		"Console": Vector3(-6.0, 0.0, 3.0),
		"Board": Vector3(-3.0, 0.0, -8.6),
		"Cache": Vector3(10.0, 0.0, -8.0),
		"Pod": Vector3(16.0, 0.0, -2.5),
	}:
		problem = "DeimosHub _spots() changed."
	if problem == "":
		problem = _animal_problem(deimos)
	_drop(deimos)
	return problem


func test_phobos_and_deimos_differ_in_look_constants() -> String:
	if MoonLook.PHOBOS_DECK == MoonLook.DEIMOS_DECK:
		return "Phobos and Deimos deck colours must differ."
	if MoonLook.PHOBOS_CRATER == MoonLook.DEIMOS_CRATER:
		return "Phobos and Deimos crater colours must differ."
	if MoonLook.PHOBOS_HULL == MoonLook.DEIMOS_HULL:
		return "Phobos and Deimos shuttle hull colours must differ."
	if MoonLook.PHOBOS_SKY == MoonLook.DEIMOS_SKY:
		return "Phobos and Deimos sky colours must differ."
	return ""
