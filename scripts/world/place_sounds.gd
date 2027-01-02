class_name PlaceSounds
extends SceneSounds
## What the caves and the moons sound like: one quiet background for each place, and where
## there is no rover (its zones have FarmSounds), the few sounds a player needs.
##
## On the moons: the phone, a refusal, a find or a crate taken, the shuttle's call, and a
## thump through one's boots. There is no air outside, so there the background is the suit's
## own fan and breath, and indoors the station's pumps. In the crawlspaces: a boot now and
## then, a lever and a door. A place with something of its own to discover keeps its own
## sounds and gets the steps alone.
##
## Nothing here tells more than the screen does. A lever sounds the same whatever it does, a
## crate the same whatever is in it, and a wrong pick on the balance or the badge is silent.
## The WAVs come from tools/soundgen/build_place_sounds.py; nobody has judged them by ear yet.
## Every loudness, pitch and time here is a [PLACEHOLDER].

## Every loudness of this file, dB. The backgrounds are set below the dome's air
## (DomeSounds.AIR_DB) by what their files hold, and the shared sounds below the dome's own.
const DB: Dictionary[StringName, float] = {
	# The backgrounds, at the deepest.
	&"rumble": -26.0, &"timber": -25.0, &"ice": -24.0, &"wind": -26.0, &"draught": -30.0,
	&"snow": -28.0, &"drips": -24.0, &"suit": -26.0, &"hum": -27.0,
	# What happens.
	&"horn": -16.0, &"take": -17.0, &"shuttle": -21.0, &"thump": -12.0, &"land": -18.0,
	&"lever": -12.0, &"door": -12.0, &"drum": -10.0, &"clap": -17.0,
	# Heard in the dome and on the farm too.
	&"no": -15.0, &"phone": -22.0, &"spool": -17.0, &"stamp": -9.0,
}
const AIRS: Dictionary[StringName, AudioStream] = {
	&"rumble": preload("res://assets/sounds/place_rumble.wav"),
	&"timber": preload("res://assets/sounds/place_timber.wav"),
	&"ice": preload("res://assets/sounds/place_ice.wav"),
	&"wind": preload("res://assets/sounds/place_wind.wav"),
	&"draught": preload("res://assets/sounds/place_draught.wav"),
	&"snow": preload("res://assets/sounds/place_snow.wav"),
	&"drips": preload("res://assets/sounds/farm_drips.wav"),
	&"suit": preload("res://assets/sounds/place_suit.wav"),
	&"hum": preload("res://assets/sounds/place_hum.wav"),
}
## The rover zones' backgrounds. The Flooded Aquifer has its own (AquiferAmbience).
const ZONE_AIRS: Dictionary[String, StringName] = {
	ZoneDepth.ZONE: &"rumble",
	MineDepth.ZONE: &"timber",
	IceDepth.ZONE: &"ice",
	VallesDepth.ZONE: &"wind",
	OlympusDepth.ZONE: &"draught",
	PolarDepth.ZONE: &"snow",
}
## The crawlspaces' backgrounds: the zone's they lie under.
const AREA_AIRS: Dictionary[String, StringName] = {
	LavaCrawl.ID: &"rumble",
	MineCrawl.ID: &"timber",
	VentMaze.ID: &"timber",
	ColonyRuin.ID: &"timber",
	ColonyRuin.UPPER_ID: &"timber",
	IceCrawl.ID: &"ice",
	VallesCrawl.ID: &"wind",
	OlympusCrawl.ID: &"draught",
	PolarCrawl.ID: &"snow",
	AquiferCrawl.ID: &"drips",
	MaybeYard.ID: &"draught",  # Air through a patched roof.
	AiringCupboard.ID: &"draught",  # The hill breathes.
	WhiteWalk.ID: &"snow",
	RelayHut.ID: &"hum",
	"umbra_stone_e": &"wind", "umbra_stone_n": &"wind", "umbra_stone_s": &"wind", "umbra_flag": &"wind",
	DeepLockers.ID: &"draught",
	WinterGarden.ID: &"draught",
	LowerGallery.ID: &"drips",
	UmbraLedge.ID: &"suit",
	NumberNought.ID: &"timber",
	CircusTank.ID: &"timber",  # Ropes, poles and canvas.
	Hairbreadth.ID: &"drips",
	TowerTop.ID: &"draught",  # Open arches all round.
	Nearly.ID: &"drips",
	"elevator_lobby": &"hum", "elevator_car": &"hum", "elevator_f1": &"hum", "elevator_f2": &"hum",
	"elevator_f3": &"hum", "elevator_f4": &"hum", "elevator_f5": &"hum", "elevator_top": &"hum",
}
## What is left of a background at a zone's hub. It swells to all of it at DEEPEST.
const HUB_SHARE: float = 0.6
const DEEPEST: int = 6

