extends RefCounted
## Screens of another shape than 16:9: the picture fills them from 16:10 to 21:9, every panel
## stays on them, and a click lands on what it points at. The window is shared by all tests, so
## _shaped() always puts it back.

class Ear extends Node:
	var heard: Vector2 = Vector2.INF

	func _input(event: InputEvent) -> void:
		if event is InputEventMouse:
			heard = (event as InputEventMouse).position


## A window's pixels, and the units it must show at normal text size.
const SHAPES: Array[Array] = [
	["4:3", Vector2i(1600, 1200), Vector2(1920, 1200)],
	["16:10", Vector2i(1280, 800), Vector2(1920, 1200)],
	["16:9", Vector2i(1920, 1080), Vector2(1920, 1080)],
	["a laptop's 16:9", Vector2i(1366, 768), Vector2(1921, 1080)],
	["21:9", Vector2i(3440, 1440), Vector2(2580, 1080)],
	["32:9", Vector2i(3840, 1080), Vector2(2592, 1080)],
]
const TALL := Vector2i(1280, 800)
const WIDE := Vector2i(2560, 1072)  # a hair wider than 21:9 monitors are
const TextSize: GDScript = preload("res://tests/test_text_size.gd")
const PhotoTest: GDScript = preload("res://tests/test_photo_mode.gd")
const SettingsTest: GDScript = preload("res://tests/test_screen_settings.gd")
const DomeScene: PackedScene = preload("res://scenes/dome_interior.tscn")
const FarmScene: PackedScene = preload("res://scenes/main_farm.tscn")


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _frames(count: int = 4) -> void:
	for i: int in count:
		await _tree().process_frame


func _shaped(size: Vector2i, body: Callable) -> String:
	var root: Window = _tree().root
	var held: Array = [root.size, root.content_scale_size, root.content_scale_aspect]
	root.size = size
	GameSettings.fill(root)
	var said: Variant = await body.call()
	root.size = held[0]
	root.content_scale_size = held[1]
	root.content_scale_aspect = held[2]
	return said if said is String else "The check did not finish."


## The same check on the tallest and the widest picture.
func _both(body: Callable) -> String:
	for size: Vector2i in [TALL, WIDE]:
		var problem: String = await _shaped(size, body)
		if problem != "":
			return "At %s: %s" % [size, problem]
	return ""


# --- How much is shown --------------------------------------------------------------------------

func test_each_shape_shows_what_it_has_room_for() -> String:
	for shape: Array in SHAPES:
		var problem: String = await _shaped(shape[1], func() -> String:
			var root: Window = _tree().root
			var seen: Vector2 = root.get_visible_rect().size
			if seen.distance_to(shape[2]) > 1.5 or seen.distance_to(GameSettings.units_for(shape[1])) > 1.5:
				return "%s must show %s units, got %s (%s)." % [shape[0], shape[2], seen, GameSettings.units_for(shape[1])]
			# What is left of the window is bars, and only outside the limits.
			var drawn: Vector2 = seen * root.get_final_transform().get_scale()
			var bars: bool = drawn.x < root.size.x - 2.0 or drawn.y < root.size.y - 2.0
			return "" if bars == (shape[0] in ["4:3", "32:9"]) else "%s: the picture is %s of %s." % [shape[0], drawn, root.size])
		if problem != "":
			return problem
	return ""


func test_a_window_pulled_into_another_shape_follows() -> String:
	return await _shaped(SHAPES[2][1], func() -> String:
		var root: Window = _tree().root
		var keys := GameSettings.ScreenKeys.new()
		var screen: GameSettings.Screen = GameSettings.screen
		GameSettings.screen = OurScreen.new()
		root.add_child(keys)
		var problem: String = ""
		for shape: Array in SHAPES + [SHAPES[2]] as Array[Array]:
			root.size = shape[1]
			if problem == "" and root.get_visible_rect().size.distance_to(shape[2]) > 1.5:
				problem = "Pulled to %s it shows %s." % [shape[0], root.get_visible_rect().size]
		keys.free()
		GameSettings.screen = screen
		return problem)


## The game's own window, which a test's is not.
class OurScreen extends GameSettings.Screen:
	func is_ours() -> bool:
		return true


