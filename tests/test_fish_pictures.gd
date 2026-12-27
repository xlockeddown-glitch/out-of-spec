extends RefCounted

const Masks := preload("res://tests/test_pucker_fish.gd")
const Pages := preload("res://tests/test_planboard_kestrel_ui.gd")
const Hud := preload("res://ui/field_phone_hud.tscn")


func test_every_species_has_a_clear_distinct_picture() -> String:
	var shapes := Masks.new()
	var ids: Array[StringName] = Fishing.all_species_ids()
	if ids.size() != 77:
		return "Expected 77 fish, got %d." % ids.size()
	var masks: Dictionary[String, Array] = {}
	var colors: Dictionary[String, Image] = {}
	for key: StringName in ids:
		var id: String = key
		var art: Texture2D = FishPictures.picture(id)
		if art == null or art == FishPictures.OUTLINE or art != FishPictures.picture(id):
			return "Missing or uncached picture for " + id
		var image: Image = art.get_image()
		if image.get_size() != Masks.CARD_SIZE:
			return "Wrong dimensions for " + id
		for x: int in [0, 255]:
			for y: int in [0, 159]:
				if image.get_pixel(x, y).a > 0.01:
					return "Paint in the corner of " + id
		var mask: Array = shapes._mask(image)
		if mask.count(true) < 40:
			return id + " is nearly empty."
		for other: String in masks:
			var apart: float = shapes._unlike(mask, masks[other])
			if apart < Masks.MOST_ALIKE or (apart < 0.10 and not _different_colors(image, colors[other])):
				return "%s and %s look too much alike on the grid." % [id, other]
		masks[id] = mask
		colors[id] = image
	return ""


## Check nearby silhouettes for matching markings on the same grid, too.
func _different_colors(a: Image, b: Image) -> bool:
	var different: int = 0
	for y: int in range(4, 160, 8):
		for x: int in range(4, 256, 8):
			var one: Color = a.get_pixel(x, y)
			var two: Color = b.get_pixel(x, y)
			if minf(one.a, two.a) > 0.5 and Vector3(one.r - two.r, one.g - two.g, one.b - two.b).length() > 0.23:
				different += 1
	return different >= 640 * Masks.MOST_ALIKE


func test_unnamed_fish_share_one_dark_outline() -> String:
	var plain: Texture2D = FishPictures.picture("no_such_fish")
	if plain == null or plain != FishPictures.picture("") or plain != FishPictures.picture("../tilapia"):
		return "Missing fallback."
	var image: Image = plain.get_image()
	var solid: int = 0
	for y: int in image.get_height():
		for x: int in image.get_width():
			var pixel: Color = image.get_pixel(x, y)
			if pixel.a > 0.5:
				if pixel.get_luminance() > 0.3:
					return "Bright paint on an unknown fish."
				solid += 1
	if solid < 1000 or image.get_pixel(110, 80).a > 0.01:
		return "Expected a hollow outline."
	return ""


func test_log_and_notebook_show_only_caught_fish() -> String:
	return await Pages.new()._with_state(func() -> String:
		GameState.new_farm()
		var player: String = GameState.local_player_id
		Fishing.record_catch(GameState, player, {"species": "tilapia", "length_cm": 23, "weight_kg": 0.5, "stars": 2})
		var root: Window = (Engine.get_main_loop() as SceneTree).root
		var log_page := FishingUI.open_log(root)
		var book := NotebookUI.open_at(root, Notebook.FISH)
		await root.get_tree().process_frame
		var why: String = ""
		for page: Control in [log_page._scroll.get_child(0), book._leaves]:
			var pictures: Array[Node] = page.find_children("*", "TextureRect", true, false)
			var known: int = 0
			for art: TextureRect in pictures:
				if art.texture == FishPictures.picture("tilapia"):
					known += 1
				elif art.texture != FishPictures.OUTLINE:
					why = "A mystery fish showed its colors at %s: %s" % [art.get_path(), art.texture]
			if pictures.size() < 2 or known != 1:
				why = "Found %d pictures with %d tilapia." % [pictures.size(), known]
			for label: Label in page.find_children("*", "Label", true, false):
				if "Channel catfish" in label.text:
					why = "An unseen name slipped out."
		book.close()
		log_page.free()
		return why)


