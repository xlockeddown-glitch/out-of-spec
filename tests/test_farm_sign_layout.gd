extends RefCounted
## Slice 1283 (#8): farm signs give way to HUD bars, people and screen edges,
## without hiding the sign of the current quest step.


func _make_stage() -> Dictionary:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var vp := SubViewport.new()
	vp.size = Vector2i(800, 600)
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	tree.root.add_child(vp)
	var cam := Camera3D.new()
	cam.fov = 50.0
	vp.add_child(cam)
	cam.look_at_from_position(Vector3(0.0, 10.0, 12.0), Vector3.ZERO, Vector3.UP)
	cam.current = true
	return {"vp": vp, "cam": cam}


func _make_sign(text: String, at: Vector3, place_id: String = "") -> ZoomLabel:
	var label := ZoomLabel.new()
	label.text = text
	label.font_size = 56
	label.pixel_size = 0.007
	label.position = at
	label.place_id = place_id
	ZoomLabel.dress(label, LavaHubProps.CYAN)
	label.add_to_group(ZoomLabel.GROUP)
	return label


func _settle(cam: Camera3D) -> void:
	ZoomLabel._settled.clear()
	ZoomLabel._settle(cam)


func test_toolbar_and_hud_widgets_register_as_sign_covers() -> String:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var bar := FarmToolbar.new()
	var mark := NorthMark.new()
	var guide := QuestGuide.new()
	tree.root.add_child(bar)
	tree.root.add_child(mark)
	tree.root.add_child(guide)
	var ok_bar: bool = bar.is_in_group(ZoomLabel.COVER)
	var ok_mark: bool = mark.is_in_group(ZoomLabel.COVER)
	var ok_guide: bool = guide.is_in_group(ZoomLabel.COVER)
	bar.free()
	mark.free()
	guide.free()
	if not ok_bar:
		return "FarmToolbar must be in ZoomLabel.COVER even at 1.0 scale."
	if not ok_mark or not ok_guide:
		return "NorthMark and QuestGuide must register in ZoomLabel.COVER."
	return ""


func test_sign_under_toolbar_or_clipped_at_edge_gives_way() -> String:
	var stage: Dictionary = _make_stage()
	var vp: SubViewport = stage["vp"]
	var cam: Camera3D = stage["cam"]
	var cover := Control.new()
	cover.position = Vector2(200.0, 460.0)
	cover.size = Vector2(400.0, 140.0)
	cover.add_to_group(ZoomLabel.COVER)
	vp.add_child(cover)
	# Center sign is clear; bottom sign falls inside the toolbar cover; far-right sign clips the viewport edge.
	var clear_sign: ZoomLabel = _make_sign("CENTER SIGN", Vector3(0.0, 0.0, 0.0))
	var nails_sign: ZoomLabel = _make_sign("LOST NAILS", Vector3(0.0, 0.0, 5.2))
	var edge_sign: ZoomLabel = _make_sign("VERY LONG EDGE SIGN", Vector3(9.5, 0.0, 0.0))
	vp.add_child(clear_sign)
	vp.add_child(nails_sign)
	vp.add_child(edge_sign)
	var nails_box: Rect2 = nails_sign.box_on(cam)
	var edge_box: Rect2 = edge_sign.box_on(cam)
	_settle(cam)
	var clear_shows: bool = clear_sign.shows()
	var nails_shows: bool = nails_sign.shows()
	var edge_shows: bool = edge_sign.shows()
	var cover_rect: Rect2 = cover.get_global_rect()
	vp.free()
	if not clear_shows:
		return "An unobstructed centered sign must show."
	if not cover_rect.intersects(nails_box):
		return "Test setup: LOST NAILS did not project onto the toolbar cover."
	if nails_shows:
		return "A sign under the toolbar cover must give way."
	if Rect2(Vector2.ZERO, Vector2(800.0, 600.0)).encloses(edge_box):
		return "Test setup: edge sign did not cross the screen edge."
	if edge_shows:
		return "An ordinary sign clipped at the screen edge must give way."
	return ""


func test_sign_over_person_yields_unless_current_quest_step() -> String:
	var held_job: int = GameState.tractor_job
	var held_player: String = GameState.local_player_id
	GameState.local_player_id = GameState.HOST_PLAYER_ID
	var stage: Dictionary = _make_stage()
	var vp: SubViewport = stage["vp"]
	var cam: Camera3D = stage["cam"]
	var bram_tag: NameTag = NameTag.make("Bram")
	bram_tag.position = Vector3(0.0, 1.8, 0.0)
	vp.add_child(bram_tag)
	var pad_sign: ZoomLabel = _make_sign("FIELD CAL PAD", Vector3(0.0, 1.6, -0.4), GameState.TRACTOR_ERRAND_SITE)
	var near_other: ZoomLabel = _make_sign("NEARBY SIGN", Vector3(0.0, 1.6, 0.1))
	vp.add_child(pad_sign)
	vp.add_child(near_other)
	# Not the current quest step: FIELD CAL PAD gives way over Bram.
	GameState.tractor_job = GameState.TRACTOR_JOB_DONE
	_settle(cam)
	var hidden_when_idle: bool = not pad_sign.shows()
	# Active errand to the field cal pad: FIELD CAL PAD stays visible and lesser overlapping sign gives way.
	GameState.tractor_job = GameState.TRACTOR_JOB_PICK_UP
	_settle(cam)
	var shown_for_quest: bool = pad_sign.shows()
	var other_yielded: bool = not near_other.shows()
	GameState.tractor_job = held_job
	GameState.local_player_id = held_player
	vp.free()
	if not hidden_when_idle:
		return "FIELD CAL PAD must give way over Bram when it is not the current quest step."
	if not shown_for_quest:
		return "The current quest step sign must stay visible."
	if not other_yielded:
		return "An overlapping non-quest sign must yield to the current quest step sign."
	return ""


func test_place_labels_carry_quest_place_ids() -> String:
	var places: Dictionary[String, String] = {}
	for entry: Dictionary in PlaceLabels.entries():
		places[str(entry.get("name", ""))] = str(entry.get("place", ""))
	if places.get("FIELD CAL PAD", "") != GameState.TRACTOR_ERRAND_SITE:
		return "FIELD CAL PAD must carry its QuestGuide place id."
	if places.get("BRAM'S STALL", "") != "bram_bay":
		return "BRAM'S STALL must carry bram_bay place id."
	if places.get(PlaceLabels.DOME_NAME, "") != QuestGuide.DOME_DOOR:
		return "DOME must carry cal_lab place id."
	return ""
