class_name ReturnsMountain
extends Node3D
## Ta-Dah's returns counter. Only the view lives here. CurioCase supplies the labels,
## the day's finds and the verdicts, and the host decides who got each box.
## In the town's coordinates, +x is right and +z is toward the camera.

## Right, height of the stand, toward the camera, relative to the heap. The two
## stands against the front wall lift even a small carton above its cap.
const STANDS: Array[Vector3] = [
	Vector3(-4.98, 0.17, -1.95), Vector3(-4.12, 0.25, 0.12), Vector3(-2.85, 0.91, 2.14),
	Vector3(-0.95, 0.79, 3.3), Vector3(1.12, 0.4, 3.29), Vector3(3.49, 0.35, 0.59),
]
const SHELF_AT := Vector2(-16.0, -2.5)
const SHELF_SIZE := Vector3(2.32, 3.58, 0.68)
const COLUMNS: int = 3
const ROW_M: float = 0.82
const MINI: float = 0.33
const GREEN := Color("#138044")
const RED := Color("#CC2338")

var _hub: HullabalooHub
var _town: HullabalooTown
var _day: int = -1
var _seed: int
var _pile: Array[Dictionary] = []
var _shelf: Array[Dictionary] = []
var _quest_shelf: Dictionary = {}
var _next: int = 0
var _stands: Array[Node3D] = []
var _slots: Array[Node3D] = []
var _quest_slot: Node3D
var find_clicks: Array[Clickable] = []
var shelf_click: Clickable
## A guest can hear "yes" before the corresponding farm snapshot arrives.
var _accepted: Array[String] = []


func build(hub: HullabalooHub, town: HullabalooTown) -> void:
	_hub = hub
	_town = town
	name = "Returns"
	town.add_child(self)
	var heap: Node3D = town.get_node(^"ReturnsMountain")
	for i: int in CurioCase.finds_per_day():
		var at: Vector3 = heap.position + STANDS[i]
		var stand := Node3D.new()
		stand.position = at
		add_child(stand)
		_stands.append(stand)
		ClaimPatch.solid(stand, Vector3(0.9, at.y + 0.8, 0.74), Vector3.DOWN * at.y)
		_town._can(Vector3.DOWN * at.y * 0.5, 0.58, 0.52, at.y, HullabalooTown.RUST, stand)
		_town._can(Vector3.DOWN * 0.06, 0.58, 0.58, 0.12, HullabalooTown.MUSTARD, stand)
		var key: String = CurioCase.find_id(i)
		_hub._spots()[key] = to_global(at)
		var click := Clickable.new()
		click.name = key
		stand.add_child(click)
		_hub._clickable(click, Vector3.UP * 0.54, Vector3(1.22, 1.04, 0.44), "", Hullabaloo.line("dig"), _can_dig.bind(key))
		click.clicked.connect(_dig.bind(i))
		find_clicks.append(click)
	_build_shelf()
	GameState.curios_changed.connect(refresh)
	GameState.hullabaloo_changed.connect(refresh)
	GameClock.day_started.connect(_new_day.unbind(1))
	GameClock.guest_time_shown.connect(_new_day)
	refresh()


func _new_day() -> void:
	if GameClock.get_day_index() != _day:
		refresh()


func refresh() -> void:
	var day: int = GameClock.get_day_index()
	var changed: bool = _day != day or _seed != GameState.world_seed
	if changed:
		_accepted.clear()
	_day = day
	_seed = GameState.world_seed
	_pile = CurioCase.pile(_seed, _day, GameState.hullabaloo_finds_taken)
	for row: Dictionary in _pile:
		var i: int = row["index"]
		if changed:
			var old := _stands[i].get_node_or_null(^"Parcel")
			if old != null:
				old.free()
			_parcel(_stands[i], row)
			find_clicks[i].hint = Hullabaloo.line("box") % [row["rarity_name"], row["kind_name"], row["claim"]]
		if row["taken"]:
			_accepted.erase(row["id"])
		_show_find(i, not row["taken"] and not _accepted.has(row["id"]))
	var pieces: Array[Dictionary] = CurioCase.shelf(GameState.curios, _seed)
	if pieces != _shelf:
		_shelf = pieces
		_fill_shelf()
	var quest_row: Dictionary = HullabalooCase.shelf(GameState.hullabaloo_state)
	if quest_row != _quest_shelf:
		_quest_shelf = quest_row
		_fill_quest_shelf()


func _show_find(i: int, shown: bool) -> void:
	_stands[i].visible = shown
	var solid := _stands[i].get_node(^"Solid") as StaticBody3D
	solid.collision_layer = 1 if shown else 0
	find_clicks[i].enabled = shown
	find_clicks[i].collision_layer = 8 if shown else 0