## See SceneSounds._table.
const CRAWL: Dictionary[StringName, Array] = {
	&"lever": [preload("res://assets/sounds/place_lever.wav"), DB[&"lever"], 0.3, false],
	&"door": [preload("res://assets/sounds/place_door.wav"), DB[&"door"], 0.5, false],
	&"thump": [preload("res://assets/sounds/place_thump.wav"), DB[&"thump"], 0.2, false],
	# Gus's big drum in the circus tank (slice 1033), the same every time.
	&"drum": [preload("res://assets/sounds/place_thump.wav"), DB[&"drum"], 0.3, false, 1.5],
	# The guests in the circus tank (slice 1035).
	&"clap": [preload("res://assets/sounds/umbra_clap.wav"), DB[&"clap"], 0.1, true],
}
const MOONS: Dictionary[StringName, Array] = {
	&"take": [preload("res://assets/sounds/place_take.wav"), DB[&"take"], 0.3, false],
	&"shuttle": [preload("res://assets/sounds/place_shuttle.wav"), DB[&"shuttle"], 3.0, false],
	&"horn": [preload("res://assets/sounds/door_better.wav"), DB[&"horn"], 6.0, false],  # Bunting, who has seen you [PLACEHOLDER]
	&"thump": [preload("res://assets/sounds/place_thump.wav"), DB[&"thump"], 0.5, false],
	&"land": [preload("res://assets/sounds/place_thump.wav"), DB[&"land"], 0.5, true],
	&"no": [preload("res://assets/sounds/farm_no.wav"), DB[&"no"], 0.6, false],
	&"phone": [preload("res://assets/sounds/farm_phone.wav"), DB[&"phone"], 3.0, false],
	&"spool": [preload("res://assets/sounds/farm_spool.wav"), DB[&"spool"], 0.5, false],
	&"stamp": [preload("res://assets/sounds/farm_stamp.wav"), DB[&"stamp"], 0.5, false],
}
## What one pulls, turns or heaves on in a crawlspace: the start of its key (WalkAreaScene).
const LEVERS: Array[String] = ["lever", "breaker", "valve", "switch", "bulkhead", "mechanism"]
## The same among the older puzzle pieces, by kind. A note is read and a keypad is typed on.
const LEVER_PIECES: Array[String] = ["valve", "socket", "block"]
## The moons' own lines (Shuttle.text) for a press that came to nothing for a plain reason: too
## far, too poor, not open yet. A wrong pick on an instrument is not among them, and stays silent.
const REFUSALS: Array[String] = ["hub_too_far", "camp_far_text", "belt_claim_reach", "belt_gear_short",
	"belt_station_short", "moon_lift_short", "moon_deep_lift"]
## Names for the finds that have no id of their own.
const PRIZES: Array = ["prestige_cell", "prestige_spider"]
const CACHE: String = "cache"
const CAN: String = "can"
## How the decks start the line of a way down that stays shut.
const WAY_DOWN_SHUT: String = "WAY DOWN: "
## In the air this long before the ground is a landing, s. Shorter, it was a bump in the floor.
const FALL_S: float = 0.35

