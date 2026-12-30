extends AudioStreamPlayer
## One local player survives doors. Unknown places keep their own sounds.
const DB: float = -22.0
const FADE_S: float = 5.0
const ARRIVAL_S: float = 30.0
## How fast the music leaves when something else needs the quiet.
const CUT_S: float = 0.5
## The next track starts loading this long before it is due.
const AHEAD_S: float = 3.0
const CAVES: Array[String] = [LavaCrawl.ID, MineCrawl.ID, VentMaze.ID, IceCrawl.ID,
	VallesCrawl.ID, OlympusCrawl.ID, PolarCrawl.ID, AquiferCrawl.ID]
const INDOORS: Array[String] = [RelayHut.ID, ColonyRuin.ID, ColonyRuin.UPPER_ID]
const DECKS: Array[String] = [PhobosDeep.SCENE_PATH, PhobosDeep2.SCENE_PATH,
	PhobosServiceTunnel.SCENE_PATH, DeimosDeep.SCENE_PATH]

var left: float = 0.0
var wait: float = 0.0
var _elapsed: float = 0.0
## 0 to 1. Falls while the music gives way.
var _share: float = 1.0
## Files that a thread loads or has loaded, not yet collected.
var _asked: Array[String] = []
var _track: String = ""
var _place: String = ""
var _scene: int = 0
var _lake: PuckerSounds
var _door: DoorHiss


func _ready() -> void:
	GameState.farm_loaded.connect(reset)
	CoopSession.lost.connect(reset)
	GameSettings.bus().connect(&"music_changed", _volume)
	process_mode = PROCESS_MODE_ALWAYS  # A solo pause fades the music; it must not freeze it.
	process_priority = 10  # After the lake, the leak and EverydaySounds' screen check.


func reset() -> void:
	stop()
	stream = null
	left = 0.0
	wait = 0.0
	_share = 1.0
	_track = ""
	_place = ""


func tune(path: String, area: String, hour: float) -> String:
	if path == SceneSwitcher.FARM_SCENE:
		return "night" if hour < 5.0 or hour >= 18.0 else "day"
	if path == WalkAreaScene.SCENE_PATH:
		if area in CAVES:
			return "cave"
		if area == UmbraLedge.ID:
			return "moon"
		return "inside" if area in INDOORS else ""
	if SceneSwitcher.is_zone_scene(path):
		return "cave"
	if path == SceneSwitcher.DOME_SCENE or path in DECKS:
		return "inside"
	if path == SceneSwitcher.HULLABALOO_SCENE:
		return ""
	if path in SceneSwitcher.HUB_SCENES or path == MoonCave.SCENE_PATH or path == BeltClaim.SCENE_PATH:
		return "moon"
	return ""


func rest(place: String, day: int) -> float:
	# [PLACEHOLDER] Three to six minutes. Never draw from the game's random stream.
	return 180.0 + ZoneDepth.draw(ZoneDepth.stream(GameState.world_seed, place, 0, day), 767, 181)


func _process(delta: float) -> void:
	_drop_stale()
	var scene: Node = get_tree().current_scene
	if scene == null:
		if not SceneSwitcher.is_busy() and _place != "":
			reset()
		return
	var path: String = scene.scene_file_path
	if _scene != scene.get_instance_id():
		_scene = scene.get_instance_id()
		_lake = scene.find_child("PuckerSounds", true, false) as PuckerSounds if path == SceneSwitcher.FARM_SCENE else null
		_door = scene.find_child("DoorHiss", true, false) as DoorHiss if path == SceneSwitcher.FARM_SCENE else null
	var listening: bool = is_instance_valid(_lake) and _lake.is_sounding()
	listening = listening or (is_instance_valid(_door) and _door.is_heard())
	var room := scene as WalkAreaScene
	var area: String = room.area.id if room != null and room.area != null else ""
	# Read from the scene each frame, so leaving or freeing it gives the music back.
	var dark: bool = room != null and room.ledge != null and room.ledge.ring.light.get("dark", false)
	advance(delta, path, area, GameClock.get_hour(), listening or StormLook.storm_today(), dark)


## `dark` fades a playing track without ending it, and starts none.
func advance(delta: float, path: String, area: String, hour: float, listening: bool, dark: bool = false) -> void:
	if TwoScreens.second:
		if AudioServer.get_bus_index(TwoScreens.SILENT_BUS) >= 0:
			bus = TwoScreens.SILENT_BUS
		if playing or stream != null:
			reset()
		return
	var wanted: String = tune(path, area, hour)
	var here: String = area if area != "" else path
	var yields: bool = listening or EverydaySounds.screen_open()
	if playing:
		var leaving: bool = wanted != _track
		_share = move_toward(_share, 0.0 if leaving or yields or dark else 1.0, delta / CUT_S)
		left = maxf(0.0, left - delta)
		_elapsed += delta
		_volume()
		if not leaving:
			_place = here
		if (_share > 0.0 or (dark and not leaving and not yields)) and left > 0.0:
			return
		stop()
		left = 0.0
		if not leaving:
			# A track that ran out in the dark had nobody listening: the next one comes with the light.
			wait = AHEAD_S if dark and not yields else rest(here, GameClock.get_day_index())
			return
		wait = 0.0
		_track = ""
	if wanted == "":
		if _place != "":
			reset()
		return
	if wanted != _track or here != _place:
		wait = maxf(wait, ARRIVAL_S)
		_track = wanted
		_place = here
	if GameSettings.music_volume() <= 0.0:
		wait = maxf(ARRIVAL_S, wait - delta)
		return
	if yields or dark:
		# A long rest runs down to the arrival wait and is held there; a shorter wait is held as it is.
		wait = maxf(minf(wait, ARRIVAL_S), wait - delta)
		return
	wait = maxf(0.0, wait - delta)
	var file: String = _file(wanted)
	if wait <= AHEAD_S and file not in _asked and ResourceLoader.load_threaded_request(file) == OK:
		_asked.append(file)
	if wait <= 0.0:
		_begin(file, here)


func _begin(file: String, here: String) -> void:
	var tape: AudioStream = (ResourceLoader.load_threaded_get(file) if file in _asked else load(file)) as AudioStream
	_asked.erase(file)
	if tape == null:
		push_warning("QuietMusic: could not load %s" % file)
		wait = rest(here, GameClock.get_day_index())
		return
	bus = &"Master"
	stream = tape
	left = stream.get_length() * (1 + ZoneDepth.draw(ZoneDepth.stream(GameState.world_seed, here, 0, GameClock.get_day_index()), 768, 2))
	_elapsed = 0.0
	_share = 1.0
	_volume()
	play()


func _file(track: String) -> String:
	return "res://assets/sounds/radio_%s.wav" % track


## Lets go of a track that was loaded ahead and is not wanted any more.
func _drop_stale() -> void:
	for file: String in _asked.duplicate():
		if file != _file(_track) and ResourceLoader.load_threaded_get_status(file) != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			ResourceLoader.load_threaded_get(file)
			_asked.erase(file)


func _volume() -> void:
	if TwoScreens.second:
		return
	var gain: float = GameSettings.music_volume()
	volume_linear = db_to_linear(DB) * gain * _share * clampf(minf(_elapsed, left) / FADE_S, 0.0, 1.0)
	if gain <= 0.0 and playing:
		stop()
		left = 0.0
		wait = ARRIVAL_S
