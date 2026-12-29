extends RefCounted
## Kestrel's Long List: buying, the shed, putting up, moving and taking in, the save, and a guest.

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const CommandsScript: GDScript = preload("res://scripts/autoload/FarmCommands.gd")
const SEED: int = 424242
const ME: String = "player_1"

static var _spots: Dictionary = {}


func _make() -> Node:
	var gs: Node = GameStateScript.new()
	gs.build_registry()
	gs.set_world_seed(SEED)
	gs.local_player_id = ME
	gs.credits = 100000
	return gs


## The first open spot for `id` on this seed, at least `far` cells from every one in `not_by`.
func _spot(gs: Node, id: String, not_by: Array[Vector2i] = [], far: float = 8.0) -> Vector3i:
	var key: String = id + str(not_by)
	if not _spots.has(key):
		_spots[key] = Vector3i(Structures.NO_ORIGIN.x, 0, Structures.NO_ORIGIN.y)
		for x: int in range(-30, 30):
			for z: int in range(-30, 30):
				var cell := Vector2i(x, z)
				if _spots[key].x != Structures.NO_ORIGIN.x or not_by.any(func(other: Vector2i) -> bool: return Vector2(cell - other).length() < far):
					continue
				if Structures.problem(cell, id, 0, {}, gs.stone_pieces, [], gs.dug, gs.world_seed, [], 99) == "":
					_spots[key] = Vector3i(x, 0, z)
	return _spots[key]


## Runs `body` with a fresh farm, and frees it.
func _with(body: Callable) -> String:
	var gs: Node = _make()
	var said: String = body.call(gs)
	gs.free()
	return said


func test_the_list_is_six_pieces_that_can_stand() -> String:
	var problems: PackedStringArray = []
	if Showpieces.ids().size() != 6:
		problems.append("Six pieces, got %s." % [Showpieces.ids()])
	for id: String in Showpieces.ids():
		var spec: Dictionary = Structures.spec_of(id)
		if Showpieces.price(id) <= 0 or spec.is_empty() or not spec["cost"].is_empty() or not spec["blocks"] or spec["weathers"]:
			problems.append("%s needs a price, no material, a solid body and no wear." % id)
		if Structures.kinds().has(id):
			problems.append("%s must not be on build mode's list of things to build." % id)
		if str(Showpieces.row(id)["verb"]) == "" or Showpieces.has_kind("fence"):
			problems.append("%s needs a word for pressing it, and a fence is no showpiece." % id)
	if Showpieces.buy_problem("a_moon", {}, 999999) == "":
		problems.append("What is not on the list can't be bought.")
	return "\n".join(problems)


func test_money_buys_one_and_only_one() -> String:
	return _with(func(gs: Node) -> String:
		var price: int = Showpieces.price("fountain")
		gs.credits = price - 1
		if gs.buy_showpiece("fountain", ME) == "" or gs.credits != price - 1 or not gs.showpieces.is_empty():
			return "One credit short buys nothing and takes nothing."
		gs.credits = price + 7
		if gs.buy_showpiece("fountain", ME) != "" or gs.credits != 7 or str(gs.showpieces["fountain"]["by"]) != ME:
			return "The exact price buys it and keeps who bought it: %s, %d CR." % [gs.showpieces, gs.credits]
		if Showpieces.in_the_shed(gs.showpieces, gs.structures) != (["fountain"] as Array[String]):
			return "A bought one waits in the shed."
		gs.credits = 100000
		if gs.buy_showpiece("fountain", "player_2") == "" or gs.credits != 100000 or gs.buy_showpiece("nothing", ME) == "":
			return "A second one, or a thing that isn't on the list, must be refused for free."
		return "")


