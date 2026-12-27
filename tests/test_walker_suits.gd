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
	var model := WalkerModel.new()
	var blue := Color("#2b4fb0")
	var before: Array[Color] = _drawn_colors(model)
	model.set_suit(blue)
	var after: Array[Color] = _drawn_colors(model)
	model.free()
	var suits: int = 0
	var problem: String = ""
	for i: int in before.size():
		if before[i] == WalkerModel.SUIT and after[i] == blue:
			suits += 1
		elif after[i].is_equal_approx(WalkerModel.SUIT):
			problem = "a part is left in the old suit"
		elif after[i] != before[i]:
			problem = "a part that is not the suit changed color"
	if problem != "":
		return problem
	# Two legs, two arms, two forearms, torso and head.
	return "" if suits == 8 else "%d suit parts, expected 8" % suits


## What every surface of the model is drawn in.
func _drawn_colors(model: WalkerModel) -> Array[Color]:
	var out: Array[Color] = []
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		for surface: int in mesh.mesh.get_surface_count():
			var material := mesh.get_active_material(surface) as StandardMaterial3D
			if material != null:
				out.append(material.albedo_color)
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
	if absf(arms[0].rotation.x) > 0.05 or absf(arms[1].rotation.x) > 0.05:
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
		# The soles are on the detail half of each boot.
		if String(mi.name) in ["BootLDetail", "BootRDetail"] and absf(box.position.y) <= 0.02:
			boots_on_ground += 1
	model.free()
	if mesh_count == 0 or top == -INF:
		return "walker has no visible standing geometry"
	if boots_on_ground != 2:
		return "expected 2 boots at ground level, found %d" % boots_on_ground
	# Independent reference from the authored BODY scene's visible standing parts.
	var body_scene: Node = (load(OperatorArt.BODY) as PackedScene).instantiate()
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
	var boot: Color = WalkerModel.CUTE_BOOT
	if boot.get_luminance() < old_boots.get_luminance() + 0.1:
		return "The boots must be clearly lighter than #1d222b"
	var seen: Dictionary[String, int] = { "BootL": 0, "BootR": 0 }
	var model := WalkerModel.new()
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var label: String = String(mesh.name)
		if label in seen and LookProbe.material_of(mesh).albedo_color.is_equal_approx(boot):
			seen[label] += 1
	model.free()
	return "" if seen["BootL"] == 1 and seen["BootR"] == 1 else "BootL and BootR must each be drawn once in the boot color, found %s" % [seen]


func test_two_players_are_told_apart_at_a_distance() -> String:
	var roster: Array[String] = _roster(["player_1", "player_2"])
	var host: Color = WalkerModel.suit_for("player_1", roster)
	var guest: Color = WalkerModel.suit_for("player_2", roster)
	if absf(wrapf(host.h - guest.h, -0.5, 0.5)) < 0.1 or absf(host.get_luminance() - guest.get_luminance()) < 0.1:
		return "The host and the first guest look alike"
	return ""
