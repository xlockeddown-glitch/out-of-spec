class_name WeighPlank
extends Node3D
## Two scales with a plank across them, next to Asterisk's pen (slice 1196). Everything stands in the
## town's own directions: x to the right, z toward the camera.

const Q := preload("res://scripts/quest/weigh_goat_quest.gd")
const T := preload("res://scripts/world/hullabaloo_town.gd")
const TOP := 0.34
const PLANK_Y := 0.47
const DIAL_M := 2.25
const DIAL_Y := 1.42
const FACE_M := 0.56
const MAX_MARK := 16.0
## How long she stands still once two dials were read together, and how long one walk across takes.
const STILL_S := 2.6
const CROSS_S := 5.5
const STEP_S := 4.0
const WALK_M := 0.95
const BUBBLE_S := 1.6
## What fills the gap between the scales once the plank is laid.
const GAP := Vector3(1.6, 1.0, 0.8)

var hub: HullabalooHub
var plank := Node3D.new()
var gap: StaticBody3D
var goat: Node3D
var mungo := Node3D.new()
var crate := Node3D.new()
var photo := Node3D.new()
var things: Dictionary[String, Node3D] = {}
var solids: Array[StaticBody3D] = []
var needles: Array[Node3D] = []
var bubbles: Array[Label3D] = []
var clicks: Array[Clickable] = []
var mungo_click: Clickable
var _bubble_left: Array[float] = [0.0, 0.0]
var _last: Dictionary = {}
var _time := 0.0
var _still := 0.0
var _asking := false
var _day := -1
## The scale the crate was put on last, or -1 while it stands on the ground.
var _crate_side := -1


func build(scene: HullabalooHub, town: HullabalooTown) -> void:
	hub = scene
	name = "WeighPlank"
	town.add_child(self)
	position = T.spot_in(Q.MIDDLE, 0)
	for side: int in 2:
		_scale(side, town)
	_plank()
	goat = Asterisk.build()
	if goat == null:
		goat = hub.goat_boards.goat.duplicate()
	goat.position.y = PLANK_Y
	plank.add_child(goat)
	_mungo()
	_things()
	_photo()
	GameState.side_changed.connect(refresh)
	GameState.quests_changed.connect(refresh)
	GameState.farm_loaded.connect(_forget)
	GameClock.day_started.connect(_new_day)
	GameClock.guest_time_shown.connect(_new_day)  # A guest gets no day_started.
	_forget()


func _kit(parent: Node3D, kit: MoonKit) -> MeshInstance3D:
	var paint := MeshInstance3D.new()
	paint.mesh = kit.finish()
	parent.add_child(paint)
	return paint