## At the start: before the title is seen, and once more when the listener comes in a moment later,
## as the window may have changed in between.
func test_the_start_fills_the_window() -> String:
	return await _shaped(SHAPES[4][1], func() -> String:
		var settings: Object = SettingsTest.new()
		return await settings._apart(func(_fake: Object) -> String:
			var root: Window = _tree().root
			for step: int in 2:
				root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
				root.content_scale_size = GameSettings.drawn_size()
				if step == 0:
					GameSettings.start_screen()
				else:
					await _frames(2)
				if root.get_visible_rect().size.distance_to(SHAPES[4][2]) > 1.5:
					return "%s it shows %s." % [["When it starts", "A moment later"][step], root.get_visible_rect().size]
			return ""))


## A camera keeps its height by itself, so a tall screen would lose both sides of every place.
func test_a_tall_screen_sees_as_much_to_the_sides() -> String:
	var camera := IsoCamera.new()
	_tree().root.add_child(camera)
	var across: Array[float] = []
	var lens: Array[float] = []
	for shape: Array in [SHAPES[2], SHAPES[1], SHAPES[0], SHAPES[4], SHAPES[2]]:
		await _shaped(shape[1], func() -> String:
			var seen: Vector2 = _tree().root.get_visible_rect().size
			across.append(camera.size * seen.x / seen.y)
			lens.append(tan(deg_to_rad(GameSettings.fov_for(55.0)) * 0.5) * seen.x / seen.y)
			return "")
	var height: float = camera.size
	camera.free()
	if height != 22.0:
		return "Back at 16:9 the view must be as high as it was, got %s." % height
	for wide: Array[float] in [across, lens]:
		if absf(wide[1] / wide[0] - 1.0) > 0.002 or absf(wide[2] / wide[0] - 1.0) > 0.002 or wide[3] < wide[0] * 1.3 or wide[4] != wide[0]:
			return "16:9, 16:10, 4:3, 21:9 and 16:9 see %s across." % [wide]
	return ""


## The signs at the dome's two edges: HOUSE and RADIO were cut in half on 16:10.
func test_the_domes_signs_stay_in_the_picture() -> String:
	return await _both(func() -> String:
		var dome: Node = DomeScene.instantiate()
		_tree().root.add_child(dome)
		await _frames(6)
		var camera := dome.get_node(^"Camera3D") as Camera3D
		var picture: Rect2 = _tree().root.get_visible_rect()
		var found: int = 0
		var problem: String = ""
		dome.walk.set_physics_process(false)
		for click: Clickable in dome.walk.stations:
			if not click.enabled or not click.is_visible_in_tree() or click.is_in_group(NpcView.CLICK_GROUP):
				continue
			# From where you stand to use it, the thing itself is in the picture too.
			var at: Vector3 = dome.walk.point(click)
			var spot: Vector2 = dome.walk._free_spot(Vector2(at.x, at.z))
			dome.walk.position = Vector3(spot.x, 0.0, spot.y)
			dome.walk.follow(0.0)
			var pixel: Vector2 = camera.unproject_position(dome.walk.closeup.pointer.pick_point(click))
			if not picture.has_point(pixel):
				problem = "%s itself is at %s of %s from %s." % [dome.walk.station_name(click), pixel, picture.size, spot]
			click.set_hover(true)
			dome.walk.mouse = true
			await _frames(2)
			var sign: ZoomLabel = dome.walk.sign
			found += 1
			if not sign.is_visible_in_tree() or not picture.encloses(sign.box_on(camera)):
				problem = "%s is at %s of %s." % [sign.text, sign.box_on(camera), picture.size]
			click.set_hover(false)
		dome.free()
		return problem if problem != "" or found >= 20 else "Test setup: %d signs." % found)


## On 16:10 the words are as large as on 16:9, seen from afar on the hubs and up close in the dome.
func test_words_in_the_world_are_as_large_on_each_shape() -> String:
	var tall: Array[Vector2] = []
	for shape: Array in [SHAPES[2], SHAPES[1], SHAPES[4]]:
		await _shaped(shape[1], func() -> String:
			var sizes: Array[float] = []
			for near: bool in [false, true]:
				var camera: Camera3D = Camera3D.new() if near else IsoCamera.new()
				if not near:
					(camera as IsoCamera).ortho_size_m = 24.0
				_tree().root.add_child(camera)
				if near:
					camera.fov = GameSettings.fov_for(55.0)
				var sign := ZoomLabel.new()
				sign.by_screen = near
				sign.text = "HOUSE"
				_tree().root.add_child(sign)
				sign.global_position = camera.global_position - camera.global_basis.z * 8.0
				sign._fit(camera)
				sizes.append(sign.box_on(camera).size.y)
				sign.free()
				camera.free()
			tall.append(Vector2(sizes[0], sizes[1]))
			return "")
	return "" if tall[0].x > 5.0 and tall[0].distance_to(tall[1]) < 0.2 and tall[0].distance_to(tall[2]) < 0.2 else "16:9, 16:10 and 21:9 draw it %s high." % [tall]


