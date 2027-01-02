extends RefCounted
## Words and keys that a page paints itself (slice 1061): large enough on a phone, the same as ever
## on a laptop.

const PhoneTest := preload("res://tests/test_phone_readable.gd")
const World := preload("res://tests/test_claim_world.gd")
const Blocks := preload("res://tests/test_wring_the_blocks.gd")

## The same shape as the phone with twice the pixels, so a resize between the two moves no page.
const TWICE := Vector2i(1688, 780)

var phone = PhoneTest.new()


## The echo chart, which says which key was tapped. Nobody stands at its hole here.
class Echo extends EchoChartUI:
	var picked: int = -1

	func _init(crawl: WalkAreaScene) -> void:
		super(crawl)

	func pick(index: int) -> void:
		picked = index


func test_painted_words_grow_and_go_back() -> String:
	return await phone._on_a_phone(func(_zoom: PhoneZoom) -> String:
		var sizes: Array[int] = []
		var page := Control.new()
		var word := Control.new()
		page.scale = Vector2.ONE * 1.5
		page.add_child(word)
		word.draw.connect(func() -> void: sizes.append(PhoneZoom.drawn(word, 15)))
		phone._tree().root.add_child(page)
		await phone._frames(3)
		var errors: Array[String] = []
		if sizes.is_empty() or sizes[-1] * 1.5 * PhoneZoom.pixels() < PhoneTest.LEAST_WORDS:
			errors.append("Painted words are too small on a phone: %s." % [sizes])
		page.scale = Vector2.ONE * 2.0
		await phone._frames(3)
		if sizes.size() != 2 or sizes[-1] >= sizes[0]:
			errors.append("They are not painted again when the page grows: %s." % [sizes])
		phone._resize(PhoneTest.LAPTOP)
		await phone._frames(3)
		if sizes[-1] != 15:
			errors.append("They are not their own size again on a laptop: %s." % [sizes])
		page.free()
		return " ".join(errors))


## Each page that paints all of itself, held open. The scene behind it is not asked anything.
func _painted(body: Callable) -> String:
	return await phone._on_a_phone(func(_zoom: PhoneZoom) -> String:
		var root: Window = phone._tree().root
		var who: String = GameState.local_player_id
		GameState.shuttle_trips[who] = {"moon": Shuttle.BELT, "ends_at": GameClock.get_day_index() + 2}
		var belt: Node = (load("res://scenes/belt_hub.tscn") as PackedScene).instantiate()
		var moon: Node = (load("res://scenes/moon_hub.tscn") as PackedScene).instantiate()
		var cave := (load(WalkAreaScene.SCENE_PATH) as PackedScene).instantiate() as WalkAreaScene
		for scene: Node in [belt, moon, cave]:
			root.add_child(scene)
		var slab := SlabUI.new(null)
		var echo := Echo.new(cave)
		var weights := FalseWeightUI.new()
		for scene: Node in [belt, moon, cave]:
			scene.process_mode = Node.PROCESS_MODE_DISABLED
		root.add_child(slab)
		cave.get_node("UI").add_child(echo)
		belt.get_node("UI").add_child(weights)
		moon.sewing.open()
		var pages: Dictionary[String, Control] = {"slab": slab, "echo": echo, "weights": weights, "sewing": moon.sewing}
		for page: Control in pages.values():
			page.set_process(false)
			page.hide()
		await phone._frames(2)
		var said: String = await body.call(pages)
		for made: Node in [slab, belt, moon, cave]:
			made.free()
		RoverController.input_blocked = false
		return said)


## The keys of a page, as places on it: where a tap on them counts.
func _keys(name: String, page: Control) -> Array[Rect2]:
	var out: Array[Rect2] = []
	match name:
		"slab":
			# Asked of the page itself: up and down from the middle until it is another key.
			for i: int in range(SlabUI.EASY, SlabUI.CLOSE + 1):
				var at: Vector2 = page._point(i)
				var up: float = 0.0
				var down: float = 0.0
				while page._hit(at - Vector2(0, up + 0.5)) == i:
					up += 0.5
				while page._hit(at + Vector2(0, down + 0.5)) == i:
					down += 0.5
				out.append(Rect2(at - Vector2(181, up), Vector2(362, up + down)))
		"echo":
			for i: int in 6:
				out.append(page._tap(i))
		"weights":
			var marks: int = page.game.marks.size()
			for i: int in marks + 6:
				out.append(page.slot(i))
		"sewing":
			for i: int in 4:
				out.append(page._tap(i))
	return out


