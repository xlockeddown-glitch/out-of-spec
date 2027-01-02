extends RefCounted
## Slice 340: text on the phone and panels that was cut, stacked or doubled in the first
## playtest round. These measure real layout (line counts, string widths) after frames.

const HudScene: PackedScene = preload("res://ui/field_phone_hud.tscn")
const MainFarmScript: GDScript = preload("res://scripts/main_farm.gd")
## The project window is always this logical size (canvas_items stretch).
const LOGICAL := Vector2i(1920, 1080)
const SIZES: Array[Vector2i] = [Vector2i(1280, 720), LOGICAL]


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _frames(count: int = 6) -> void:
	for _i: int in count:
		await _tree().process_frame


func _free(node: Node) -> void:
	if node.get_parent() != null:
		node.get_parent().remove_child(node)
	node.free()


## The bezel width the anchors mean: the phone's fraction of the logical screen, minus the scaled inset.
func _bezel_width(screen_x: float) -> float:
	var phone: float = screen_x * FieldPhoneHUD.BASE_WIDTH_FRACTION * FieldPhoneHUD.PHONE_SCALE
	return phone - 2.0 * FieldPhoneHUD.scaled(20.0)


## A window of `window` px. 1920x1080 is the logical size itself. A smaller window
## stretches that same logical layout, as the project does (canvas_items).
func _mount(window: Vector2i) -> SubViewport:
	var viewport := SubViewport.new()
	viewport.size = window
	viewport.size_2d_override = LOGICAL
	viewport.size_2d_override_stretch = true
	viewport.disable_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_tree().root.add_child(viewport)
	return viewport


## A phone with every row that can show at once. Bram's bay hides the job list, so
## `at_bay` is that visit (standards and his buttons) and false is the field
## (the job list). The two do not show together.
func _full_phone(window: Vector2i, gossamer: String, damaged: bool, at_bay: bool = false) -> FieldPhoneHUD:
	var viewport: SubViewport = _mount(window)
	var hud: FieldPhoneHUD = HudScene.instantiate() as FieldPhoneHUD
	preload("res://tests/test_phone_scope.gd").mount_open(viewport, hud)
	hud.set_clock("DAY 12  14:30")
	hud.set_credits(12345)
	hud.set_ore(2)
	hud.set_lights(true)
	hud.configure("OPTICAL SILK RELAY", 0.5, 0.8)
	hud.set_uplink(true, 0.9, 171.0)
	hud.set_speed(3.4)
	hud.set_battery(0.62)
	hud.set_fuel(0.0)
	hud.set_drift(1.2, 1)
	hud.set_relay(true, damaged, "2 (1 DAMAGED)", true, gossamer, false, "nearly spent")
	hud.set_encoder_wrap(true, true)
	var contract: String = "OIRM CONTRACT DONE: HB-700 pressure controller at Bram's" if at_bay \
		else "OIRM CONTRACT: On-time calibrations 3/5"
	hud.set_credibility("TRUSTED, 40 % to ACCREDITED", contract, "Lab bench certified, Tier 1 standards open")
	# The longest line there can be.
	var names: Array = (GameState.all_unit_ids() + GameState.all_standard_ids()).map(GameState.instrument_name)
	names.sort_custom(func(a: String, b: String) -> bool: return a.length() > b.length())
	hud.set_exposure("DRIFT: IN SPEC. Unverified dependence: 100 %%, most from %s" % names[0])
	hud.set_loom("")
	hud.set_gauge_set("GAUGE SET 12/81, worst piece grade B")
	hud.set_molt("WEBBING  40 %")
	hud.set_storm_badge("STORM TOMORROW")
	hud.set_build("BUILD MODE: Shed  ·  40 stone  ·  Building 2")
	hud._pinned_label.text = "PINNED: Terracotta Knee - Wrap the steering encoder"
	hud._pinned_label.show()
	if at_bay:
		hud.show_bram("Bring me 6 crystal ore and I'll bolt wider treads onto your tractor. Carrying 2.", 6, 2, false)
		hud.show_wheel_service("RE-TORQUE WHEEL NUTS", true)
		hud.show_standards([
			{ "id": "field_meter_dc", "text": "BUY FM-3 FIELD METER: 250 CR + 2 CRYSTAL ORE  [1]", "disabled": false },
			{ "id": "reference_gauge", "text": "BUY WD-1 REFERENCE GAUGE: 400 CR + 3 CRYSTAL ORE  [2]", "disabled": false },
			{ "id": "torque_standard", "text": "BUY TW-6 TORQUE STANDARD: 700 CR + 3 CRYSTAL ORE  [3]", "disabled": false },
			{ "id": "pressure_controller", "text": "BUY HB-700 PRESSURE CONTROLLER: 800 CR + 4 CRYSTAL ORE  [4]", "disabled": false },
			{ "id": "ice_studs", "text": "BUY ICE STUDS: 200 CR", "disabled": false },
		], "")
	else:
		hud.show_jobs(PackedStringArray([
			"JOB-0003 Lin: a soil probe, due day 7, 100 CR",
			"JOB-0004 Dome: a hygrometer, due day 9, 80 CR",
		]), [
			{ "text": "Rover crew: a tire pressure gauge (pressure), 150 CR, 2 days", "disabled": false },
			{ "text": "Lin: a soil probe (moisture), 100 CR, 3 days", "disabled": false },
		], "", "A fourth job at lab level 28.")
	for i: int in FieldPhoneHUD.MAX_LOG_LINES:
		hud.push_log("SYS: dispatch line %d" % (i + 1))
	hud._queue_fit_to_viewport()
	return hud


