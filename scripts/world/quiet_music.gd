extends AudioStreamPlayer
## One local player survives doors. Unknown places keep their own sounds.
const DB: float = -22.0
const FADE_S: float = 5.0
const ARRIVAL_S: float = 30.0
const CAVES: Array[String] = [LavaCrawl.ID, MineCrawl.ID, VentMaze.ID, IceCrawl.ID,
	VallesCrawl.ID, OlympusCrawl.ID, PolarCrawl.ID, AquiferCrawl.ID]
const INDOORS: Array[String] = [RelayHut.ID, ColonyRuin.ID, ColonyRuin.UPPER_ID]
const DECKS: Array[String] = [PhobosDeep.SCENE_PATH, PhobosDeep2.SCENE_PATH,
	PhobosServiceTunnel.SCENE_PATH, DeimosDeep.SCENE_PATH]

var left: float = 0.0
var wait: float = 0.0
var _elapsed: float = 0.0
var _track: String = ""
var _place: String = ""
var _scene: int = 0
var _lake: PuckerSounds
var _door: DoorHiss


func _ready() -> void:
	GameState.farm_loaded.connect(reset)
	CoopSession.lost.connect(reset)
	GameSettings.bus().connect(&"music_changed", _volume)
	process_priority = 10  # After the lake, the leak and EverydaySounds' screen check.


func reset() -> void:
	stop()
	stream = null
	left = 0.0
	wait = 0.0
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
	var listening: bool = is_instance_valid(_lake) and _lake._sounding
	listening = listening or (is_instance_valid(_door) and _door._audio.playing and _door._audio.volume_linear > 0.0)
	var area: String = (scene as WalkAreaScene).area.id if scene is WalkAreaScene else ""
	advance(delta, path, area, GameClock.get_hour(), listening or StormLook.storm_today())


func advance(delta: float, path: String, area: String, hour: float, listening: bool) -> void:
	if TwoScreens.second:
		if AudioServer.get_bus_index(TwoScreens.SILENT_BUS) >= 0:
			bus = TwoScreens.SILENT_BUS
		if playing or stream != null:
			reset()
		return
	var wanted: String = tune(path, area, hour)
	if wanted == "":
		if _place != "":
			reset()
		return
	var here: String = area if area != "" else path
	if wanted != _track or here != _place:
		if wanted != _track:
			stop()
			left = 0.0
		if not playing:
			wait = maxf(wait, ARRIVAL_S)
		_track = wanted
		_place = here
	if listening or not EverydaySounds._screens.is_empty():
		if playing:
			stop()
			left = 0.0
			wait = rest(here, GameClock.get_day_index())
		wait = maxf(ARRIVAL_S, wait - delta)
		return
	if not playing:
		wait = maxf(0.0, wait - delta)
		if wait > 0.0 or GameSettings.music_volume() <= 0.0:
			return
		bus = &"Master"
		stream = load("res://assets/sounds/radio_%s.wav" % wanted) as AudioStream
		left = stream.get_length() * (1 + ZoneDepth.draw(ZoneDepth.stream(GameState.world_seed, here, 0, GameClock.get_day_index()), 768, 2))
		_elapsed = 0.0
		_volume()
		play()
		return
	left = maxf(0.0, left - delta)
	_elapsed += delta
	_volume()
	if left <= 0.0:
		stop()
		wait = rest(here, GameClock.get_day_index())


func _volume() -> void:
	var gain: float = GameSettings.music_volume()
	volume_linear = db_to_linear(DB) * gain * clampf(minf(_elapsed, left) / FADE_S, 0.0, 1.0)
	if gain <= 0.0:
		stop()
		left = 0.0