const MADE: Dictionary[String, Vector2] = {"slab": Vector2(880, 720), "echo": Vector2(960, 690), "weights": Vector2(1320, 770), "sewing": Vector2(900, 548)}


func test_painted_pages_fill_a_phone_and_their_keys_fit_a_finger() -> String:
	return await _painted(func(pages: Dictionary) -> String:
		var errors: Array[String] = []
		for name: String in pages:
			var page: Control = pages[name]
			page.show()
			await phone._frames(2)
			var px: float = page._zoom() * PhoneZoom.pixels()
			var room: Vector2 = page.size * PhoneZoom.pixels()
			if MADE[name].x * px > room.x + 0.5 or MADE[name].y * px > room.y + 0.5 or MADE[name].y * px < room.y * 0.97:
				errors.append("%s is %s of %s." % [name, MADE[name] * px, room])
			if name in ["weights", "echo", "slab"]:
				var title := page.get("_title") as Label
				var sheet := Rect2((page.size - MADE[name] * page._zoom()) / 2, MADE[name] * page._zoom())
				if title == null or title.get_child_count() == 0 or not title.get_child(0) is PaperSticker:
					errors.append("%s lost its paper heading or sticker." % name)
				elif not sheet.encloses(title.get_transform() * Rect2(Vector2.ZERO, title.size)):
					errors.append("The heading on %s is outside its sheet." % name)
				elif title.get_theme_font_size(&"font_size") * title.scale.y * PhoneZoom.pixels() < PhoneTest.LEAST_WORDS:
					errors.append("The heading on %s is too small." % name)
			for key: Rect2 in _keys(name, page):
				if key.size.y * px < PhoneTest.LEAST_KEY or not Rect2(Vector2.ZERO, MADE[name]).encloses(key):
					errors.append("%s has a key of %.1f pixels at %s." % [name, key.size.y * px, key])
				for other: Rect2 in _keys(name, page):
					if other != key and other.grow(-0.1).intersects(key):
						errors.append("Two keys of %s share a place: %s %s." % [name, key, other])
			page.hide()
		phone._resize(Vector2i(640, 360))
		await phone._frames(2)
		for name: String in ["slab", "echo", "weights"]:
			var page: Control = pages[name]
			var px: float = page._zoom() * PhoneZoom.pixels()
			for key: Rect2 in _keys(name, page):
				if key.size.y * px < PhoneTest.LEAST_KEY or not Rect2(Vector2.ZERO, MADE[name]).encloses(key):
					errors.append("%s at 640 by 360 has a key of %.1f pixels at %s." % [name, key.size.y * px, key])
		phone._resize(PhoneTest.LAPTOP)
		await phone._frames(2)
		for name: String in pages:
			if pages[name]._zoom() != 1.0:
				errors.append("%s is not its own size on a laptop." % name)
		if pages.slab._point(SlabUI.CLOSE).y != 594.0 or pages.sewing._button(3) != Rect2(464, 407, 394, 54) \
				or pages.echo._tap(4) != Rect2(180, 604, 280, 60) or pages.weights.slot(pages.weights.game.marks.size()) != Rect2(24, 690, 204, 58):
			errors.append("A key moved on a laptop.")
		return " ".join(errors))


## A tap near the edge of a key reaches it, so the page counts taps where it paints.
func test_taps_land_where_the_page_is_painted() -> String:
	return await _painted(func(pages: Dictionary) -> String:
		var errors: Array[String] = []
		var tap := func(page: Control, made: Vector2, at: Vector2) -> InputEventMouseButton:
			var click := InputEventMouseButton.new()
			click.button_index = MOUSE_BUTTON_LEFT
			click.pressed = true
			click.position = page.size / 2 + (at - made / 2) * page._zoom()
			return click
		var near := Vector2(0.95, 0.95)
		var echo: Control = pages.echo
		echo.show()
		for i: int in 6:
			var key: Rect2 = echo._tap(i)
			if echo._hit(tap.call(echo, MADE.echo, key.position + key.size * near).position) != i:
				errors.append("Key %d of the echo chart is not where it is painted." % i)
		echo.hide()
		var weights: Control = pages.weights
		weights.show()
		weights._input(tap.call(weights, MADE.weights, weights.slot(1).position + weights.slot(1).size * Vector2(0.1, 0.95)))
		if weights.left != 2:
			errors.append("The second weight is not on the left pan.")
		weights.hide()
		var sewing: Control = pages.sewing
		sewing.show()
		sewing._input(tap.call(sewing, MADE.sewing, sewing._tap(0).position + sewing._tap(0).size * near))
		if sewing.turn != 1:
			errors.append("The patch did not turn.")
		sewing.hide()
		var slab: Control = pages.slab
		slab.show()
		slab._gui_input(tap.call(slab, MADE.slab, slab._point(SlabUI.EASY + 1) + Vector2(170, 43)))
		if slab.which != 1:
			errors.append("The harder route was not picked.")
		return " ".join(errors))