var _place: Node
## Seconds left of the place's newest line when last looked at, to tell a new one.
var _line_left_s: float = 0.0
## The finds taken on this moon today, here or on another deck, and what floats in the claims,
## when last looked at.
var _taken: Array = []
var _taken_day: int = 0
var _afloat: Array = []
var _open_doors: int = 0
var _away: bool = false
var _in_air_s: float = 0.0
var _boots := GroundSounds.new()
var _floor: StringName = &"metal"


## A place's background. It fades in, and goes with the scene.
class Air extends AudioStreamPlayer:
	var full: float = 0.0
	var _share: float = 0.0

	func _process(delta: float) -> void:
		_share = move_toward(_share, 1.0, FADE_PER_S * delta)
		volume_linear = full * _share
		if not playing:
			play()
		set_process(_share < 1.0)


static func _air(called: StringName, share: float) -> Air:
	var air := Air.new()
	air.name = "PlaceAir"
	air.stream = AIRS[called]
	air.full = db_to_linear(DB[called]) * share
	air.volume_linear = 0.0
	return air


## A rover zone's background, beside FarmSounds, which has the rest.
static func add_zone_air(parent: Node, zone: String, depth: int) -> void:
	if ZONE_AIRS.has(zone):
		parent.add_child(_air(ZONE_AIRS[zone], lerpf(HUB_SHARE, 1.0, clampf(float(depth) / DEEPEST, 0.0, 1.0))))


## For a place without a rover: a moon's hub, claim, cave or deck, or a crawlspace. Add it last
## in the place's _ready.
static func build(place: Node) -> PlaceSounds:
	var sounds := PlaceSounds.new()
	sounds.name = "PlaceSounds"
	sounds._place = place
	return sounds


## What pressing a crawlspace's control does, with its sound: the same whether it works or not.
static func with_lever(scene: WalkAreaScene, key: String, click: Clickable, act: Callable) -> Callable:
	var kind: String = key.get_slice(":", 0)
	if kind == "piece":
		kind = "lever" if str(scene.area.piece_in(key.get_slice(":", 1)).get("kind", "")) in LEVER_PIECES else ""
	if not kind in LEVERS:
		return act
	return func() -> void:
		var sounds := scene.get_node_or_null(^"PlaceSounds") as PlaceSounds
		if sounds != null and not scene._busy and scene._dist(click.position) <= WalkAreaScene.REACH_M:
			sounds.ask(&"lever")
		act.call()


## The background of a place without a rover, or "" where it has sounds of its own.
static func air_of(place: Node) -> StringName:
	if place is WalkAreaScene:
		return AREA_AIRS.get((place as WalkAreaScene).area.id, &"")
	# Ta-Dah has air of its own, more or less, and machines that make it.
	return &"suit" if place is PhobosHub and not place is HullabalooHub else &"hum"


func _crawlspace() -> bool:
	return _place is WalkAreaScene and (_place as WalkAreaScene).ledge == null