func _scale(side: int, town: HullabalooTown) -> void:
	var out := 1.0 if side else -1.0
	var body := StaticBody3D.new()
	body.position.x = out * Q.HALF_M
	body.input_ray_pickable = false
	add_child(body)
	solids.append(body)
	var hull := CollisionShape3D.new()
	hull.shape = BoxShape3D.new()
	hull.shape.size = Vector3(2.1, 1.0, 1.3)
	hull.position = Vector3(out * 0.25, 0.5, 0)
	body.add_child(hull)
	var tint := T.MAGENTA if side else T.TEAL
	var kit := MoonKit.new(T.GROUND)
	kit.can(Vector3.ZERO, 0.78, 0.14, T.PLUM)
	kit.can(Vector3.UP * 0.12, 0.5, 0.12, T.MUSTARD)
	kit.can(Vector3.UP * 0.21, 0.72, TOP - 0.21, tint, 0.05)
	var post := Vector3(out * (DIAL_M - Q.HALF_M), 0, 0)
	kit.rod(Vector3(out * 0.4, 0.09, 0), post + Vector3.UP * 0.09, 0.09, T.PLUM)
	kit.can(post, 0.3, 0.16, T.PLUM)
	kit.can(post + Vector3.UP * 0.12, 0.1, DIAL_Y - 0.5, T.MUSTARD)
	# The housing is a round drum that faces the camera.
	kit.can(post + Vector3(0, DIAL_Y, -0.13), FACE_M + 0.1, 0.26, tint, 0.08, 28, 0, tint, 1, Vector3(90, 0, 0))
	kit.ball(post + Vector3(0, DIAL_Y + FACE_M + 0.16, 0), 0.12, T.MUSTARD)
	_kit(body, kit)
	var face := Node3D.new()
	face.position = post + Vector3(0, DIAL_Y, 0.14)
	body.add_child(face)
	var plate := MoonKit.new(T.GROUND)
	plate.can(Vector3.ZERO, FACE_M, 0.03, T.CREAM, 0.01, 28, 0, T.CREAM, 1, Vector3(90, 0, 0))
	_kit(face, plate)
	for mark: int in range(0, int(MAX_MARK) + 1, 2):
		var way := Vector3.UP.rotated(Vector3.BACK, turn(mark))
		town._words(str(mark), way * 0.43 + Vector3.BACK * 0.05, 17, T.INK, face)
	var needle := Node3D.new()
	needle.position.z = 0.07
	face.add_child(needle)
	var hand := MoonKit.new(T.GROUND)
	hand.rod(Vector3.DOWN * 0.08, Vector3.UP * 0.33, 0.042, T.ORANGE)
	hand.ball(Vector3.ZERO, 0.08, T.INK)
	_kit(needle, hand)
	needles.append(needle)
	var bubble := town._words(Q.line("now"), post + Vector3.UP * 2.45, 46, T.CREAM, body)
	bubble.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	bubble.outline_size = 12
	bubble.outline_modulate = T.INK
	bubble.visible = false
	bubbles.append(bubble)
	var at := Q.side_at(side)
	var key := "WeighRight" if side else "WeighLeft"
	hub._spots()[key] = T.spot(at)
	var words := Q.line("right" if side else "left")
	var click := hub._clickable(Clickable.new(), T.spot(at + Vector2(out * 0.35, 0), 1.0), Vector3(2.2, 2.0, 1.4), words, words, near.bind(side))
	click.rotation_degrees.y = T.TURN_DEG
	click.name = key + "Click"
	click.clicked.connect(use.bind(side))
	clicks.append(click)


## How far the needle has turned for a number on the dial.
static func turn(mark: float) -> float:
	return deg_to_rad(lerpf(130.0, -130.0, clampf(mark / MAX_MARK, 0.0, 1.0)))


func _plank() -> void:
	add_child(plank)
	var kit := MoonKit.new(T.GROUND)
	kit.box(Vector3.UP * (TOP + 0.065), Vector3(2 * Q.HALF_M + 1.0, 0.13, 0.78), T.WOOD, 0.06)
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(side * (Q.HALF_M + 0.28), TOP + 0.075, 0), Vector3(0.16, 0.15, 0.82), T.CREAM, 0.06)
		for z: float in [-0.24, 0.24]:
			kit.ball(Vector3(side * (Q.HALF_M + 0.28), TOP + 0.15, z), 0.05, T.PLUM, 8)
	_kit(plank, kit)
	# Fills the gap between the two scales, so nobody walks through the wood.
	gap = ClaimPatch.solid(plank, GAP)
	gap.collision_layer = 0
	solids.append(gap)


## Until the plank is laid, people walk through the gap. Each machine moves its own player out of the way.
func _clear_gap() -> void:
	if hub.walker == null or not hub.walker.is_inside_tree():
		return
	var at := to_local(hub.walker.global_position)
	var room := Vector2(GAP.x, GAP.z) / 2.0 + Vector2.ONE * Walker.RADIUS_M
	if absf(at.x) < room.x and absf(at.z) < room.y:
		at.z = (room.y + 0.05) * (-1.0 if at.z < 0.0 else 1.0)
		hub.walker.global_position = to_global(at)
		hub.walker.velocity = Vector3.ZERO


func _mungo() -> void:
	add_child(mungo)
	mungo.position = T.spot_in(Q.MUNGO_AT - Q.MIDDLE, 0)
	mungo.rotation_degrees.y = 180.0
	mungo.add_child(NpcFigure.make("mungo"))
	CuteLook.add_blob_shadow(mungo, Vector2(0.75, 0.75))
	solids.append(ClaimPatch.solid(mungo, Vector3(0.9, 2.2, 0.9)))
	hub._spots()["WeighMungo"] = T.spot(Q.MUNGO_AT)
	mungo_click = hub._clickable(Clickable.new(), T.spot(Q.MUNGO_AT, 1.1), Vector3(1.8, 2.4, 1.8), Q.line("mungo"), Q.line("mungo"), _by_mungo)
	mungo_click.name = "WeighMungoClick"
	mungo_click.clicked.connect(func() -> void:
		if _by_mungo():
			SideCardUI.open_for(hub, Q.ID, Q.mungo_card)
		elif _free():
			hub._toast(Shuttle.text("hub_too_far")))