## Where a place on a page is on the window, in pixels: the page is in the middle, and as large as
## fits, up to 2.6 times on a phone and 1 time on a larger window. Worked out here, not by the page.
func _pixel(name: String, at: Vector2) -> Vector2:
	var root: Window = phone._tree().root
	var window := Vector2(root.size)
	var unit: float = window.y / root.get_visible_rect().size.y
	var most: float = 2.6 if root.size == PhoneTest.PHONE else 1.0
	return window / 2 + (at - MADE[name] / 2) * unit * minf(most, minf(window.x / unit / MADE[name].x, window.y / unit / MADE[name].y))


## A mouse at a place on a page, given to the whole window as the player's would be.
func _mouse(name: String, at: Vector2, pressed: bool, moves: bool = false) -> void:
	var event: InputEventMouse = InputEventMouseMotion.new() if moves else InputEventMouseButton.new()
	event.position = _pixel(name, at)
	event.global_position = event.position
	if moves:
		event.button_mask = MOUSE_BUTTON_MASK_LEFT
	else:
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
	phone._tree().root.push_input(event)


## The printed places near the edge of a key, on a phone, on the larger window and on a phone again,
## and what the page says after a click on each.
const CLICKS: Dictionary[String, Array] = {
	"slab": [Vector2(790, 249), 1, Vector2(790, 150), 0, Vector2(790, 249), 1],
	"echo": [Vector2(450, 686), 4, Vector2(450, 660), 4, Vector2(690, 525), 2],
	"weights": [Vector2(1, 610), 2, Vector2(0, 610), 3, Vector2(2, 610), 7],  # x is which weight
	"sewing": [Vector2(850, 273), 1, Vector2(850, 263), 2, Vector2(850, 273), 3],
}


## What no click on the echo chart picks: two of its answers below are the same.
const UNTOUCHED: int = -99


func _says(name: String, page: Control) -> int:
	return page.get({"slab": "which", "echo": "picked", "weights": "left", "sewing": "turn"}[name])


## A window that grows or shrinks and keeps its shape changes the size of no page, so Godot paints
## nothing again by itself.
func test_an_open_page_is_painted_again_when_the_window_keeps_its_shape() -> String:
	return await _painted(func(pages: Dictionary) -> String:
		var errors: Array[String] = []
		var root: Window = phone._tree().root
		for page: Control in pages.values():
			page.process_mode = Node.PROCESS_MODE_DISABLED
		for name: String in pages:
			var page: Control = pages[name]
			# The scenes behind would take the click.
			var others: Array[Node] = root.find_children("*", "CanvasLayer", true, false).filter(func(it: Node) -> bool: return it.visible and not it.is_ancestor_of(page))
			for other: CanvasLayer in others:
				other.hide()
			page.process_mode = Node.PROCESS_MODE_ALWAYS
			phone._resize(PhoneTest.PHONE)
			page.show()
			await phone._frames(3)
			var units: Vector2 = page.size
			var painted: Array[int] = [0]
			page.draw.connect(func() -> void: painted[0] += 1)
			for i: int in 3:
				if i > 0:
					painted[0] = 0
					page.remove_meta(PhoneZoom.LAID)
					phone._resize(TWICE if i == 1 else PhoneTest.PHONE)
					await phone._frames(3)
					if page.size != units or not page.is_visible_in_tree():
						errors.append("%s moved or closed, so nothing is tested." % name)
					if painted[0] != 1:
						errors.append("%s is painted %d times after resize %d." % [name, painted[0], i])
				# The card itself, where it was painted last, is where the clicks below are counted.
				var laid: Transform2D = root.get_stretch_transform() * page.get_global_transform() * page.get_meta(PhoneZoom.LAID, Transform2D())
				for corner: Vector2 in [Vector2.ZERO, MADE[name]]:
					if (laid * corner).distance_to(_pixel(name, corner)) > 1.0:
						errors.append("%s is painted with %s at %s after resize %d, not at %s." % [name, corner, laid * corner, i, _pixel(name, corner)])
				if name == "echo":
					page.picked = UNTOUCHED
				var at: Vector2 = CLICKS[name][i * 2]
				if name == "weights":
					at.x = 660 - page.game.marks.size() * 71 + at.x * 142 + 14
				_mouse(name, at, true)
				_mouse(name, at, false)
				if _says(name, page) != CLICKS[name][i * 2 + 1]:
					errors.append("%s says %d after click %d." % [name, _says(name, page), i])
				await phone._frames(2)
			if name == "sewing":
				page.sending = true
				for size: Vector2i in [TWICE, PhoneTest.PHONE]:
					painted[0] = 0
					phone._resize(size)
					await phone._frames(3)
					if painted[0] != 1:
						errors.append("Sewing is painted %d times while it waits for an answer." % painted[0])
				page.sending = false
				# From the tray to the cloth: the patch is picked, the mark follows and only a click lays it.
				var cell := Vector2(52 + 2.9 * 60, 108 + 3.9 * 60)
				_mouse(name, Vector2(464 + 2 * 80 + 70, 185), true)
				_mouse(name, cell, true, true)
				_mouse(name, cell, false)
				if page.piece != 2 or page.cursor != Vector2i(2, 3) or page.proof != "":
					errors.append("A drag over the cloth gives patch %d at %s, laid: %s." % [page.piece, page.cursor, page.proof])
			page.hide()
			page.process_mode = Node.PROCESS_MODE_DISABLED
			for other: CanvasLayer in others:
				other.show()
		return " ".join(errors))