func _lines_ok(label: Label) -> bool:
	return label.get_visible_line_count() >= label.get_line_count() and label.get_line_count() > 0


## Item 1: the whole relay line shows (every line visible, no trimming) and the phone fits.
func test_relay_status_fully_shown_and_phone_inside_screen() -> String:
	var problem: String = ""
	for screen: Vector2i in SIZES:
		for damaged: bool in [true, false]:
			for at_bay: bool in [false, true]:
				var hud: FieldPhoneHUD = _full_phone(screen, "Gossamer link: stuttering", damaged, at_bay)
				await _frames()
				var label: Label = hud.get_node("%RelayStatusLabel")
				var font: Font = label.get_theme_font(&"font")
				var font_size: int = label.get_theme_font_size(&"font_size")
				var whole: float = font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
				var bezel: Control = hud.get_node("Bezel")
				var rect: Rect2 = bezel.get_global_rect()
				var viewport: Viewport = hud.get_viewport()
				var pixels: Rect2 = viewport.get_stretch_transform() * rect
				var where: String = "%s %s (damaged: %s)" % [screen, "bay" if at_bay else "field", damaged]
				print("PHONE_EDGE %s bottom %.1f logical, %.1f window px" % [where, rect.end.y, pixels.end.y])
				if label.text_overrun_behavior != TextServer.OVERRUN_NO_TRIMMING:
					problem = "The relay line must not be trimmed (%s)" % where
				elif not _lines_ok(label):
					problem = "Every line of the relay status must be visible at %s" % where
				elif whole > label.size.x and label.get_line_count() < 2:
					problem = "A relay line wider than its label (%.0f > %.0f) must wrap at %s" % [whole, label.size.x, where]
				elif label.get_line_count() * label.get_line_height() > label.size.y + 1.0:
					problem = "The relay label is too short for its lines at %s" % where
				elif not Rect2(Vector2.ZERO, Vector2(screen)).grow(0.5).encloses(pixels):
					problem = "The phone spills off %s: %s" % [where, pixels]
				elif at_bay and hud._bram_panel.size.x > hud._bram_scroll.size.x:
					problem = "Bram's stock is wider than its scroll area at %s" % where
				_free(viewport)
				if problem != "":
					return problem
	return ""


