extends RefCounted
## Slice 412: the two UI font roles (ScopeTheme). Every character the game's text
## uses has a glyph, readout digits are one width, and key labels fit their boxes.

## The sizes readouts are drawn at.
const READOUT_SIZES: Array[int] = [14, 16, 18, 20, 22, 28, 38, 52]


func test_every_shown_character_has_a_glyph() -> String:
	var used: String = _used_characters()
	for needed: String in ["°", "±", "×", "µ", "—", "’", "−"]:
		if not used.contains(needed):
			return "the scan no longer finds %s" % needed
	for font: Font in [ScopeTheme.display_font(), ScopeTheme.body_font()]:
		var missing: String = _missing(font, used)
		if missing != "":
			return "%s has no glyph for %s" % [font, missing]
	# Without the machine's own fonts: one of those can have any character.
	var alone: FontFile = (ScopeTheme.display_font() as FontVariation).base_font.duplicate() as FontFile
	alone.allow_system_fallback = false
	alone.fallbacks = []
	if _missing(alone, "A") != "" or _missing(alone, String.chr(0xE000)) == "":
		return "the check does not see a missing glyph"
	return ""


## A PC without the machine's own fonts must still draw every shown character: only the
## game's pixel font and the engine's built-in font count here.
func test_every_shown_character_has_a_glyph_without_the_machines_fonts() -> String:
	var own: FontFile = (ScopeTheme.display_font() as FontVariation).base_font.duplicate() as FontFile
	own.allow_system_fallback = false
	own.fallbacks = []
	var engine: Font = ThemeDB.fallback_font
	var engine_only: Font = engine.duplicate() as Font
	if engine_only is FontFile:
		(engine_only as FontFile).allow_system_fallback = false
	var used: String = _used_characters()
	var rids: Array[RID] = []
	rids.append_array(own.get_rids())
	rids.append_array(engine_only.get_rids())
	var server: TextServer = TextServerManager.get_primary_interface()
	var out: String = ""
	for i: int in used.length():
		var line: RID = server.create_shaped_text()
		server.shaped_text_add_string(line, used[i], rids, 20)
		server.shaped_text_shape(line)
		for glyph: Dictionary in server.shaped_text_get_glyphs(line):
			if not (glyph["font_rid"] as RID).is_valid():
				out += "U+%04X " % used.unicode_at(i)
		server.free_rid(line)
	return "" if out == "" else "Neither the game's font nor the engine's draws: %s" % out


