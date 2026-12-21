extends RefCounted
## Slice 349: wayfinding. The errand hint gives the pad's distance and compass
## direction, the farm's landmarks carry floating name labels, and every road sign
## has a camera-facing copy of its board text.

const ORIGIN := Vector2(10.0, -4.0)

var _nodes: Array[Node] = []


func _cleanup() -> void:
	for node: Node in _nodes:
		if node.get_parent() != null:
			node.get_parent().remove_child(node)
		node.free()
	_nodes.clear()


func test_bearing_word_names_all_eight_directions() -> String:
	# x east, z south: north is -z.
	var want: Dictionary[String, Vector2] = {
		"N": Vector2(0.0, -10.0),
		"NE": Vector2(10.0, -10.0),
		"E": Vector2(10.0, 0.0),
		"SE": Vector2(10.0, 10.0),
		"S": Vector2(0.0, 10.0),
		"SW": Vector2(-10.0, 10.0),
		"W": Vector2(-10.0, 0.0),
		"NW": Vector2(-10.0, -10.0),
	}
	for word: String in want:
		var got: String = PlaceBearing.bearing_word(ORIGIN, ORIGIN + want[word])
		if got != word:
			return "%s from the start reads '%s', want '%s'" % [want[word], got, word]
	# Just inside a sector's edge still reads as that sector (22.5 degrees each side).
	if PlaceBearing.bearing_word(Vector2.ZERO, Vector2(3.0, -10.0)) != "N":
		return "17 degrees east of north should still read N"
	if PlaceBearing.bearing_word(Vector2.ZERO, Vector2(5.0, -10.0)) != "NE":
		return "27 degrees east of north should read NE"
	return ""


func test_bearing_word_is_empty_at_zero_distance() -> String:
	var got: String = PlaceBearing.bearing_word(ORIGIN, ORIGIN)
	return "" if got == "" else "The same point reads '%s', want ''" % got


func test_line_gives_name_distance_and_direction() -> String:
	# 3-4-5 times 6.6: 33 m up and to the right is north-east-ish (east 19.8, north 26.4 is NE).
	var got: String = PlaceBearing.line("Field cal pad", Vector2.ZERO, Vector2(23.3345, -23.3345))
	if got != "Field cal pad: 33 m NE":
		return "Got '%s', want 'Field cal pad: 33 m NE'" % got
	var south: String = PlaceBearing.line("Pad", Vector2(2.0, 2.0), Vector2(2.0, 9.4))
	if south != "Pad: 7 m S":
		return "Got '%s', want 'Pad: 7 m S'" % south
	var here: String = PlaceBearing.line("Pad", ORIGIN, ORIGIN)
	if here != "Pad: here":
		return "At the place itself got '%s', want 'Pad: here'" % here
	var close: String = PlaceBearing.line("Pad", ORIGIN, ORIGIN + Vector2(0.2, 0.0))
	if close != "Pad: here":
		return "0.2 m away got '%s', want 'Pad: here' (never '0 m')" % close
	return ""


func test_errand_line_only_on_run_and_pick_up_steps() -> String:
	var gs: Node = GameState
	var from := Vector2.ZERO
	var pad: Vector2 = gs.tractor_errand_at()
	if pad != StationLayout.FIELD_CAL_PAD:
		return "The errand place is %s, want the field cal pad" % pad
	var want: String = PlaceBearing.line(PlaceBearing.ERRAND_LABEL, from, pad)
	if not want.begins_with("Field cal pad: ") or not want.contains(" m "):
		return "The errand line reads '%s'" % want
	for job: int in range(gs.TRACTOR_JOB_WALK, gs.TRACTOR_JOB_DONE + 1):
		var shows: bool = job == gs.TRACTOR_JOB_RUN or job == gs.TRACTOR_JOB_PICK_UP
		var got: String = PlaceBearing.errand_line(job, true, from, pad)
		if got != (want if shows else ""):
			return "Job step %d gives '%s', want '%s'" % [job, got, want if shows else ""]
	if PlaceBearing.errand_line(gs.TRACTOR_JOB_RUN, false, from, pad) != "":
		return "A guest should get no errand line"
	if PlaceBearing.errand_line(gs.TRACTOR_JOB_RUN, true, Vector2.INF, pad) != "":
		return "A player who is not on foot should get no errand line"
	if PlaceBearing.errand_line(gs.TRACTOR_JOB_RUN, true, from, Vector2.INF) != "":
		return "An unknown errand place should give no errand line"
	return ""


