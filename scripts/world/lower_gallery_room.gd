class_name LowerGalleryRoom
extends Node3D

const G := preload("res://scripts/world/lower_gallery.gd")
const Q := preload("res://scripts/quest/gallery_quests.gd")
const P := preload("res://scripts/world/maybe_yard_props.gd")
const Form := preload("res://scripts/world/lower_gallery_art.gd")
const ICE := Form.ICE
const TINT: Array[Color] = [Color("#eb727c"), Color("#66dccc"), Color("#ffd076")]
const POOL_LINES: Array[String] = [
	"Did it hum? Mine hummed.",
	"You have to be very quiet. I was quiet for a WHOLE minute.",
	"I named that one. You can't tell which. It's a secret.",
]
static var _scenery: PackedScene
# A catch lasts this visit. A second visit must not repeat the line.
static var _told_day: int = -1
var _caught_day: int = -1
var _local_catch_day: int = -1
var scene: WalkAreaScene
var slate := SubViewport.new()
var chime := AudioStreamPlayer.new()
var tubes := preload("res://scripts/world/tuning_tubes.gd").new()
var _passing: bool
var _seen: String
var _pim: NpcFigure

# The small slate and the close view use the same drawing. One cell is two meters.
class Plan extends Node2D:
	const SCALE: int = 32
	const PIXELS_PER_METER: float = SCALE / WalkArea.CELL_M
	var radii: Dictionary[String, float] = {}

	func update_rings(farm: Node) -> void:
		radii.clear()
		var heard: Dictionary = Q.readings(farm.side_state[Q.ID], farm)
		for key: String in heard:
			radii[key] = 2.0 * heard[key] * PIXELS_PER_METER
		queue_redraw()

	func _draw() -> void:
		var area: WalkArea = WalkArea.get_area(G.ID)
		draw_rect(Rect2(Vector2.ZERO, Vector2(19, 13) * SCALE), Color("#232538"))
		for y: int in area.height():
			for x: int in area.width():
				if area.char_at(Vector2i(x, y)) == WalkArea.FLOOR:
					draw_rect(Rect2(Vector2(x, y) * SCALE, Vector2.ONE * SCALE), Color("#536078"))
		for key: String in radii:
			var at: Vector2 = (Vector2(G.CELLS[key]) + Vector2.ONE * 0.5) * SCALE
			var tint: Color = TINT[Q.POSTS.find(key)]
			draw_arc(at, radii[key], 0, TAU, 256, Color(tint, 0.42), SCALE, true)
			draw_arc(at, radii[key], 0, TAU, 256, tint, 2.0, true)
		for key: String in G.CELLS:
			if key.length() == 1:
				var at: Vector2 = (Vector2(G.CELLS[key]) + Vector2.ONE * 0.5) * SCALE
				draw_circle(at, 14, P.INK)
				draw_string(ThemeDB.fallback_font, at + Vector2(-14, 8), key, HORIZONTAL_ALIGNMENT_CENTER, 28, 21, P.CREAM if key.is_valid_int() else TINT[Q.POSTS.find(key)])

func build(parent: WalkAreaScene) -> void:
	name = "LowerGalleryRoom"
	scene = parent
	scene._root.add_child(self)
	scene._torch.visible = false
	CoopWalkers.area_moved(G.ID, scene.walker.global_position, scene.walker.rotation.y, 0.0)
	add_child(_fixed_scenery(scene.area))
	chime.stream = SingingCaveSounds.CHIME
	chime.volume_db = -24
	add_child(chime)
	tubes.position = scene.area.cell_to_world(G.CELLS.tubes)
	add_child(tubes)
	for spot: String in G.CELLS:
		var text: String = Q.line("nook" if spot.is_valid_int() else "post") % spot if spot.length() == 1 else Q.line(spot)
		scene._click(scene.area.cell_to_world(G.CELLS[spot]), "[%s] %s" % [Controls.prompt(&"interact"), text], use.bind(spot), "gallery:" + spot, true)
	for key: String in ["lamp", "3", "C", "map"]:
		var light := OmniLight3D.new()
		light.position = scene.area.cell_to_world(G.CELLS[key]) + Vector3.UP * 2.1
		light.light_color = P.LAMP if key in ["lamp", "map"] else ICE
		light.omni_range = 10
		light.shadow_enabled = key == "lamp"
		add_child(light)
	slate.size = Vector2i(19, 13) * Plan.SCALE
	slate.disable_3d = true
	add_child(slate)
	slate.add_child(Plan.new())
	var face := Sprite3D.new()
	face.texture = slate.get_texture()
	face.pixel_size = 0.003
	face.position = scene.area.cell_to_world(G.CELLS.map) + Vector3(0, 0.72, 0)
	face.rotation_degrees.x = -54
	add_child(face)
	_seen = GameState.side_state[Q.ID].stage
	GameState.side_changed.connect(_refresh)
	FarmCommands.answered.connect(_on_answer)
	GameState.farm_loaded.connect(_forget_catch)
	_refresh()

