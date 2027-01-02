extends RefCounted
## Slice 1261. The open quest rows without the done ones, and the ground under each find's ring kept
## while the ground is the same. Both must give just what asking for everything gives.

const Frame: GDScript = preload("res://tests/test_frame_prompt.gd")
const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const HOST: String = "player_1"


# --- The quest list ------------------------------------------------------------

## Every quest as open, done or not taken by turns, `turn` moving which is which.
static func _entries(turn: int) -> Dictionary:
	var out: Dictionary = {}
	var at: int = turn
	for quest: Dictionary in QuestEngine.quests():
		at += 1
		if at % 4 != 0:
			out[str(quest.id)] = {"accepted": 3, "steps_done": [], "done": 5 if at % 4 == 1 else -1}
	return out


static func _ids(rows: Array) -> Array:
	return rows.map(func(row: Dictionary) -> String: return row.id)


func test_the_open_rows_alone_are_the_same_rows_in_the_same_order() -> String:
	var seen: int = 0
	for turn: int in 4:
		var state: Dictionary = _entries(turn)
		var kept: Dictionary = {"soil_left": 0}
		var both: Dictionary = QuestLog.build(QuestEngine.quests(), state, state, kept)
		var alone: Dictionary = QuestLog.build(QuestEngine.quests(), state, state, kept, false)
		if alone.open != both.open or not alone.done.is_empty():
			return "Without the done rows, the open ones must be the same."
		# By kind, then as the data file has them.
		for list: String in [QuestLog.OPEN, QuestLog.DONE]:
			var want: Array = []
			for kind: String in QuestLog.KIND_ORDER:
				for quest: Dictionary in QuestEngine.quests():
					if quest.kind == kind and quest.id in _ids(both[list]):
						want.append(quest.id)
			if _ids(both[list]) != want:
				return "The %s rows changed order: %s" % [list, _ids(both[list])]
			seen += want.size()
	return "" if seen > 300 else "Only %d rows were compared." % seen


func test_soil_is_counted_only_for_a_step_that_tills() -> String:
	var calls: Array[int] = [0]
	var left: Array[int] = [0]
	var kept: Dictionary = {"soil_left": func() -> int:
		calls[0] += 1
		return left[0]}
	var till: Dictionary = {"id": "t", "kind": "story", "title": "T", "steps": [{"id": "a", "text": "Till six.", "check": "counter", "counter": "till", "at_least": 6}]}
	var other: Dictionary = {"id": "o", "kind": "story", "title": "O", "steps": [{"id": "a", "text": "Do it.", "check": "counter", "counter": "weigh", "at_least": 6}]}
	var state: Dictionary = {"t": {"accepted": 1, "steps_done": [], "done": -1}, "o": {"accepted": 1, "steps_done": [], "done": -1}}
	QuestLog.build([other], state, {}, kept)
	if calls[0] != 0:
		return "No step tills, so the soil must not be counted."
	if not str(QuestLog.build([till], state, {}, kept).open[0].step).ends_with("No new soil left: planting counts."):
		return "With no soil left the step must say that planting counts."
	left[0] = 3
	if str(QuestLog.build([till], state, {}, kept).open[0].step).contains("No new soil"):
		return "With soil left the step must not say there is none."
	return ""


func test_the_phone_follows_a_quest_at_once_for_host_and_guest() -> String:
	return await Frame.new()._on_farm(func(_farm: Node) -> String:
		for who: String in [HOST, Frame.GUEST]:
			FarmCommands.guest = who != HOST
			GameState.local_player_id = who
			for turn: int in 4:
				# A guest's farm comes as new dictionaries, a host's is changed in place.
				GameState.quest_state = _entries(turn)
				GameState.player_quest_state[who] = _entries(turn + 1)
				var rows: Array = QuestLog.open_of(GameState, who)
				if rows.is_empty() or rows != QuestLog.of(GameState, who).open:
					return "%s: the open rows differ from the whole list's." % who
				var id: String = str(rows[-1].id)
				if QuestGuide.guided(GameState, who) != QuestGuide.guided(GameState, who, rows):
					return "%s: rows passed in must lead to the same quest." % who
				QuestPin.pin(id)
				if QuestGuide.guided(GameState, who, rows) != id or QuestGuide.guided(GameState, who) != id:
					return "%s: the pinned open quest must lead." % who
				for state: Dictionary in [GameState.quest_state, GameState.player_quest_state[who]]:
					if state.has(id):
						state[id]["done"] = 6
				if id in _ids(QuestLog.open_of(GameState, who)) or QuestGuide.guided(GameState, who) == id:
					return "%s: %s is done and must no longer be open or lead." % [who, id]
		return "")