func test_errand_line_replaces_only_the_rover_distance_caption() -> String:
	var away: String = "%s 12 m away." % FarmWalkers.AWAY_PREFIX
	if away != "On foot. The rover is 12 m away.":
		return "The rover-distance caption changed: '%s'" % away
	if not PlaceBearing.drops_caption("Field cal pad: 33 m NE", away):
		return "The rover distance should step aside while the errand line shows"
	if PlaceBearing.drops_caption("", away):
		return "The rover distance should stay when no errand line shows"
	if PlaceBearing.drops_caption("Field cal pad: 33 m NE", GameState.TRACTOR_LOCK_TEXT):
		return "Only the rover-distance caption steps aside"
	return ""


func test_place_labels_name_the_five_landmarks_at_their_spots() -> String:
	var want: Dictionary[String, Vector2] = {
		"FIELD CAL PAD": StationLayout.FIELD_CAL_PAD,
		"BADLANDS": BiomeData.marker(&"badlands"),
		"LANDING GANTRY": Vector2(0.0, LandingDressing.GANTRY_Z_M),
		"BRAM'S STALL": StationLayout.site_at("bram_bay"),
		"RIVER PUMP": RiverPumpSite.HOUSE_AT,
	}
	var entries: Array[Dictionary] = PlaceLabels.entries()
	if entries.size() != want.size():
		return "%d entries, want %d" % [entries.size(), want.size()]
	for entry: Dictionary in entries:
		var entry_name: String = entry["name"]
		if not want.has(entry_name):
			return "Unexpected label '%s'" % entry_name
		var at: Vector2 = entry["at"]
		if at == Vector2.INF or at.distance_to(want[entry_name]) > 0.01:
			return "%s is at %s, want %s" % [entry_name, at, want[entry_name]]
		want.erase(entry_name)
	if not want.is_empty():
		return "Missing labels: %s" % ", ".join(want.keys())
	# The gantry's label stands between its posts, and Bram's by the bay node at (16, -2).
	if absf(LandingDressing.GANTRY_X_M) < 1.0:
		return "The gantry's posts are not either side of x = 0"
	var bram: Vector2 = StationLayout.site_at("bram_bay")
	if bram.distance_to(Vector2(16.0, -2.0)) > 8.0:
		return "Bram's label at %s is not by his bay at (16, -2)" % bram
	return ""


func test_place_labels_keep_clear_of_each_other() -> String:
	var entries: Array[Dictionary] = PlaceLabels.entries()
	for i: int in entries.size():
		for j: int in range(i + 1, entries.size()):
			var gap: float = (entries[i]["at"] as Vector2).distance_to(entries[j]["at"])
			if gap < 2.0:
				return "%s and %s are %.2f m apart, want 2 m or more" % [entries[i]["name"], entries[j]["name"], gap]
	return ""


func test_place_labels_build_billboards_above_the_ground() -> String:
	var node := PlaceLabels.new()
	_nodes.append(node)
	var none: Dictionary[Vector2i, int] = {}
	node.build(none)
	var entries: Array[Dictionary] = PlaceLabels.entries()
	var labels: Array[Label3D] = node.labels()
	var problem: String = ""
	if labels.size() != entries.size():
		problem = "%d labels built, want %d" % [labels.size(), entries.size()]
	for i: int in mini(labels.size(), entries.size()):
		var label: Label3D = labels[i]
		var at: Vector2 = entries[i]["at"]
		var want_y: float = Terrain.height(at, none) + float(entries[i]["height_m"])
		if problem != "":
			break
		if label.text != entries[i]["name"]:
			problem = "Label %d reads '%s', want '%s'" % [i, label.text, entries[i]["name"]]
		elif not label is ZoomLabel or label.billboard != BaseMaterial3D.BILLBOARD_ENABLED or not label.is_in_group(&"place_label"):
			problem = "%s is not the board's billboard label" % label.text
		elif label.position.distance_to(Vector3(at.x, want_y, at.y)) > 0.01:
			problem = "%s stands at %s, want %s" % [label.text, label.position, Vector3(at.x, want_y, at.y)]
		elif label.text == "LANDING GANTRY" and float(entries[i]["height_m"]) <= 5.0:
			problem = "The gantry's label does not clear its 5 m beams"
		elif float(entries[i]["height_m"]) < 2.4:
			problem = "%s floats at %.1f m, want about 2.5 m or more" % [label.text, float(entries[i]["height_m"])]
	_cleanup()
	return problem