## The first export's rocket: what it takes for the farm's view is what the camera sees beside the phone.
func test_the_rocket_knows_how_far_the_view_goes() -> String:
	return await _both(func() -> String:
		var farm: Node = FarmScene.instantiate()
		_tree().root.add_child(farm)
		await _frames(6)
		var launch := farm.find_child("ExportLaunch", true, false) as ExportLaunch
		if launch == null:
			farm.free()
			return "Test setup: no launch."
		var camera: IsoCamera = launch.camera
		var view := farm.get_node(^"WorldView") as PhoneWorldView
		var half: Vector2 = launch.view_half()
		var middle: Vector3 = camera.global_position - camera.global_basis.z * camera.distance_m
		var problem: String = ""
		var corner: Vector2 = camera.unproject_position(middle + camera.global_basis.x * half.x - camera.global_basis.y * half.y)
		if corner.distance_to(view.clear_rect().size) > 2.0:
			problem = "Its corner is at %s, the view's at %s." % [corner, view.clear_rect().size]
		# The slab just inside the side of the picture, and just outside.
		var held: Vector3 = camera.target.global_position
		for past: float in [-0.5, 0.5]:
			camera.target.global_position = launch._pad() - camera.global_basis.x * (half.x + past)
			if problem == "" and launch.pad_in_view() != (past < 0.0):
				problem = "The slab %s m past the edge counts as %s." % [past, "in view" if past > 0.0 else "out of view"]
		camera.target.global_position = held
		farm.free()
		return problem)


func test_the_lens_goes_home_to_the_shape_it_finds() -> String:
	return await _shaped(SHAPES[2][1], func() -> String:
		var closeup := TankCloseup.new()
		closeup.camera = Camera3D.new()
		closeup.set_room_fov(55.0)
		var at_home: float = closeup.camera.fov
		closeup.camera.fov = TankCloseup.FOV
		closeup._away = true
		closeup._home_fov = 55.0
		closeup._goal_fov = 55.0
		closeup.set_room_fov(60.0)
		var said: String = "" if at_home == 55.0 and closeup.camera.fov == TankCloseup.FOV and closeup._home_fov == 60.0 and closeup._goal_fov == 60.0 \
			else "While it is close the lens stays, and home is as the screen is now."
		closeup.camera.free()
		closeup.camera = null
		closeup.free()
		return said)


# --- The panels -------------------------------------------------------------------------------------

## The checks of the text sizes, all at each size, on the tallest and the widest picture.
func test_every_panel_fits_a_tall_screen() -> String:
	return await _shaped(TALL, _panels)


func test_every_panel_fits_a_wide_screen() -> String:
	return await _shaped(WIDE, _panels)


func _panels() -> String:
	var checks: Object = TextSize.new()
	for check: StringName in [&"test_every_panel_fits_at_each_size", &"test_the_line_cards_fit_at_each_size", &"test_the_pairing_panel_fits_at_its_fullest",
			&"test_the_calibration_bench_fits_at_its_fullest", &"test_the_calibration_games_fit", &"test_the_long_recal_fits_at_every_stage",
			&"test_the_log_stays_in_the_phone_in_brams_bay", &"test_the_farm_view_keeps_its_pixels_and_places"]:
		var problem: String = await checks.call(check)
		if problem != "":
			return "%s: %s" % [check, problem]
	return ""