func _can_dig(key: String) -> bool:
	return not _hub._busy and _hub._in_reach(key)


func _hands() -> String:
	var ids: Array[String] = CurioCase.carried_ids(GameState.curios, GameState.local_player_id)
	for id: String in _accepted:
		if not ids.has(id):
			ids.append(id)
	return Hullabaloo.line("carrying") % [SP811.number(ids.size(), 0), SP811.number(CurioCase.carry_limit(), 0)]


func notice() -> String:
	var left: int = find_clicks.filter(func(click: Clickable) -> bool: return click.enabled).size()
	var said: String = Hullabaloo.line("empty_pile") if left == 0 else str(Hullabaloo.place("Junk")["says"]) % SP811.number(left, 0)
	return said + " " + _hands()


func _dig(i: int) -> void:
	var row: Dictionary = _pile[i]
	if _hub._leaving or _hub._busy or not _hub._near(row["find"]):
		return
	_hub._busy = true
	var reason: String = await CurioCase.ask_take(row["find"], row["day"])
	if not is_inside_tree():
		return
	_hub._busy = false
	if reason != "":
		_hub._toast(reason)
		return
	if row["day"] == _day:
		if not _pile[i]["taken"]:
			_accepted.append(row["id"])
			_show_find(i, false)
		if not GameSettings.reduced_effects():
			var pop: Node3D = _stands[i].get_node(^"Parcel").duplicate()
			add_child(pop)
			pop.position = _stands[i].position
			var tween := pop.create_tween().set_parallel()
			tween.tween_property(pop, "position:y", pop.position.y + 0.9, 0.24).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
			tween.tween_property(pop, "scale", Vector3.ONE * 0.02, 0.2).set_delay(0.04)
			tween.chain().tween_callback(pop.queue_free)
	var sounds := _hub.get_node_or_null(^"PlaceSounds") as PlaceSounds
	if sounds != null:
		sounds.ask(&"take")
	_hub._toast(Hullabaloo.line("dug") % [row["rarity_name"], row["kind_name"]] + " " + _hands())


# --- Brag Shelf -----------------------------------------------------------------

func _build_shelf() -> void:
	var rack := Node3D.new()
	rack.name = "BragShelf"
	rack.position = Vector3(SHELF_AT.x, 0.0, -SHELF_AT.y)
	add_child(rack)
	ClaimPatch.solid(rack, SHELF_SIZE)
	_round(rack, Vector3(0, 1.8, -0.27), Vector3(2.3, 3.5, 0.14), HullabalooTown.PLUM.darkened(0.55))
	for x: float in [-1.09, 1.09]:
		_round(rack, Vector3(x, 1.79, 0), Vector3(0.14, 3.58, 0.68), HullabalooTown.TEAL)
		_town._ball(Vector3(x, 3.59, 0), Vector3.ONE * 0.23, HullabalooTown.MUSTARD, rack)
	for i: int in CurioCase.shelf_size():
		var slot := Node3D.new()
		# Keep even the spring star below the next board from the camera's angle.
		slot.position = Vector3((i % COLUMNS - 1) * 0.68, 0.24 + floorf(float(i) / COLUMNS) * ROW_M, 0.25)
		rack.add_child(slot)
		_slots.append(slot)
		if i % COLUMNS == 0:
			_round(rack, Vector3(0, slot.position.y - 0.06, 0), Vector3(2.28, 0.12, 0.68), HullabalooTown.CREAM)
		_town._can(Vector3(0, 0, -0.07), 0.28, 0.28, 0.035, HullabalooTown.MUSTARD, slot).scale.z = 0.57
	_round(rack, Vector3(0, 3.5, 0), Vector3(2.32, 0.16, 0.68), HullabalooTown.TEAL)
	# Otto's pinned gray box stands on the top board, between the posts: nothing new to walk round.
	_town._can(Vector3(0, 3.58, 0.0), 0.28, 0.28, 0.035, HullabalooTown.MUSTARD, rack)
	_quest_slot = Node3D.new()
	_quest_slot.name = "QuestShelfSlot"
	_quest_slot.position = Vector3(0.0, 3.58, 0.0)
	rack.add_child(_quest_slot)
	var key := "BragShelf"
	_hub._spots()[key] = rack.global_position
	_hub.add_child(_hub._label(Hullabaloo.line("shelf_sign"), rack.global_position + Vector3.UP * 4.95))
	shelf_click = Clickable.new()
	shelf_click.name = "ShelfClick"
	rack.add_child(shelf_click)
	_hub._clickable(shelf_click, Vector3.UP * SHELF_SIZE.y * 0.5, SHELF_SIZE, Hullabaloo.line("shelf_hint"), _hub.VERB_READ, _hub._in_reach.bind(key))
	shelf_click.clicked.connect(_read)