# --- The rings -----------------------------------------------------------------

class Rings extends PickupGlint:
	var at: Vector3
	var up: Vector3

	func mark(spot: Vector3, _foot: Vector2, _selected: bool, _ring_only: bool = false, lean: Vector3 = Vector3.UP) -> void:
		at = spot
		up = lean


static func _rings() -> Rings:
	return Rings.new(4, func(signs: PickupGlint) -> void: signs.mark_ground(_spot(), Vector2.ZERO, false))


## "" when the ring lies as the ground is now, and not where it lay at `before`.
static func _lies(signs: Rings, what: String, before: Variant = null) -> String:
	signs.refresh()
	if signs.at != ForageView._ground(_spot()) or signs.up != ForageView.lean(_spot()):
		return "%s: the ring must lie on the ground as it is now." % what
	return "%s: the ground did not change, so nothing was checked." % what if before == [signs.at, signs.up] else ""


func test_a_ring_moves_with_the_ground() -> String:
	return await Frame.new()._on_farm(func(_farm: Node) -> String:
		var signs: Rings = _rings()
		_tree().root.add_child(signs)
		var levels: Dictionary[Vector2i, float] = Terrain.level_points
		var problem: String = _lies(signs, "At first")
		var kept: Array = signs._lies.get(_spot(), [])
		signs.refresh()
		if problem == "" and not is_same(signs._lies.get(_spot()), kept):
			problem = "The same ground must not be looked at again."
		if problem == "":
			var was: Array = [signs.at, signs.up]
			_dig(GameState.dug, 1)
			problem = _lies(signs, "Dug", was)
		if problem == "":
			var was: Array = [signs.at, signs.up]
			_dig(GameState.dug, 2)
			problem = _lies(signs, "Dug deeper", was)
		if problem == "":
			var was: Array = [signs.at, signs.up]
			Terrain.level_points = levels.duplicate()
			for x: int in 2:
				for z: int in 2:
					Terrain.level_points[Vector2i(_spot().floor()) + Vector2i(x, z)] = 7.0 + x
			problem = _lies(signs, "Leveled", was)
			Terrain.level_points = levels
		signs.free()
		return problem)


func test_a_guests_ring_moves_when_the_host_digs() -> String:
	return await Frame.new()._on_farm(func(_farm: Node) -> String:
		var signs: Rings = _rings()
		_tree().root.add_child(signs)
		var host: Node = GameStateScript.new()
		host.build_registry()
		var problem: String = host.farm_from_dict(GameState.farm_to_dict())
		FarmCommands.guest = true
		if problem == "":
			problem = FarmSync.join(FarmSync.capture(host))
		if problem == "":
			problem = _lies(signs, "Joined")
		var was: Array = [signs.at, signs.up]
		_dig(host.dug, 2)
		if problem == "":
			problem = FarmSync.update(FarmSync.capture(host))
		if problem == "":
			problem = _lies(signs, "The host dug", was)
		host.free()
		signs.free()
		return problem)


## A cell on the open land with its neighbors all free to dig.
static func _cell() -> Vector2i:
	for x: int in range(12, 40):
		var all: bool = true
		for side: int in 9:
			@warning_ignore("integer_division")
			all = all and Terrain.can_dig(Vector2i(x + side % 3 - 1, side / 3 - 1))
		if all:
			return Vector2i(x, 0)
	return Vector2i.ZERO


## A find in that cell, a little off its middle.
static func _spot() -> Vector2:
	return Vector2(_cell() * Terrain.CELL_M) + Vector2(Terrain.CELL_M, Terrain.CELL_M) * 0.5 + Vector2(0.3, 0.2)


## The cell `steps` deep, its neighbors one.
static func _dig(dug: Dictionary[Vector2i, int], steps: int) -> void:
	for x: int in range(-1, 2):
		for z: int in range(-1, 2):
			dug[_cell() + Vector2i(x, z)] = 1
	dug[_cell()] = steps


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree
