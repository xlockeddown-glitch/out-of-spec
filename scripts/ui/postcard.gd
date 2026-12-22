class_name Postcard
extends RefCounted
## A postcard from Mars (PhotoMode): the card drawn round a picture, and the folder it is
## kept in on this player's own machine. Nothing here is saved with the farm or sent, and
## the card never holds a player's name, a path or anything else about the machine.
## Every number and player-facing word here is a [PLACEHOLDER].

const FOLDER: String = "user://postcards"
const PREFIX: String = "postcard_"
## The picture on a 16:9 screen, and the card round it, px. On another shape the picture is as wide
## and in that shape (picture_px).
const PICTURE_PX := Vector2i(1536, 864)
const MARGIN_PX: int = 56
const FOOT_PX: int = 268
const CARD_PX := Vector2i(PICTURE_PX.x + 2 * MARGIN_PX, PICTURE_PX.y + MARGIN_PX + FOOT_PX)
## The most a file in the folder may be, and the most pixels its picture may have [PLACEHOLDER]: a postcard is
## a few MB and about two million pixels, so these leave room and no more.
const MAX_FILE_BYTES: int = 32 * 1024 * 1024
const MAX_PIXELS: int = 16 * 1024 * 1024
const STAMP_PX := Vector2(132, 156)

const FARM_NAME: String = "The farm, Mars"
const DOME_NAME: String = "The dome, Mars"
const SOMEWHERE: String = "Mars"
const LINES: Array[String] = [
	"Measured by eye. U: unknown.",
	"Traceable to one very nice afternoon.",
	"Shown as found. We would not adjust a thing.",
	"Wish you were here. We are short of hands.",
	"Repeatability: we only looked once.",
	"The colors are nominal.",
	"Next calibration due: whenever we look again.",
	"No instruments were harmed. One was warned.",
]

const NO_PICTURE: String = "There is no picture to keep."
const NO_FOLDER: String = "The postcards folder could not be made, so the picture was not kept."
const NO_SAVE: String = "The postcard could not be saved. The disk may be full, or the folder locked."


## Where a scene is, as the card says it.
static func place_text(scene_path: String) -> String:
	var at: Array = ZonePresence.for_scene(scene_path)
	if at.is_empty():
		return SOMEWHERE
	if at[0] == ZonePresence.FARM:
		return FARM_NAME
	if at[0] == ZonePresence.DOME:
		return DOME_NAME
	var title: String = str(ZoneData.zone(StringName(at[0])).get("name", SOMEWHERE))
	return title if int(at[1]) == 0 else "%s, depth %s" % [title, SP811.integer(int(at[1]))]


## "Day 3, 14:20", from the farm's own clock.
static func when_text() -> String:
	return GameClock.format_now().replace("DAY ", "Day ").replace("  ", ", ")


## The line for the next card: they take turns.
static func line_for(count: int) -> String:
	return LINES[posmod(count, LINES.size())]


## A picture in the shape of a view of `view` units: what the player framed, all of it.
static func picture_px(view: Vector2) -> Vector2i:
	if view.x <= 0.0 or view.y <= 0.0:
		return PICTURE_PX
	var shape: float = clampf(view.x / view.y, GameSettings.NARROWEST, GameSettings.WIDEST)
	return Vector2i(PICTURE_PX.x, roundi(PICTURE_PX.x / shape))


## The card round a picture of `picture` px.
static func card_px(picture: Vector2i) -> Vector2i:
	return picture + CARD_PX - PICTURE_PX


## The whole card at card_px(), ready to be drawn.
static func card(picture: Texture2D, place: String, when: String, line: String) -> Control:
	var root := Panel.new()
	root.name = "Postcard"
	var shown: Vector2i = Vector2i(picture.get_size()) if picture != null else PICTURE_PX
	var whole: Vector2i = card_px(shown)
	root.size = whole
	root.add_theme_stylebox_override(&"panel", ScopeTheme.box(ScopeTheme.ENAMEL_TOP, ScopeTheme.ENAMEL_LIP, 6, 0, 0))
	var edge := Panel.new()
	edge.position = Vector2.ONE * (MARGIN_PX - 6)
	edge.size = Vector2(shown) + Vector2.ONE * 12.0
	edge.add_theme_stylebox_override(&"panel", ScopeTheme.box(ScopeTheme.TERRA, ScopeTheme.TERRA_DARK, 6, 0, 0))
	root.add_child(edge)
	var view := TextureRect.new()
	view.name = "Picture"
	view.texture = picture
	view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	view.position = Vector2.ONE * MARGIN_PX
	view.size = shown
	root.add_child(view)
	var words := VBoxContainer.new()
	words.position = Vector2(MARGIN_PX, MARGIN_PX + shown.y + 18)
	words.size = Vector2(shown.x - STAMP_PX.x - 32.0, FOOT_PX - 40)
	# The game's font asks for more height than its letters use.
	words.add_theme_constant_override(&"separation", -12)
	root.add_child(words)
	words.add_child(_text("Place", place, ScopeTheme.TERRA_DARK, 75))
	words.add_child(_text("When", when, ScopeTheme.CARD_INK_MUTED, 50))
	words.add_child(_text("Line", line, ScopeTheme.CARD_INK, 50))
	root.add_child(_stamp(Vector2(whole.x - MARGIN_PX - STAMP_PX.x, MARGIN_PX + shown.y + 40)))
	return root


