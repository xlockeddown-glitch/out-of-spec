class_name FishPictures
extends RefCounted
## Keep only the pictures this player has seen. All mysteries share the same outline.

const OUTLINE: Texture2D = preload("res://assets/ui/fish/outline.svg")
static var _seen: Dictionary[String, Texture2D] = {}


static func picture(id: String) -> Texture2D:
	if _seen.has(id):
		return _seen[id]
	if id.is_empty() or Fishing.species(id).is_empty():
		return OUTLINE
	var path: String = PuckerFish.PICTURE_DIR % id if id in PuckerFish.IDS else "res://assets/ui/fish/%s.png" % id
	if not ResourceLoader.exists(path):
		return OUTLINE
	var art := load(path) as Texture2D
	if art == null:
		return OUTLINE
	_seen[id] = art
	return art


static func thumbnail(id: String, bounds: Vector2) -> TextureRect:
	var art := TextureRect.new()
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.texture = picture(id)
	art.custom_minimum_size = bounds
	art.size = bounds
	return art