func _things() -> void:
	add_child(crate)
	_kit(crate, _crate_kit(0.72))
	for look: String in ["crate", "sack", "barrel"]:
		var node := Node3D.new()
		node.name = look.capitalize()
		node.position.y = PLANK_Y
		add_child(node)
		things[look] = node
	_kit(things.crate, _crate_kit(0.78))
	var sack := MoonKit.new(T.GROUND)
	sack.lathe(Vector3.ZERO, PackedVector2Array([Vector2(0, 0), Vector2(0.34, 0.02), Vector2(0.43, 0.2), Vector2(0.38, 0.5), Vector2(0.17, 0.72),
		Vector2(0.11, 0.78), Vector2(0.2, 0.92), Vector2(0, 0.94)]), T.CREAM)
	sack.can(Vector3.UP * 0.74, 0.14, 0.07, T.MAGENTA)
	_kit(things.sack, sack)
	var barrel := MoonKit.new(T.GROUND)
	barrel.lathe(Vector3.ZERO, PackedVector2Array([Vector2(0, 0), Vector2(0.34, 0.01), Vector2(0.43, 0.25), Vector2(0.45, 0.48), Vector2(0.43, 0.7),
		Vector2(0.34, 0.95), Vector2(0, 0.96)]), T.TEAL)
	for up: float in [0.2, 0.68]:
		barrel.can(Vector3.UP * up, 0.455, 0.08, T.MUSTARD)
	_kit(things.barrel, barrel)


func _crate_kit(size: float) -> MoonKit:
	var kit := MoonKit.new(T.GROUND)
	kit.box(Vector3.UP * size / 2, Vector3.ONE * size * 0.94, T.WOOD, 0.08)
	for up: float in [0.1, 0.9]:
		kit.box(Vector3.UP * size * up, Vector3(size, 0.12, size), T.MUSTARD, 0.05)
	for x: float in [-0.44, 0.44]:
		kit.box(Vector3(size * x, size / 2, size * 0.45), Vector3(0.12, size, 0.1), T.MUSTARD, 0.05)
	return kit


## Asterisk with the eleven children, on the front of her fence.
func _photo() -> void:
	add_child(photo)
	photo.position = T.spot_in(HullabalooHub.PLACES["Goat"] - Q.MIDDLE, 0) + Vector3(-1.0, 1.25, 2.72)
	var frame := MoonKit.new(T.GROUND)
	frame.box(Vector3.ZERO, Vector3(1.9, 1.32, 0.12), T.MUSTARD, 0.06)
	frame.box(Vector3.BACK * 0.05, Vector3(1.68, 1.1, 0.06), T.TEAL, 0.03)
	frame.box(Vector3(0, -0.4, 0.08), Vector3(1.66, 0.3, 0.03), T.GROUND, 0.02)
	_kit(photo, frame)
	for pick: String in Q.PHOTOS:
		var picture := Node3D.new()
		picture.name = pick.capitalize()
		photo.add_child(picture)
		_kit(picture, _photo_kit(pick == "front"))