func test_every_signpost_has_a_billboard_with_its_board_text() -> String:
	var posts := ExitSignposts.new()
	_nodes.append(posts)
	var none: Dictionary[Vector2i, int] = {}
	posts.build(none)
	var problem: String = ""
	if ExitSignposts.signs().is_empty():
		problem = "No signs to check"
	for entry: Dictionary in ExitSignposts.signs():
		var id: StringName = entry["id"]
		var board_text: Label3D = posts.get_node_or_null("Sign_%s/Board/Text" % id) as Label3D
		var billboard: Label3D = posts.get_node_or_null("Sign_%s/%s" % [id, ExitSignposts.BILLBOARD_NAME]) as Label3D
		if board_text == null:
			problem = "%s lost its board text node" % id
		elif billboard == null:
			problem = "%s has no billboard label" % id
		elif billboard.text != board_text.text or billboard.text != posts.text_of(id) or posts.billboard_text_of(id) != billboard.text:
			problem = "%s: the billboard reads '%s', the board '%s'" % [id, billboard.text, board_text.text]
		elif billboard.text != ExitSignposts.text_for(str(entry["name"]), entry["distance_m"]):
			problem = "%s: the billboard is not the SP 811 sign text" % id
		elif not billboard is ZoomLabel or billboard.billboard != BaseMaterial3D.BILLBOARD_ENABLED:
			problem = "%s: the billboard is not a camera-facing label" % id
		elif absf(billboard.position.y - 2.4) > 0.3 or billboard.position.y <= ExitSignposts.POST_HEIGHT_M:
			problem = "%s: the billboard sits at %.2f m, want about 2.4 m above the post's foot" % [id, billboard.position.y]
		else:
			var want: Color = ExitSignposts.BILLBOARD_LIT if posts.is_lit(id) else ExitSignposts.BILLBOARD_UNLIT
			if not billboard.modulate.is_equal_approx(want):
				problem = "%s: the billboard's colour does not follow lit = %s" % [id, posts.is_lit(id)]
		if problem != "":
			break
	_cleanup()
	return problem


func test_signpost_billboards_grey_until_the_destination_opens() -> String:
	var xp: int = GameState.lab_xp
	var kept: Array[Dictionary] = GameState.audit_log.duplicate()
	var posts := ExitSignposts.new()
	_nodes.append(posts)
	var none: Dictionary[Vector2i, int] = {}
	var problem: String = ""
	var seen_lit: bool = false
	var seen_dark: bool = false
	for level: int in [1, 99]:
		GameState.lab_xp = GameState.xp_for_level(level)
		GameState.audit_log.clear()
		if level == 99:
			for i: int in 60:
				GameState.audit_log.append({})
		posts.build(none)
		for entry: Dictionary in ExitSignposts.signs():
			var id: StringName = entry["id"]
			var billboard: Label3D = posts.get_node("Sign_%s/%s" % [id, ExitSignposts.BILLBOARD_NAME]) as Label3D
			var lit: bool = posts.is_lit(id)
			seen_lit = seen_lit or lit
			seen_dark = seen_dark or not lit
			if not billboard.modulate.is_equal_approx(ExitSignposts.BILLBOARD_LIT if lit else ExitSignposts.BILLBOARD_UNLIT):
				problem = "%s at level %d: lit is %s but the billboard's colour is %s" % [id, level, lit, billboard.modulate]
	GameState.lab_xp = xp
	GameState.audit_log.assign(kept)
	_cleanup()
	if problem == "" and not (seen_lit and seen_dark):
		problem = "Expected both lit and dark signs across level 1 and level 99 (lit %s, dark %s)" % [seen_lit, seen_dark]
	return problem
