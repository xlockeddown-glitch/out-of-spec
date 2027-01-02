extends RefCounted
## The field phone in the Scope family (feat/phone-scope): its own case and glass
## from ScopeTheme, and every row it showed before still there with the same text.

const HudScene: PackedScene = preload("res://ui/field_phone_hud.tscn")

var _kept_path: String


## Phone cards and put_away live in the settings file: each test gets a file of its own, so none
## depends on what an earlier one (or the player) left there.
func _own(body: Callable) -> String:
	_kept_path = GameSettings.path
	GameSettings.path = "user://test_phone_scope_settings.cfg"
	DirAccess.remove_absolute(GameSettings.path)
	GameSettings.reset()
	GameSettings._config().set_value("phone", "put_away", false)
	var out: String = await body.call()
	DirAccess.remove_absolute(GameSettings.path)
	GameSettings.path = _kept_path
	GameSettings.reset()
	return out



## For tests that measure the open glass. Restore the exact previous key without saving.
static func mount_open(parent: Node, hud: Node) -> void:
	var config: ConfigFile = GameSettings._config()
	# A small window has its own key, and the window can be any size here.
	for key: String in ["put_away", "put_away_small"]:
		var before: Variant = config.get_value("phone", key) if config.has_section_key("phone", key) else null
		config.set_value("phone", key, false)
		hud.tree_exited.connect(func() -> void: config.set_value("phone", key, before), CONNECT_ONE_SHOT)
	parent.add_child(hud)


func _hud() -> FieldPhoneHUD:
	var hud: FieldPhoneHUD = HudScene.instantiate() as FieldPhoneHUD
	(Engine.get_main_loop() as SceneTree).root.add_child(hud)
	return hud


func _free(hud: FieldPhoneHUD) -> void:
	(Engine.get_main_loop() as SceneTree).root.remove_child(hud)
	hud.free()


func _speed_formats_reverse_and_clears_when_the_rover_is_away() -> String:
	var hud: FieldPhoneHUD = _hud()
	var label: Label = hud.get_node("%SpeedLabel")
	var problem: String = ""
	if label.is_visible_in_tree():
		problem = "The shared phone must hide speed until a rover zone supplies it."
	hud.set_speed(-3.46)
	if problem == "" and (not label.is_visible_in_tree() or label.text != "SPEED  3.5 m/s"):
		problem = "Reverse speed must display as a positive value with one decimal."
	hud.set_rover_away()
	if problem == "" and (label.is_visible_in_tree() or label.text != "SPEED  --"):
		problem = "An away rover must clear the live speed."
	_free(hud)
	return problem


func _tunnel_phone_refreshes_speed_before_draw() -> String:
	var scene: Node = (load("res://scenes/basalt_tunnels.tscn") as PackedScene).instantiate()
	var rover: RoverController = scene.get_node("WorldView/WorldViewport/World/Rover")
	var hud: FieldPhoneHUD = scene.get_node("HUDLayer/FieldPhoneHUD")
	var zone_before: String = GameState.rover_zone
	var depth_before: int = GameState.rover_depth
	var heat_before: bool = GameState.zone_heat_trip
	var lent_before: bool = GameState.rover_lent
	var lent_from_before: String = GameState.rover_lent_from
	var root: Window = (Engine.get_main_loop() as SceneTree).root
	GameState.rover_zone = ZoneDepth.ZONE
	root.add_child(scene)
	var label: Label = hud.get_node("%SpeedLabel")
	var problem: String = ""
	rover._speed_mps = -2.76
	# Headless rendering does not emit the draw signal itself.
	RenderingServer.frame_pre_draw.emit()
	if not label.is_visible_in_tree() or label.text != "SPEED  2.8 m/s" or not is_equal_approx(rover.speed_mps(), 2.76):
		problem = "The tunnel phone must read the rover's current speed before draw."
	GameState.rover_zone = ""
	RenderingServer.frame_pre_draw.emit()
	if problem == "" and (label.is_visible_in_tree() or label.text != "SPEED  --"):
		problem = "The tunnel phone must clear speed when the rover leaves."
	root.remove_child(scene)
	scene.free()
	GameState.rover_zone = zone_before
	GameState.rover_depth = depth_before
	GameState.zone_heat_trip = heat_before
	GameState.rover_lent_from = lent_from_before
	GameState.rover_lent = lent_before
	return problem