func test_only_a_bought_one_goes_up_and_only_once() -> String:
	return _with(func(gs: Node) -> String:
		var at: Vector3i = _spot(gs, "tall_stack")
		var other: Vector3i = _spot(gs, "tall_stack", [Vector2i(at.x, at.z)])
		if at.x == Structures.NO_ORIGIN.x or other.x == Structures.NO_ORIGIN.x:
			return "Precondition: two open spots."
		if gs.place_structure(at, "tall_stack", 0, ME) != Showpieces.line("not_owned") or not gs.structures.is_empty():
			return "Nobody puts up what the farm hasn't bought."
		gs.buy_showpiece("tall_stack", ME)
		var before: Dictionary = gs.player_skill_xp.duplicate(true)
		var stone: int = gs.stone
		if gs.place_structure(at, "tall_stack", 0, ME) != "":
			return "A bought one goes up at Building level 1: %s" % gs.preview_structure(at, "tall_stack", 0)
		if gs.player_skill_xp != before or gs.stone != stone:
			return "It must pay no Building XP and take no stone."
		if gs.place_structure(other, "tall_stack", 0, ME) != Showpieces.line("standing"):
			return "There is only one."
		if gs.move_structure(at, other, 0, ME) != "" or Showpieces.standing_at("tall_stack", gs.structures) != Vector2i(other.x, other.z):
			return "It moves like any structure."
		var money: int = gs.credits
		if gs.remove_structure(other, ME) != "" or gs.credits != money or gs.stone != stone or gs.player_skill_xp != before:
			return "Taking it in pays nothing back."
		if Showpieces.in_the_shed(gs.showpieces, gs.structures) != (["tall_stack"] as Array[String]) or gs.place_structure(at, "tall_stack", 0, ME) != "":
			return "Taken in, it waits in the shed and can go up again for nothing."
		return "")


func test_a_save_keeps_them_and_an_old_one_has_none() -> String:
	var problems: PackedStringArray = []
	var kept: Dictionary = GameState.showpieces
	var stood: Dictionary = GameState.structures
	var data: Dictionary = SaveGame.snapshot()
	var farm: Dictionary = data["farm"] if data.has("farm") else data
	if not farm.has("showpieces"):
		problems.append("The save must hold them.")
	if not GameState.SAVED_LATER.has("showpieces"):
		problems.append("A save from before them must still load.")
	GameState.showpieces = kept
	GameState.structures = stood
	for bad: Variant in [[], "x", { 3: {} }, { "fountain": 1 }, { "fountain": { "by": 2, "day": 1 } }, { "fountain": { "by": "a", "day": "b" } },
			{ "farm_sign": { "by": "a", "day": 1, "text": 5 } }]:
		if Showpieces.saved_problem(bad) == "":
			problems.append("A damaged save must be refused: %s" % [bad])
	if Showpieces.saved_problem({ "farm_sign": { "by": ME, "day": 62, "text": "Dust" }, "gone": { "by": "", "day": 0 } }) != "":
		problems.append("A good one must load.")
	var stands: Dictionary = { Vector2i(3, 3): { "kind": "the_click", "rot": 0 } }
	var clean: Dictionary = Showpieces.clean({ "farm_sign": { "by": ME, "day": 62, "text": "Dust" }, "gone": { "by": "", "day": 0 } }, stands)
	if clean != { "farm_sign": { "by": ME, "day": 62, "text": "Dust" }, "the_click": { "by": "", "day": 0 } }:
		problems.append("Unknown ones go, and what stands on the farm was paid for: %s" % clean)
	return "\n".join(problems)