## What shows but has stopped painting words is asked once for each size, not every frame.
func test_a_picture_without_words_is_not_painted_every_frame() -> String:
	return await phone._on_a_phone(func(_zoom: PhoneZoom) -> String:
		var painted: Array[int] = [0]
		var word := Control.new()
		word.draw.connect(func() -> void:
			painted[0] += 1
			if painted[0] == 1:
				PhoneZoom.drawn(word, 15))
		# Godot paints everything again by itself when the window changes: this one shows how often.
		var others: Array[int] = [0]
		var other := Control.new()
		other.draw.connect(func() -> void: others[0] += 1)
		phone._resize(TWICE)
		phone._tree().root.add_child(word)
		phone._tree().root.add_child(other)
		await phone._frames(3)
		var said: String = ""
		for size: Vector2i in [PhoneTest.PHONE, TWICE]:
			for frames: int in [4, 8]:
				var before: int = painted[0]
				others[0] = 0
				if frames == 4:
					phone._resize(size)
				await phone._frames(frames)
				var asked: int = painted[0] - before - others[0]
				if asked != (1 if frames == 4 else 0) or frames == 8 and others[0] > 0:
					said += "Asked to paint %d times in %d frames at %s, where Godot painted %d times. " % [asked, frames, size, others[0]]
		word.free()
		other.free()
		return said)


## The rounds that stand over the farm: horseshoes, the pet's toy and the flat stones. Each is one
## long key with its words on it, and horseshoes has a corner that closes it.
func test_rounds_over_the_farm_fit_a_finger() -> String:
	return await phone._on_a_phone(func(_zoom: PhoneZoom) -> String:
		var world := World.new()
		GameState.pucker_state.mark = "q7"
		GameState.grant_pet("hen", "gift", GameState.local_player_id)
		GameState.set_active_pet("hen", GameState.local_player_id)
		var farm: Node = await world._open_farm()
		var errors: Array[String] = []
		var rounds: Dictionary[String, Array] = {
			"horseshoes": [farm._pitch, Vector2(13, 50.3)],
			"fetch": [farm._hud.get_parent().get_node("FetchRound"), Vector2(0, 38)],
			"stones": [farm._skipping, farm._skipping.beach.sites[0]],
		}
		for name: String in rounds:
			var panel: Control = rounds[name][0]
			await world._stand(rounds[name][1])
			for size: Vector2i in [PhoneTest.PHONE, PhoneTest.LAPTOP]:
				phone._resize(size)
				await phone._frames(3)
				if not panel.visible:
					errors.append("%s is not there." % name)
					continue
				var px: float = panel.scale.x * PhoneZoom.pixels()
				var words: int = panel.get_script().get_script_constant_map()["WORDS"]
				if size == PhoneTest.LAPTOP:
					var high: float = {"horseshoes": 86.0, "fetch": 50.0, "stones": 46.0}[name]
					if panel.scale != Vector2.ONE or panel.size.y != high:
						errors.append("%s is not its own size on a laptop: %s, %s." % [name, panel.size, panel.scale])
				elif words * px < PhoneTest.LEAST_WORDS or panel.size.y * px < PhoneTest.LEAST_KEY:
					errors.append("%s is too small: words %.1f, key %.1f." % [name, words * px, panel.size.y * px])
				elif not panel.get_viewport_rect().encloses(panel.get_global_rect()):
					errors.append("%s leaves the screen: %s." % [name, panel.get_global_rect()])
		var pitch: Control = farm._pitch
		await world._stand(rounds.horseshoes[1])
		phone._resize(PhoneTest.PHONE)
		await phone._frames(3)
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = true
		var box: Rect2 = pitch.get_global_rect()
		click.position = Vector2(box.end.x, box.position.y) + Vector2(-46, 46) / PhoneZoom.pixels()
		pitch._input(click)
		if pitch.held != null or not pitch.dismissed:
			errors.append("A tap 46 pixels into the corner does not close horseshoes.")
		world._end_farm(farm)
		return " ".join(errors))