## The dispatch log stays inside the phone's case, at the small and the middle window.
## The word the dome's panel and the loom show once the silk has faded is on the phone's relay line too.
func test_a_faded_silk_says_so_on_the_relay_line() -> String:
	var viewport: SubViewport = _mount(SIZES[0])
	var hud: FieldPhoneHUD = HudScene.instantiate() as FieldPhoneHUD
	preload("res://tests/test_phone_scope.gd").mount_open(viewport, hud)
	var said: Array[String] = []
	for word: String in ["", "fresh", "tired", "nearly spent"]:
		hud.set_relay(true, false, "1", true, "", true, word)
		said.append(hud._relay_status_label.text)
	_free(viewport)
	if said[0] != said[1] or said[0].contains("TIRED") or said[0].contains("SPENT"):
		return "A fresh silk should add nothing: %s" % [said]
	return "" if said[2].ends_with(", TIRED") and said[3].ends_with(", NEARLY SPENT") else "Faded silk is not named: %s" % [said]


func test_the_dispatch_log_stays_inside_the_case() -> String:
	for screen: Vector2i in [Vector2i(1280, 720), Vector2i(1600, 900), LOGICAL]:
		for at_bay: bool in [false, true]:
			var hud: FieldPhoneHUD = _full_phone(screen, "Gossamer link: stuttering", true, at_bay)
			hud.set_glitch("GLITCH: the relay is dropping packets, hold still")
			hud.set_loom("The loom is missing a spool and has no thread")
			hud.set_fuel(5.0, true)
			hud.show_fuel_can()
			for i: int in FieldPhoneHUD.MAX_LOG_LINES:
				hud.push_log("SYS: a long dispatch line that wraps over two lines of the log, number %d" % i)
			await _frames(8)
			var case_rect: Rect2 = hud.get_node("Bezel").get_global_rect()
			var log_rect: Rect2 = hud._log_scroll.get_global_rect()
			var where: String = "%s %s" % [screen, "bay" if at_bay else "field"]
			var problem: String = ""
			if log_rect.size.y <= 0.0 or not case_rect.grow(0.5).encloses(log_rect):
				problem = "The log %s runs past the case %s at %s" % [log_rect, case_rect, where]
			_free(hud.get_viewport())
			if problem != "":
				return problem
	return ""


## Slice 399: a guest who joins brings a rover, which moves the Drift Exposure number on the
## host's phone as well as on their own.
func test_the_exposure_line_follows_a_new_rover_and_lets_go() -> String:
	var owners: Dictionary = GameState.rover_owners.duplicate()
	var suspects: Dictionary = GameState.suspect_units.duplicate()
	GameState.suspect_units["hygrometer"] = 0
	var hud: FieldPhoneHUD = HudScene.instantiate() as FieldPhoneHUD
	var viewport: SubViewport = _mount(Vector2i(1280, 720))
	preload("res://tests/test_phone_scope.gd").mount_open(viewport, hud)
	hud.set_page(FieldPhoneHUD.Page.TASKS, false)
	await _frames()
	var label: Label = hud.find_child("ExposureLabel", true, false)
	var before: String = label.text
	for i: int in 5:
		GameState.rover_owners["rover_guest_%d" % i] = "guest_%d" % i
	GameState.rovers_changed.emit()
	await _frames()
	var problem: String = ""
	if label.text == before or label.text != PlayerText.glue(GameState.exposure_text()):
		problem = "After new rovers the phone says '%s' (was '%s')." % [label.text, before]
	elif not label.is_visible_in_tree() or not _lines_ok(label):
		problem = "The exposure line is not wholly shown."
	var refresh: Callable = hud._refresh_exposure
	viewport.remove_child(hud)
	for shown: StringName in FieldPhoneHUD.EXPOSURE_SIGNALS:
		if problem == "" and GameState.is_connected(shown, refresh):
			problem = "A phone that is gone still hears %s." % shown
	hud.free()
	_free(viewport)
	GameState.rover_owners = owners
	GameState.suspect_units = suspects
	GameState.rovers_changed.emit()
	return problem