func test_a_farm_goes_through_a_file_with_its_showpieces() -> String:
	var gs: Node = _make()
	var next: Node = _make()
	var at: Vector3i = _spot(gs, "moon_clock")
	gs.buy_showpiece("moon_clock", ME)
	gs.buy_showpiece("farm_sign", "player_2")
	gs.paint_farm_sign("Second Sunrise")
	gs.place_structure(at, "moon_clock", 1, ME)
	var data: Dictionary = gs.farm_to_dict()
	var problem: String = next.farm_dict_problem(data)
	if problem == "":
		next.farm_from_dict(data)
		if next.showpieces != gs.showpieces or Showpieces.standing_at("moon_clock", next.structures) != Vector2i(at.x, at.z):
			problem = "Got %s, wanted %s." % [next.showpieces, gs.showpieces]
		elif Showpieces.sign_text(next) != "Second Sunrise":
			problem = "The sign keeps its name."
		data.erase("showpieces")
		data["structures"] = {}
		problem = problem if problem != "" else next.farm_dict_problem(data)
		if problem == "":
			next.farm_from_dict(data)
			problem = "" if next.showpieces.is_empty() else "An older save has none: %s" % next.showpieces
	gs.free()
	next.free()
	return problem


func test_a_guest_buys_and_puts_up_through_the_host() -> String:
	var commands: Node = CommandsScript.new()
	commands.state = _make()
	var gs: Node = commands.state
	var at: Vector3i = _spot(gs, "fountain")
	var guest: Node = _make()
	var problem: String = ""
	var before: int = gs.credits
	if commands.execute("player_2", &"buy_showpiece", [7]) == "":
		problem = "A wrong type must be refused."
	elif commands.execute("player_2", &"buy_showpiece", ["fountain"]) != "" or gs.credits != before - Showpieces.price("fountain"):
		problem = "A guest buys from the shared wallet."
	elif str(gs.showpieces["fountain"]["by"]) != "player_2":
		problem = "The guest is the buyer: %s" % gs.showpieces
	elif commands.execute("player_2", &"place_structure", [at, "fountain", 0]) != "":
		problem = "A guest puts it up."
	else:
		problem = _mirrored(gs, guest)
	guest.free()
	gs.free()
	commands.free()
	return problem


## The guest's farm after the host's news: the same showpieces, and the panel is told of a sale.
func _mirrored(gs: Node, guest: Node) -> String:
	var was_guest: bool = FarmCommands.guest
	var open: bool = SaveGame.farm_open
	FarmCommands.guest = true
	var problem: String = FarmSync.join(FarmSync.capture(gs), guest)
	if problem == "" and (guest.showpieces != gs.showpieces or Showpieces.standing_at("fountain", guest.structures) == Structures.NO_ORIGIN):
		problem = "Joining brings the host's showpieces: %s." % guest.showpieces
	var told: Array[int] = [0]
	guest.structures_changed.connect(func() -> void: told[0] += 1)
	gs.buy_showpiece("the_click", ME)
	if problem == "":
		problem = FarmSync.update(FarmSync.capture(gs), guest)
	if problem == "" and (not guest.showpieces.has("the_click") or told[0] != 1):
		problem = "A sale alone reaches the guest and shows, told %d times: %s." % [told[0], guest.showpieces]
	FarmCommands.guest = was_guest
	SaveGame.farm_open = open
	return problem


func test_the_farm_sign_says_the_farms_name() -> String:
	return _with(func(gs: Node) -> String:
		var none: Dictionary = gs.showpieces.duplicate(true)
		gs.paint_farm_sign("Dust")
		if gs.showpieces != none:
			return "No sign, no paint."
		gs.buy_showpiece(Showpieces.SIGN, ME)
		if Showpieces.sign_text(gs) == "":
			return "An unpainted sign still says something."
		gs.paint_farm_sign("  Dust [b]Bowl[/b]\n ")
		var said: String = Showpieces.sign_text(gs)
		if not said.begins_with("Dust") or said.contains("\n") or not Showpieces.press_text(gs, Showpieces.SIGN).begins_with(said):
			return "The name is cleaned and read out: '%s', '%s'." % [said, Showpieces.press_text(gs, Showpieces.SIGN)]
		return "")