## All but QuietNeedle are scenes. The bench makes that one from its script.
const GAMES: Array[String] = ["coffee_pour", "fixed_points", "hold_the_reading", "pump_to_points", "quiet_needle", "set_the_zero", "thread_the_spool", "torque_to_spec", "wring_the_blocks"]


## The bench games ask for a press at the right moment, so the whole game is on the screen: its key
## never has to be scrolled to.
func test_bench_games_are_whole_on_a_phone() -> String:
	return await phone._on_a_phone(func(zoom: PhoneZoom) -> String:
		var errors: Array[String] = []
		for file: String in GAMES:
			phone._resize(PhoneTest.PHONE)
			var scene: String = "res://ui/minigames/%s.tscn" % file
			if file != "quiet_needle" and not ResourceLoader.exists(scene):
				errors.append("%s has no scene." % file)
				continue
			var layer := CanvasLayer.new()
			phone._tree().root.add_child(layer)
			var game: Control = QuietNeedle.new() if file == "quiet_needle" else load(scene).instantiate()
			layer.add_child(game)
			if game is CoffeePour:
				game.setup(CoffeeOrders.order(385, 1, 2))
			if game is WringTheBlocks:
				game.play(0.5, 0, 5, GaugeStack.target(Blocks.HELD, 5), "Gauge blocks")
			else:
				game.play(0.5, 0, 5, "Test gauge")
			# Taller keys make the page taller, so it takes a few looks until both fit.
			await phone._tree().create_timer(PhoneZoom.LOOK_EVERY * 5).timeout
			var px: float = game.scale.y * PhoneZoom.pixels()
			var view: Rect2 = game.get_viewport_rect().grow(0.5)
			if zoom._keys.visible:
				errors.append("%s has to be scrolled." % file)
			var keys: int = 0
			for node: Node in game.find_children("*", "Control", true, false):
				var it := node as Control
				if not it.is_visible_in_tree():
					continue
				keys += int(it is BaseButton)
				if it is BaseButton and (it.size.y * px < PhoneTest.LEAST_KEY or not view.encloses(it.get_global_rect())):
					errors.append("%s: the key %s is %.1f pixels high at %s." % [file, it.text, it.size.y * px, it.get_global_rect()])
				if it is Label and it.text != "" and it.get_theme_font_size(&"font_size") * px < PhoneTest.LEAST_WORDS:
					errors.append("%s: \"%s\" is too small." % [file, it.text.left(20)])
			if keys == 0:
				errors.append("%s shows no key, so none was measured." % file)
			phone._resize(PhoneTest.LAPTOP)
			await phone._frames(3)
			if game.scale != Vector2.ONE or game.size != game.get_viewport_rect().size:
				errors.append("%s is not its own size on a laptop." % file)
			layer.free()
		return " ".join(errors))


## The line that says a rare result, and the row of good ones, are painted over the bench's chart.
func test_the_bench_paints_its_result_large_enough() -> String:
	return await phone._on_a_phone(func(_zoom: PhoneZoom) -> String:
		var errors: Array[String] = []
		var chart := Control.new()
		chart.size = Vector2(760, 260)
		phone._tree().root.add_child(chart)
		for grade: String in [MinigameScore.RARE, "Good"]:
			var result := BenchResult.new()
			chart.add_child(result)
			result.begin(chart, grade, 3)
			await phone._frames(2)
			if not result.is_in_group(PhoneZoom.DRAWN):
				errors.append("%s is as small as on a larger window." % grade)
			result.free()
		chart.free()
		return " ".join(errors))