func test_the_phone_is_no_wider_on_a_wide_screen() -> String:
	var widths: Array[float] = []
	for shape: Array in [SHAPES[2], SHAPES[1], SHAPES[4], SHAPES[5]]:
		await _shaped(shape[1], func() -> String:
			var hud: Control = (load("res://ui/field_phone_hud.tscn") as PackedScene).instantiate()
			preload("res://tests/test_phone_scope.gd").mount_open(_tree().root, hud)
			await _frames(2)
			widths.append(hud.size.x)
			var robots := RobotsUI.new()
			_tree().root.add_child(robots)
			if not is_equal_approx((robots.get_child(0) as Control).anchor_right, hud.anchor_left):
				widths.append(-1.0)
			robots.free()
			hud.free()
			return "")
	for width: float in widths:
		if absf(width - widths[0]) > 1.0:
			return "The phone is %s units wide (-1: the robots panel doesn't end where it begins)." % [widths]
	return ""


# --- The mouse ------------------------------------------------------------------------------------------

## As the window gets it, in its own pixels.
func _click(at: Vector2) -> void:
	var root: Window = _tree().root
	var pixel: Vector2 = root.get_final_transform() * at
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = pixel
		event.global_position = pixel
		event.pressed = pressed
		root.push_input(event)


## The farm at its far left and close beside the phone, from the window into the world and back.
func test_a_click_on_the_farm_lands_where_it_points() -> String:
	return await _both(func() -> String:
		var farm: Node = FarmScene.instantiate()
		_tree().root.add_child(farm)
		await _frames(6)
		var view := farm.get_node(^"WorldView") as PhoneWorldView
		var world := view.get_node(^"WorldViewport") as SubViewport
		var ear := Ear.new()
		world.add_child(ear)
		var problem: String = ""
		var clear: Rect2 = view.clear_rect()
		if view.shown_size().distance_to(_tree().root.get_visible_rect().size) > 1.5:
			problem = "The world is drawn %s of %s." % [view.shown_size(), _tree().root.get_visible_rect().size]
		for at: Vector2 in [Vector2(6, 6), Vector2(6, clear.size.y - 6), Vector2(clear.size.x - 6, 6), clear.size - Vector2(6, 6)]:
			ear.heard = Vector2.INF
			_click(at)
			var camera: Camera3D = world.get_camera_3d()
			var ground: Variant = Plane(Vector3.UP, 0.0).intersects_ray(camera.project_ray_origin(ear.heard), camera.project_ray_normal(ear.heard)) if ear.heard.is_finite() else null
			if problem == "" and (ear.heard.distance_to(at) > 1.5 or ground == null or camera.unproject_position(ground).distance_to(at) > 1.5):
				problem = "A click at %s of %s reaches the world at %s." % [at, clear.size, ear.heard]
		farm.free()
		return problem)


## Whatever stands farthest left and right in the dome, clicked with the mouse. Clickable hears it
## from the physics, through the dome's own camera.
func test_a_click_in_the_dome_hits_the_outermost_things() -> String:
	return await _both(func() -> String:
		var dome: Node = DomeScene.instantiate()
		_tree().root.add_child(dome)
		await _frames(6)
		var camera := dome.get_node(^"Camera3D") as Camera3D
		var picture: Rect2 = _tree().root.get_visible_rect().grow(-4.0)
		var pointer := dome.get_node(^"DomePadPointer") as DomePadPointer
		var spots: Array[Array] = []
		for node: Node in dome.find_children("*", "Clickable", true, false):
			var thing := node as Clickable
			if thing == null or not thing.enabled or not thing.is_visible_in_tree():
				continue
			var at: Vector2 = pointer.screen_point(thing)
			if picture.has_point(at):
				spots.append([at.x, at, thing])
		spots.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
		var problem: String = "" if spots.size() > 4 else "Test setup: %d things." % spots.size()
		for spot: Array in [spots.front(), spots.back()] if problem == "" else []:
			var hits: Array[int] = [0]
			var hears: Callable = func() -> void: hits[0] += 1
			(spot[2] as Clickable).clicked.connect(hears)
			_click(spot[1])
			await _tree().physics_frame
			await _tree().physics_frame
			if is_instance_valid(spot[2]):
				(spot[2] as Clickable).clicked.disconnect(hears)
			if hits[0] != 1:
				problem = "A click on %s at %s was heard %d times." % [(spot[2] as Clickable).hint, spot[1], hits[0]]
				break
		_tree().paused = false
		dome.free()
		return problem)