# Only this screen's own replies arrive here, including on a guest.
func _on_answer(action: StringName, _args: Array, answer: Variant) -> void:
	if action == &"fish_reel" and answer is Dictionary and answer.get("ok", false) and answer.get("spot") == "gallery_pool":
		var local_day: int = GameClock.get_day_index()
		_caught_day = local_day
		var tired: Variant = answer.get("tired")
		if tired is Array and tired.size() == 2 and tired[0] is int and tired[1] is int \
				and tired[0] > 0 and tired[0] <= Fishing.MOST_COUNT and tired[1] > 0 and tired[1] <= Fishing.MOST_COUNT:
			_caught_day = tired[0]
		_local_catch_day = local_day if FarmCommands.guest else _caught_day

func _forget_catch() -> void:
	_caught_day = -1
	_local_catch_day = -1

static func _forget_talk() -> void:
	_told_day = -1

func _pim_line() -> String:
	# The guest's midnight can fall on either side of the host's.
	var day: int = GameClock.get_day_index()
	var current: bool = mini(_local_catch_day, _caught_day) <= day and day <= maxi(_local_catch_day, _caught_day)
	if current and _told_day != _caught_day:
		if _told_day == -1:
			GameState.farm_loaded.connect(_forget_talk, CONNECT_ONE_SHOT)
		_told_day = _caught_day
		# [PLACEHOLDER] Take turns so all three secrets get a day.
		return POOL_LINES[posmod(_caught_day - 1, 3)]
	return Q.line(SomewhereCase.of(GameState.second_state).choice)

func _process(_delta: float) -> void:
	if is_instance_valid(_pim) and not Q.pim_in_gallery(GameState):
		_pim.free()
	if GameState.side_state[TuneQuest.ID].stage != "":
		return
	var at: Vector3 = tubes.position
	var near: bool = scene.walker.position.distance_to(at) < 1.9
	for friend: Node3D in scene.friends.values():
		near = near or friend.global_position.distance_to(at) < 1.9
	if near and not _passing:
		chime.play()
	_passing = near

func _refresh() -> void:
	(slate.get_child(0) as Plan).update_rings(GameState)
	slate.render_target_update_mode = SubViewport.UPDATE_ONCE
	var stage: String = GameState.side_state[Q.ID].stage
	if stage != _seen and stage in ["bolted", "found"]:
		for child: Node in get_children():
			if child is SideCardUI:
				child.queue_free()
		scene._toast(Q.line(stage))
		reveal(1 if stage == "bolted" else Q.second(GameState), stage == "bolted")
	_seen = stage

func reveal(nook: int, running: bool = false) -> void:
	if is_instance_valid(_pim):
		_pim.free()
	if not Q.pim_in_gallery(GameState):
		return
	_pim = NpcFigure.make(BreakfastCase.KEEPER, true)
	_pim.position = scene.area.cell_to_world(G.CELLS[str(nook)]) + Vector3(0.42, 0, -0.21)
	_pim.rotation.y = -3 * PI / 4
	_pim.get_node("NameTag").words = BreakfastCase.KEEPER.capitalize()
	_pim.get_node("NameTag").position.y = 1.7
	_pim.get_node("MoodIcon").hide()
	add_child(_pim)
	if running:
		_bolt()
		return
	var laugh: Tween = _pim.create_tween().set_loops(5)
	laugh.tween_property(_pim, "position:y", 0.13, 0.2).set_trans(Tween.TRANS_SINE)
	laugh.tween_property(_pim, "position:y", 0.0, 0.4).set_trans(Tween.TRANS_BOUNCE)
	laugh.finished.connect(_pim.queue_free)