func _ready() -> void:
	var air: StringName = air_of(_place)
	match air:
		&"ice", &"snow": _floor = &"ice"
		&"drips": _floor = &"wet"
		&"rumble", &"wind", &"draught", &"timber": _floor = &"stone"
		&"suit": _floor = &"dust"
	if _place is WalkAreaScene and (_place as WalkAreaScene).area.id == SingingCave.ID:
		_floor = &"stone"
	if not _crawlspace():
		_table = MOONS
	elif air != &"":
		_table = CRAWL.duplicate()
	super()
	if air != &"":
		add_child(_air(air, 1.0))
	if _place is WalkAreaScene:
		var scene := _place as WalkAreaScene
		scene.quest_sounds = QuestSounds.listen(self, scene.area.id)
		DailySounds.listen(self, scene.area.id, func() -> Vector3: return scene.walker.global_position)
		if scene.area.id == BurrowEnd.ID:
			add_child(BurrowSounds.build(_place as WalkAreaScene))
		return
	for changed: Signal in [GameState.phobos_finds_changed, GameState.deimos_crates_changed, GameState.moon_finds_changed,
			GameState.belt_finds_changed, GameState.strays_changed, GameState.deimos_cache_changed,
			GameState.belt_spider_changed, GameState.prestige_changed, GameState.enclosures_changed]:
		changed.connect(_on_taken)
	GameState.floaters_changed.connect(_on_floaters_changed)
	var hub := _place as PhobosHub
	if hub is HullabalooHub:
		QuestSounds.listen(self, Shuttle.HULLABALOO, func() -> Vector3: return hub.walker.global_position)
	if hub != null and hub.shuttle != null:
		hub.shuttle.flight_done.connect(_on_flight_done)
		GameState.shuttle_trips_changed.connect(_on_trips_changed)


## A few short spits of static, only for the mender who got the reply.
func lamp_crackle() -> void:
	if not _table.has(&"crackle"):
		var noise := RandomNumberGenerator.new()
		noise.seed = 745
		var samples := PackedByteArray()
		samples.resize(6400)
		for start: int in [0, 550, 2100, 2590]:
			for i: int in 310:
				samples.encode_s16(2 * (start + i), int(noise.randf_range(-16000, 16000) * exp(-i / 64.0)))
		var clip := AudioStreamWAV.new()
		clip.format = AudioStreamWAV.FORMAT_16_BITS
		clip.mix_rate = 22050
		clip.data = samples
		_table = _table.duplicate()
		_table[&"crackle"] = [clip, -18.0, 0.2, false]
	ask(&"crackle")


## Only what this place has a sound for.
func ask(sound: StringName) -> void:
	if _table.has(sound):
		super(sound)


func _hush() -> void:
	super()
	_taken = _finds()[1]
	_taken_day = GameClock.get_day_index()
	_afloat = _floaters().keys()
	_open_doors = _doors_open()
	_away = _place is PhobosHub and (_place as PhobosHub)._has_trip()


func _process(delta: float) -> void:
	_listen_for_steps()
	if _crawlspace():
		var open: int = _doors_open()
		if open > _open_doors:
			ask(&"door")
		_open_doors = open
	else:
		_listen_for_refusals()
		_listen_for_landings(delta)
	super(delta)


func _on_phone_message(text: String) -> void:
	if text.begins_with(Shuttle.text("expedition_warn_text")):
		ask(&"shuttle")
	else:
		ask(&"no" if text.begins_with(DomeSounds.AIRLOCK_REFUSED) else &"phone")


# --- The moons ----------------------------------------------------------------------

## The places have no word for a refusal but the line they show, so that is what is read.
func _listen_for_refusals() -> void:
	var left: float = _place.get(&"_toast_left")
	if left > _line_left_s and is_refusal((_place.get(&"_hint") as Label).text):
		ask(&"no")
	_line_left_s = left


static func is_refusal(line: String) -> bool:
	if line.begins_with(WAY_DOWN_SHUT) or line in [PhobosDepth.TOO_FAR_TEXT, DeimosDepth.LOCKED_REFUSAL_TEXT] \
			or line.ends_with(GameState.DEIMOS_CACHE_LOCKED_LINE):
		return true
	for key: String in REFUSALS:
		var start: String = Shuttle.text(key).get_slice("%", 0)  # up to its first number
		if start != "" and line.begins_with(start):
			return true
	return false


## A jump that ends, on a moon: no air carries it, one's boots do.
func _listen_for_landings(delta: float) -> void:
	var walker := _place.get(&"walker") as PhobosWalker
	if walker == null:
		return
	if walker.is_on_floor():
		if _in_air_s >= FALL_S:
			ask(&"land")
		_in_air_s = 0.0
	elif walker.velocity.y != 0.0:  # in a belt claim one floats, and never lands
		_in_air_s += delta