func test_readout_digits_are_one_width() -> String:
	var font: Font = ScopeTheme.display_font()
	# This font's digits are one width anyway: the feature is for one whose are not.
	var tnum: int = TextServerManager.get_primary_interface().name_to_tag("tnum")
	if (font as FontVariation).opentype_features.get(tnum, 0) != 1:
		return "equal-width digits are not asked for"
	for size: int in READOUT_SIZES:
		var zero: float = font.get_string_size("0", HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		for digit: int in range(1, 10):
			var width: float = font.get_string_size(str(digit), HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
			if not is_equal_approx(width, zero):
				return "digit %d is %s wide at size %d, 0 is %s" % [digit, width, size, zero]
	return ""


func test_the_pixel_font_is_drawn_unsmoothed_at_whole_sizes() -> String:
	var file: FontFile = (ScopeTheme.display_font() as FontVariation).base_font as FontFile
	if file.fixed_size != 25 or file.fixed_size_scale_mode != TextServer.FIXED_SIZE_SCALE_INTEGER_ONLY:
		return "drawn at size %d, mode %d" % [file.fixed_size, file.fixed_size_scale_mode]
	if file.antialiasing != TextServer.FONT_ANTIALIASING_NONE or file.hinting != TextServer.HINTING_NONE:
		return "the pixel font is smoothed"
	if file.subpixel_positioning != TextServer.SUBPIXEL_POSITIONING_DISABLED:
		return "the pixel font sits between pixels"
	return ""


func test_a_missing_font_file_falls_back_to_the_engine_font() -> String:
	var path: String = ScopeTheme.display_font_path
	ScopeTheme.display_font_path = "res://assets/fonts/none.ttf"
	ScopeTheme.reset()
	var font: Font = ScopeTheme.display_font()
	ScopeTheme.display_font_path = path
	ScopeTheme.reset()
	return "" if font == ThemeDB.fallback_font else "got %s" % font


func test_keyboard_key_labels_fit_their_keys() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var keyboard := PadKeyboard.new()
	tree.root.add_child(keyboard)
	keyboard.show()
	var problem: String = ""
	for caps: bool in [false, true]:
		keyboard._caps = caps
		keyboard._refresh_visuals()
		await tree.process_frame
		await tree.process_frame
		for key: Button in keyboard.find_children("Key_*", "Button", true, false):
			var needs: Vector2 = key.get_combined_minimum_size()
			# A one-character key keeps its box; a worded key may widen, inside the panel.
			var wide: bool = key.text.length() == 1 and needs.x > key.custom_minimum_size.x
			if wide or needs.y > key.custom_minimum_size.y:
				problem = "key \"%s\" needs %s in a %s box" % [key.text, needs, key.custom_minimum_size]
		var panel: Control = keyboard.find_children("*", "PanelContainer", true, false)[0] as Control
		if panel.get_combined_minimum_size().x > PadKeyboard.PANEL_WIDTH:
			problem = "the keys need %s, the panel is %s wide" % [panel.get_combined_minimum_size().x, PadKeyboard.PANEL_WIDTH]
	tree.root.remove_child(keyboard)
	keyboard.free()
	return problem


func test_keys_and_headings_are_pixel_and_long_text_plain() -> String:
	var theme: Theme = ScopeTheme.theme()
	for type: StringName in [&"Button", &"OptionButton", &"CheckButton", ScopeTheme.TITLE, ScopeTheme.PHONE_KEY]:
		if not theme.has_font(&"font", type) or theme.get_font(&"font", type).get_font_name() != "VT323":
			return "%s is not drawn in the pixel font" % type
	if theme.default_font.get_font_name() == "VT323":
		return "long text is drawn in the pixel font"
	if ScopeTheme.calibration_theme().default_font.get_font_name() != "VT323":
		return "the bench is not drawn in the pixel font"
	return ""


## The non-ASCII characters in the data, the scripts' strings and the scenes.
func _used_characters() -> String:
	var seen: Dictionary = {}
	var literal := RegEx.create_from_string("\"(?:[^\"\\\\\\n]|\\\\.)*\"|#[^\\n]*")
	var escape := RegEx.create_from_string("\\\\u([0-9a-fA-F]{4})")
	for path: String in _files("res://data", "json") + _files("res://scripts", "gd") + _files("res://scenes", "tscn") + _files("res://ui", "tscn"):
		var text: String = FileAccess.get_file_as_string(path)
		if not path.ends_with(".json"):
			var strings := PackedStringArray()
			for found: RegExMatch in literal.search_all(text):
				if not found.get_string().begins_with("#"):
					strings.append(found.get_string())
			text = "".join(strings)
		for found: RegExMatch in escape.search_all(text):
			seen[found.get_string(1).hex_to_int()] = true
		for i: int in text.length():
			if text.unicode_at(i) > 126:
				seen[text.unicode_at(i)] = true
	# The byte order mark is stripped, never shown.
	seen.erase(0xFEFF)
	var out: String = ""
	for code: int in seen:
		out += String.chr(code)
	return out


func _files(dir: String, extension: String) -> PackedStringArray:
	var out := PackedStringArray()
	for file: String in DirAccess.get_files_at(dir):
		if file.get_extension() == extension:
			out.append(dir.path_join(file))
	for sub: String in DirAccess.get_directories_at(dir):
		out.append_array(_files(dir.path_join(sub), extension))
	return out


## The characters of `text` that neither the font nor its fallbacks can draw.
func _missing(font: Font, text: String) -> String:
	var server: TextServer = TextServerManager.get_primary_interface()
	var out: String = ""
	for i: int in text.length():
		var line: RID = server.create_shaped_text()
		server.shaped_text_add_string(line, text[i], font.get_rids(), 20)
		server.shaped_text_shape(line)
		for glyph: Dictionary in server.shaped_text_get_glyphs(line):
			# An unfound character comes back with no font: the hex box.
			if not (glyph["font_rid"] as RID).is_valid():
				out += "U+%04X " % text.unicode_at(i)
		server.free_rid(line)
	return out
