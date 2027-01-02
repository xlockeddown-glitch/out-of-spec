extends RefCounted
## Each walking character's suit color, and its arms.

const LookProbe := preload("res://tests/look_probe.gd")


func _roster(ids: Array) -> Array[String]:
	var roster: Array[String] = []
	roster.assign(ids)
	return roster


func _lightness(color: Color) -> float:
	return 0.2126 * color.r + 0.7152 * color.g + 0.0722 * color.b


func test_host_and_solo_wear_the_same_suit() -> String:
	var roster: Array[String] = _roster(["player_1", "player_2"])
	if WalkerModel.suit_for("player_1", roster) != WalkerModel.SUIT:
		return "the host is not in the host's suit"
	if WalkerModel.suit_for("player_1", _roster([])) != WalkerModel.SUIT:
		return "solo is not in the host's suit"
	var model := WalkerModel.new()
	var dressed: bool = model.suit() == WalkerModel.SUIT
	model.free()
	if not dressed:
		return "a new model is not in the host's suit"
	if WalkerModel.suit_for("player_2", roster) == WalkerModel.SUIT:
		return "a guest wears the host's suit"
	return ""


func test_everyone_differs() -> String:
	var roster: Array[String] = _roster(["player_1", "player_2", "player_3", "player_4"])
	var seen: Array[Color] = []
	for id: String in roster:
		var color: Color = WalkerModel.suit_for(id, roster)
		if color in seen:
			return "%s has a color already taken" % id
		seen.append(color)
	# Ids that all prefer the same color, as happens after guests come and go.
	roster = _roster(["player_1", "player_2", "player_6", "player_10"])
	seen.clear()
	for id: String in roster:
		var color: Color = WalkerModel.suit_for(id, roster)
		if color in seen:
			return "%s shares a color" % id
		seen.append(color)
	return ""


func test_a_full_roster_and_more_still_answers() -> String:
	var roster: Array[String] = _roster(["player_1", "player_2", "player_3", "player_4", "player_5", "player_6", "player_7"])
	for id: String in roster.slice(1):
		if not WalkerModel.suit_for(id, roster) in WalkerModel.GUEST_SUITS:
			return "%s has no guest suit" % id
	return ""


func test_leaving_gives_back_a_shared_preference() -> String:
	var after: Array[String] = _roster(["player_1", "player_6"])
	if WalkerModel.suit_for("player_6", _roster(["player_1", "player_2", "player_6"])) == WalkerModel.suit_for("player_6", after):
		return "player_6 had no need to give way"
	return "" if WalkerModel.suit_for("player_6", after) == WalkerModel.GUEST_SUITS[0] else "player_6 did not get its own suit back"


func test_leaving_recolors_nobody() -> String:
	var before: Array[String] = _roster(["player_1", "player_2", "player_3", "player_4"])
	var after: Array[String] = _roster(["player_1", "player_3", "player_4"])
	for id: String in after:
		if WalkerModel.suit_for(id, before) != WalkerModel.suit_for(id, after):
			return "%s changed color when player_2 left" % id
	return ""


func test_colors_are_safe() -> String:
	var banned: Array[Color] = [Color("#38e1c6"), Color("#f5a623"), Color("#ff5a5f")]
	var all: Array[Color] = [WalkerModel.SUIT]
	all.append_array(WalkerModel.GUEST_SUITS)
	for color: Color in all:
		for ban: Color in banned:
			var gap: float = absf(color.r - ban.r) + absf(color.g - ban.g) + absf(color.b - ban.b)
			if gap < 0.5:
				return "%s is too near a HUD color" % color.to_html(false)
	# Lightness apart, for color-blind players: as listed, and as the model wears them.
	var drawn: Array[Color] = []
	for color: Color in all:
		var model := WalkerModel.new()
		model.set_suit(color)
		drawn.append(model._suit_materials[0].albedo_color)
		model.free()
	for suits: Array[Color] in [all, drawn]:
		for i: int in suits.size():
			for j: int in range(i + 1, suits.size()):
				if absf(_lightness(suits[i]) - _lightness(suits[j])) < 0.08:
					return "suits %d and %d are alike in lightness" % [i, j]
	return ""