## 3 m of steel, 11.5 x 10-6 per degree: 7 degrees above 20 is 0.2415 mm.
func test_the_stack_grows_as_steel_does() -> String:
	if not is_equal_approx(Showpieces.stack_growth_mm(27.0), 0.2415) or not is_zero_approx(Showpieces.stack_growth_mm(20.0)) \
			or not is_equal_approx(Showpieces.stack_growth_mm(-20.0), -1.38):
		return "Growth at 27 °C: %f mm." % Showpieces.stack_growth_mm(27.0)
	var row: Dictionary = Showpieces.row(Showpieces.STACK)
	var warm: String = Showpieces._stack_text(str(row["press"]), 27.0)
	var cold: String = Showpieces._stack_text(str(row["press"]), -20.0)
	var even: String = Showpieces._stack_text(str(row["press"]), 20.0)
	if not warm.contains("27.0 °C") or not warm.contains("0.24 mm taller") or not cold.contains("1.38 mm shorter") or not even.contains("exactly"):
		return "\n".join([warm, cold, even])
	return ""


func test_the_clock_is_at_its_mark_when_a_window_opens() -> String:
	for moon: String in [Shuttle.PHOBOS, Shuttle.DEIMOS]:
		var cycle: Array[float] = Shuttle.cycle(moon)
		var opens: float = (cycle[2] + cycle[0] * 5.0) / 24.0
		var turn: float = Showpieces.moon_turn(moon, opens + 0.0001)
		if turn > 0.01:
			return "%s should be at the mark as its window opens, is at %f." % [moon, turn]
		if Shuttle.window_line(moon, opens - 0.02) == Shuttle.window_line(moon, opens + 0.02):
			return "%s: its window really opens there." % moon
		if absf(Showpieces.moon_turn(moon, opens + cycle[0] / 48.0) - 0.5) > 0.01:
			return "%s goes round once a cycle." % moon
	return ""


func test_pressing_one_says_something_plain() -> String:
	return _with(func(gs: Node) -> String:
		for id: String in Showpieces.ids():
			gs.buy_showpiece(id, ME)
			var said: String = Showpieces.press_text(gs, id)
			if said.length() < 20 or said.contains("[") or said.contains("%") or not said.contains("Bought by"):
				return "%s: '%s'" % [id, said]
		return "")


## What is drawn stays over the cells it takes, and as tall as the table says.
func test_each_model_fits_its_ground() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var problems: PackedStringArray = []
	for id: String in Showpieces.ids():
		var spec: Dictionary = Structures.spec_of(id)
		var model := ShowpieceModel.make(id)
		tree.root.add_child(model)
		var box := AABB()
		for part: Node in model.find_children("*", "MeshInstance3D", true, false):
			var mesh := part as MeshInstance3D
			box = box.merge(model.global_transform.affine_inverse() * mesh.global_transform * mesh.get_aabb())
		var half := Vector2(spec["wide"], spec["deep"]) * Terrain.CELL_M * 0.5
		if box.position.x < -half.x or box.end.x > half.x or box.position.z < -half.y or box.end.z > half.y:
			problems.append("%s is drawn over its edge: %s." % [id, box])
		if absf(box.end.y - float(spec["height"])) > 0.45 or box.position.y < -0.05:
			problems.append("%s is %f m tall, the table says %f." % [id, box.end.y, spec["height"]])
		if id == "bronze_spider":
			var feet: float = INF
			for part: Node in model._bronze.find_children("*", "MeshInstance3D", true, false):
				feet = minf(feet, ((part as MeshInstance3D).global_transform * (part as MeshInstance3D).get_aabb()).position.y)
			if absf(feet - 0.57) > 0.01:
				problems.append("She stands on her plinth, not in it: %f." % feet)
		model.press()
		model._move(0.4)
		if not model.is_busy():
			problems.append("%s: a press shows." % id)
		if id == "moon_clock":
			var gaps: Dictionary[String, float] = _arm_gaps(model)
			for pair: String in gaps:
				print("clock gap ", pair, " ", snappedf(gaps[pair], 0.0001))
				if gaps[pair] < 0.02:
					problems.append("Clock arms, %s: only %f m clear, wanted 0.02." % [pair, gaps[pair]])
		model.free()
	return "\n".join(problems)


