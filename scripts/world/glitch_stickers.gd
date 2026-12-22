class_name GlitchStickers
extends Node
## Puts a CalSticker over each instrument Glitches names, on the models under `root`. One that the
## Curlyhair has taken is gone from its instrument (Terrarium shows it).

const CHECK_S: float = 0.5

var root: Node

var _shown: Dictionary[String, CalSticker] = {}
var _wait: float = 0.0


static func attach(to: Node, models: Node) -> GlitchStickers:
	var made := GlitchStickers.new()
	made.name = "GlitchStickers"
	made.root = models
	to.add_child(made)
	return made


func _process(delta: float) -> void:
	_wait -= delta
	if _wait <= 0.0:
		_wait = CHECK_S
		refresh(GameState, GameClock.get_day_index())


func refresh(farm: Node, day: int) -> void:
	var now: Dictionary = Glitches.of(farm, day)
	var due: Array[String] = now["stickers"].filter(func(id: String) -> bool: return not id in now["hoard"])
	for id: String in _shown.keys():
		# A swapped-out model takes its sticker with it: forget it and stick a new one.
		if not is_instance_valid(_shown[id]):
			_shown.erase(id)
		elif not id in due:
			_shown[id].queue_free()
			_shown.erase(id)
	for id: String in due:
		if _shown.has(id):
			continue
		var place: Variant = DataManager.get_value(Glitches.TABLE, "stickers/places/" + id, null)
		if not place is Dictionary:
			continue
		var model := root.find_child(str(place["node"]), true, false) as Node3D
		if model == null:
			continue
		var sticker := CalSticker.new()
		var at: Array = place["offset"]
		sticker.setup(id, farm.instrument_name(id), float(hash("%d:%d:%s" % [farm.world_seed, day, id]) % 360))
		sticker.offset = Vector3(at[0], at[1], at[2])
		model.add_child(sticker)
		_shown[id] = sticker


func shown_ids() -> Array:
	return _shown.keys()
