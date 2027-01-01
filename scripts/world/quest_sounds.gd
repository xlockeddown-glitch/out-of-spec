class_name QuestSounds
extends Node
## Each room listens to its own part of the shared book. Never play the page we opened on.
## Levels are [PLACEHOLDER] until heard in game. See tools/soundgen/build_quest_sounds.py.

const SOUNDS: Dictionary[StringName, Array] = {
	&"giggle": [preload("res://assets/sounds/quest_giggle.wav"), -19.0, 0.0, false],
	&"slide": [preload("res://assets/sounds/quest_slide.wav"), -18.0, 0.0, false],
	&"crowbar": [preload("res://assets/sounds/quest_crowbar.wav"), -13.0, 0.0, false],
	&"breath": [preload("res://assets/sounds/quest_breath.wav"), -16.0, 0.0, false],
	&"crank": [preload("res://assets/sounds/quest_crank.wav"), -15.0, 0.0, false],
	&"snow_off": [preload("res://assets/sounds/quest_snow_off.wav"), -15.0, 0.0, false],
	&"thunder": [preload("res://assets/sounds/quest_thunder.wav"), -16.0, 0.0, false],
	&"bleat": [preload("res://assets/sounds/quest_bleat.wav"), -19.0, 0.0, false],
	&"cups": [preload("res://assets/sounds/quest_cups.wav"), -17.0, 0.0, false],
	&"peas": [preload("res://assets/sounds/quest_peas.wav"), -20.0, 0.0, false],
	&"drum": [preload("res://assets/sounds/quest_drum.wav"), -20.0, 0.0, false],
	&"pour": [preload("res://assets/sounds/quest_pour.wav"), -17.0, 0.0, false],
}
const HERE: Dictionary[String, Array] = {
	LowerGallery.ID: [&"giggle", &"slide", &"pour"],
	ZonePresence.FARM: [&"crowbar", &"peas"],
	AiringCupboard.ID: [&"breath"],
	WinterGarden.ID: [&"crank", &"snow_off"],
	MaybeYard.ID: [&"thunder", &"pour"],
	Shuttle.HULLABALOO: [&"bleat", &"cups"],
	NumberNought.ID: [&"drum", &"pour"],
	CircusTank.ID: [&"drum"],
}

var _sounds: SceneSounds
var _farm: Node
var _place: String
var _ear: Callable
var _before: Dictionary
var _departing: Array[String] = []
var _waiting: Array[StringName] = []
var _delay: float = 0.0


static func listen(sounds: SceneSounds, place: String, ear: Callable = Callable(), farm: Node = GameState) -> QuestSounds:
	if not HERE.has(place):
		return null
	var watch := QuestSounds.new()
	watch._sounds = sounds
	watch._place = place
	watch._ear = ear
	watch._farm = farm
	sounds._table = sounds._table.duplicate()
	for sound: StringName in HERE[place]:
		sounds._table[sound] = SOUNDS[sound]
	sounds.add_child(watch)
	farm.farm_loaded.connect(watch._reset)
	farm.side_changed.connect(watch._changed)
	watch._reset()
	return watch


func _reset() -> void:
	set_process(false)
	_waiting.clear()
	_departing.clear()
	_before = _farm.side_state.duplicate(true)


func _near(at: Vector2, reach: float) -> bool:
	var ear: Vector3 = _ear.call()
	return Vector2(ear.x, ear.z).distance_to(at) <= reach


func _in_town(at: Vector2) -> bool:
	var spot: Vector3 = HullabalooTown.spot(at)
	return _near(Vector2(spot.x, spot.z), HullabalooHub.VIEW_M)


## A single guest update can bring several marks on the stick, or both turns of the cups.
## Space those out. SceneSounds joins identical requests made on the same frame.
func _repeat(sound: StringName, count: int = 1) -> void:
	if _sounds._hush_s > 0.0:
		return
	for i: int in count:
		if _waiting.is_empty() and not _sounds._wanted.has(sound):
			_sounds.ask(sound)
		else:
			if _waiting.is_empty():
				_delay = 0.16
				set_process(true)
			_waiting.append(sound)