## Item 2: "%" never starts a line, in the log and in every wrapping phone label.
func test_percent_never_starts_a_line() -> String:
	var problem: String = ""
	for screen: Vector2i in SIZES:
		var hud: FieldPhoneHUD = _full_phone(screen, "", false)
		hud.set_page(FieldPhoneHUD.Page.TASKS, false)
		# Growing the text one letter at a time moves the line break past every position,
		# including the one just before "%".
		for pad: int in 40:
			hud.push_log("Soil " + "w".repeat(pad) + " 55 % of its set point")
			hud.set_credibility("TRUSTED " + "w".repeat(pad) + ", 40 % to ACCREDITED", "", "")
			hud.set_page(FieldPhoneHUD.Page.TASKS, false)
			await _frames(2)
			var cred: Label = hud.find_child("CredibilityLabel", true, false)
			hud.set_page(FieldPhoneHUD.Page.COMMS, false)
			await _frames(2)
			var comms_row: Control = hud._comms_list.get_child(0) if hud._comms_list.get_child_count() > 0 else null
			var comms_body: Label = comms_row.get_child(comms_row.get_child_count() - 1) as Label if comms_row != null and comms_row.get_child_count() > 0 else hud.get_node("%LogLabel")
			var labels: Array[Label] = [comms_body, cred]
			for label: Label in labels:
				if label.text.contains(" %"):
					problem = "%s still has a plain space before a percent sign" % label.name
					break
				for line: String in _wrapped_lines(label):
					if line.strip_edges().begins_with("%"):
						problem = "%s: a line starts with a percent sign at %s: '%s'" % [label.name, screen, line]
			if problem != "":
				break
		_free(hud.get_viewport())
		if problem != "":
			return problem
	return ""


## The lines a label wrapped its text into, measured with a fresh text shaper.
func _wrapped_lines(label: Label) -> PackedStringArray:
	var out := PackedStringArray()
	var font: Font = label.get_theme_font(&"font")
	var font_size: int = label.get_theme_font_size(&"font_size")
	for paragraph: String in label.text.split("\n"):
		var buffer := TextParagraph.new()
		buffer.width = label.size.x
		buffer.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
		buffer.add_string(paragraph, font, font_size)
		for i: int in buffer.get_line_count():
			var span: Vector2i = buffer.get_line_range(i)
			out.append(paragraph.substr(span.x, span.y - span.x))
	return out