## What is drawn of each stays inside its triangle limit (the drops count), the spider is as wide as her plinth
## wants, and no drop is drawn inside out.
func test_triangle_limits_spider_span_and_drops() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var limits: Dictionary[String, int] = { "fountain": 6000, "bronze_spider": 7000, "moon_clock": 5000 }
	var problems: PackedStringArray = []
	for id: String in limits:
		var model := ShowpieceModel.make(id)
		tree.root.add_child(model)
		var tris: int = 0
		for part: Node in model.find_children("*", "MeshInstance3D", true, false):
			tris += (part as MeshInstance3D).mesh.get_faces().size() / 3
		for many: Node in model.find_children("*", "MultiMeshInstance3D", true, false):
			var many_mesh := (many as MultiMeshInstance3D).multimesh
			tris += many_mesh.mesh.get_faces().size() / 3 * many_mesh.instance_count
		if tris > limits[id]:
			problems.append("%s is %d triangles, the limit is %d." % [id, tris, limits[id]])
		if id == "bronze_spider":
			var span: float = TankRoom.leg_span(model._bronze)
			if absf(span - ShowpieceModel.SPIDER_SPAN_M) > 0.05:
				problems.append("She is %f m foot to foot, wanted %f." % [span, ShowpieceModel.SPIDER_SPAN_M])
		if id == "fountain":
			# A headless MultiMesh keeps no transforms, so ask the function that makes them.
			for up: float in [1.0, ShowpieceModel.WISH_UP]:
				for step: int in 5:
					for i: int in ShowpieceModel.DROPS:
						var basis: Basis = ShowpieceModel.drop_transform(i, 0.7 + 0.9 * step, up).basis
						if basis.determinant() <= 0.0:
							problems.append("Drop %d is drawn inside out." % i)
							break
		model.free()
	return "\n".join(problems)


## The smallest clear air, m, between the two clock arms turned to the same bearing, for each pair:
## tube to tube, each tube to the other's moon and each tube to the other arm's hub.
## Segment to segment, and the hubs and moons as drawn.
func _arm_gaps(model: ShowpieceModel) -> Dictionary[String, float]:
	var p_reach: float = ShowpieceModel.ARMS_M["phobos"]
	var d_reach: float = ShowpieceModel.ARMS_M["deimos"]
	var ph: Array[Vector3] = ShowpieceArt.phobos_arm_path(p_reach)
	var de: Array[Vector3] = ShowpieceArt.deimos_arm_path(d_reach)
	var lift_p := Vector3(0.0, ShowpieceArt.PHOBOS_ARM_Y, 0.0)
	var lift_d := Vector3(0.0, ShowpieceArt.DEIMOS_ARM_Y, 0.0)
	var p_moon: Array = _moon_ball(model._arms["phobos"], lift_p)
	var d_moon: Array = _moon_ball(model._arms["deimos"], lift_d)
	var gaps: Dictionary[String, float] = { "tubes": INF, "phobos tube to deimos moon": INF, "deimos tube to phobos moon": INF,
			"deimos tube to phobos hub": INF, "phobos tube to deimos hub": INF }
	for i: int in ph.size() - 1:
		var a0: Vector3 = ph[i] + lift_p
		var a1: Vector3 = ph[i + 1] + lift_p
		for j: int in de.size() - 1:
			var b0: Vector3 = de[j] + lift_d
			var b1: Vector3 = de[j + 1] + lift_d
			var near: PackedVector3Array = Geometry3D.get_closest_points_between_segments(a0, a1, b0, b1)
			gaps["tubes"] = minf(gaps["tubes"], near[0].distance_to(near[1]) - ShowpieceArt.PHOBOS_TUBE_M - ShowpieceArt.DEIMOS_TUBE_M)
		var at_moon: Vector3 = Geometry3D.get_closest_point_to_segment(d_moon[0], a0, a1)
		gaps["phobos tube to deimos moon"] = minf(gaps["phobos tube to deimos moon"], at_moon.distance_to(d_moon[0]) - d_moon[1] - ShowpieceArt.PHOBOS_TUBE_M)
		for k: int in 11:
			gaps["phobos tube to deimos hub"] = minf(gaps["phobos tube to deimos hub"], _gap_to_drum(a0.lerp(a1, k / 10.0),
					ShowpieceArt.DEIMOS_HUB_R, ShowpieceArt.DEIMOS_ARM_Y + ShowpieceArt.DEIMOS_HUB_FOOT, ShowpieceArt.DEIMOS_HUB_H) - ShowpieceArt.PHOBOS_TUBE_M)
	for j: int in de.size() - 1:
		var b0: Vector3 = de[j] + lift_d
		var b1: Vector3 = de[j + 1] + lift_d
		var at_moon: Vector3 = Geometry3D.get_closest_point_to_segment(p_moon[0], b0, b1)
		gaps["deimos tube to phobos moon"] = minf(gaps["deimos tube to phobos moon"], at_moon.distance_to(p_moon[0]) - p_moon[1] - ShowpieceArt.DEIMOS_TUBE_M)
		for k: int in 11:
			gaps["deimos tube to phobos hub"] = minf(gaps["deimos tube to phobos hub"], _gap_to_drum(b0.lerp(b1, k / 10.0),
					ShowpieceArt.PHOBOS_HUB_R, ShowpieceArt.PHOBOS_ARM_Y + ShowpieceArt.PHOBOS_HUB_FOOT, ShowpieceArt.PHOBOS_HUB_H) - ShowpieceArt.DEIMOS_TUBE_M)
	return gaps