func _on_flight_done() -> void:
	if not (_place as PhobosHub).shuttle.is_away():
		ask(&"thump")


## The trip is over, so the shuttle calls before it lifts off.
func _on_trips_changed() -> void:
	var away: bool = (_place as PhobosHub)._has_trip()
	if _away and not away:
		ask(&"shuttle")
	_away = away


## Something let go in this claim. The walker changes claims without a new scene, so what is
## new is told by its id and not by how many there are.
func _on_floaters_changed() -> void:
	var afloat: Dictionary = _floaters()
	for id: Variant in afloat:
		if _place is BeltClaim and not id in _afloat and int(afloat[id]) == BeltClaim.local_depth:
			ask(&"thump")
	_afloat = afloat.keys()


static func _floaters() -> Dictionary:
	var out: Dictionary = {}
	for entry: Dictionary in GameState.floaters_now():
		out[entry["id"]] = entry["depth"]
	return out


## A find or a crate of this place went, to this player or to a friend beside them.
func _on_taken() -> void:
	var day: int = GameClock.get_day_index()
	if day != _taken_day:
		_taken_day = day
		_taken = []  # a new day lays out new ones, with the old names
	var finds: Array[Array] = _finds()
	for id: Variant in finds[1]:
		if not id in _taken and id in finds[0]:
			ask(&"take")
	_taken = finds[1]


## The finds of this place, and those taken today on its moon.
func _finds() -> Array[Array]:
	if _place is PhobosDeep:
		return [(_place as PhobosDeep).find_ids, GameState.phobos_finds_taken_today()]
	if _place is PhobosDeep2:
		return [(_place as PhobosDeep2).find_ids, GameState.phobos_finds_taken_today()]
	if _place is DeimosDeep:
		return [(_place as DeimosDeep).crate_ids, GameState.deimos_crates_opened_today()]
	if _place is PhobosServiceTunnel:
		return [(_place as PhobosServiceTunnel).stray_indices, GameState.strays_caught_today()]
	if _place is BeltClaim:
		return [(_place as BeltClaim)._samples.keys(), GameState.belt_finds_taken_today()]
	if _place is MoonCave:
		var taken: Array = Array(GameState.moon_finds_taken_today(), TYPE_NIL, &"", null)
		if GameState.prestige_cell_owned:
			taken.append(PRIZES[0])
		if GameState.is_caught(String(GameState.PRESTIGE_MORPH)):
			taken.append(PRIZES[1])
		return [(_place as MoonCave)._finds.keys() + (PRIZES if MoonCave.local_depth == MoonDepth.MAX_DEPTH else []), taken]
	if _place is DeimosHub:
		return [[CACHE], [CACHE] if GameState.deimos_cache_opened_today() else []]
	if _place is BeltHub and not _place is MoonHub:
		return [[CAN], [CAN] if GameState.belt_spider_day == GameClock.get_day_index() else []]
	return [[], []]


# --- The crawlspaces ----------------------------------------------------------------

## The doors that stand open. One that opens is heard by everyone in the area, whoever did it.
func _doors_open() -> int:
	if not _place is WalkAreaScene:
		return 0
	return (_place as WalkAreaScene).door_bodies.values().filter(func(door: Node3D) -> bool: return not door.visible).size()


## Every other footfall of one's own, as the walk's own swing puts the foot down.
func _listen_for_steps() -> void:
	var walker := _place.get(&"walker") as PhobosWalker
	if walker == null:
		return
	var down: bool = walker.is_on_floor() or (_crawlspace() and walker.global_position.y == 0.0 and walker.velocity.y == 0.0)
	if _boots.landed(walker.model, down and not walker.climbing and not walker.asleep):
		_boot(_boots.take(_floor))