static func _text(title: String, text: String, color: Color, font_size: int) -> Label:
	var label: Label = ScopeTheme.label(text, color, font_size)
	label.name = title
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.clip_text = true
	label.add_theme_font_override(&"font", ScopeTheme.display_font())
	label.add_theme_constant_override(&"line_spacing", 0)
	return label


## Mars and its two moons on a stamp, from plain rounded boxes.
static func _stamp(at: Vector2) -> Control:
	var stamp := Panel.new()
	stamp.name = "Stamp"
	stamp.position = at
	stamp.size = STAMP_PX
	stamp.add_theme_stylebox_override(&"panel", ScopeTheme.box(ScopeTheme.SHADOW, ScopeTheme.INK, 8, 4, 0))
	for disc: Array in [[Vector2(66, 66), 34.0, ScopeTheme.TERRA], [Vector2(30, 34), 6.0, ScopeTheme.ENAMEL_INSET], [Vector2(106, 98), 4.0, ScopeTheme.ENAMEL_INSET]]:
		var round_box := Panel.new()
		var radius: float = disc[1]
		round_box.position = (disc[0] as Vector2) - Vector2.ONE * radius
		round_box.size = Vector2.ONE * radius * 2.0
		round_box.add_theme_stylebox_override(&"panel", ScopeTheme.box(disc[2], disc[2], 0, int(radius), 0))
		stamp.add_child(round_box)
	var word: Label = _text("Word", "MARS", ScopeTheme.INK, 25)
	word.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	word.position = Vector2(0, 116)
	word.size = Vector2(STAMP_PX.x, 25)
	stamp.add_child(word)
	return stamp


## Keeps `image` as a PNG in `folder`, never over another one: { "path", "problem" },
## one of them "". `date` is the machine's own date and time, for the file's name only.
static func save(image: Image, folder: String = FOLDER, date: Dictionary = Time.get_datetime_dict_from_system()) -> Dictionary:
	if image == null or image.is_empty():
		return { "path": "", "problem": NO_PICTURE }
	if not DirAccess.dir_exists_absolute(folder) and DirAccess.make_dir_recursive_absolute(folder) != OK:
		return { "path": "", "problem": NO_FOLDER }
	var stem: String = folder.path_join("%s%04d%02d%02d_%02d%02d%02d" % [PREFIX,
		date["year"], date["month"], date["day"], date["hour"], date["minute"], date["second"]])
	var path: String = stem + ".png"
	var again: int = 2
	while FileAccess.file_exists(path):
		path = "%s_%d.png" % [stem, again]
		again += 1
	var bytes: PackedByteArray = image.save_png_to_buffer()
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return { "path": "", "problem": NO_SAVE }
	file.store_buffer(bytes)
	file.flush()
	var whole: bool = file.get_error() == OK and not bytes.is_empty() and file.get_length() == bytes.size()
	file.close()
	if not whole:
		DirAccess.remove_absolute(path)  # half a postcard is no postcard
		return { "path": "", "problem": NO_SAVE }
	return { "path": path, "problem": "" }


## Every postcard in `folder`, newest first.
static func all(folder: String = FOLDER) -> PackedStringArray:
	var found: PackedStringArray = []
	if DirAccess.dir_exists_absolute(folder):
		for file: String in DirAccess.get_files_at(folder):
			if file.begins_with(PREFIX) and file.get_extension() == "png":
				found.append(folder.path_join(file))
	# By name without the ending, so the second of two in one second comes after the first.
	var names: Array = Array(found)
	names.sort_custom(func(a: String, b: String) -> bool: return a.get_basename().naturalnocasecmp_to(b.get_basename()) > 0)
	return PackedStringArray(names)


## A kept postcard, or null if the file is not a picture any more, or is far bigger than a postcard
## ever is (a file put in the folder by hand): its size and its width and height are looked at first.
static func read(path: String) -> Image:
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return null
	var length: int = file.get_length()
	file.close()
	if length > MAX_FILE_BYTES:
		return null
	var bytes: PackedByteArray = FileAccess.get_file_as_bytes(path)
	# Looked at first: the engine logs an error for a file that is no PNG.
	if bytes.size() < 24 or bytes.slice(0, 8) != PackedByteArray([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]):
		return null
	# The header's width and height, big-endian at 16 and 20, before anything is unpacked.
	var wide: int = (bytes[16] << 24) | (bytes[17] << 16) | (bytes[18] << 8) | bytes[19]
	var high: int = (bytes[20] << 24) | (bytes[21] << 16) | (bytes[22] << 8) | bytes[23]
	if wide <= 0 or high <= 0 or wide * high > MAX_PIXELS:
		return null
	var image := Image.new()
	return image if image.load_png_from_buffer(bytes) == OK and not image.is_empty() else null


## Shows the folder in the machine's own file window.
static func open_folder(folder: String = FOLDER) -> void:
	if DirAccess.dir_exists_absolute(folder) or DirAccess.make_dir_recursive_absolute(folder) == OK:
		OS.shell_open(ProjectSettings.globalize_path(folder))