## Every corner of the house's ground floor, beside its panel.
func test_a_click_in_the_house_hits_the_cell_it_points_at() -> String:
	return await _both(func() -> String:
		var wing := HouseWing.new()
		_tree().root.add_child(wing)
		await _frames(1)
		wing.view_floor(0, HouseUI.PANEL_WIDTH + HouseUI.PANEL_MARGIN)
		var room: Dictionary = House.floors(GameState.house_state)[0]
		var problem: String = ""
		for x: int in [0, int(room["w"]) - 1]:
			for y: int in [0, int(room["h"]) - 1]:
				var screen: Vector2 = wing._camera.unproject_position(wing.global_position + Vector3((x + 0.5) * HouseWing.CELL_M, 0.0, (y + 0.5) * HouseWing.CELL_M))
				if not _tree().root.get_visible_rect().has_point(screen) or screen.x < HouseUI.PANEL_WIDTH or wing.cell_at_screen(screen) != Vector2i(x, y):
					problem = "Cell %d, %d is at %s, and a click there is on %s." % [x, y, screen, wing.cell_at_screen(screen)]
		wing.restore_camera()
		wing.free()
		return problem)


# --- The photo ---------------------------------------------------------------------------------------------

func test_a_photo_has_the_shape_of_the_screen() -> String:
	if Postcard.picture_px(Vector2(1920, 1080)) != Postcard.PICTURE_PX or Postcard.card_px(Postcard.PICTURE_PX) != Postcard.CARD_PX:
		return "On 16:9 a postcard is as it was."
	for view: Vector2 in [Vector2(1920, 1200), Vector2(2580, 1080)]:
		var picture: Vector2i = Postcard.picture_px(view)
		if absf(picture.x / float(picture.y) - view.x / view.y) > 0.01:
			return "A view of %s makes a picture of %s." % [view, picture]
		var image := Image.create_empty(picture.x, picture.y, false, Image.FORMAT_RGB8)
		var card: Control = Postcard.card(ImageTexture.create_from_image(image), "The farm, Mars", "Day 3", "A line.")
		var whole := Rect2(Vector2.ZERO, card.size)
		var shown := card.get_node(^"Picture") as Control
		var problem: String = "" if Vector2i(shown.size) == picture and Vector2i(card.size) == Postcard.card_px(picture) else "The card is %s round %s." % [card.size, shown.size]
		var stamp := card.get_node(^"Stamp") as Control
		if problem == "" and (not whole.encloses(Rect2(stamp.position, stamp.size)) or stamp.position.y < shown.position.y + shown.size.y):
			problem = "The stamp is at %s." % stamp.position
		card.free()
		var thumb: Vector2i = PhotoMode.thumb_px(Postcard.card_px(picture))
		if problem == "" and (thumb.x > PhotoMode.THUMB_PX.x or thumb.y > PhotoMode.THUMB_PX.y or (thumb.x < PhotoMode.THUMB_PX.x and thumb.y < PhotoMode.THUMB_PX.y)):
			problem = "In the album it is %s." % thumb
		if problem != "":
			return problem
	return ""


## On a large text size the kept card ran past the screen's foot, with its buttons.
func test_a_kept_card_and_its_buttons_stay_on_the_screen() -> String:
	for shape: Array in [SHAPES[1], SHAPES[2], SHAPES[4]]:
		var problem: String = await _shaped(shape[1], func() -> String:
			var root: Window = _tree().root
			var photos: Object = PhotoTest.new()
			var size: float = root.content_scale_factor
			var card: Vector2i = Postcard.card_px(Postcard.picture_px(shape[2]))
			var said: String = ""
			for text: float in GameSettings.TEXT_SIZES:
				root.content_scale_factor = text
				var here: String = await photos._in_scene(PhotoTest.PHOBOS, func(scene: Node) -> String:
					var mode: PhotoMode = PhotoMode.open_from(photos._menu(scene))
					mode.folder = photos._folder()
					mode._keep(photos._image(card))
					await _frames(3)
					var out: String = TextSize.new()._outside(mode._root)
					var shown: Vector2 = mode._shown_card.custom_minimum_size
					if out == "" and (shown.y < 400.0 or absf(shown.x / shown.y - card.x / float(card.y)) > 0.01):
						out = "The card is shown %s, and is %s." % [shown, card]
					photos._remove(mode.folder)
					mode.close()
					return out)
				if said == "" and here != "":
					said = "%s at %s: %s" % [shape[0], text, here]
			root.content_scale_factor = size
			return said)
		if problem != "":
			return problem
	return ""