func _fill_shelf() -> void:
	_next = 0
	for i: int in _slots.size():
		var slot: Node3D = _slots[i]
		var old := slot.get_node_or_null(^"Parcel")
		if old != null:
			old.free()
		if i < _shelf.size():
			var parcel: Node3D = _parcel(slot, _shelf[i])
			parcel.scale = Vector3.ONE * MINI
			_stamp(parcel, _shelf[i]["lives_up"])


func _fill_quest_shelf() -> void:
	var old := _quest_slot.get_node_or_null(^"Parcel")
	if old != null:
		old.free()
	if not _quest_shelf.is_empty():
		var parcel: Node3D = _parcel(_quest_slot, _quest_shelf)
		parcel.scale = Vector3.ONE * MINI
		_stamp(parcel, _quest_shelf["lives_up"])


func _read() -> void:
	if _hub._leaving or not _hub._near("BragShelf"):
		return
	var items: Array[Dictionary] = _shelf.duplicate()
	if not _quest_shelf.is_empty():
		items.push_front(_quest_shelf)
	if items.is_empty():
		_hub._toast(Hullabaloo.line("empty_shelf"))
		return
	var idx: int = _next % items.size()
	var row: Dictionary = items[idx]
	if row.get("id", "") == "gray":
		_hub._toast("%s. %s" % [PlayerText.clean(str(row["name"])), PlayerText.clean(str(row["text"]))])
	else:
		_hub._toast(Hullabaloo.line("shelf_piece") % [SP811.number(idx + 1, 0), SP811.number(items.size(), 0),
				row["rarity_name"], row["kind_name"], row["text"]])
	_next = (idx + 1) % items.size()


## A round seal with a check or a slanted cancellation with a cross. The full
## words of each stamp are in the verdict, at the player's own text size.
func _stamp(parcel: Node3D, lives_up: bool) -> void:
	var stamp := Node3D.new()
	stamp.position = Vector3(0.37, 0.32, 0.67)
	stamp.rotation_degrees.x = -35.0
	parcel.add_child(stamp)
	if lives_up:
		stamp.name = "Truth"
		_disc(stamp, Vector3.ZERO, 0.39, HullabalooTown.CREAM)
		_disc(stamp, Vector3.BACK * 0.02, 0.33, GREEN)
		_round(stamp, Vector3(-0.12, -0.06, 0.04), Vector3(0.1, 0.22, 0.03), HullabalooTown.CREAM).rotation.z = 0.76
		_round(stamp, Vector3(0.07, 0, 0.04), Vector3(0.1, 0.42, 0.03), HullabalooTown.CREAM).rotation.z = -0.62
	else:
		stamp.name = "OutOfSpec"
		stamp.rotation_degrees.z = 24.0
		_round(stamp, Vector3.ZERO, Vector3(0.97, 0.56, 0.04), HullabalooTown.CREAM)
		_round(stamp, Vector3.BACK * 0.03, Vector3(0.88, 0.47, 0.04), RED)
		for turn: float in [-0.8, 0.8]:
			_round(stamp, Vector3.BACK * 0.06, Vector3(0.1, 0.46, 0.03), HullabalooTown.CREAM).rotation.z = turn


# --- The same parcel on the heap and in miniature --------------------------------