func _the_phone_uses_the_scope_theme() -> String:
	var hud: FieldPhoneHUD = _hud()
	var problem: String = ""
	var case_box := (hud.get_node("Bezel") as Control).get_theme_stylebox("panel") as StyleBoxFlat
	var glass_box := (hud.get_node("Bezel/Screen") as Control).get_theme_stylebox("panel") as StyleBoxFlat
	var band := hud.get_node("Band") as PanelContainer
	if hud.theme != ScopeTheme.theme():
		problem = "The phone must carry the Scope theme."
	elif case_box.bg_color != ScopeTheme.ENAMEL or case_box.border_color != ScopeTheme.TERRA_DARK:
		problem = "The case must be putty with a terracotta edge."
	elif glass_box.bg_color != ScopeTheme.SHADOW:
		problem = "The screen must be the dark Scope glass."
	elif (band.get_theme_stylebox("panel") as StyleBoxFlat).bg_color != ScopeTheme.TERRA:
		problem = "The band across the top must be terracotta."
	elif (band.get_theme_stylebox("panel") as StyleBoxFlat).anti_aliasing:
		problem = "Softened edges on so low a band turn into two lines down the phone in a small window."
	elif hud._zero_button.theme_type_variation != ScopeTheme.PHONE_KEY_OUTLINE \
			or (hud._zero_button.get_theme_stylebox("normal") as StyleBoxFlat).content_margin_left != 8.0:
		problem = "The zero key must be the small outlined phone key."
	elif (hud._zero_button.get_theme_stylebox("normal") as StyleBoxFlat).border_width_bottom > 4:
		problem = "The phone keys' bottom edge must fit their small margins."
	_free(hud)
	return problem


func _the_cards_are_cream_with_dark_ink_and_a_state_chip() -> String:
	var hud: FieldPhoneHUD = _hud()
	var problem: String = ""
	var cards: Array[PanelContainer] = [
		hud.get_node("Bezel/Screen/Content/HeaderCard") as PanelContainer,
		hud.get_node("Bezel/Screen/Content/PageScroll/PageStack/DrivePage/DriftCard") as PanelContainer,
		hud.get_node("Bezel/Screen/Content/PageScroll/PageStack/CommsPage/LogCard") as PanelContainer,
	]
	var captions: Array[Label] = [hud._tolerance_label, hud._drift_value.get_parent().get_child(0) as Label,
		cards[2].get_child(0).get_child(0) as Label]
	var plain: Array[Label] = [hud._clock_label, hud._credits_label, hud._drift_value, hud._log_label]
	hud.set_credits(5)
	hud.set_drift(0.3, DriftingSensor.Band.GUARDBAND)
	for card: PanelContainer in cards:
		if card.theme_type_variation != ScopeTheme.PHONE_CARD:
			problem = "%s must carry ScopePhoneCard." % card.name
		elif (card.get_theme_stylebox("panel") as StyleBoxFlat).bg_color != ScopeTheme.ENAMEL_TOP:
			problem = "%s must be cream." % card.name
	for label: Label in plain:
		if problem == "" and label.get_theme_color("font_color") != ScopeTheme.CARD_INK:
			problem = "Text on a card must be the dark card ink: %s" % label.name
	for label: Label in captions:
		if problem == "" and label.get_theme_color("font_color") != ScopeTheme.CARD_INK_MUTED:
			problem = "A caption on a card must be the muted card ink: %s" % label.name
	hud.set_credits(-5)
	if problem == "" and hud._credits_label.get_theme_color("font_color") != ScopeTheme.CARD_ALERT:
		problem = "Negative credits must be the card alert red."
	var bands: Array[int] = [DriftingSensor.Band.IN_BAND, DriftingSensor.Band.GUARDBAND, DriftingSensor.Band.OUT_OF_TOLERANCE]
	var wants: Array[Color] = [ScopeTheme.TEAL, ScopeTheme.AMBER, ScopeTheme.RED]
	var chip := hud._status_label.get_parent() as PanelContainer
	for i: int in bands.size():
		hud.set_drift(0.3, bands[i])
		var edge := chip.get_theme_stylebox("panel") as StyleBoxFlat
		if problem == "" and (hud._status_label.get_theme_color("font_color") != wants[i] 				or edge.border_color != wants[i] or edge.bg_color != ScopeTheme.GLASS_DEEP 				or hud._drift_value.get_theme_color("font_color") != ScopeTheme.CARD_INK):
			problem = "The state chip must follow band %d." % bands[i]
	if problem == "" and chip.get_parent().get_parent().name != &"DriftCard":
		problem = "The chip must sit on the drift card."
	if problem == "" and hud._clock_label.get_parent().get_parent().get_parent() != cards[0]:
		problem = "Day, time and credits must sit on the header card."
	if problem == "" and (hud._zero_button.get_parent().get_parent() != cards[1] or hud._log_label.get_parent().get_parent() != cards[2]):
		problem = "The zero key belongs on the drift card and the log on the log card."
	if problem == "" and hud._zero_button.theme_type_variation != ScopeTheme.PHONE_KEY_OUTLINE:
		problem = "The zero key must be outlined."
	_free(hud)
	return problem


