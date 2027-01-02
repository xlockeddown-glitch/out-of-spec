extends SceneSounds
## The sounds of every scene: planting, harvesting and selling, and a screen over the game
## opening or closing. An autoload, so it outlives the scenes. It only listens: FarmCommands
## answers for the player at this screen alone, so a friend, a robot or a machine is silent.
## A harvest and a sale sound the same whatever the grade or the price. Nothing is saved or sent.
## Every loudness and time here is [PLACEHOLDER].

const SOUNDS: Dictionary[StringName, Array] = {
	&"gem": [preload("res://assets/sounds/daily_right.wav"), -19.0, 0.2, false],
	&"plant": [preload("res://assets/sounds/everyday_plant.wav"), -11.0, 0.12, true],
	&"harvest": [preload("res://assets/sounds/everyday_harvest.wav"), -12.0, 0.12, true],
	&"sell": [preload("res://assets/sounds/everyday_sell.wav"), -10.0, 0.3, false],
	&"open": [preload("res://assets/sounds/everyday_panel_open.wav"), -18.0, 0.08, false],
	&"close": [preload("res://assets/sounds/everyday_panel_close.wav"), -17.0, 0.08, false],
	&"level": [preload("res://assets/sounds/level_up.wav"), -14.0, 1.4, false],
	&"level_grand": [preload("res://assets/sounds/level_grand.wav"), -13.0, 2.0, false],
	&"level_soft": [preload("res://assets/sounds/level_soft.wav"), -18.0, 1.4, false],
}
## A screen gone this many frames has closed. Sooner, and another has taken its place, or it
## only stepped out of the way (a picture being taken).
const CLOSE_FRAMES: int = 3

## The screens over the game at the last frame, by instance id.
var _screens: Dictionary[int, bool] = {}
## The ones gone since, while their close waits, and the frames it still waits.
var _gone: Dictionary[int, bool] = {}
var _close_in: int = 0
var _scene_id: int = 0


func _ready() -> void:
	_table = SOUNDS
	process_mode = Node.PROCESS_MODE_ALWAYS  # the pause menu stops the tree
	super._ready()


## Not the scene's phone, spool and stamp: each scene's own sounds play those.
func _listen() -> void:
	FarmCommands.answered.connect(_on_answered)


func _on_answered(action: StringName, arguments: Array, answer: Variant) -> void:
	match action:
		&"gem_case_put", &"gem_case_take":
			if answer == "":
				ask(&"gem")
		&"plant_crop", &"hydro_plant":
			if answer == "":
				ask(&"plant")
		&"harvest_crop":
			if answer.has("crop_id"):
				ask(&"harvest")
		&"hydro_harvest":
			if answer == "":
				ask(&"harvest")
		&"trade_sell", &"sell_slings", &"larder_export", &"put_in_basket":
			if answer == "":
				ask(&"sell")
		&"sell_fish", &"sell_to_buyer", &"sell_gem", &"fill_gem_order", &"barrel_sell", &"marmalade_sell", &"coffee_serve":
			if answer.get("ok", false):
				ask(&"sell")
		&"plant_deliver":  # water to the colony is paid for, water to the farm is not
			if answer.get("ok", false) and arguments.size() > 0 and arguments[0] == "colony":
				ask(&"sell")
		&"sell_harvest_to_lin":
			if answer > 0:
				ask(&"sell")


func _hush() -> void:
	super._hush()
	_gone.clear()
	_close_in = 0


func _process(delta: float) -> void:
	_watch_screens()
	super._process(delta)


## Whether a screen covers the game, as of the last look.
func screen_open() -> bool:
	return not _screens.is_empty()


## Every screen that covers the game is in QuestsUI.MODAL_GROUP, so they are all watched here.
func _watch_screens() -> void:
	var scene: Node = get_tree().current_scene
	var scene_id: int = scene.get_instance_id() if scene != null else 0
	var left: bool = scene_id != _scene_id
	if left:
		_scene_id = scene_id
		_hush()
	var now: Dictionary[int, bool] = {}
	var opened: bool = false
	for node: Node in get_tree().get_nodes_in_group(QuestsUI.MODAL_GROUP):
		if node is CanvasItem and (node as CanvasItem).is_visible_in_tree():
			var id: int = node.get_instance_id()
			now[id] = true
			# One that is only back before its close was heard is not news.
			if not _screens.has(id) and not _gone.has(id):
				opened = true
	var gone: Array = [] if _screens.is_empty() else _screens.keys().filter(func(id: int) -> bool: return not now.has(id))
	_screens = now
	if left or SceneSwitcher.is_busy():  # screens that go with their scene close in silence
		_gone.clear()
		return
	for id: int in now:
		_gone.erase(id)
	if opened:  # one screen for another is one sound
		_gone.clear()
		ask(&"open")
		return
	if not gone.is_empty():
		for id: int in gone:
			_gone[id] = true
		_close_in = CLOSE_FRAMES
	elif not _gone.is_empty():
		_close_in -= 1
		if _close_in <= 0:
			_gone.clear()
			ask(&"close")