func _round(parent: Node3D, at: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	return _town._add(CuteLook.box_mesh(size), at, color, parent)


func _disc(parent: Node3D, at: Vector3, radius: float, color: Color) -> void:
	_town._flat(HullabalooTown._oval(Vector2.ONE * radius), at, color, parent)


func _parcel(parent: Node3D, row: Dictionary) -> Node3D:
	var parcel := Node3D.new()
	parcel.name = "Parcel"
	parent.add_child(parcel)
	var color: Color = row["color"]
	var size := Vector3(1.08, 0.86, 0.84)
	match row.get("rarity", "plain"):
		"plain":
			size = Vector3(0.92, 0.76, 0.74)
			_round(parcel, Vector3(0, 0.77, 0), Vector3(0.24, 0.04, 0.75), HullabalooTown.WOOD)
			_round(parcel, Vector3(0, 0.66, 0.37), Vector3(0.24, 0.23, 0.03), HullabalooTown.WOOD)
		"handy":
			for x: float in [-0.26, 0.26]:
				_round(parcel, Vector3(x, 1, 0), Vector3(0.13, 0.32, 0.15), HullabalooTown.INK)
			_round(parcel, Vector3(0, 1.16, 0), Vector3(0.65, 0.15, 0.18), HullabalooTown.CREAM)
		"swanky":
			_round(parcel, Vector3(0, 0.44, 0), Vector3(1.11, 0.2, 0.88), HullabalooTown.CREAM)
			_round(parcel, Vector3(0, 0.44, 0), Vector3(0.2, 0.9, 0.88), HullabalooTown.MAGENTA)
			for side: float in [-1, 1]:
				_town._ball(Vector3(side * 0.21, 0.99, 0), Vector3(0.48, 0.23, 0.28), HullabalooTown.MAGENTA, parcel).rotation.z = side * 0.42
			_town._ball(Vector3(0, 0.95, 0.09), Vector3.ONE * 0.25, HullabalooTown.MUSTARD, parcel)
		"outrageous":
			_town._flat(HullabalooTown._star(10, 0.73, 0.44), Vector3(0, 0.73, -0.32), HullabalooTown.MUSTARD, parcel)
			_town._flat(HullabalooTown._star(10, 0.54, 0.33), Vector3(0, 0.73, -0.3), color, parcel)
		"preposterous":
			size = Vector3(1.28, 1.0, 0.92)
			for y: float in [0.09, 0.93]:
				_round(parcel, Vector3(0, y, 0), Vector3(1.36, 0.18, 0.98), color.darkened(0.24))
			for x: float in [-0.54, 0.54]:
				_round(parcel, Vector3(x, 0.5, 0.47), Vector3(0.15, 1.02, 0.08), HullabalooTown.CREAM)
			for j: int in 4:
				_round(parcel, Vector3(0, 1.06 + j * 0.09, 0), Vector3(0.28, 0.055, 0.06), HullabalooTown.INK).rotation.z = 0.38 if j % 2 else -0.38
			_town._flat(HullabalooTown._star(5, 0.35, 0.18), Vector3(0, 1.55, 0), color, parcel)
			_town._flat(HullabalooTown._star(5, 0.19, 0.1), Vector3(0, 1.55, 0.02), HullabalooTown.CREAM, parcel)
	_round(parcel, Vector3.UP * size.y * 0.5, size, color).name = "Carton"
	_emblem(parcel, Vector3(0, size.y * 0.53, size.z * 0.5 + 0.11), row["kind"])
	return parcel


## Dark pictograms on a light button, tilted up to the walker.
func _emblem(parcel: Node3D, at: Vector3, kind: String) -> void:
	var badge := Node3D.new()
	badge.name = kind
	badge.position = at
	badge.rotation_degrees.x = -16.0
	parcel.add_child(badge)
	_disc(badge, Vector3.ZERO, 0.36, HullabalooTown.INK)
	_disc(badge, Vector3.BACK * 0.01, 0.31, HullabalooTown.CREAM)
	match kind:
		CurioCase.THERMOMETER:
			_disc(badge, Vector3(-0.04, -0.12, 0.03), 0.115, HullabalooTown.INK)
			_round(badge, Vector3(-0.04, 0.06, 0.03), Vector3(0.1, 0.37, 0.02), HullabalooTown.INK)
			for y: float in [0.06, 0.17]:
				_round(badge, Vector3(0.09, y, 0.03), Vector3(0.1, 0.045, 0.02), HullabalooTown.INK)
		CurioCase.SCALE:
			_round(badge, Vector3(0, 0.11, 0.03), Vector3(0.44, 0.06, 0.02), HullabalooTown.INK)
			_round(badge, Vector3(0, 0, 0.03), Vector3(0.06, 0.4, 0.02), HullabalooTown.INK)
			_round(badge, Vector3(0, -0.19, 0.03), Vector3(0.26, 0.06, 0.02), HullabalooTown.INK)
			for x: float in [-0.17, 0.17]:
				_round(badge, Vector3(x, 0.045, 0.03), Vector3(0.04, 0.14, 0.02), HullabalooTown.INK)
				_town._flat(HullabalooTown._oval(Vector2(0.1, 0.1), PI, TAU), Vector3(x, -0.02, 0.03), HullabalooTown.INK, badge)
		CurioCase.CLOCK:
			_disc(badge, Vector3.BACK * 0.02, 0.25, HullabalooTown.INK)
			_disc(badge, Vector3.BACK * 0.03, 0.19, HullabalooTown.CREAM)
			_round(badge, Vector3(0, 0.06, 0.05), Vector3(0.06, 0.17, 0.02), HullabalooTown.INK)
			_round(badge, Vector3(0.05, -0.03, 0.05), Vector3(0.15, 0.06, 0.02), HullabalooTown.INK).rotation.z = -0.55
		CurioCase.NOISEMAKER:
			_town._can(Vector3(0.02, 0, 0.04), 0.06, 0.21, 0.32, HullabalooTown.INK, badge).rotation.z = -PI / 2
			_round(badge, Vector3(-0.19, 0, 0.04), Vector3(0.12, 0.14, 0.04), HullabalooTown.INK)
			_round(badge, Vector3(0.18, 0, 0.04), Vector3(0.06, 0.43, 0.03), HullabalooTown.INK)