func _the_case_is_the_same_size_and_the_other_keys_still_work() -> String:
	var holder := Control.new()
	holder.size = Vector2(1920, 1080)
	(Engine.get_main_loop() as SceneTree).root.add_child(holder)
	var hud: FieldPhoneHUD = HudScene.instantiate() as FieldPhoneHUD
	holder.add_child(hud)
	var problem: String = ""
	# The phone column keeps its width (0.8 of 0.32 of 1080p) and full height.
	var width: float = 1920.0 * (1.0 - hud.anchor_left)
	if absf(width - 491.5) > 2.0:
		problem = "The phone must stay 491.5 px wide at 1080p: %s" % width
	var pressed: Array[String] = []
	hud.slot_spool_pressed.connect(func() -> void: pressed.append("spool"))
	hud.enter_dome_pressed.connect(func() -> void: pressed.append("dome"))
	hud._slot_spool_button.pressed.emit()
	hud._dome_button.pressed.emit()
	if problem == "" and pressed != ["spool", "dome"]:
		problem = "The spool and dome keys must send their signals: %s" % [pressed]
	for key: Button in [hud._slot_spool_button, hud._dome_button, hud._trade_button]:
		if problem == "" and key.theme_type_variation != ScopeTheme.PHONE_KEY:
			problem = "%s must be a phone key." % key.name
	hud.set_relay(false, false, "0", false)
	if problem == "" and hud._relay_status_label.get_theme_color("font_color") != ScopeTheme.CARD_INK_MUTED:
		problem = "A stock relay must be muted."
	hud.set_relay(true, true, "0", false)
	if problem == "" and hud._relay_status_label.get_theme_color("font_color") != ScopeTheme.CARD_WARN:
		problem = "A damaged relay must be amber."
	hud.set_relay(true, false, "0", false)
	if problem == "" and hud._relay_status_label.get_theme_color("font_color") != ScopeTheme.CARD_OK:
		problem = "A working relay must be teal."
	if problem == "" and hud._link_label.get_theme_color("font_color") != ScopeTheme.CARD_INK_MUTED:
		problem = "The link text must be muted until the uplink is set."
	hud.set_speed(6.0)
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	await tree.process_frame
	await tree.process_frame
	var speed: Label = hud.get_node("%SpeedLabel")
	var bezel: Control = hud.get_node("Bezel")
	var text_width: float = speed.get_theme_font("font").get_string_size(
		speed.text, HORIZONTAL_ALIGNMENT_LEFT, -1, speed.get_theme_font_size("font_size")).x
	if problem == "" and (speed.get_line_count() != 1 or text_width > speed.size.x
			or not hud.get_global_rect().encloses(bezel.get_global_rect())):
		problem = "Speed must fit on one line and the bezel must fit inside the 1080p phone."
	holder.remove_child(hud)
	hud.free()
	(Engine.get_main_loop() as SceneTree).root.remove_child(holder)
	holder.free()
	return problem