## A moon as drawn: its middle in the clock's own frame, and half its widest side (a ball that holds it).
func _moon_ball(arm: Node3D, lift: Vector3) -> Array:
	var moon := arm.get_node("Moon") as MeshInstance3D
	var box: AABB = moon.mesh.get_aabb()
	return [moon.position + box.get_center() + lift, maxf(box.size.x, maxf(box.size.y, box.size.z)) * 0.5]


## How far a point is from an upright drum on the spindle (radius r, foot at height y, height h).
func _gap_to_drum(at: Vector3, r: float, y: float, h: float) -> float:
	var out_r: float = maxf(Vector2(at.x, at.z).length() - r, 0.0)
	var out_y: float = maxf(maxf(y - at.y, at.y - (y + h)), 0.0)
	return Vector2(out_r, out_y).length()

## What each piece takes up as it is made, m: its lowest corner and its size.
const DRAWN: Dictionary[String, AABB] = {
	"farm_sign": AABB(Vector3(-2.650, 0.000, -0.300), Vector3(5.300, 2.560, 1.220)),
	"fountain": AABB(Vector3(-1.643, -0.028, -1.683), Vector3(3.325, 1.778, 3.375)),
	"tall_stack": AABB(Vector3(-0.545, 0.006, -0.210), Vector3(1.090, 2.988, 0.420)),
	"the_click": AABB(Vector3(-2.459, 0.000, -0.550), Vector3(4.889, 2.205, 1.100)),
	"bronze_spider": AABB(Vector3(-2.594, -0.030, -2.671), Vector3(5.186, 1.236, 5.342)),
	"moon_clock": AABB(Vector3(-1.200, -0.018, -1.224), Vector3(2.400, 2.378, 2.448)),
}