func _process(delta: float) -> void:
	_delay -= delta
	if _delay <= 0.0 and not _waiting.is_empty():
		_sounds.ask(_waiting.pop_front())
		_delay = 0.16
		set_process(not _waiting.is_empty())


func _changed() -> void:
	var book: Dictionary = _farm.side_state
	match _place:
		ZonePresence.FARM:
			if _before[HillQuests.ID].stage == "asked" and book[HillQuests.ID].stage == "open" and _near(CupboardCrack.MOUTH, FarmSounds.DIG_NEAR_M):
				_sounds.ask(&"crowbar")
			if _before[PeasQuest.ID].stage == "heard" and book[PeasQuest.ID].stage == "soaking" and _near(PeasQuest.CLOTH, FarmSounds.DIG_NEAR_M):
				_sounds.ask(&"peas")
		AiringCupboard.ID:
			if _before[HillQuests.ID].stage == "open" and book[HillQuests.ID].stage == "found":
				_sounds.ask(&"breath")
		WinterGarden.ID:
			if _before[WatchesQuest.ID].stage == "timed" and book[WatchesQuest.ID].stage == "clear":
				_sounds.ask(&"crank")
				_sounds.ask(&"snow_off")
		MaybeYard.ID:
			if _before[YardQuests.ID].stage == "asked" and book[YardQuests.ID].stage == "loose":
				_sounds.ask(&"thunder")
			if _before[SoupQuest.ID].stage != book[SoupQuest.ID].stage and book[SoupQuest.ID].stage in ["refused", "served"]:
				_repeat(&"pour")
		LowerGallery.ID:
			# Any new look behind a curtain. The first post resets the guess to zero.
			var old: Dictionary = _before[GalleryQuests.ID]
			var now: Dictionary = book[GalleryQuests.ID]
			if old.stage in ["halved", "bolted"] and now.value > 0 and old.value != now.value:
				_sounds.ask(&"giggle")
			for bit: int in range(1, 4):
				if book[TuneQuest.ID].found & ~_before[TuneQuest.ID].found & (1 << bit):
					_repeat(&"pour")
		NumberNought.ID:
			var marks: int = DipstickQuest.marks(book[DipstickQuest.ID])
			_repeat(&"pour", marks - DipstickQuest.marks(_before[DipstickQuest.ID]))
		Shuttle.HULLABALOO:
			var goat: Dictionary = _before[GoatPrint.ID]
			var station: int = GoatPrint.STAGES.find(goat.stage)
			var roll: float = book[GoatPrint.ID].value
			if station in [0, 1, 2] and roll != goat.value and _in_town(GoatPrint.START[station]):
				if roll in [GoatPrint.answer(goat, 0), GoatPrint.answer(goat, 1)]:
					_sounds.ask(&"bleat")
			var cups: String = book[FizzSurvey.ID].stage
			var was: String = _before[FizzSurvey.ID].stage
			if cups in ["shuffled", "tasted"] and cups != was and _in_town(FizzSurvey.TABLE):
				_repeat(&"cups", 2 if was == "seen" and cups == "tasted" else 1)
	_before = book.duplicate(true)


## The one-way exits have no book entry. Remember the last shared pose, before smoothing.
func walkers(poses: Dictionary, area: WalkArea) -> void:
	var slide: bool = area.id == LowerGallery.ID
	var at: Vector3 = area.cell_to_world(LowerGallery.OUT if slide else NumberNought.HOIST)
	for who: String in _departing:
		if not poses.has(who) and who in _farm.players_present() and not _farm._walkers().is_in_area(who):
			depart(LowerGallery.SLIDE if slide else NumberNought.ROPE)
	_departing.clear()
	for who: String in poses:
		if who != _farm.local_player_id and CoopWalkers.spot(poses[who]).distance_to(at) <= WalkArea.REACH_M + CoopWalkers.AREA_SLACK_M:
			_departing.append(who)


func depart(door: String) -> void:
	if door == LowerGallery.SLIDE:
		_repeat(&"slide")
	elif door == NumberNought.ROPE:
		_repeat(&"drum")