func _photo_kit(front: bool) -> MoonKit:
	var kit := MoonKit.new(T.GROUND)
	var skins: Array[Color] = [Color("#F2C9A4"), Color("#8A5A3C"), Color("#D9A06E"), Color("#5E3B28")]
	var coats: Array[Color] = [T.MAGENTA, T.MUSTARD, T.PLUM, T.ORANGE]
	for i: int in 11:
		var back := i < 6
		var at := Vector3(-0.65 + i * 0.26, 0.12, 0.1) if back else Vector3(-0.62 + (i - 6) * 0.31, -0.13, 0.13)
		if not front and not back:
			at.x += -0.1 if i < 8 else 0.1
			if i == 8:
				at.x = 0.68
		kit.ball(at, 0.085, skins[i % 4])
		kit.dome(at + Vector3.UP * 0.02, 0.09, 0.08, T.INK if i % 3 else T.RUST)
		kit.ball(at + Vector3(0, -0.14, -0.01), 0.1, coats[i % 4])
		for side: float in [-1.0, 1.0]:
			kit.ball(at + Vector3(side * 0.03, 0.0, 0.08), 0.012, T.INK, 6)
	var goat_at := Vector3(0, -0.33, 0.2) if front else Vector3(0, -0.2, 0.17)
	kit.ball(goat_at + Vector3(-0.1, 0, 0), 0.15, T.CREAM)
	kit.ball(goat_at + Vector3(0.08, 0, 0), 0.14, T.CREAM)
	kit.ball(goat_at + Vector3(0.2, 0.17, 0.03), 0.11, T.CREAM)
	for side: float in [-1.0, 1.0]:
		kit.frustum(goat_at + Vector3(0.2 + side * 0.05, 0.25, 0.03), 0.03, 0.005, 0.12, T.INK)
		kit.ball(goat_at + Vector3(0.2 + side * 0.04, 0.18, 0.13), 0.015, T.INK, 6)
	return kit


func _free() -> bool:
	return visible and not hub._busy and not hub._leaving and not hub.zip_line.riding


func near(side: int) -> bool:
	return _free() and hub.distance_to("WeighRight" if side else "WeighLeft") <= Q.REACH


func _by_mungo() -> bool:
	return _free() and mungo.visible and hub.distance_to("WeighMungo") <= Q.REACH


func use(side: int) -> void:
	if not near(side):
		if _free():
			hub._toast(Shuttle.text("hub_too_far"))
		return
	var row: Dictionary = GameState.side_state[Q.ID]
	if row.stage == "":
		hub._toast(Q.line("idle"))
	elif row.stage != "laid":
		SideCardUI.open_for(hub, Q.ID, Q.card.bind(side))
	elif not _asking:
		_asking = true
		var reply: Variant = await FarmCommands.request(&"side_step", [Q.ID, Q.CALLS[side]])
		_asking = false
		if is_inside_tree() and not hub._leaving:
			hub._toast(WellUI.said_by(reply))


## A guest hears this every frame, so only a new day counts.
func _new_day(_index: int = 0) -> void:
	if _day != GameClock.get_day_index():
		refresh()


func _forget() -> void:
	_last = {}
	_crate_side = -1
	_still = 0.0
	refresh()


## Whether she is up on the plank, and so not in her pen.
func weighing() -> bool:
	return visible and GameState.side_state[Q.ID].stage in ["laid", "noted"]


func refresh() -> void:
	var row: Dictionary = GameState.side_state[Q.ID]
	var today := GameClock.get_day_index()
	_day = today
	visible = GameState.quest_state.has(Q.ID) or QuestEngine.is_done(GameState, Q.ID)
	var over: bool = row.stage == "chosen"
	plank.visible = row.stage in ["laid", "noted", "weighed", "chosen"]
	goat.visible = weighing()
	goat.process_mode = Node.PROCESS_MODE_INHERIT if goat.visible else Node.PROCESS_MODE_DISABLED
	hub.goat_boards.goat.visible = not goat.visible
	crate.visible = not plank.visible
	_crate_side = _last_tried(row)
	crate.position = Vector3(0, 0, 0.1) if _crate_side < 0 else Vector3(Q.HALF_M if _crate_side else -Q.HALF_M, TOP, 0)
	mungo.visible = not over or today <= row.wait_until
	photo.visible = over and today > row.wait_until
	for child: Node3D in photo.get_children():
		if child.name in [&"Front", &"Middle"]:
			child.visible = child.name == str(row.pick).capitalize()
	for look: String in things:
		things[look].visible = over and Q.today(today).look == look
	if over:
		var thing := Q.today(today)
		things[thing.look].position.x = Q.HALF_M * (thing.right - thing.left) / (thing.left + thing.right)
	if visible and plank.visible and gap.collision_layer == 0:
		_clear_gap()
	for body: StaticBody3D in solids:
		body.collision_layer = 1 if visible and body.get_parent().visible else 0
	for side: int in 2:
		clicks[side].enabled = visible
		clicks[side].visible = visible
		var verb := Q.line(("call_right" if side else "call_left") if row.stage == "laid" else ("right" if side else "left"))
		clicks[side].verb = verb
		clicks[side].hint = verb
	mungo_click.enabled = visible and mungo.visible
	mungo_click.visible = mungo_click.enabled
	_news(row)
	_last = row.duplicate()
	_show_dials()