## Two of a piece share every finish, and each is drawn at its own size.
func test_two_of_a_piece_share_their_finishes() -> String:
	var problems: PackedStringArray = []
	for id: String in Showpieces.ids():
		var pair: Array[ShowpieceModel] = [ShowpieceModel.make(id), ShowpieceModel.make(id)]
		var looks: Array[Array] = [[], []]
		var box := AABB()
		for i: int in 2:
			(Engine.get_main_loop() as SceneTree).root.add_child(pair[i])
			for part: Node in pair[i].find_children("*", "MeshInstance3D", true, false):
				var mesh := part as MeshInstance3D
				for s: int in mesh.mesh.get_surface_count():
					looks[i].append(mesh.get_active_material(s))
				var at := Transform3D.IDENTITY
				var up: Node3D = mesh
				while up != pair[i]:
					at = up.transform * at
					up = up.get_parent() as Node3D
				var own: AABB = at * mesh.get_aabb()
				box = own if box.size == Vector3.ZERO else box.merge(own)
		if looks[0].is_empty() or looks[0] != looks[1] or looks[0].has(null):
			problems.append("%s: each copy brings finishes of its own." % id)
		var want: AABB = DRAWN.get(id, AABB())
		if box.position.distance_to(want.position) > 0.01 or box.end.distance_to(want.end) > 0.01:
			problems.append("%s is drawn at %s, wanted %s." % [id, box, want])
		pair[0].free()
		pair[1].free()
	return "\n".join(problems)


func test_the_farm_draws_it_and_says_its_line() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var kept: Array = [GameState.structures, GameState.showpieces]
	GameState.structures = { Vector2i(2, 2): { "kind": "the_click", "rot": 1, "by": ME } }
	GameState.showpieces = { "the_click": { "by": ME, "day": 3 } }
	var view := StructuresView.new()
	var heard: Array[String] = []
	view.said.connect(func(text: String) -> void: heard.append(text))
	tree.root.add_child(view)
	var models: Array[Node] = view.find_children("Showpiece", "", true, false)
	var press: Array[Node] = view.find_children("Press", "", true, false)
	var problem: String = ""
	if models.size() != 1 or press.size() != 1:
		problem = "One model and one thing to press, got %d and %d." % [models.size(), press.size()]
	else:
		(press[0] as Inspectable).clicked.emit()
		if heard.size() != 1 or not heard[0].contains("CLICK") or not (models[0] as ShowpieceModel).is_busy():
			problem = "Pressing it moves it and says its line: %s" % [heard]
		elif maxf((press[0] as Inspectable).half_m.x, (press[0] as Inspectable).half_m.y) < 2.7:
			problem = "Someone on foot reaches the end of a 6 m piece."
	view.free()
	GameState.structures = kept[0]
	GameState.showpieces = kept[1]
	return problem


func test_a_distant_dig_keeps_a_wish_running() -> String:
	var kept: Array = [GameState.structures, GameState.showpieces, GameState.dug.duplicate()]
	var origin := Vector2i(2, 2)
	GameState.structures = {origin: {"kind": "fountain", "rot": 0, "by": ME}}
	GameState.showpieces = {"fountain": {"by": ME, "day": 3}}
	var view := StructuresView.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(view)
	var model: ShowpieceModel = view._nodes[origin].get_node("Showpiece")
	(view._nodes[origin].get_node("Press") as Inspectable).clicked.emit()
	GameState.dug[Vector2i(-20, -20)] = 1
	view.refresh(true)
	var kept_wish := is_instance_valid(model) and view._nodes[origin].get_node("Showpiece") == model and model.is_busy()
	view.free()
	GameState.structures = kept[0]
	GameState.showpieces = kept[1]
	GameState.dug.assign(kept[2])
	return "" if kept_wish else "Digging far away stopped the fountain."


## On a slope it stands on the highest ground under it, and its feet go down to the lowest.
func test_it_stands_level_on_a_slope() -> String:
	var kept: Array = [GameState.structures, GameState.showpieces]
	GameState.structures = {}
	GameState.showpieces = { "bronze_spider": { "by": ME, "day": 3 } }
	var view := StructuresView.new()
	var problem: String = "Precondition: a sloping cell."
	for x: int in range(-24, 24):
		var fall: Vector2 = view._low_and_high(Vector2i(x, 14), Vector2i(3, 3))
		if fall.y - fall.x < 0.1:
			continue
		var node: Node3D = view._build(Vector2i(x, 14), "bronze_spider", 0, 0, false, true)
		var model: ShowpieceModel = node.get_node("Showpiece")
		problem = "" if is_equal_approx(node.position.y + model.position.y, fall.y) and is_equal_approx(model.sink_m, fall.y - fall.x) \
			else "Its foot is at %f, the ground from %f to %f." % [node.position.y + model.position.y, fall.x, fall.y]
		node.free()
		break
	view.free()
	GameState.structures = kept[0]
	GameState.showpieces = kept[1]
	return problem