func test_set_suit_recolors_the_suit_only() -> String:
	for id: String in HeroBody.ids():
		var model := WalkerModel.new("", id)
		var before: Dictionary[String, Color] = _drawn_colors(model)
		model.set_suit(Color("#2b4fb0"))
		var after: Dictionary[String, Color] = _drawn_colors(model)
		var now: Color = model._hero.suit.albedo_color
		model.free()
		var suits: Array[String] = []
		for part: String in before:
			var is_suit: bool = part.ends_with("/suit")
			if is_suit != (before[part] != after[part]):
				return "%s: %s %s" % [id, part, "is left in the old suit" if is_suit else "is not the suit and changed color"]
			if is_suit:
				if after[part] != now or after[part].b <= after[part].r:
					return "%s: %s is not in the color of the suit." % [id, part]
				suits.append(part.get_slice("/", 0))
		if not "Torso" in suits or suits.size() < 4:
			return "%s: the suit must be seen on more than %s." % [id, suits]
	return ""


## What every surface of the model is drawn in.
func _drawn_colors(model: WalkerModel) -> Dictionary[String, Color]:
	var out: Dictionary[String, Color] = {}
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		for surface: int in mesh.mesh.get_surface_count() if mesh.mesh != null else 0:
			var drawn := mesh.get_active_material(surface) as StandardMaterial3D
			var cut: Material = mesh.mesh.surface_get_material(surface)
			if drawn != null:
				out["%s/%d/%s" % [mesh.name, surface, cut.resource_name if cut != null else ""]] = drawn.albedo_color
	return out


func test_arms_swing_against_legs() -> String:
	var model := WalkerModel.new()
	model.speed_mps = Walker.SPEED_MPS
	var furthest: float = 0.0
	# Walk until leg 0 is as far forward as it goes.
	for frame: int in 240:
		var was: float = model._legs[0].position.z
		model._process(1.0 / 60.0)
		furthest = minf(furthest, model._legs[0].position.z)
		if frame > 60 and was <= furthest + 0.001 and model._legs[0].position.z > was:
			break
	var legs: Array[MeshInstance3D] = model._legs
	var arms: Array[Node3D] = model._arms
	var problem: String = ""
	# Leg 0 forward is toward -z; its arm goes back, so its hand is at +z.
	if legs[0].position.z >= 0.0 or not (arms[0].transform * Vector3(0.0, -0.4, 0.0)).z > 0.0:
		problem = "arm 0 is not against leg 0"
	if (arms[1].transform * Vector3(0.0, -0.4, 0.0)).z >= 0.0:
		problem = "arm 1 is not against leg 1"
	model.speed_mps = 0.0
	for _frame: int in 180:
		model._process(1.0 / 60.0)
	# Somebody who stands still sways a little. A walking arm swings by more than 0.6.
	if absf(arms[0].rotation.x) > 0.2 or absf(arms[1].rotation.x) > 0.2:
		problem = "arms do not rest when standing"
	model.free()
	return problem


func _effectively_visible(node: Node3D, stop_at: Node3D) -> bool:
	var cur: Node3D = node
	while cur != null:
		if not cur.visible:
			return false
		if cur == stop_at:
			break
		cur = cur.get_parent_node_3d()
	return true


func test_height_unchanged() -> String:
	var model := WalkerModel.new()
	var top: float = -INF
	var mesh_count: int = 0
	var boots_on_ground: int = 0
	for node: Node in model.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi.mesh == null or not _effectively_visible(mi, model):
			continue
		if mi == model._shadow or mi.name == &"Shadow" or (model._name_tag != null and (mi == model._name_tag or model._name_tag.is_ancestor_of(mi))):
			continue
		var pose: Transform3D = mi.transform
		var parent: Node3D = mi.get_parent_node_3d()
		while parent != null and parent != model:
			pose = parent.transform * pose
			parent = parent.get_parent_node_3d()
		var box: AABB = pose * mi.mesh.get_aabb()
		top = maxf(top, box.end.y)
		mesh_count += 1
		if String(mi.name) in ["FootL", "FootR"] and absf(box.position.y) <= 0.02:
			boots_on_ground += 1
	model.free()
	if mesh_count == 0 or top == -INF:
		return "walker has no visible standing geometry"
	if boots_on_ground != 2:
		return "expected 2 feet at ground level, found %d" % boots_on_ground
	# Independent reference from the standing parts of the authored body of whoever it is.
	var body_scene: Node = (load("res://assets/voxels_cute/hero_mika.glb") as PackedScene).instantiate()
	var expected_top: float = -INF
	for node: Node in body_scene.find_children("*", "MeshInstance3D", true, false):
		var piece := node as MeshInstance3D
		if piece.mesh == null or String(piece.name) == "eyes_shut":
			continue
		var piece_box: AABB = piece.transform * piece.mesh.get_aabb()
		expected_top = maxf(expected_top, piece_box.end.y)
	body_scene.free()
	expected_top *= WalkerModel.FIGURE_SCALE
	if absf(top - expected_top) > 0.001:
		return "top is %.4f m, expected %.4f m" % [top, expected_top]
	return ""