func test_card_beside_the_phone_and_no_picture_on_junk() -> String:
	return await Pages.new()._with_state(func() -> String:
		var root: Window = (Engine.get_main_loop() as SceneTree).root
		var size: Vector2i = root.size
		var scale: float = root.content_scale_factor
		var away: bool = GameSettings.put_away()
		var reduced: bool = GameSettings.reduced_effects()
		var remote: Callable = FarmCommands.remote
		root.size = Vector2i(1024, 576)
		root.content_scale_factor = 1.25
		if away:
			GameSettings.toggle_phone()
		var phone: FieldPhoneHUD = Hud.instantiate()
		root.add_child(phone)
		FarmCommands.guest = true
		FarmCommands.remote = func(action: StringName, _args: Array) -> Variant:
			if action == &"fish_bite":
				return {"ok": true, "level": 1, "style": "steady", "difficulty": 0.5, "steady": 0, "smooth": 0, "special": false, "hot": false}
			return {"ok": true, "junk": "Bottle note: Surprise!"}
		var why: String = ""
		for pair: Array in [["farm_tank", "red_claw_crayfish"], [Fishing.PUCKER_LAKE, "pucker_dace"], ["ice_hole", "ice_pool_copepod_swarm"]]:
			var id: String = pair[1]
			GameSettings.set_reduced_effects(id == "pucker_dace")
			var ui := FishingUI.open_fishing(root, pair[0])
			ui.set_process(false)
			var name: String = Fishing.species(id).name
			if not ui._playing or ui._picture.visible or name in ui._info.text:
				why = "A fish was shown too soon."
			ui._show_catch({"species": id, "name": name, "length_cm": 121.5, "weight_kg": 1.9,
				"stars": 10, "value": 1850, "released": id == "pucker_dace"})
			ui._again.show()
			for frame: int in 4:
				await root.get_tree().process_frame
			var panel: Control = ui._title.get_parent().get_parent().get_parent()
			if not ui._picture.visible or ui._picture.texture != FishPictures.picture(id) or name not in ui._info.text:
				why = "Wrong catch card for " + id
			if ui._picture.size.x < 154 or ui._picture.size.y < 96 or ui._picture.get_global_rect().intersects(ui._info.get_global_rect()):
				why = "The art is small or covers the words."
			if not ui.get_global_rect().encloses(panel.get_global_rect()) or panel.get_global_rect().intersects(phone.get_global_rect()) or phone.put_away:
				why = "The catch card does not fit beside the phone."
			if ui._info.get_visible_line_count() < ui._info.get_line_count() or (GameSettings.reduced_effects() and ui._picture.scale != Vector2.ONE):
				why = "Clipped words or moving art."
			ui._cast()
			ui._reel()
			if ui._picture.visible or ui._picture.texture != null or not ui._info.text.begins_with("Bottle note"):
				why = "A note kept the last picture."
			ui.free()
		FarmCommands.guest = false
		FarmCommands.remote = remote
		phone.free()
		if away:
			GameSettings.toggle_phone()
		GameSettings.set_reduced_effects(reduced)
		root.content_scale_factor = scale
		root.size = size
		return why)


## West River, a pole of your own and Lantern Roe: every line the card can have at once.
func test_the_tallest_card_fits_at_the_largest_text() -> String:
	return await Pages.new()._with_state(func() -> String:
		var root: Window = (Engine.get_main_loop() as SceneTree).root
		var size: Vector2i = root.size
		var scale: float = root.content_scale_factor
		var away: bool = GameSettings.put_away()
		root.size = Vector2i(1024, 576)
		root.content_scale_factor = GameSettings.TEXT_SIZES.max()
		if away:
			GameSettings.toggle_phone()
		var phone: FieldPhoneHUD = Hud.instantiate()
		root.add_child(phone)
		GameState.fishing_poles[GameState.local_player_id] = {"kind": "own", "color": "fern", "parts": {"rod": 95, "drag": 95, "rings": 95}}
		var ui := FishingUI.open_fishing(root, Fishing.WEST_RIVER)
		ui.set_process(false)
		ui._begin({"level": 99, "style": "steady", "difficulty": 0.5, "steady": 30, "smooth": 12, "special": false, "hot": true}, MinigameSettings.Mode.STANDARD)
		var name: String = Fishing.species("silt_sturgeon").name
		ui._show_catch({"species": "silt_sturgeon", "name": name, "length_cm": 188.8, "weight_kg": 88.88,
			"stars": 10, "value": 1850, "roe": 1, "new": true})
		ui._again.show()
		for frame: int in 4:
			await root.get_tree().process_frame
		var why: String = ""
		var panel: Control = ui._title.get_parent().get_parent().get_parent()
		var words: Array[Node] = ui.find_children("*", "Label", true, false)
		if not ui._water.visible or not "Lantern Roe" in ui._info.text or not ui._picture.visible or not ui._size_line.visible \
				or not words.any(func(label: Label) -> bool: return label.text.begins_with("Your pole:")):
			why = "This is not the tallest card."
		elif not ui.get_global_rect().encloses(panel.get_global_rect()) or panel.get_global_rect().intersects(phone.get_global_rect()):
			why = "The tallest card is %s on %s." % [panel.get_global_rect(), ui.get_global_rect()]
		for label: Label in words:
			if label.is_visible_in_tree() and (label.get_visible_line_count() < label.get_line_count() or not panel.get_global_rect().encloses(label.get_global_rect())):
				why = "Clipped words: " + label.text
		ui.free()
		phone.free()
		if away:
			GameSettings.toggle_phone()
		root.content_scale_factor = scale
		root.size = size
		return why)