## The other player's half of a reading, and the moment that both of you got: each number hangs over its dial.
func _news(row: Dictionary) -> void:
	if _last.is_empty() or _last.stage != "laid":
		return
	for side: int in 2:
		if (row.found ^ _last.found) & (1 << (Q.CALLED + side)):
			_say(side, Q.line("now"), BUBBLE_S)
	var got := Q.moments(row.found)
	if got > Q.moments(_last.found):
		_still = STILL_S
		for side: int in 2:
			_say(side, Q.number(Q.dials(got - 1)[side]), STILL_S)
		if not _asking and row.by != GameState.local_player_id and visible and (hub.distance_to("WeighLeft") <= Q.REACH or hub.distance_to("WeighRight") <= Q.REACH):
			hub._toast(Q.said(got - 1))


func _say(side: int, words: String, seconds: float) -> void:
	bubbles[side].text = words
	bubbles[side].visible = true
	_bubble_left[side] = seconds


## Which scale the crate was tried on last. The row only knows that both were, so this watches which came second.
func _last_tried(row: Dictionary) -> int:
	var tried: int = row.found & 3
	if row.stage != "asked" or tried == 0:
		return -1
	if tried < 3:
		return tried - 1
	var before: int = _last.get("found", 0) & 3
	if before in [1, 2]:
		return Q.RIGHT if before == 1 else Q.LEFT
	return _crate_side if _crate_side >= 0 else Q.RIGHT


## Where she stands when the left dial says so much.
static func x_for(left: float) -> float:
	var half: float = Q.tuning("plank") / 2.0
	return 2.0 * Q.HALF_M * (0.5 - (left - half) / Q.tuning("goat"))


static func dials_for(x: float) -> Vector2:
	var half: float = Q.tuning("plank") / 2.0
	var share := 0.5 - x / (2.0 * Q.HALF_M)
	return Vector2(half + Q.tuning("goat") * share, half + Q.tuning("goat") * (1.0 - share))


func _process(delta: float) -> void:
	if not visible:
		return
	for side: int in 2:
		_bubble_left[side] -= delta
		bubbles[side].visible = _bubble_left[side] > 0.0
	if weighing():
		walk(delta, GameSettings.reduced_effects())
		_show_dials()


func walk(delta: float, calm: bool) -> void:
	var got := Q.moments(GameState.side_state[Q.ID].found)
	if _still > 0.0 and got > 0:
		_still -= delta
		goat.position = Vector3(x_for(Q.dials(got - 1).x), PLANK_Y, 0)
		return
	_time += delta
	if calm:
		goat.position = Vector3([-0.8, 0.0, 0.8, 0.0][int(_time / STEP_S) % 4], PLANK_Y, 0)
		goat.rotation.y = 0.0
		return
	var phase := fmod(_time / CROSS_S, 2.0)
	var going := phase < 1.0
	var along := smoothstep(0.08, 0.92, phase if going else 2.0 - phase)
	var moving := absf(along - 0.5) < 0.49
	goat.position = Vector3(lerpf(-WALK_M, WALK_M, along), PLANK_Y + (absf(sin(_time * 7.0)) * 0.07 if moving else 0.0), 0)
	goat.rotation.y = lerp_angle(goat.rotation.y, 0.0 if going else PI, minf(1.0, delta * 6.0))


## What the two dials show right now.
func marks() -> Vector2:
	var row: Dictionary = GameState.side_state[Q.ID]
	var half: float = Q.tuning("plank") / 2.0
	match row.stage:
		"asked":
			var mark: float = Q.tuning("crate_kg") / Q.tuning("per_number")
			if crate.position.y > 0.0:
				return Vector2(mark, 0) if crate.position.x < 0.0 else Vector2(0, mark)
		"laid", "noted":
			return dials_for(goat.position.x)
		"weighed":
			return Vector2(half, half)
		"chosen":
			var thing := Q.today(GameClock.get_day_index())
			return Vector2(thing.left, thing.right)
	return Vector2.ZERO


func _show_dials() -> void:
	var shown := marks()
	for side: int in 2:
		needles[side].rotation.z = turn(shown[side])
