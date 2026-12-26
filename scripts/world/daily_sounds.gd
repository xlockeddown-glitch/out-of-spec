class_name DailySounds
extends Node
## The shared book names the actor. Only a wrong reading is private.
## Levels, pitch and spacing are [PLACEHOLDER] until heard in play.

const CLIPS: Dictionary[StringName, AudioStreamWAV] = {
	&"chip": preload("res://assets/sounds/daily_chip.wav"),
	&"chirp": preload("res://assets/sounds/daily_chirp.wav"),
	&"right": preload("res://assets/sounds/daily_right.wav"),
	&"wrong": preload("res://assets/sounds/daily_wrong.wav"),
}
const PITCH: Dictionary[String, float] = {"goat": 0.78, "hen": 1.0, "rabbit": 1.19}
const DB: float = -18.0
const GAP: float = 0.24

var _sounds: SceneSounds
var _farm: Node
var _place: String
var _ear: Callable
var _dial: String
var _day: int
var _today: Array[Dictionary] = []
var _met: Dictionary
var _read: Dictionary
var _counts: Dictionary = {}
var _waiting: Array[Array] = []
var _next: float


static func listen(sounds: SceneSounds, place: String, ear: Callable, farm: Node = GameState, commands: Node = FarmCommands) -> void:
	var animals: bool = place == ZonePresence.FARM or place in HandMining.NODES or Meetings.has_room(place)
	if not animals and not DailyDials.PLACES.has(place):
		return
	var watch := DailySounds.new()
	watch._sounds = sounds
	watch._farm = farm
	watch._place = place
	watch._ear = ear
	watch._dial = DailyDials.PLACES.get(place, "")
	sounds._table = sounds._table.duplicate()
	sounds.add_child(watch)
	if place in HandMining.NODES:
		watch._add(&"chip")
		farm.skill_xp_changed.connect(watch._mined)
	if animals:
		watch._add(&"chirp")
		farm.meetings_changed.connect(watch._greeted)
	else:
		# A guest in a dial-only room gets no meetings_changed at daybreak.
		GameClock.guest_time_shown.connect(watch._new_day)
	if watch._dial != "":
		watch._add(&"right")
		watch._add(&"wrong")
		farm.dials_changed.connect(watch._written)
		commands.answered.connect(watch._answered)
	farm.farm_loaded.connect(watch._reset)
	GameClock.day_started.connect(watch._reset.unbind(1))
	watch._reset()


func _add(sound: StringName) -> void:
	_sounds._table[sound] = [CLIPS[sound], DB, 0.0, false, 1.0]


func _reset() -> void:
	set_process(false)
	_waiting.clear()
	for sound: StringName in CLIPS:
		_sounds._wanted.erase(sound)
	_next = 0.0
	_day = GameClock.get_day_index()
	_today.clear()
	if _sounds._table.has(&"chirp"):
		_met = _farm.meetings_today().get("players", {}).duplicate(true)
	if _dial != "":
		_read = _farm.dial_days.duplicate(true)
	_counts.clear()
	if _place in HandMining.NODES:
		for who: String in _farm.action_counts:
			_count(who, false)


# A guest can see a new day and several pages of the book in one update.
func _new_day() -> bool:
	if _day == GameClock.get_day_index():
		return false
	_reset()
	return true


func _mined(who: String, skill: String) -> void:
	if skill == "hand_mining" and not _new_day():
		_count(who, true)


# A depleted cell gives no name. Each seam has its own counted XP source.
func _count(who: String, live: bool) -> void:
	var before: Dictionary = _counts.get_or_add(who, {})
	for row: Dictionary in HandMining.NODES[_place]:
		var now: int = _farm.action_count(row.source, who)
		if live and now > before.get(row.source, 0):
			_queue(&"chip", who, WalkArea.get_area(_place).cell_to_world(row.cell))
		before[row.source] = now


func _greeted() -> void:
	if _new_day():
		return
	var players: Dictionary = _farm.meetings_today().get("players", {})
	for who: String in players:
		for id: String in players[who]:
			if id not in _met.get(who, []):
				_greet(id, who)
	_met = players.duplicate(true)


func _greet(id: String, who: String) -> void:
	var spec: Dictionary = Meetings.ROOMS.get(id, Meetings.CAVES.get(id, {}))
	if spec.get("area", ZonePresence.FARM) != _place:
		return
	if _today.is_empty():
		if _place == ZonePresence.FARM:
			_today = Meetings.for_day(_farm.world_seed, _day)
		elif id in Meetings.ROOMS:
			_today = Meetings.rooms_for_day(_farm.world_seed, _day)
		else:
			_today = Meetings.cave_for_day(_farm.world_seed, _day)
	for m: Dictionary in _today:
		if m.id == id:
			if _place == ZonePresence.FARM:
				spec = Meetings.KINDS[m.kind]
				_queue(&"chirp", who, Vector3(m.at.x, 0, m.at.y), PITCH[spec.animal])
			else:
				_queue(&"chirp", who, m.at, PITCH[spec.animal])
			return


func _written() -> void:
	if _new_day():
		return
	for who: String in _farm.dial_days:
		if _farm.dial_days[who].get(_dial, -1) == _day and _read.get(who, {}).get(_dial, -1) != _day:
			_queue(&"right", who, DailyDials.SPOTS[_dial])
	_read = _farm.dial_days.duplicate(true)


func _answered(action: StringName, args: Array, reply: Variant) -> void:
	if action == &"read_dial" and args.size() == 3 and args[0] == _dial and args[1] == GameClock.get_day_index() \
			and reply is Dictionary and reply.get("line") == DailyDials.line("hint"):
		_queue(&"wrong", _farm.local_player_id, DailyDials.SPOTS[_dial])


func _queue(sound: StringName, who: String, at: Vector3, pitch: float = 1.0) -> void:
	var db: float = DB
	if who != _farm.local_player_id:
		var ear: Vector3 = _ear.call()
		if Vector2(ear.x - at.x, ear.z - at.z).length() > FarmSounds.DIG_NEAR_M:
			return
		db += linear_to_db(FarmSounds.OTHERS_SHARE)
	_waiting.append([sound, db, pitch])
	set_process(true)


# Wait out the opening hush even for a player who acts straight away.
func _process(_delta: float) -> void:
	if _sounds._hush_s > 0 or _sounds._clock_s < _next:
		return
	var shot: Array = _waiting.pop_front()
	var row: Array = _sounds._table[shot[0]]
	row[1] = shot[1]
	row[4] = shot[2]
	_sounds.ask(shot[0])
	_next = _sounds._clock_s + GAP
	set_process(not _waiting.is_empty())