func _every_row_the_phone_showed_is_still_there() -> String:
	var hud: FieldPhoneHUD = _hud()
	hud.configure("SAT-RELAY", 0.5, 0.25)
	hud.set_clock("DAY 3  09:40")
	hud.set_credits(1240)
	hud.set_uplink(true, 0.75, 0.32)
	hud.set_drift(0.31, DriftingSensor.Band.GUARDBAND)
	hud.set_relay(true, false, "2", true)
	hud.set_ore(4)
	hud.set_credibility("TRUSTED, 40 % to ACCREDITED", "Contract", "LEVEL 4")
	hud.set_gauge_set("GAUGE SET 12/81")
	hud.set_lights(true)
	hud.push_log("one")
	var got: Dictionary[String, String] = {
		"clock": hud._clock_label.text, "credits": hud._credits_label.text, "relay": hud._relay_label.text,
		"link": hud._link_label.text, "lag": hud._lag_label.text, "status": hud._status_label.text,
		"tol": hud._tolerance_label.text, "relay_status": hud._relay_status_label.text,
		"spools": hud._spool_label.text, "ore": hud._ore_label.text, "cred": hud._credibility_label.text,
		"gauge": hud._gauge_label.text, "lights": hud._lights_label.text, "log": hud._log_label.text,
		"title": (hud.get_node("Bezel/Screen/Content/Title") as Label).text,
		"caption": ((hud.get_node("Bezel/Screen/Content/PageScroll/PageStack/DrivePage/DriftCard") as Control).get_child(0).get_child(0) as Label).text,
	}
	var want: Dictionary[String, String] = {
		"clock": "DAY 3  09:40", "credits": "1 240 CR", "relay": "SAT-RELAY", "link": "LINK OK",
		"lag": "LAG  320 ms", "status": "IN GUARD BAND", "tol": "MPE ±0.50°   ACCEPT ±0.13° (25\u00a0%)",
		"relay_status": "RELAY: OPTICAL SILK", "spools": "SILK SPOOLS 2", "ore": "ORE 4   ",
		"cred": "CRED: TRUSTED, 40\u00a0% to ACCREDITED\nLAB: LEVEL 4\nContract", "gauge": "GAUGE SET 12/81",
		"lights": "LIGHTS: ON", "log": "one", "title": "FIELD PHONE", "caption": "STEERING DRIFT",
	}
	var problem: String = ""
	for key: String in want:
		# Numbers format through SP811, so only the digits are compared for credits.
		if key == "credits":
			if not (hud._credits_label.text.ends_with(" CR") and hud._credits_label.text.contains("240")):
				problem = "Credits row changed: %s" % hud._credits_label.text
		elif str(got[key]) != str(want[key]):
			problem = "Row %s changed: %s" % [key, got[key]]
	if problem == "" and (hud._drift_value.text != SP811.signed(0.31) + "°" or hud._drift_value.get_parent().get_parent().name != &"DriftCard"):
		problem = "The drift reading must sit on its card: %s" % hud._drift_value.text
	# The keys the phone had are still its buttons.
	if problem == "" and (not hud._zero_button.text.begins_with("ZERO STEERING") or not hud._dome_button.text.begins_with("ENTER DOME") \
			or hud._slot_spool_button.text != "INSTALL SILK SPOOL  [%s]" % Controls.short_prompt(&"install_spool") or hud._slot_spool_button.disabled):
		problem = "The phone's keys changed: %s | %s | %s" % [hud._zero_button.text, hud._dome_button.text, hud._slot_spool_button.text]
	_free(hud)
	return problem