func test_glue_helper_and_font_glyph() -> String:
	var plain := "80 %"
	var glued: String = PlayerText.glue(plain)
	if plain.unicode_at(2) != 0x20 or glued != "80\u00a0%" or glued.unicode_at(2) != 0xA0:
		return "glue must turn an ordinary space before % into U+00A0"
	if PlayerText.NO_BREAK_SPACE != "\u00a0":
		return "NO_BREAK_SPACE must be U+00A0"
	if PlayerText.glue("no percent here") != "no percent here":
		return "glue must leave other text alone"
	var label := Label.new()
	var font: Font = label.get_theme_font(&"font")
	label.free()
	if not font.has_char(0xA0):
		return "the default font has no U+00A0 glyph"
	var theme_font: Font = ScopeTheme.theme().default_font
	if theme_font != null and not theme_font.has_char(0xA0):
		return "the Scope theme font has no U+00A0 glyph"
	# A width that fits "word 80 " but not "word 80 %": a plain space lets "%"
	# start the next line, and U+00A0 must not.
	const FONT_SIZE: int = 16
	var with_space: float = font.get_string_size("word 80 ", HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
	var with_percent: float = font.get_string_size("word 80 %", HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
	if with_percent <= with_space + 0.5:
		return "the font did not make % wider than the space before it"
	var width: float = (with_space + with_percent) * 0.5
	if not _line_starts_with_percent("word 80 % word", width, font, FONT_SIZE):
		return "an ordinary space at this width must let a line start with %"
	if _line_starts_with_percent("word 80\u00a0% word", width, font, FONT_SIZE):
		return "a line breaks at the no-break space"
	return ""


func _line_starts_with_percent(text: String, width: float, font: Font, font_size: int) -> bool:
	var buffer := TextParagraph.new()
	buffer.width = width
	buffer.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
	buffer.add_string(text, font, font_size)
	for i: int in buffer.get_line_count():
		var span: Vector2i = buffer.get_line_range(i)
		if text.substr(span.x, span.y - span.x).strip_edges().begins_with("%"):
			return true
	return false


## Item 3: the picker's stat value ("Base", "+12 %") sits on one line.
func test_picker_stats_are_on_one_line() -> String:
	var picker := PickerUI.new()
	_tree().root.add_child(picker)
	picker.open()
	await _frames()
	var preview := picker.find_child("PickerPreview", true, false) as PickerPreview
	if preview == null:
		_free(picker)
		return "PickerUI is missing PickerPreview."
	var problem: String = ""
	for text: String in [PickerPreview.BASE_TEXT, PlayerText.glue("+12 %"), PlayerText.glue("−12 %")]:
		for key: StringName in Loadout.DRIVE_KEYS:
			var label: Label = preview._stat_values[key]
			label.text = text
		await _frames(3)
		for key: StringName in Loadout.DRIVE_KEYS:
			var label: Label = preview._stat_values[key]
			var font: Font = label.get_theme_font(&"font")
			var wide: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size(&"font_size")).x
			if label.get_line_count() != 1:
				problem = "Stat '%s' for %s is on %d lines" % [text, key, label.get_line_count()]
			elif label.size.x + 0.5 < wide:
				problem = "Stat '%s' for %s is %.0f px wide in a %.0f px label" % [text, key, wide, label.size.x]
			if problem != "":
				break
		if problem != "":
			break
	picker.close()
	_free(picker)
	return problem


## Item 4: the set-point hint names the key that lowers and the one that raises.
func test_set_point_hint_names_both_keys_for_keyboard_and_pad() -> String:
	var saved_device: int = Controls.last_device
	var saved_pad: Variant = Controls.pad_present_override
	var problem: String = ""
	var seen: Array[String] = []
	for device: int in [Controls.Device.KEY, Controls.Device.PAD]:
		Controls.last_device = device
		Controls.pad_present_override = device == Controls.Device.PAD
		var text: String = MainFarmScript.set_point_keys_text()
		var down: String = Controls.prompt(&"setpoint_down")
		var up: String = Controls.prompt(&"setpoint_up")
		var lower_at: int = text.find("lowers")
		var raise_at: int = text.find("raises")
		if down == "" or up == "" or down == up:
			problem = "Set point keys must differ and be named (%s / %s)" % [down, up]
		elif not text.begins_with(down) or lower_at < 0 or raise_at < lower_at or text.find(up) < lower_at or text.find(up) > raise_at:
			problem = "'%s' must say %s lowers and %s raises" % [text, down, up]
		seen.append(text)
		if problem != "":
			break
	Controls.last_device = saved_device
	Controls.pad_present_override = saved_pad
	if problem == "" and seen[0] == seen[1]:
		return "The pad hint must use pad button names, not the keyboard's"
	return problem


## Item 5: the spool button names its key (slice 355; it said [click]) and the phone does not widen.
func test_spool_button_says_click_and_phone_does_not_widen() -> String:
	var problem: String = ""
	for screen: Vector2i in SIZES:
		var hud: FieldPhoneHUD = _full_phone(screen, "", false)
		hud.set_encoder_wrap(false, false)
		await _frames()
		var spool: Button = hud.get_node("%SlotSpoolButton")
		var wrap: Button = hud.get_node("%WrapEncoderButton")
		var dome: Button = hud.get_node("%DomeButton")
		var font: Font = spool.get_theme_font(&"font")
		var text_width: float = font.get_string_size(spool.text, HORIZONTAL_ALIGNMENT_LEFT, -1, spool.get_theme_font_size(&"font_size")).x
		var padding: float = spool.get_theme_stylebox(&"normal").get_minimum_size().x
		var bezel: Control = hud.get_node("Bezel")
		var intended: float = _bezel_width(LOGICAL.x)
		if spool.text != "INSTALL SILK SPOOL  [%s]" % Controls.short_prompt(&"install_spool"):
			problem = "Spool button text is '%s'" % spool.text
		elif not wrap.text.ends_with("[%s]" % Controls.short_prompt(&"wrap_encoder")):
			problem = "The wrap encoder button text is '%s'" % wrap.text
		elif spool.get_parent() != dome.get_parent() or text_width + padding > spool.size.x + 0.5:
			problem = "The spool label must fit on one line beside ENTER DOME"
		elif absf(bezel.size.x - intended) > 1.0:
			problem = "The phone is %.0f px wide, not %.0f" % [bezel.size.x, intended]
		_free(hud.get_viewport())
		if problem != "":
			return problem
	return ""


## Item 6: the tool roll's one line is whole, one line, and names live keys.
func test_tool_roll_line_is_one_whole_line() -> String:
	var saved_device: int = Controls.last_device
	var saved_pad: Variant = Controls.pad_present_override
	Controls.last_device = Controls.Device.KEY
	Controls.pad_present_override = false
	var roll := ToolRollUI.new()
	_tree().root.add_child(roll)
	roll.open()
	await _frames()
	var label := roll.find_child("HowToLine", true, false) as Label
	var problem: String = ""
	var key_line: String = ToolRollUI.how_to_text()
	if label == null:
		problem = "The tool roll has no how-to line"
	elif label.text != key_line or not label.text.contains(Controls.prompt(&"check_block")) or not label.text.contains(Controls.prompt(&"survey")):
		problem = "The tool roll line must use the live key names: '%s'" % label.text
	elif label.get_theme_color(&"font_color") != ScopeTheme.CARD_INK_MUTED:
		problem = "The tool roll line must use the dark ink that reads on cream"
	elif label.get_line_count() != 1:
		problem = "The tool roll line wraps onto %d lines" % label.get_line_count()
	else:
		Controls.last_device = Controls.Device.PAD
		Controls.pad_present_override = true
		await _frames(2)
		var pad_line: String = ToolRollUI.how_to_text()
		if label.text != pad_line or label.text == key_line:
			problem = "While the tool roll is open the line must follow the pad: '%s'" % label.text
		elif label.get_line_count() != 1:
			problem = "The tool roll pad hint wraps onto %d lines" % label.get_line_count()
		else:
			roll.close()
			Controls.last_device = Controls.Device.KEY
			Controls.pad_present_override = false
			roll.open()
			if label.text != ToolRollUI.how_to_text() or label.text == pad_line:
				problem = "Opening the tool roll must name the keyboard keys: '%s'" % label.text
	Controls.last_device = saved_device
	Controls.pad_present_override = saved_pad
	roll.close()
	_free(roll)
	return problem


## Item 7: only one get-in prompt: the caption goes while the world prompt says it.
func test_one_get_in_prompt_and_caption_returns_without_it() -> String:
	var held: Dictionary = SaveGame.snapshot()
	var saved_local: String = GameState.local_player_id
	var saved_guest: bool = FarmCommands.guest
	GameState.local_player_id = "player_1"
	FarmCommands.guest = false
	GameState.ensure_player_rover("player_1")
	GameState.park_rover(GameState.ROVER, Transform3D(Basis.IDENTITY, Vector3(-20.0, 0.05, 0.0)))
	var farm: Node = (load("res://scenes/main_farm.tscn") as PackedScene).instantiate()
	_tree().root.add_child(farm)
	var walkers: FarmWalkers = farm.get(&"_walkers") as FarmWalkers
	var prompt: VerbPrompt = farm.get(&"_verb_prompt") as VerbPrompt
	CoopWalkers.out["player_1"] = [-19.0, 0.05, 0.0, 0.0, 0.0]
	walkers._physics_process(0.016)
	var problem: String = ""
	var caption: String = walkers.hint()
	var target: Dictionary = farm.call(&"verb_target")
	var key: String = Controls.prompt(&"get_out_in")
	if caption != "%s: %s" % [key, FarmWalkers.GET_IN_CAPTION]:
		problem = "Beside the rover the walkers' caption is '%s'" % caption
	elif target.get("action", &"") != &"get_out_in":
		problem = "Beside the rover the world prompt must offer get in, got %s" % [target]
	else:
		prompt.show()
		var shown: String = farm.call(&"walker_caption")
		prompt.hide()
		var hidden: String = farm.call(&"walker_caption")
		if shown != "":
			problem = "With the world prompt up the caption must go, got '%s'" % shown
		elif hidden != caption:
			problem = "With the world prompt hidden the caption must return, got '%s'" % hidden
	CoopWalkers.forget()
	_tree().root.remove_child(farm)
	farm.free()
	FarmCommands.guest = saved_guest
	GameState.local_player_id = saved_local
	SaveGame.restore(held)
	return problem


## Item 8: a refused bad request shows no action id or technical reason, host or guest.
func test_no_refusal_shown_to_a_player_has_an_action_id() -> String:
	var commands: Node = (load("res://scripts/autoload/FarmCommands.gd") as GDScript).new()
	commands.state = (load("res://scripts/autoload/GameState.gd") as GDScript).new()
	commands.state.build_registry()
	var problem: String = ""
	commands.guest = true
	var guest_answer: Variant = await commands.request(&"upgrade_house", [1.5])
	commands.guest = false
	var host_answer: Variant = commands.execute("player_1", &"upgrade_house", [1.5])
	for answer: Variant in [guest_answer, host_answer]:
		var text: String = str(answer.get("reason", "")) if answer is Dictionary else str(answer)
		# One apostrophe is a contraction ("didn't"). A technical id is quoted on both sides.
		var quote: int = text.find("'")
		var quoted_id: bool = quote >= 0 and text.find("'", quote + 1) > quote
		if text == "" or text.contains("upgrade_house") or not text.contains("tier") or quoted_id:
			problem = "A refusal shown to a player shows a technical reason: '%s'" % text
	commands.state.free()
	commands.free()
	return problem


## Item 9: the phone terms are explained in tooltips and in guide rows that are not clipped.
func test_term_explanations_exist_and_guide_rows_are_whole() -> String:
	var terms: Array[String] = ControlsGuideUI.terms()
	var joined: String = " ".join(terms)
	for word: String in ["drift", "MPE", "LIMIT", "JOBS", "CRED"]:
		if not joined.contains(word):
			return "The guide's terms must explain %s" % word
	if not terms[0].contains(Controls.prompt(&"rover_zero_steering")):
		return "The drift line must name the live zero-steering key"
	var hud: FieldPhoneHUD = HudScene.instantiate() as FieldPhoneHUD
	preload("res://tests/test_phone_scope.gd").mount_open(_tree().root, hud)
	await _frames(2)
	var problem: String = ""
	var drift: Label = hud.get_node("%DriftValue")
	if drift.tooltip_text == "" or hud.get_node("%ToleranceLabel").tooltip_text == "" or hud.find_child("CredibilityLabel", true, false).tooltip_text == "":
		problem = "The phone's drift, MPE and CRED need tooltips"
	else:
		var saved_device: int = Controls.last_device
		var saved_pad: Variant = Controls.pad_present_override
		var key_tip: String = drift.tooltip_text
		Controls.last_device = Controls.Device.PAD
		Controls.pad_present_override = true
		hud._process(0.0)
		if drift.tooltip_text != FieldPhoneHUD.drift_term_text() or drift.tooltip_text == key_tip:
			problem = "The drift tooltip must name the pad button: '%s'" % drift.tooltip_text
		Controls.last_device = saved_device
		Controls.pad_present_override = saved_pad
	_free(hud)
	var guide := ControlsGuideUI.new()
	_tree().root.add_child(guide)
	guide.open()
	await _frames(3)
	var rows: VBoxContainer = guide.get("_rows") as VBoxContainer
	for row: Node in rows.get_children():
		var control: Control = row as Control
		if problem == "" and absf(control.size.y - float(ControlsGuideUI.ROW_H)) > 0.5:
			problem = "A guide row is %.0f px tall, not %d" % [control.size.y, ControlsGuideUI.ROW_H]
		var label := row as Label
		if problem == "" and label != null and label.text.strip_edges() != "":
			var wide: float = label.get_theme_font(&"font").get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size(&"font_size")).x
			if wide > label.size.x + 1.0:
				problem = "Guide text is cut off: '%s' (%.0f in %.0f)" % [label.text, wide, label.size.x]
	guide.close()
	_free(guide)
	return problem


## On a phone-size screen the strip's NEXT line ended right after the quest's name.
func test_a_small_strip_names_the_step_without_the_title() -> String:
	for row: Array in [["NEXT: Read the Probe - Walk to the soil probe.", "NEXT: Walk to the soil probe."], ["NEXT: Walk to the soil probe.", "NEXT: Walk to the soil probe."], ["", ""]]:
		if FieldPhoneHUD.step_only(row[0]) != row[1]:
			return "'%s' became '%s'" % [row[0], FieldPhoneHUD.step_only(row[0])]
	return ""