## After a dig it stands by the same rule: the model, the collision and the press box follow.
func test_it_follows_a_dig_on_a_slope() -> String:
	var kept: Array = [GameState.structures, GameState.showpieces, GameState.dug.duplicate()]
	GameState.showpieces = { "bronze_spider": { "by": ME, "day": 3 } }
	var view := StructuresView.new()
	var problem: String = "Precondition: a sloping cell."
	for x: int in range(-24, 24):
		var origin := Vector2i(x, 14)
		GameState.dug.clear()
		var size := Vector2i(3, 3)
		if view._low_and_high(origin, size).y - view._low_and_high(origin, size).x < 0.1:
			continue
		GameState.structures = { origin: { "kind": "bronze_spider", "rot": 0, "by": ME } }
		view.refresh()
		var before: Vector2 = view._low_and_high(origin, size)
		for dx: int in range(-1, 4):  # a ground point drops only when every cell round it is dug
			for dz: int in range(-1, 4):
				GameState.dug[origin + Vector2i(dx, dz)] = 2 if dx > 1 else 1
		var after: Vector2 = view._low_and_high(origin, size)
		if is_equal_approx(before.y, after.y) and is_equal_approx(before.x, after.x):
			continue
		view.refresh(true)
		var node: Node3D = view._nodes[origin]
		var model: ShowpieceModel = node.get_node("Showpiece")
		var press: Node3D = node.get_node("Press")
		var half: float = Structures.height_of("bronze_spider") * 0.5
		var foot: float = node.position.y - half
		problem = ""
		if not is_equal_approx(foot, after.y):
			problem = "Its foot is at %f, the highest ground is %f." % [foot, after.y]
		elif not is_equal_approx(model.sink_m, after.y - after.x):
			problem = "It sinks %f, the ground falls %f." % [model.sink_m, after.y - after.x]
		elif not _body_reaches_down(node, after.y - after.x):
			problem = "The footing has no collision down to the lowest ground."
		elif not press.position.is_zero_approx() or (node.has_node("Body") and not (node.get_node("Body") as Node3D).position.is_zero_approx()):
			problem = "The press box and the collision are not with the model."
		break
	view.free()
	GameState.structures = kept[0]
	GameState.showpieces = kept[1]
	GameState.dug.clear()
	GameState.dug.merge(kept[2])
	return problem


## The Body's box runs from the top of the piece down to `fall` m below the foot.
func _body_reaches_down(node: Node3D, fall: float) -> bool:
	if not node.has_node("Body") or node.get_node("Body").get_child_count() == 0:
		return false
	var shape: CollisionShape3D = node.get_node("Body").get_child(0)
	var box: BoxShape3D = shape.shape
	var low: float = shape.position.y - box.size.y * 0.5
	return is_equal_approx(low, -Structures.height_of("bronze_spider") * 0.5 - fall)


## A thin piece is reached from beside its box, not from a circle round its middle.
func test_reach_is_to_the_box() -> String:
	var press := Inspectable.new()
	press.half_m = Vector2(3.0, 0.3)
	var near: float = press.away_from(Vector2(0.0, 1.3))
	var side: float = press.away_from(Vector2(5.0, 0.0))
	press.free()
	if not is_equal_approx(near, 1.0) or not is_equal_approx(side, 2.0):
		return "Away from the box: %f and %f, wanted 1 and 2." % [near, side]
	return ""