func _bram_and_the_jobs_keep_their_rows_and_work() -> String:
	var hud: FieldPhoneHUD = _hud()
	var pressed: Array[String] = []
	hud.trade_pressed.connect(func() -> void: pressed.append("trade"))
	hud.zero_steering_pressed.connect(func() -> void: pressed.append("zero"))
	hud.buy_standard_pressed.connect(func(id: String) -> void: pressed.append(id))
	hud.wheel_service_pressed.connect(func() -> void: pressed.append("wheels"))
	hud.accept_job_pressed.connect(func(i: int) -> void: pressed.append("job%d" % i))
	var standards: Array[Dictionary] = [{"id": "a", "text": "BUY A", "disabled": false}]
	var offers: Array[Dictionary] = [{"text": "Recal", "disabled": false}]
	var empty: Array[Dictionary] = []
	hud._process(0.0)
	var zero_key: String = "[%s]" % Controls.short_prompt(&"rover_zero_steering")
	hud.show_bram("Treads for ore.", 6, 9, false)
	hud.show_standards(standards, "")
	hud.show_wheel_service("Wheel nuts due", true)
	hud.show_jobs(PackedStringArray(["Dome seal check"]), offers, "")
	hud.set_molt("SILK READY")
	var problem: String = ""
	var accept: Button = hud._jobs_box.get_child(1) as Button
	if not hud._bram_panel.visible or hud._bram_label.text != "BRAM: Treads for ore.":
		problem = "Bram's line must show."
	elif hud._trade_button.text != "TRADE 6 ORE: WIDE TREADS  [%s]" % Controls.short_prompt(&"interact"):
		problem = "Bram's trade key changed: %s" % hud._trade_button.text
	elif hud._zero_button.text != "ZERO STEERING  " + zero_key:
		problem = "The zero key must end in its prompt: %s" % hud._zero_button.text
	elif (hud._standards_box.get_child(0) as Button).theme_type_variation != ScopeTheme.PHONE_KEY:
		problem = "Bram's stock must be phone keys."
	elif hud._wheels_button.text != "Tractor grade: Ungraded\nWheel nuts due  [%s]" % Controls.short_prompt(&"wheel_service") \
			or hud._wheels_button.theme_type_variation != ScopeTheme.PHONE_KEY:
		problem = "The wheel key changed: %s" % hud._wheels_button.text
	elif not hud._molt_label.visible or hud._molt_label.text != "SILK READY":
		problem = "The molt row must show its text."
	elif (hud._jobs_box.get_child(0) as Label).text != "Dome seal check" or accept.text != "ACCEPT Recal" + ("" if Controls.shown_pad() else "  [%s]" % Controls.key_label(&"accept_job_1")) \
			or accept.theme_type_variation != ScopeTheme.PHONE_KEY:
		problem = "The job list changed."
	else:
		hud._trade_button.pressed.emit()
		hud._zero_button.pressed.emit()
		(hud._standards_box.get_child(0) as Button).pressed.emit()
		hud._wheels_button.pressed.emit()
		accept.pressed.emit()
		if pressed != ["trade", "zero", "a", "wheels", "job0"]:
			problem = "Keys must still send their signals: %s" % [pressed]
	# show_jobs queue_frees the old rows; free them now so the test leaves no orphans.
	for old: Node in hud._jobs_box.get_children():
		hud._jobs_box.remove_child(old)
		old.free()
	hud.show_jobs(PackedStringArray(), empty, "No offers today")
	if problem == "" and ((hud._jobs_box.get_child(0) as Label).text != "No offers today" \
			or (hud._jobs_box.get_child(0) as Label).get_theme_color("font_color") != ScopeTheme.CARD_INK_MUTED):
		problem = "The jobs note must be a muted caption."
	hud.hide_bram()
	if problem == "" and hud._bram_panel.visible:
		problem = "Leaving Bram's bay must hide his panel."
	_free(hud)
	return problem