func use(spot: String) -> void:
	if spot == "tubes" and GameState.side_state[TuneQuest.ID].stage != "":
		if GameState.side_state[TuneQuest.ID].stage == "played":
			scene._toast(TuneQuest.line("after"))
			tubes.play_tune()
		else:
			tubes.open_card()
		return
	if spot in ["tubes", "snacks"]:
		scene._toast(Q.line(spot + "_hint"))
		return
	var stage: String = GameState.side_state[Q.ID].stage
	if stage == "found" and spot.length() == 1:
		var n: int = Q.daily_nook(GameState, GameClock.get_day_index())
		var message: String = Q.line("hours" if spot in Q.POSTS else "empty")
		if Q.pim_in_gallery(GameState):
			if spot in Q.POSTS:
				message = Q.line("report") % [spot, Q.said(spot, str(n))]
			elif spot == str(n):
				reveal(n)
				message = _pim_line()
		scene._toast(message)
		return
	var bit: int = -1
	if stage == "agreed" and spot in ["lamp", "A"]:
		bit = int(spot == "A")
	elif stage in ["halved", "bolted"] and spot in Q.POSTS:
		bit = Q.first_bit(stage) + Q.POSTS.find(spot)
	if bit >= 0:
		var reply: Variant = await FarmCommands.request(&"side_read", [Q.ID, bit])
		if not is_inside_tree():
			return
		if not reply is Dictionary or not reply.ok:
			scene._toast(WellUI.said_by(reply))
			return
	SideCardUI.open_for(self, Q.ID, Q.card.bind(spot))
	if spot == "map" and get_child(-1) is SideCardUI:
		var page := get_child(-1) as SideCardUI
		var view := TextureRect.new()
		view.texture = slate.get_texture()
		view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		page._lines.get_parent().add_child(view)

static func rock_top(area: WalkArea, cell: Vector2i) -> float:
	var rise: float = SingingCaveRoom._wobble(cell)
	for side: Vector2i in [Vector2i.UP, Vector2i.LEFT, Vector2i(-1, -1)]:
		if not area.is_solid(cell + side):
			return 0.3 + 0.6 * rise
	return 2.2 + rise

static func _fixed_scenery(area: WalkArea) -> Node3D:
	if _scenery != null:
		return _scenery.instantiate() as Node3D
	var root := Node3D.new()
	root.name = "Scenery"
	var art := Form.new()
	art.shares = true
	for key: String in G.CELLS:
		var prop: Node3D = P._group(root, key, area.cell_to_world(G.CELLS[key]))
		art.frame = prop.transform
		if key.is_valid_int():
			_curtain(art, prop, int(key))
		elif key in Q.POSTS:
			prop.rotation.y = PI / 4
			art.frame = prop.transform
			art.horn(TINT[Q.POSTS.find(key)])
			P.words(prop, key, Vector3(0, 1.66, 0.56), P.CREAM, 0.009, Vector3(-25, 0, 0))
		else:
			match key:
				"lamp": art.lantern()
				"map": art.stand()
				"snacks": art.bowl()
				"tubes": art.chimes()
	art.vaults(area)
	art.frame = Transform3D.IDENTITY
	for y: int in area.height():
		for x: int in area.width():
			var cell := Vector2i(x, y)
			var at: Vector3 = area.cell_to_world(cell)
			if area.char_at(cell) == WalkArea.LEDGE:
				var pit := P._group(root, "Pit%d_%d" % [x, y], at)
				P.solid_box(pit, 2, 2)
				for side: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
					if area.char_at(cell + side) != WalkArea.LEDGE:
						art.pit_edge(at, side, x + y * 3 + side.x)
			elif area.char_at(cell) == WalkArea.WALL and (x == 0 or y == 0) and rock_top(area, cell) > 2:
				art.cluster(at + Vector3.UP * rock_top(area, cell), x + y * 7)
	for end: Vector2i in [G.UP, G.OUT]:
		var ramp := P._group(root, "Slope" if end == G.UP else "Slide", area.cell_to_world(end))
		art.frame = ramp.transform
		if end == G.UP:
			art.ramp()
		else:
			art.slide()
	art.join(root)
	for child: Node in root.find_children("*", "", true, false):
		child.owner = root
	_scenery = PackedScene.new()
	_scenery.pack(root)
	return root

static func _curtain(art: Form, prop: Node3D, n: int) -> void:
	prop.rotation.y = PI / 2 if n in [6, 7] else 0.0
	art.frame = prop.transform
	art.curtain(n, TINT[(n - 1) % 3])

func _bolt() -> void:
	var speed: float = Walker.SPEED_MPS - 1.0
	_pim.speed_mps = speed
	_pim.position = scene.area.cell_to_world(G.CELLS["1"])
	var run: Tween = _pim.create_tween()
	var last: Vector3 = _pim.position
	for cell: Vector2i in G.route(Q.second(GameState)).slice(1):
		var at: Vector3 = scene.area.cell_to_world(cell)
		run.tween_callback(_pim.set.bind("rotation", Vector3(0, atan2(last.x - at.x, last.z - at.z), 0)))
		run.tween_property(_pim, "position", at, WalkArea.CELL_M / speed)
		last = at
	run.finished.connect(_vanish)

func _vanish() -> void:
	_pim.queue_free()
	if not GameSettings.reduced_effects():
		var puff := MaybeShed.Puffs.new()
		puff.position = _pim.position
		for x: float in [-0.3, 0, 0.3]:
			puff.add_puff(Vector3.RIGHT * x, ICE)
		add_child(puff)
		puff.create_tween().tween_callback(puff.queue_free).set_delay(0.55)