func test_players_getting_out_together_try_different_spots() -> String:
	var firsts: Array[Vector3] = []
	for place: int in FarmWalkers.SPOTS.size():
		var spots: Array[Vector3] = FarmWalkers.spots_for(place)
		if spots[0] in firsts:
			return "two players try %s first" % spots[0]
		firsts.append(spots[0])
		for spot: Vector3 in FarmWalkers.SPOTS:
			if not spot in spots:
				return "player %d never tries %s" % [place, spot]
	if FarmWalkers.spots_for(-1) != FarmWalkers.SPOTS:
		return "solo tries them as before"
	var out: Dictionary = CoopWalkers.out.duplicate()
	CoopWalkers.out.clear()
	CoopWalkers.out["someone_else"] = [5.0, 0.0, 5.0, 0.0, 0.0]
	var problem: String = ""
	if not FarmWalkers._is_taken(Vector3(5, 0, 5)):
		problem = "a spot someone stands on is taken"
	elif FarmWalkers._is_taken(Vector3(7, 0, 5)):
		problem = "a spot 2 m from them is not"
	CoopWalkers.out.clear()
	CoopWalkers.out[GameState.local_player_id] = [5.0, 0.0, 5.0, 0.0, 0.0]
	if problem == "" and FarmWalkers._is_taken(Vector3(5, 0, 5)):
		problem = "one's own place is not taken"
	CoopWalkers.out.clear()
	CoopWalkers.out.merge(out)
	return problem


func test_boots_are_lighter_than_the_old_dark_ones() -> String:
	var old_boots := Color("#1d222b")
	var booted: int = 0
	for id: String in HeroBody.ids():
		var own: String = str(DataManager.get_record("hero_bodies", StringName(id), "bodies").boot)
		if own == "":
			continue  # bare feet
		booted += 1
		if Color(own).get_luminance() < old_boots.get_luminance() + 0.1:
			return "The boots of %s must be clearly lighter than #1d222b" % id
		var model := WalkerModel.new("", id)
		var seen: Dictionary[String, int] = { "FootL": 0, "FootR": 0 }
		for mesh: MeshInstance3D in model.find_children("Foot?", "MeshInstance3D", true, false):
			for surface: int in mesh.mesh.get_surface_count():
				if mesh.get_surface_override_material(surface) == model._hero.boots:
					seen[String(mesh.name)] += 1
		# Drawn on shaded gray, so the light parts of the boot come out as `own`.
		var drawn: Color = model._hero.boots.albedo_color.srgb_to_linear() * HeroBody.SHADE.srgb_to_linear()
		var asked: Color = Color(own).srgb_to_linear()
		model.free()
		if seen["FootL"] != 1 or seen["FootR"] != 1:
			return "%s: FootL and FootR must each have the boot color once, found %s" % [id, seen]
		if absf(drawn.r - asked.r) + absf(drawn.g - asked.g) + absf(drawn.b - asked.b) > 0.03:
			return "%s: the boots are drawn in %s, not %s" % [id, drawn, asked]
	return "" if booted >= 2 else "Mika and Timo wear boots."


func test_two_players_are_told_apart_at_a_distance() -> String:
	var roster: Array[String] = _roster(["player_1", "player_2"])
	var host: Color = WalkerModel.suit_for("player_1", roster)
	var guest: Color = WalkerModel.suit_for("player_2", roster)
	if absf(wrapf(host.h - guest.h, -0.5, 0.5)) < 0.1 or absf(host.get_luminance() - guest.get_luminance()) < 0.1:
		return "The host and the first guest look alike"
	return ""