## playtest.md #4: a Trusted phone (every row and line filled, tunnel speed included)
## must fit a 1920x1080 viewport, with room left for the log.
func _full_trusted_phone_fits_1080() -> String:
	var holder := Control.new()
	holder.size = Vector2(1920, 1080)
	(Engine.get_main_loop() as SceneTree).root.add_child(holder)
	var hud: FieldPhoneHUD = HudScene.instantiate() as FieldPhoneHUD
	holder.add_child(hud)
	hud.set_clock("DAY 12  14:30")
	hud.set_credits(12345)
	hud.configure("OPTICAL SILK RELAY", 0.5, 0.8)
	hud.set_uplink(true, 0.9, 171.0)
	hud.set_speed(3.4)
	hud.set_drift(1.2, 1)
	hud.set_relay(true, true, "2 (1 DAMAGED)", true, "Gossamer link: stuttering", false)
	hud.set_encoder_wrap(true, true)
	hud.set_credibility("TRUSTED (120)", "CONTRACT: Deliver 3 gauge sets to the Foundry by day 14", "Lab bench certified, Tier 1 standards open")
	hud.set_gauge_set("GAUGE SET: 2 of 3 certified")
	hud.set_molt("SILK READY: take it from the tank")
	hud.set_lights(true)
	hud.set_ore(14)
	hud.show_wheel_service("WHEELS: service due in 2 days", true)
	hud.set_loom("")
	var standards: Array[Dictionary] = [
		{ "id": "a", "text": "BUY STANDARD A  (200 CR, 3 ore)", "disabled": false },
		{ "id": "b", "text": "BUY STANDARD B  (400 CR, 6 ore)", "disabled": true },
		{ "id": "c", "text": "BUY STUDS  (50 CR)", "disabled": false },
	]
	hud.show_standards(standards, "")
	var offers: Array[Dictionary] = []
	for i: int in 5:
		offers.append({ "text": "JOB %d: haul %d crates to the Foundry, pays %d CR" % [i, i + 2, 300 + i], "disabled": i > 2, "tooltip": "" })
	hud.show_jobs(PackedStringArray(["ACTIVE: Deliver 3 gauge sets", "ACTIVE: Calibrate the relay"]), offers, "", "Next job slot opens at 18:00")
	for i: int in 8:
		hud.push_log("Log line %d: tilled a cell and logged a long enough message to wrap" % i)
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	for _i: int in 6:
		await tree.process_frame
	var bezel: Control = hud.get_node("Bezel")
	var log_label: Label = hud.get_node("%LogLabel")
	var relay_label: Label = hud.get_node("%RelayStatusLabel")
	var settled_h: float = bezel.size.y
	var runs_before: int = hud._fit_runs
	for _i: int in 3:
		await tree.process_frame
	var rect: Rect2 = bezel.get_global_rect()
	var entries: PackedStringArray = log_label.text.split("\n")
	var problem: String = ""
	if rect.position.y < 0.0 or rect.end.y > 1080.0 or rect.position.x < 0.0 or rect.end.x > 1920.0:
		problem = "Full Trusted phone spills outside 1920x1080: %s (log h %.0f entries %d, jobs h %.0f, content min %.0f)" % [str(rect), log_label.size.y, entries.size(), (hud.find_child("JobsScroll", true, false) as Control).size.y, bezel.get_combined_minimum_size().y]
	elif entries.size() < 3 or not entries[0].begins_with("Log line 7"):
		problem = "Log must keep at least 3 entries, newest first (got %d, first '%s')" % [entries.size(), entries[0]]
	elif not is_equal_approx(settled_h, bezel.size.y):
		problem = "The fit must settle, not keep changing the phone height (%.0f then %.0f)" % [settled_h, bezel.size.y]
	elif hud._fit_runs != runs_before:
		problem = "The fit must stop refitting once settled (%d extra runs)" % (hud._fit_runs - runs_before)
	elif not relay_label.tooltip_text.contains("stuttering"):
		problem = "A trimmed relay line must keep its full text in the tooltip"
	if problem == "":
		holder.size = Vector2(1920, 3000)
		for _i: int in 6:
			await tree.process_frame
		if log_label.text.split("\n").size() != 8:
			problem = "A roomy screen must restore all 8 log entries"
	if problem != "":
		var wide: PackedStringArray = []
		for c: Node in hud.find_children("*", "Control", true, false):
			var m: float = (c as Control).get_combined_minimum_size().x
			if m > 400.0:
				wide.append("%s %.0f" % [c.name, m])
		problem += " wide: " + ", ".join(wide)
		var rows: PackedStringArray = []
		for c: Node in hud.get_node("Bezel/Screen/Content").get_children():
			if c is Control and (c as Control).visible:
				rows.append("%s %.0f" % [c.name, (c as Control).size.y])
		problem += " rows: " + ", ".join(rows)
	holder.remove_child(hud)
	hud.free()
	tree.root.remove_child(holder)
	holder.free()
	return problem


func test_speed_formats_reverse_and_clears_when_the_rover_is_away() -> String:
	return await _own(_speed_formats_reverse_and_clears_when_the_rover_is_away)

func test_tunnel_phone_refreshes_speed_before_draw() -> String:
	return await _own(_tunnel_phone_refreshes_speed_before_draw)

func test_the_phone_uses_the_scope_theme() -> String:
	return await _own(_the_phone_uses_the_scope_theme)

func test_the_cards_are_cream_with_dark_ink_and_a_state_chip() -> String:
	return await _own(_the_cards_are_cream_with_dark_ink_and_a_state_chip)

func test_the_case_is_the_same_size_and_the_other_keys_still_work() -> String:
	return await _own(_the_case_is_the_same_size_and_the_other_keys_still_work)

func test_every_row_the_phone_showed_is_still_there() -> String:
	return await _own(_every_row_the_phone_showed_is_still_there)

func test_bram_and_the_jobs_keep_their_rows_and_work() -> String:
	return await _own(_bram_and_the_jobs_keep_their_rows_and_work)

func test_full_trusted_phone_fits_1080() -> String:
	return await _own(_full_trusted_phone_fits_1080)
