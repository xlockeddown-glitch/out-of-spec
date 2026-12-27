class_name FieldPhoneHUD
extends Control
## Right-side handheld field phone. Presentation only: renders state handed to
## it and emits intent signals. No gameplay rules live here.
## Its own device in the Meridiani Scope family (ScopeTheme): a putty case with a
## terracotta band around dark glass, the same rows and keys as before.

signal zero_steering_pressed
signal slot_spool_pressed
signal wrap_encoder_pressed
signal enter_dome_pressed
signal loom_pressed
signal trade_pressed
signal wheel_service_pressed
signal fuel_can_pressed
## A Tier 1 standard's buy button (milestone 3a).
signal buy_standard_pressed(standard_id: String)
## An ACCEPT button on the job board (paid calibration jobs).
signal accept_job_pressed(index: int)

## How big the phone is, as a fraction of its original size. Fonts, fixed
## sizes, margins and the width all follow this one number.
const PHONE_SCALE: float = 0.8 # [PLACEHOLDER] Ryan: 20 % smaller
## The phone's width on the screen before PHONE_SCALE (0.32 of the screen).
const BASE_WIDTH_FRACTION: float = 0.32
## Where the phone starts, as a fraction of the width of a 16:9 screen (left_anchor() for others).
const LEFT_ANCHOR: float = 1.0 - BASE_WIDTH_FRACTION * PHONE_SCALE
const MAX_LOG_LINES: int = 8
## The most lines kept while the phone is put away; the badge stops counting at 99 too. [PLACEHOLDER]
const MAX_UNREAD_LINES: int = 99
## [PLACEHOLDER] What the phone's terms mean, for a tooltip (a mouse) and the controls
## guide's TERMS group (a pad cannot hover). Each is one short line.
const DRIFT_TERM: String = "Steering drift: how far the steering reads from true. %s zeroes it."
const MPE_TERM: String = "MPE: the maximum permissible error, the limit."
const ACCEPT_TERM: String = "ACCEPT: the tighter limit a job needs to pass."
const CRED_TERM: String = "CRED: the lab's credibility. It opens jobs and contracts."
## What can change the Drift Exposure line: its tier, or a rover, tank, plot, robot or standard
## that counts towards it. So a host's phone and a joining guest's say the same.
const EXPOSURE_SIGNALS: Array[StringName] = [&"drift_exposure_changed", &"farm_loaded", &"rovers_changed",
	&"enclosures_changed", &"crops_changed", &"robots_changed", &"upgrades_changed", &"oirm_changed", &"quests_changed", &"certainty_changed"]
## [PLACEHOLDER] Before an opening quest that is guided with nothing pinned, where a pin says PINNED.
const NEXT: String = "NEXT"
const EXPOSURE_TERM: String = "DRIFT: how much of the farm rests on instruments that are overdue or recalled."
## Tallest the job list grows before it scrolls, px.
const JOBS_MAX_HEIGHT: float = 130.0 # before PHONE_SCALE; [PLACEHOLDER] five offers scroll
## The dispatch log keeps room for six lines while the job list can still shrink, px (before PHONE_SCALE).
const LOG_MIN_HEIGHT: float = 188.0 # [PLACEHOLDER]
## Where everything has shrunk and the phone is still too tall (a larger text size), these go, in this
## order: what says nothing about the farm, then the Loom's key, which the keyboard and the actions menu have too.
const TRIMMINGS: Array[NodePath] = [^"Title", ^"Sep1", ^"Sep2", ^"LoomButton"]
## Two whole lines of the job list, px (before PHONE_SCALE).
const SCROLL_MIN_HEIGHT: float = 44.0
## [PLACEHOLDER] A full right-stick push scrolls the dispatch log this fast, px per second.
const LOG_STICK_SPEED: float = 600.0
const TIGHT_SEPARATION: int = 4
const COLOR_BAR_ON := DriftingSensor.COLOR_IN_BAND
const COLOR_BAR_OFF := ScopeTheme.GLASS_LINE
const COLOR_OK := DriftingSensor.COLOR_IN_BAND
const COLOR_WARN := DriftingSensor.COLOR_GUARDBAND
const COLOR_FAIL := DriftingSensor.COLOR_OUT_OF_TOLERANCE

var _log_lines: PackedStringArray = []
var _log_capacity: int = MAX_LOG_LINES
var _log_scroll_anchor: int = 0
var _log_scroll_origin: float = 0.0
var _log_scroll_kept: int = 0
var _log_scroll_restore_pending: bool = false
## The fraction of a pixel the stick scroll has not applied yet.
var _log_stick_carry: float = 0.0
## Bram's Tier 1 buttons, built in code under the trade button.
var _standards_box: VBoxContainer
## The offer ids the standard buttons were built for.
var _standard_ids: PackedStringArray = []
var _wheels_button: Button
var _fuel_can_button: Button
var _loom_button: Button
## Lab credibility band, a row under the clock, built in code.
var _credibility_label: Label
var _exposure_label: Label
## What Certainty Plus says, over the exposure line and never in place of it.
var _certainty_label: Label
## The Long Recal's one line (RecoveryChain.phone_text), under Drift Exposure; hidden with none.
var _recal_label: Label
## The pinned open quest's title and current step under the clock row; hidden when none.
var _pinned_label: Label
## The molt, once Husbandry shows it on the phone; hidden until then.
var _molt_label: Label
## "STORM TOMORROW" / "STORM TODAY" (StormForecast.badge_text); hidden when no storm is near.
var _storm_badge_label: Label
## "BUILD MODE: ..." while structures are being placed. Hidden when build mode is off.
var _build_label: Label
## Amber, like the other warnings on the phone [PLACEHOLDER].
const STORM_BADGE_COLOR := Color(0.85, 0.52, 0.10) # [PLACEHOLDER]
## "LIGHTS: LOW" or "LIGHTS: ON" in the tunnels; hidden elsewhere.
var _lights_label: Label
var _battery_label: Label
var _fuel_label: Label
## "GAUGE SET n/81" once a reference block is found; hidden until then.
var _gauge_label: Label
## Accepted jobs and today's offers, under the credibility row.
var _jobs_box: VBoxContainer
## Holds _jobs_box; scrolls when the jobs are taller than JOBS_MAX_HEIGHT.
var _jobs_scroll: ScrollContainer
var _jobs_cap: float = INF
var _fit_queued: bool = false
var _fit_passes: int = 0
## Far more than a settling phone needs (a handful); only an endless one gets here.
const MAX_FITS_A_FRAME: int = 24
## Under this height, a larger text size, Bram's shop has the steering drift's place too.
const ROOMY_PX: float = 1000.0
var _fit_frame: int = -1
var _fits_this_frame: int = 0
var _fit_runs: int = 0 # for tests: how often the fit has run
var _log_scroll: ScrollContainer
var _last_fit_height: float = 0.0
@onready var _bezel: Control = $Bezel
## The state chip on the drift card, and its three styles (one per band colour), built once.
var _drift_card: Control
var _status_chip: PanelContainer
var _status_color: Color = COLOR_OK
var _chip_styles: Dictionary[Color, StyleBoxFlat] = {}

@onready var _bars: Array[ColorRect] = [%Bar1, %Bar2, %Bar3, %Bar4]
@onready var _relay_label: Label = %RelayLabel
@onready var _link_label: Label = %LinkLabel
@onready var _lag_label: Label = %LagLabel
@onready var _speed_label: Label = %SpeedLabel
@onready var _drift_value: Label = %DriftValue
## What set_drift was last given, so a tag coming off shows it again.
var _drift_shown: Array = []
@onready var _tolerance_label: Label = %ToleranceLabel
@onready var _status_label: Label = %StatusLabel
@onready var _zero_button: Button = %ZeroButton
@onready var _log_label: Label = %LogLabel
@onready var _relay_status_label: Label = %RelayStatusLabel
@onready var _spool_label: Label = %SpoolLabel
@onready var _slot_spool_button: Button = %SlotSpoolButton
@onready var _wrap_encoder_button: Button = %WrapEncoderButton
@onready var _dome_button: Button = %DomeButton
@onready var _clock_label: Label = %ClockLabel
var _clock_cause: String = ""
var _clock_check_msec: int = 0
var _clock_noted_day: int = -1
var _glitch_label: Label
@onready var _clock_size: int = _clock_label.get_theme_font_size(&"font_size")
@onready var _credits_label: Label = %CreditsLabel
@onready var _ore_label: Label = %OreLabel
@onready var _bram_scroll: ScrollContainer = %BramScroll
@onready var _bram_panel: VBoxContainer = %BramPanel
@onready var _bram_label: Label = %BramLabel
@onready var _trade_button: Button = %TradeButton


## A size in px at the phone's scale.
static func scaled(base: float) -> float:
	return roundf(base * PHONE_SCALE)


## The key or button in each button's brackets follows the device in use.
## Only the key text changes, never a button's size: Controls.short_prompt is
## never longer than a button can hold.
var _keys_pad: bool = false
var _keys_known: bool = false
## What Bram's buttons were last told, so a device switch can redraw their text.
var _trade_cost: int = 0
var _trade_owned: bool = false
var _trade_told: bool = false
var _wheels_text: String = ""
var _wheels_due: bool = false
## What the Loom button and the jobs were last told, for the same redraw.
var _loom_problem: String = ""
var _jobs_told: bool = false
var _jobs_active: PackedStringArray = []
var _jobs_offers: Array[Dictionary] = []
var _jobs_note: String = ""
var _jobs_slot_note: String = ""


const Strip: GDScript = preload("res://scripts/ui/phone_strip.gd")
var strip: Strip
var put_away: bool = false
var _phone_key: Button
var _messages_key: Button
var _message := ScopeTheme.label("", ScopeTheme.INK, 16)
var _season := ScopeTheme.label("", ScopeTheme.INK_MUTED, 15)
var _attention := Timer.new()
var _shortcuts := HBoxContainer.new()
var _readings := VBoxContainer.new()
var _compact: bool = false
var _driving: bool = true
var _link_warning: bool
var _silk_warning: bool
var _has_spools: bool
var _linked: bool
var _low_battery: bool
var _low_fuel: bool
## The fuel gauge is tagged out: its row reads "--" and stays up with the power card on.
var _fuel_tagged: bool
var _battery_color: Color
var _fuel_color: Color
var _slide: Tween
var _replaying: bool
var _job_buttons: Dictionary[int, Button] = {}
var _job_requested: bool
var _offer: StringName
var _offer_id: String
var _alerts: PackedStringArray = []
var _letter: Dictionary = {}
var _on_letters: Callable
## The first board, exposure tier and molt line seen on a farm are the starting point, not news.
var _jobs_seen: bool
var _jobs_known: PackedStringArray = []
var _exposure_seen: int = -1
var _molt_seen: bool
var _molt_told: String
var _build_told: PackedStringArray = []
## The way back in the Olympus tube. It changes with every metre, so it is a reading and never news.
var _way: String


func _shortcut(words: String, act: Callable) -> Button:
	var key: Button = ScopeTheme.button(words, 16)
	key.theme_type_variation = ScopeTheme.PHONE_KEY
	key.add_theme_font_override(&"font", ScopeTheme.body_font())
	key.focus_mode = FOCUS_NONE
	key.pressed.connect(act)
	_shortcuts.add_child(key)
	return key


func _make_strip() -> void:
	strip = Strip.new()
	add_child(_shortcuts)
	_shortcuts.set_anchors_preset(PRESET_TOP_RIGHT)
	_shortcuts.grow_horizontal = GROW_DIRECTION_BEGIN
	_shortcuts.offset_right = -32
	_shortcuts.offset_top = 12
	_shortcut("PUT AWAY", _toggle)
	_phone_key = _shortcut("PHONE", SettingsRows.open_phone.bind(self))
	_messages_key = _shortcut("MESSAGES", MessagesUI.open_for.bind(self))
	_credibility_label.add_sibling(_season)
	_season.add_sibling(_message)
	_message.max_lines_visible = 2
	_message.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_attention.one_shot = true
	add_child(_attention)
	_attention.timeout.connect(_show_log)
	GameSettings.bus().cards_changed.connect(_cards)
	_on_letters = _latest.bind(true)
	GameState.letters_changed.connect(_on_letters)
	GameClock.day_started.connect(_forecast.unbind(1))
	_cards()
	add_child(strip)
	strip.opened.connect(_toggle)
	GameSettings.bus().phone_changed.connect(_switch)
	_switch(false)


## Runs before any row is read again, so the new farm is not measured against the old one.
func _forget_farm() -> void:
	_letter = {}
	_jobs_seen = false
	_jobs_known = PackedStringArray()
	_exposure_seen = -1
	_molt_seen = false
	_molt_told = ""
	_build_told.clear()


## A loaded farm has no unread news from the previous one.
func _on_farm_loaded() -> void:
	finish_offer(_offer)
	_attention.stop()
	_cards()
	strip.clear()


func _cards() -> void:
	_refresh_pinned()
	_forecast()
	_latest()
	_show_jobs()
	_show_log()
	_battery_label.visible = not _battery_label.text.ends_with("--") and (_low_battery or GameSettings.phone_card("power"))
	# A level that ends in "?" (the gauge is overdue) stays up even with the power card off:
	# a reading the player cannot trust is not one to hide.
	_fuel_label.visible = (_fuel_tagged and GameSettings.phone_card("power")) or not _fuel_label.text.ends_with("--") and (_low_fuel or GameSettings.phone_card("power") or _fuel_label.text.ends_with("?"))


func _forecast() -> void:
	_season.text = String(Weather.season_for_day(GameClock.get_day_index())).capitalize()
	_season.visible = GameSettings.phone_card("weather") and not _storm_badge_label.visible


func _latest(arrived: bool = false) -> void:
	var letters: Array[Dictionary] = Letters.of(GameState, GameState.local_player_id)
	var latest: Dictionary = letters[0] if not letters.is_empty() else {}
	if arrived and put_away and not latest.is_empty() and latest != _letter:
		strip.notify_line(latest.who, PlayerText.glue(latest.text))
	_letter = latest
	_messages_key.visible = GameSettings.phone_card("messages")
	_message.visible = _messages_key.visible and not letters.is_empty()
	if _message.visible:
		_message.text = PlayerText.glue("%s: %s" % [letters[0].who, letters[0].text])


func _show_jobs() -> void:
	var choices: bool = _jobs_offers.any(func(job: Dictionary) -> bool: return not job.disabled)
	# A numbered offer can be requested even while the shop has the screen.
	var board: bool = not _bram_scroll.visible and (GameSettings.phone_card("jobs") or choices or not _jobs_active.is_empty())
	_jobs_scroll.visible = _jobs_box.get_child_count() > 0 and (_job_requested or board)


func _show_log() -> void:
	_log_scroll.get_parent().get_parent().visible = not _log_lines.is_empty() and (GameSettings.phone_card("log") or not _attention.is_stopped())


func _toggle() -> void:
	if is_visible_in_tree() and not PlaytestNotes.is_typing() and not QuestsUI.other_panel_open(get_tree()):
		GameSettings.toggle_phone()


# Borrow the phone for one offer. The menu and camera follow the same visible
# state as Home, but only a player press ever writes a preference.
func _show_offer(kind: StringName, id: String = "") -> void:
	if not put_away and GameSettings.bus().offer_phone != self:
		return
	_offer = kind
	_offer_id = id
	GameSettings.bus().offer_phone = self
	GameSettings.bus().phone_changed.emit()


## `id` names which of two offers of one kind is ending; "" ends whatever is open.
func finish_offer(kind: StringName, id: String = "") -> void:
	if kind == _offer and (id == "" or id == _offer_id) and GameSettings.bus().offer_phone == self:
		GameSettings.bus().offer_phone = null
		GameSettings.bus().phone_changed.emit()


func follow_sheet(sheet: OfferSheet) -> void:
	var id: String = str(sheet.get_instance_id())
	if sheet.visible:
		_show_offer(&"sheet", id)
	else:
		finish_offer(&"sheet", id)


func _switch(animate: bool = true) -> void:
	if GameSettings.bus().offer_phone != self:
		_offer = &""
	put_away = GameSettings.put_away()
	_bezel.visible = not put_away
	$Band.visible = not put_away
	_shortcuts.visible = not put_away
	mouse_filter = MOUSE_FILTER_IGNORE if put_away else MOUSE_FILTER_STOP
	strip.visible = put_away
	_job_requested = false
	_show_jobs()
	# Old slips go first, so an alert that began while the phone was out still shows on the watch.
	strip.clear()
	_refresh_strip()
	if not put_away:
		_log_scroll_anchor = 0
		_log_scroll.scroll_vertical = 0
		_draw_log()
		_queue_fit_to_viewport()
	if _slide:
		_slide.kill()
		_slide = null
	_slide_by(0.0)
	if animate and not GameSettings.reduced_effects():
		_slide = create_tween()
		_slide.tween_method(_slide_by, 22.0, 0.0, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


# Keep the original insets while the glass settles to its new minimum size.
func _slide_by(px: float) -> void:
	position.x += px - offset_left


func _refresh_strip() -> void:
	if _storm_badge_label == null:
		return  # the rows are not built yet
	# Most urgent first: what goes wrong under the wheels now, then what is due, then the forecast.
	var alerts: PackedStringArray = []
	var storm: String = _storm_badge_label.text if _storm_badge_label.visible else ""
	var storm_later: bool = storm == PlayerText.glue(StormForecast.BADGE_TOMORROW)
	# With reduced effects the wheel never swaps: the line only says the encoder is due, all day long.
	var glitch: String = _glitch_label.text if _glitch_label != null and _glitch_label.visible else ""
	if glitch != "" and not GameSettings.reduced_effects(): alerts.append(glitch)
	if _status_color == COLOR_FAIL: alerts.append("Steering out of tolerance")
	if _link_warning: alerts.append("Link blocked")
	if _low_battery: alerts.append("Low battery")
	if _low_fuel: alerts.append("Low fuel")
	if storm != "" and not storm_later: alerts.append(storm)
	if _status_color == COLOR_WARN: alerts.append("Steering near its limit")
	elif _status_label.text == TagOut.TAG: alerts.append("Steering tagged out")
	if _silk_warning: alerts.append("Silk worn")
	if glitch != "" and GameSettings.reduced_effects(): alerts.append(glitch)
	if _recal_label.visible: alerts.append(_recal_label.text)
	if storm_later: alerts.append(storm)
	if not put_away:
		# A warning that went away while the phone was out may be told again when it returns.
		var standing: PackedStringArray = []
		for alert: String in _alerts:
			if alerts.has(alert): standing.append(alert)
		_alerts = standing
		return
	for alert: String in alerts:
		if not _alerts.has(alert): strip.notify_line("Alert", alert, true)
	_alerts = alerts
	var offers: PackedStringArray = []
	if _bram_scroll.visible:
		offers.append("Bram")
		if _wheels_due: offers.append("wheels")
		if _fuel_can_button.visible: offers.append("fuel can")
		if _standard_ids.size() > int(_standard_ids.has("ice_studs")): offers.append("standards")
	if _jobs_offers.any(func(job: Dictionary) -> bool: return not job.disabled): offers.append("Jobs")
	if not _slot_spool_button.disabled: offers.append("Silk spool")
	if _wrap_encoder_button.visible and not _wrap_encoder_button.disabled: offers.append("Wrap")
	var key: String = Controls.short_prompt(&"phone_toggle")
	if key == Controls.SHORT_MENU: key = ActionsMenuUI.CHORD_TEXT
	var job: String = ""
	if not _jobs_active.is_empty():
		job = PlayerText.glue(("%d jobs: " % _jobs_active.size() if _jobs_active.size() > 1 else "") + _jobs_active[0])
	var pinned: String = _pinned_label.text if _pinned_label != null and _pinned_label.visible else ""
	# One line for the goal: the pinned step, or else the job under way. The second line takes turns.
	var next: String = pinned if pinned != "" else job
	var others: PackedStringArray = []
	if pinned != "" and job != "": others.append(job)
	if _driving and zero_steering_pressed.has_connections(): others.append(_zero_button.text.replace("  ", " "))
	if not _dome_button.disabled and enter_dome_pressed.has_connections(): others.append(_dome_button.text.replace("  ", " "))
	var lights: String = _lights_label.text if _lights_label != null and _lights_label.visible else ""
	var warning: String = alerts[0] if not alerts.is_empty() else ""
	if alerts.size() > 1:
		warning = "%d warnings: %s" % [alerts.size(), warning]
	var dusty: bool = Weather.storm_on(GameState.world_seed, GameClock.get_day_index())
	if _way != "" and lights != "": others.append(lights)
	strip.tell(_clock_label.text, _credits_label.text, dusty, next, warning, ", ".join(offers), key, _way if _way != "" else lights, others, _way != "")
	_watch_readings()


func _watch_readings() -> void:
	if not put_away: return
	var level: int = [COLOR_OK, COLOR_WARN, COLOR_FAIL].find(_status_color)
	# The words stay as the phone shows them: EMPTY, +CAN, an overdue "?" and the tagged-out "--".
	var volts: String = _battery_label.text.trim_prefix("BATTERY  ")
	var liters: String = _fuel_label.text.trim_prefix("FUEL  ")
	strip.drive(_driving, _status_label.text, level, volts, liters)


## The scene has resolved shared keys (especially E) before asking to reveal a row. A key brings
## the phone out only for a row that can be pressed now; otherwise the key does what it always did.
func reveal(kind: StringName, index: int = 0) -> bool:
	if not put_away or not is_visible_in_tree() or PlaytestNotes.is_typing() or QuestsUI.other_panel_open(get_tree()):
		return false
	var target: Button
	match kind:
		&"spool": target = _slot_spool_button
		&"wrap": target = _wrap_encoder_button
		&"job": target = _job_buttons.get(index)
		&"trade": target = _trade_button
		&"wheels": target = _wheels_button
		&"can": target = _fuel_can_button
		&"buy":
			if index < _standards_box.get_child_count():
				target = _standards_box.get_child(index) as Button
	if target == null or not target.visible or target.disabled:
		return false
	var shop: bool = kind in [&"trade", &"wheels", &"can", &"buy"]
	if shop and not _bram_scroll.visible:
		return false
	_show_offer(kind, job_offer_id(index) if kind == &"job" else _standard_ids[index] if kind == &"buy" else "")
	if kind == &"job":
		_job_requested = true
		_show_jobs()
	if kind in [&"job", &"trade", &"wheels", &"can", &"buy"]:
		_focus_row(_jobs_scroll if kind == &"job" else _bram_scroll, target)
	return true


func _focus_row(scroll: ScrollContainer, row: Control) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if is_instance_valid(row) and row.is_visible_in_tree():
		scroll.ensure_control_visible(row)


func _process(delta: float) -> void:
	if not _keys_known or Controls.shown_pad() != _keys_pad:
		_refresh_keys()
	_commit_los()
	_scroll_log_stick(delta)


func _refresh_keys() -> void:
	_keys_known = true
	_keys_pad = Controls.shown_pad()
	_zero_button.text = "ZERO STEERING  [%s]" % Controls.short_prompt(&"rover_zero_steering")
	_dome_button.text = "ENTER DOME  [%s]" % Controls.short_prompt(&"swap_scene")
	_slot_spool_button.text = "INSTALL SILK SPOOL  [%s]" % Controls.short_prompt(&"install_spool")
	_wrap_encoder_button.text = "WRAP ENCODER  [%s]" % Controls.short_prompt(&"wrap_encoder")
	set_loom(_loom_problem)
	_refresh_pinned()
	if _jobs_told:
		show_jobs(_jobs_active, _jobs_offers, _jobs_note, _jobs_slot_note)
	# The drift tooltip names the zero key, so it follows the device with the buttons.
	_drift_value.tooltip_text = drift_term_text()
	if _trade_told:
		_draw_trade()
	if _wheels_button != null:
		_draw_wheels()
	if _fuel_can_button != null and _fuel_can_button.visible:
		_draw_fuel_can()


## Where the phone starts on a screen of `view` units, and panels beside it end. It is never wider
## than on a 16:9 screen of that height: the rest of a wide screen is for the world.
static func left_anchor(view: Vector2) -> float:
	var drawn: Vector2 = GameSettings.drawn_size()
	return 1.0 - (1.0 - LEFT_ANCHOR) * minf(1.0, view.y * drawn.x / maxf(1.0, view.x * drawn.y))


func _keep_width() -> void:
	anchor_left = left_anchor(get_viewport_rect().size)


## A font size at the phone's scale.
static func scaled_font(base: int) -> int:
	return roundi(base * PHONE_SCALE)


## Gives a key its text size at the phone's scale. The keys' pixel font draws nothing this
## small, so such a key takes the plain font instead.
static func _size_key(key: Button, base: int) -> void:
	key.add_theme_font_size_override(&"font_size", scaled_font(base))
	if not ScopeTheme.display_font_shows(scaled_font(base)):
		key.add_theme_font_override(&"font", ScopeTheme.body_font())


func _ready() -> void:
	_keep_width()
	get_viewport().size_changed.connect(_keep_width)
	theme = ScopeTheme.theme()
	_style_case()
	_refresh_keys()
	_scale_scene_nodes(self)
	# The relay line has its own row and wraps (never trimmed), so the whole status is
	# readable and a long one cannot widen the phone past the screen edge.
	_relay_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_relay_status_label.mouse_filter = Control.MOUSE_FILTER_PASS
	_relay_status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_relay_status_label.custom_minimum_size.x = scaled(60.0)
	# The spool, wrap and Loom buttons skip focus like the rest: each has its own key and an
	# actions-menu row (slice 355), named in its brackets by _refresh_keys.
	# The spool label is the long one on the shared row, so it takes more of the width than ENTER DOME.
	_slot_spool_button.size_flags_stretch_ratio = 1.35
	for button: Button in [_slot_spool_button, _wrap_encoder_button]:
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# The pixel font is too wide for the spool and dome keys to share a row on one
	# line each, so that pair keeps the plain font.
	for button: Button in [_slot_spool_button, _dome_button]:
		button.add_theme_font_override(&"font", ThemeDB.fallback_font)
	_drift_value.mouse_filter = Control.MOUSE_FILTER_PASS
	_tolerance_label.mouse_filter = Control.MOUSE_FILTER_PASS
	_tolerance_label.tooltip_text = MPE_TERM + "\n" + ACCEPT_TERM
	_zero_button.pressed.connect(func() -> void: zero_steering_pressed.emit())
	_slot_spool_button.pressed.connect(func() -> void: slot_spool_pressed.emit())
	_wrap_encoder_button.pressed.connect(func() -> void: wrap_encoder_pressed.emit())
	_dome_button.pressed.connect(func() -> void: enter_dome_pressed.emit())
	_loom_button = Button.new()
	_loom_button.name = "LoomButton"
	_loom_button.focus_mode = Control.FOCUS_NONE
	_loom_button.theme_type_variation = ScopeTheme.PHONE_KEY
	_loom_button.custom_minimum_size = Vector2(0, scaled(40.0))
	_size_key(_loom_button, 15)
	_loom_button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_loom_button.pressed.connect(func() -> void: loom_pressed.emit())
	var action_row: Node = _dome_button.get_parent()
	action_row.get_parent().add_child(_loom_button)
	action_row.get_parent().move_child(_loom_button, action_row.get_index() + 1)
	_trade_button.pressed.connect(func() -> void: trade_pressed.emit())
	# It wraps like the other keys here: one that can't would push the phone wider whenever
	# the shop's scroll bar shows.
	_trade_button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_wheels_button = Button.new()
	_wheels_button.name = "WheelServiceButton"
	_wheels_button.focus_mode = Control.FOCUS_NONE
	_wheels_button.theme_type_variation = ScopeTheme.PHONE_KEY
	_wheels_button.custom_minimum_size = Vector2(0, scaled(40.0))
	_size_key(_wheels_button, 15)
	_wheels_button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_wheels_button.pressed.connect(func() -> void: wheel_service_pressed.emit())
	_bram_panel.add_child(_wheels_button)
	_fuel_can_button = Button.new()
	_fuel_can_button.name = "FuelCanButton"
	_fuel_can_button.focus_mode = Control.FOCUS_NONE
	_fuel_can_button.theme_type_variation = ScopeTheme.PHONE_KEY
	_fuel_can_button.custom_minimum_size = Vector2(0, scaled(40.0))
	_size_key(_fuel_can_button, 15)
	_fuel_can_button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_fuel_can_button.pressed.connect(func() -> void: fuel_can_pressed.emit())
	_fuel_can_button.hide()
	_bram_panel.add_child(_fuel_can_button)
	for npc_id: String in ["bram", "lin"]:
		var talk := Button.new()
		talk.name = "Talk" + npc_id.capitalize()
		talk.text = "Talk to " + str(NpcMoods.definition(npc_id)["name"])
		talk.theme_type_variation = ScopeTheme.PHONE_KEY
		talk.custom_minimum_size.y = scaled(40.0)
		_size_key(talk, 15)
		talk.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		talk.focus_mode = Control.FOCUS_NONE
		talk.pressed.connect(func() -> void: ConversationUI.open_for(self, npc_id))
		_bram_panel.add_child(talk)

	_standards_box = VBoxContainer.new()
	_standards_box.name = "StandardsBox"
	_bram_panel.add_child(_standards_box)
	_log_label.text = ""
	_credibility_label = Label.new()
	_credibility_label.name = "CredibilityLabel"
	_credibility_label.mouse_filter = Control.MOUSE_FILTER_PASS
	_credibility_label.tooltip_text = CRED_TERM
	_credibility_label.add_theme_font_size_override("font_size", scaled_font(16))
	# A long contract line wraps rather than widening the phone off the screen.
	_credibility_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var clock_row: Node = _credits_label.get_parent()
	clock_row.get_parent().add_child(_credibility_label)
	clock_row.get_parent().move_child(_credibility_label, clock_row.get_index() + 1)
	_molt_label = _credibility_label.duplicate()
	_molt_label.name = "MoltLabel"
	_molt_label.hide()
	_credibility_label.add_sibling(_molt_label)
	_storm_badge_label = _credibility_label.duplicate()
	_storm_badge_label.name = "StormBadgeLabel"
	_storm_badge_label.add_theme_color_override("font_color", STORM_BADGE_COLOR)
	_storm_badge_label.hide()
	_credibility_label.add_sibling(_storm_badge_label)
	_build_label = _credibility_label.duplicate()
	_build_label.name = "BuildLabel"
	_build_label.hide()
	_credibility_label.add_sibling(_build_label)
	# The three live readings leave together when the tractor is elsewhere.
	_speed_label.add_sibling(_readings)
	_speed_label.reparent(_readings, false)
	_readings.hide()
	_battery_label = _speed_label.duplicate()
	_battery_label.name = "BatteryLabel"
	_battery_label.text = "BATTERY  --"
	_speed_label.add_sibling(_battery_label)
	_fuel_label = _speed_label.duplicate()
	_fuel_label.name = "FuelLabel"
	_fuel_label.text = "FUEL  --"
	_battery_label.add_sibling(_fuel_label)
	var reading_font: Font = ScopeTheme.display_font()
	for reading: Label in [_drift_value, _lag_label, _speed_label, _battery_label, _fuel_label]:
		reading.add_theme_font_override(&"font", reading_font)
	_lights_label = _credibility_label.duplicate()
	_lights_label.name = "LightsLabel"
	_lights_label.hide()
	_credibility_label.add_sibling(_lights_label)
	_gauge_label = _credibility_label.duplicate()
	_gauge_label.name = "GaugeSetLabel"
	_gauge_label.hide()
	_molt_label.add_sibling(_gauge_label)
	_pinned_label = _credibility_label.duplicate()
	_pinned_label.name = "PinnedQuestLabel"
	_pinned_label.hide()
	_pinned_label.add_theme_font_size_override("font_size", 18)
	clock_row.add_sibling(_pinned_label)
	_credibility_label.hide()
	_exposure_label = _credibility_label.duplicate()
	_exposure_label.name = "ExposureLabel"
	_exposure_label.tooltip_text = EXPOSURE_TERM
	_credibility_label.add_sibling(_exposure_label)
	_certainty_label = _credibility_label.duplicate()
	_certainty_label.name = "CertaintyLabel"
	_certainty_label.tooltip_text = CertaintyCase.line("phone_term")
	_certainty_label.add_theme_color_override(&"font_color", CertaintyUI.GREEN)
	_certainty_label.hide()
	_credibility_label.add_sibling(_certainty_label)
	_recal_label = _credibility_label.duplicate()
	_recal_label.name = "LongRecalLabel"
	_recal_label.tooltip_text = ""
	_recal_label.hide()
	_exposure_label.add_sibling(_recal_label)
	_jobs_box = VBoxContainer.new()
	_jobs_box.name = "JobsBox"
	_jobs_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_jobs_scroll = ScrollContainer.new()
	_jobs_scroll.name = "JobsScroll"
	_jobs_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_jobs_scroll.add_child(_jobs_box)
	clock_row.get_parent().add_child(_jobs_scroll)
	clock_row.get_parent().move_child(_jobs_scroll, _gauge_label.get_index() + 1)
	_jobs_box.minimum_size_changed.connect(_fit_jobs_scroll)
	_bram_panel.minimum_size_changed.connect(_queue_fit_to_viewport)
	resized.connect(_show_readings)
	resized.connect(_queue_fit_to_viewport)
	_bezel.get_node("Screen/Content").minimum_size_changed.connect(_queue_fit_to_viewport)
	_link_label.add_theme_color_override("font_color", ScopeTheme.INK_MUTED)
	_card_the_drift()
	_card_the_header()
	_card_the_log()
	_make_strip()
	_jobs_scroll.hide()
	_log_scroll.get_parent().get_parent().hide()
	_ore_label.hide()
	_spool_label.hide()
	_show_readings()
	GameState.quests_changed.connect(_refresh_pinned)
	GameState.quests_changed.connect(_refresh_loom)
	GameState.lab_xp_changed.connect(_refresh_loom)
	GameState.credibility_changed.connect(_on_credibility_changed)
	GameState.farm_loaded.connect(_forget_farm)
	for shown: StringName in EXPOSURE_SIGNALS:
		GameState.connect(shown, _refresh_exposure)
	GameState.recal_changed.connect(_refresh_exposure)
	GameState.calibration_recorded.connect(_on_calibration_recorded)
	GameState.tractor_job_changed.connect(_refresh_pinned)
	GameState.farm_loaded.connect(_refresh_loom)
	GameState.farm_loaded.connect(_on_farm_loaded)
	QuestPin.add_listener(_refresh_pinned)
	_refresh_pinned()
	_refresh_loom()
	_refresh_exposure()


func _exit_tree() -> void:
	if GameSettings.bus().offer_phone == self:
		GameSettings.bus().offer_phone = null
	QuestPin.remove_listener(_refresh_pinned)
	if GameState.quests_changed.is_connected(_refresh_pinned):
		GameState.quests_changed.disconnect(_refresh_pinned)
	if GameState.quests_changed.is_connected(_refresh_loom):
		GameState.quests_changed.disconnect(_refresh_loom)
	if GameState.lab_xp_changed.is_connected(_refresh_loom):
		GameState.lab_xp_changed.disconnect(_refresh_loom)
	if GameState.credibility_changed.is_connected(_on_credibility_changed):
		GameState.credibility_changed.disconnect(_on_credibility_changed)
	for shown: StringName in EXPOSURE_SIGNALS:
		if GameState.is_connected(shown, _refresh_exposure):
			GameState.disconnect(shown, _refresh_exposure)
	if GameState.recal_changed.is_connected(_refresh_exposure):
		GameState.recal_changed.disconnect(_refresh_exposure)
	if GameState.calibration_recorded.is_connected(_on_calibration_recorded):
		GameState.calibration_recorded.disconnect(_on_calibration_recorded)
	if GameState.farm_loaded.is_connected(_forget_farm):
		GameState.farm_loaded.disconnect(_forget_farm)
	if GameState.farm_loaded.is_connected(_on_farm_loaded):
		GameState.farm_loaded.disconnect(_on_farm_loaded)
	if GameState.tractor_job_changed.is_connected(_refresh_pinned):
		GameState.tractor_job_changed.disconnect(_refresh_pinned)
	if GameState.farm_loaded.is_connected(_refresh_loom):
		GameState.farm_loaded.disconnect(_refresh_loom)
	if _on_letters.is_valid() and GameState.letters_changed.is_connected(_on_letters):
		GameState.letters_changed.disconnect(_on_letters)


func _refresh_loom() -> void:
	set_loom(GameState.phone_loom_problem())


func set_loom(problem: String) -> void:
	_loom_problem = problem
	if _loom_button == null:
		return
	_loom_button.disabled = problem != ""
	_loom_button.text = "LOOM  [%s]" % Controls.short_prompt(&"open_loom") if problem == "" else "LOOM (%s)" % problem


func _on_credibility_changed(_points: int) -> void:
	_refresh_pinned()


## Shows the locally pinned quest's title and current step under the clock row, or in the first
## days the next opening quest's (QuestGuide.suggested), or hides the line when there is neither.
func _refresh_pinned() -> void:
	_find_step()
	_show_readings()
	_refresh_strip()


func _find_step() -> void:
	if _pinned_label == null:
		return
	var pinned_id: String = QuestGuide.guided(GameState, GameState.local_player_id)
	if pinned_id == "" or not GameSettings.phone_card("step"):
		_pinned_label.hide()
		return
	var lists: Dictionary = QuestLog.of(GameState, GameState.local_player_id)
	for row: Dictionary in lists.get(QuestLog.OPEN, []):
		if str(row.get("id", "")) == pinned_id:
			var step: String = QuestLog.step_text(row)
			_pinned_label.text = PlayerText.glue("%s: %s%s" % ["PINNED" if pinned_id == QuestPin.pinned() else NEXT, str(row.get("title", "")), "" if step == "" else " - " + step])
			_pinned_label.show()
			return
	_pinned_label.hide()


## The case and the glass carry the Scope styles. They are set as overrides (copies
## of the theme's, at the scene's original margins) so _scale_scene_nodes scales
## their margins with the rest; then the terracotta band goes across the top.
func _style_case() -> void:
	var bezel := get_node("Bezel") as PanelContainer
	var screen := get_node("Bezel/Screen") as PanelContainer
	var case_box := theme.get_stylebox(&"panel", ScopeTheme.PHONE_CASE).duplicate() as StyleBoxFlat
	case_box.set_content_margin(SIDE_TOP, 40.0)
	case_box.set_content_margin(SIDE_BOTTOM, 40.0)
	bezel.add_theme_stylebox_override(&"panel", case_box)
	screen.add_theme_stylebox_override(&"panel", theme.get_stylebox(&"panel", ScopeTheme.PHONE_GLASS).duplicate() as StyleBoxFlat)
	var band := PanelContainer.new()
	band.name = "Band"
	band.theme_type_variation = ScopeTheme.PHONE_BAND
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	band.set_anchors_preset(Control.PRESET_TOP_WIDE)
	band.offset_left = scaled(20.0 + 70.0)
	band.offset_right = -scaled(20.0 + 70.0)
	band.offset_top = scaled(20.0 + 14.0)
	band.offset_bottom = scaled(20.0 + 28.0)
	add_child(band)


## A cream card (ScopePhoneCard) with a VBox inside; margins are scaled by hand.
func _make_card(card_name: String) -> VBoxContainer:
	var card := PanelContainer.new()
	card.name = card_name
	card.theme_type_variation = ScopeTheme.PHONE_CARD
	var cream := theme.get_stylebox(&"panel", ScopeTheme.PHONE_CARD).duplicate() as StyleBoxFlat
	cream.set_content_margin_all(scaled(8.0))
	card.add_theme_stylebox_override(&"panel", cream)
	var rows := VBoxContainer.new()
	card.add_child(rows)
	return rows


func _ink(label: Label, color: Color = ScopeTheme.CARD_INK) -> void:
	label.add_theme_color_override(&"font_color", color)


## The drift reading sits on a cream card: the number big in dark ink, the state a
## coloured chip, the zero key outlined.
func _card_the_drift() -> void:
	var content: Node = _drift_value.get_parent()
	var first: Node = content.get_node("DriftCaption")
	var rows := _make_card("DriftCard")
	var card: Node = rows.get_parent()
	_drift_card = card as Control
	content.add_child(card)
	content.move_child(card, first.get_index())
	var chip := PanelContainer.new()
	chip.name = "StatusChip"
	chip.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	for state_color: Color in [COLOR_OK, COLOR_WARN, COLOR_FAIL, ScopeTheme.INK_MUTED]:
		_chip_styles[state_color] = _chip_style(state_color)
	chip.add_theme_stylebox_override(&"panel", _chip_styles[COLOR_OK])
	for node: Node in [first, _drift_value, _status_label, _tolerance_label, _zero_button]:
		node.reparent(rows, false)
	# The chip goes where the status label was.
	rows.add_child(chip)
	rows.move_child(chip, _status_label.get_index())
	_status_label.reparent(chip, false)
	_ink(first as Label, ScopeTheme.CARD_INK_MUTED)
	_ink(_drift_value)
	_ink(_tolerance_label, ScopeTheme.CARD_INK_MUTED)
	_status_label.add_theme_color_override(&"font_color", COLOR_OK)
	_status_chip = chip
	_zero_button.theme_type_variation = ScopeTheme.PHONE_KEY_OUTLINE


func _chip_style(state: Color) -> StyleBoxFlat:
	var style := ScopeTheme.state_chip_box(state)
	style.content_margin_left = scaled(12.0)
	style.content_margin_right = scaled(12.0)
	style.content_margin_top = scaled(2.0)
	style.content_margin_bottom = scaled(2.0)
	return style


## Day, time and credits on one cream card.
func _card_the_header() -> void:
	var row: Node = _credits_label.get_parent()
	var content: Node = row.get_parent()
	var rows := _make_card("HeaderCard")
	var card: Node = rows.get_parent()
	content.add_child(card)
	content.move_child(card, row.get_index())
	row.reparent(rows, false)
	_ink(_clock_label)
	_ink(_credits_label)


## The dispatch log on a cream card.
func _card_the_log() -> void:
	var caption: Node = _log_label.get_parent().get_node("LogCaption")
	var content: Node = _log_label.get_parent()
	var rows := _make_card("LogCard")
	var card := rows.get_parent() as Control
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(card)
	content.move_child(card, caption.get_index())
	caption.reparent(rows, false)
	_log_scroll = ScrollContainer.new()
	_log_scroll.name = "LogScroll"
	_log_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_log_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_log_scroll.custom_minimum_size.y = scaled(LOG_MIN_HEIGHT)
	rows.add_child(_log_scroll)
	_log_label.reparent(_log_scroll, false)
	_log_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_log_label.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_ink(caption as Label, ScopeTheme.CARD_INK_MUTED)
	_ink(_log_label)
	_log_label.add_theme_font_size_override("font_size", 16)


## Scales what the scene file sets by hand (written at the original size):
## fonts, fixed sizes, gaps, the bezel inset and the case margins.
func _scale_scene_nodes(node: Node) -> void:
	if node is Control:
		var control: Control = node
		if control.has_theme_font_size_override("font_size"):
			control.add_theme_font_size_override("font_size", scaled_font(control.get_theme_font_size("font_size")))
		control.custom_minimum_size = Vector2(scaled(control.custom_minimum_size.x), scaled(control.custom_minimum_size.y))
		if control.name == &"Bezel":
			control.offset_left = scaled(control.offset_left)
			control.offset_top = scaled(control.offset_top)
			control.offset_right = -scaled(-control.offset_right)
			control.offset_bottom = -scaled(-control.offset_bottom)
		if control.has_theme_constant_override("separation"):
			control.add_theme_constant_override("separation", roundi(scaled(control.get_theme_constant("separation"))))
		if control.has_theme_stylebox_override("panel"):
			# Copied first: the scene's style is shared by every phone.
			var box: StyleBox = control.get_theme_stylebox("panel").duplicate()
			for side: Side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
				box.set_content_margin(side, scaled(box.get_content_margin(side)))
			control.add_theme_stylebox_override("panel", box)
	for child: Node in node.get_children():
		_scale_scene_nodes(child)


## The drift line, with the live zero-steering key.
static func drift_term_text() -> String:
	return DRIFT_TERM % Controls.prompt(&"rover_zero_steering")


func configure(relay_name: String, mpe_deg: float, acceptance_ratio: float) -> void:
	_relay_label.text = relay_name
	_tolerance_label.text = PlayerText.glue("MPE ±%s°   ACCEPT ±%s° (%d %%)" % [
		SP811.number(mpe_deg, 2), SP811.number(mpe_deg * acceptance_ratio, 2), roundi(acceptance_ratio * 100.0)])


func set_uplink(has_los: bool, quality: float, lag_s: float) -> void:
	var lit: int = ceili(clampf(quality, 0.0, 1.0) * _bars.size())
	for i: int in _bars.size():
		_bars[i].color = COLOR_BAR_ON if i < lit else COLOR_BAR_OFF
	if not _linked or _link_warning == has_los:
		_linked = true
		_link_warning = not has_los
		_show_readings()
		_refresh_strip()
	var link: String = "LINK OK" if has_los else "LINK BLOCKED"
	if _link_label.text != link:
		_link_label.text = link
		_link_label.add_theme_color_override("font_color", COLOR_OK if has_los else COLOR_FAIL)
	_lag_label.text = "LAG  %d ms" % roundi(lag_s * 1000.0)


func set_speed(mps: float) -> void:
	var text: String = "SPEED  %.1f m/s" % absf(mps)
	if _speed_label.text != text:
		_speed_label.text = text
	_speed_label.visible = _driving and GameSettings.phone_card("tractor")
	if _speed_label.visible:
		_readings.show()


## The rover's battery sensor: `charge` is 0..1 (GameState.rover_charge). The pack's
## voltage is amber when low and red when nearly flat.
func set_battery(charge: float) -> void:
	var last: String = _battery_label.text
	_battery_label.text = "BATTERY  " + RoverBattery.text(RoverBattery.shown_voltage(charge))
	if RoverBattery.is_empty(charge):
		_battery_label.text += "  EMPTY"
	var color: Color = COLOR_OK
	match RoverBattery.band(charge):
		RoverBattery.WARN:
			color = COLOR_WARN
		RoverBattery.FAIL:
			color = COLOR_FAIL
	if color != _battery_color:
		_battery_color = color
		_battery_label.add_theme_color_override("font_color", color)
	_readings.show()
	_battery_label.visible = color != COLOR_OK or GameSettings.phone_card("power")
	if last != _battery_label.text: _watch_readings()
	if _low_battery != (color != COLOR_OK):
		_low_battery = color != COLOR_OK
		_refresh_strip()


## Slice 443: ENTER DOME is gray while the airlock would refuse, as for someone on foot.
func set_dome_usable(usable: bool) -> void:
	if _dome_button.disabled == usable:
		_dome_button.disabled = not usable


## No rover here to read.
func set_battery_away() -> void:
	_battery_color = Color.TRANSPARENT
	if _battery_label.text != "BATTERY  --":
		_battery_label.text = "BATTERY  --"
		_watch_readings()
	_battery_label.remove_theme_color_override("font_color")
	_battery_label.hide()
	if _low_battery:
		_low_battery = false
		_refresh_strip()


func set_fuel(liters: float, with_can: bool = false) -> void:
	var last: String = _fuel_label.text
	if GameState.is_tagged(GameState.FUEL_GAUGE_ID):
		set_fuel_away()
		_fuel_tagged = true
		_fuel_label.visible = GameSettings.phone_card("power")
		return
	_fuel_tagged = false
	_fuel_label.text = RoverFuel.fuel_row(liters, with_can)
	var gauge: DriftingSensor = GameState.get_sensor(GameState.FUEL_GAUGE_ID)
	if gauge != null and gauge.is_overdue(GameClock.get_day_index()):
		_fuel_label.text += " ?"
	var color: Color = COLOR_OK
	match RoverFuel.band(liters):
		RoverFuel.WARN:
			color = COLOR_WARN
		RoverFuel.FAIL:
			color = COLOR_FAIL
	if color != _fuel_color:
		_fuel_color = color
		_fuel_label.add_theme_color_override("font_color", color)
	_readings.show()
	# The "?" stays up with the power card off, on purpose: an overdue gauge is not to be trusted.
	_fuel_label.visible = color != COLOR_OK or GameSettings.phone_card("power") or _fuel_label.text.ends_with("?")
	if last != _fuel_label.text: _watch_readings()
	if _low_fuel != (color != COLOR_OK):
		_low_fuel = color != COLOR_OK
		_refresh_strip()


func set_fuel_away() -> void:
	_fuel_tagged = false
	_fuel_color = Color.TRANSPARENT
	if _fuel_label.text != "FUEL  --":
		_fuel_label.text = "FUEL  --"
		_watch_readings()
	_fuel_label.remove_theme_color_override("font_color")
	_fuel_label.hide()
	if _low_fuel:
		_low_fuel = false
		_refresh_strip()


## The rover is in the other scene, so there is no link or speed to show.
func set_rover_away() -> void:
	_los_pending = false
	_linked = false
	var was_blocked: bool = _link_warning
	_link_warning = false
	_readings.hide()
	set_driving(false)
	_link_label.text = "NO ROVER HERE"
	_link_label.add_theme_color_override("font_color", COLOR_WARN)
	_lag_label.text = "LAG  --"
	_speed_label.text = "SPEED  --"
	set_battery_away()
	set_fuel_away()
	if was_blocked:
		_refresh_strip()


## band is a DriftingSensor.Band value.
func set_drift(drift_deg: float, band: int) -> void:
	_drift_shown = [drift_deg, band]
	if GameState.is_tagged(GameState.STEERING_ID):
		_drift_value.text = TagOut.NO_READING
		_set_status(TagOut.TAG, ScopeTheme.INK_MUTED)
		return
	_drift_value.text = SP811.signed(drift_deg) + "°"
	match band:
		DriftingSensor.Band.IN_BAND:
			_set_status("IN TOLERANCE", COLOR_OK)
		DriftingSensor.Band.GUARDBAND:
			_set_status("IN GUARD BAND", COLOR_WARN)
		_:
			_set_status("OUT OF TOLERANCE", COLOR_FAIL)


func set_relay(slotted: bool, damaged: bool, spools: String, can_slot: bool, gossamer: String = "", gossamer_up: bool = true, silk_word: String = "") -> void:
	var base: String = "RELAY: STOCK" if not slotted \
			else "RELAY: DAMAGED SILK" if damaged else "RELAY: OPTICAL SILK"
	# The same word the dome's panel and the loom use: "tired" or "nearly spent" once it has faded.
	if slotted and silk_word in ["tired", "nearly spent"]:
		base += ", " + silk_word.to_upper()
	_relay_status_label.text = base if gossamer == "" else "%s · %s" % [base, gossamer]
	var color: Color = ScopeTheme.INK_MUTED if not slotted else COLOR_WARN if damaged else ScopeTheme.TEAL
	if gossamer != "" and not gossamer_up:
		color = COLOR_WARN
	_relay_status_label.tooltip_text = _relay_status_label.text
	_relay_status_label.add_theme_color_override("font_color", color)
	_spool_label.text = "SILK SPOOLS %s" % spools
	_slot_spool_button.disabled = not can_slot
	if not can_slot: finish_offer(&"spool")
	_silk_warning = color == COLOR_WARN or silk_word in ["tired", "nearly spent"]
	_has_spools = spools != "" and spools != "0"
	_show_readings()
	_refresh_strip()


func set_encoder_wrap(open: bool, has_spool: bool) -> void:
	_wrap_encoder_button.visible = open
	_wrap_encoder_button.disabled = not has_spool
	if not open or not has_spool: finish_offer(&"wrap")
	_refresh_strip()


## Slice 411: with the timebase (or enough else) overdue, the clock hedges.
func set_clock(text: String) -> void:
	var now: int = Time.get_ticks_msec()
	if now >= _clock_check_msec:
		_clock_check_msec = now + 500
		_hedge_for(str(Glitches.of(GameState, GameClock.get_day_index())["clock"]))
	var shown: String = text if _clock_cause == "" else Glitches.hedge(text)
	if _clock_label.text != shown:
		_clock_label.text = shown
		_refresh_strip()


func _hedge_for(cause: String) -> void:
	if cause == _clock_cause:
		return
	_clock_cause = cause
	_clock_label.mouse_filter = Control.MOUSE_FILTER_STOP
	_clock_label.tooltip_text = "" if cause == "" else Glitches.clock_note(GameState, cause)
	# The hedge is long: smaller, so the credits keep their place.
	_clock_label.add_theme_font_size_override(&"font_size", _clock_size if cause == "" else _clock_size - 5)
	if cause != "" and _clock_noted_day != GameClock.get_day_index():
		_clock_noted_day = GameClock.get_day_index()
		push_log(Glitches.clock_note(GameState, cause))


## The steering glitch's line under the clock; "" hides it.
func set_glitch(text: String) -> void:
	if _glitch_label == null:
		_glitch_label = Label.new()
		_glitch_label.name = "GlitchLabel"
		_glitch_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_glitch_label.add_theme_font_size_override(&"font_size", 20)
		_glitch_label.add_theme_color_override(&"font_color", Color(0.72, 0.13, 0.1))
		var row: Node = _clock_label.get_parent()
		row.add_sibling(_glitch_label)
	_glitch_label.text = text
	_glitch_label.visible = text != ""
	_refresh_strip()
	_queue_fit_to_viewport()


func set_credits(credits: int) -> void:
	_credits_label.text = "%s CR" % SP811.integer(credits)
	_refresh_strip()
	# On cream: dark ink, a deep red only when the lab is in debt.
	_credits_label.add_theme_color_override("font_color", ScopeTheme.CARD_ALERT if credits < 0 else ScopeTheme.CARD_INK)


## e.g. "TRUSTED, 40 % to ACCREDITED" from GameState.credibility_text(), and
## the open contract objective (GameState.contract_text()) on a second line.
## `lab` is the lab's level (GameState.lab_phone_text()), on a line between them.
func set_credibility(text: String, contract: String = "", lab: String = "") -> void:
	_credibility_label.visible = text != ""
	_credibility_label.text = PlayerText.glue("CRED: %s" % text + ("" if lab == "" else "\nLAB: " + lab) + ("" if contract == "" else "\n" + contract))


## A guest hears of a calibration this way: its tier may not have moved.
func _on_calibration_recorded(_record: Dictionary) -> void:
	_refresh_exposure()


func _refresh_exposure() -> void:
	_certainty_label.visible = GameState.certainty_stage == "subscribed"
	if _certainty_label.visible:
		_certainty_label.text = PlayerText.glue(CertaintyCase.line("phone_label") % [
			CertaintyCase.counted("count", CertaintyCase.stickered(GameState).size()), SP811.integer(CertaintyCase.price())])
	set_exposure(GameState.exposure_text())
	var recal: String = RecoveryChain.phone_text(GameState)
	_recal_label.visible = recal != ""
	_recal_label.text = PlayerText.glue(recal)
	_refresh_strip()
	# The same signal brings a tag going on or off.
	if not _drift_shown.is_empty():
		set_drift(_drift_shown[0], _drift_shown[1])


## Drift Exposure's tier and number (GameState.exposure_text()), under the credibility band.
func set_exposure(text: String) -> void:
	# Only a tier higher than the last one seen is news; the first look at a farm is not.
	var tier: int = GameState.exposure_tier
	if put_away and text != "" and _exposure_seen >= 0 and tier > _exposure_seen:
		_news(PlayerText.glue(text), true)
	_exposure_seen = tier
	_exposure_label.visible = text != ""
	_exposure_label.text = PlayerText.glue(text)
	_queue_fit_to_viewport()


## The gauge set's progress (GaugeSet.text), "" to hide the row.
func set_gauge_set(text: String) -> void:
	_gauge_label.visible = text != ""
	_gauge_label.text = PlayerText.glue(text)
	_queue_fit_to_viewport()


## The enclosure's molt, "" to hide the row. `way` says the row is the way back to the skylight instead.
func set_molt(text: String, way: bool = false) -> void:
	var shown: String = PlayerText.glue(text)
	# The webbing percent ticks all day; a pause, a ready spool or a molt is told once.
	var progress: bool = shown == "" or shown.begins_with("WEBBING  ")
	if not way and not _molt_seen:
		# The first line on a farm is where things stand, even an empty one or the row's old words.
		_molt_seen = true
		_molt_told = "" if progress else shown
	if _molt_label.text == shown and _molt_label.visible == (text != ""):
		return
	_molt_label.visible = text != ""
	_molt_label.text = shown
	var heading: String = shown if way else ""
	if _way != heading:
		_way = heading
		_refresh_strip()
	if not way:
		if put_away and not progress and shown != _molt_told:
			_news(shown)
		_molt_told = "" if progress else shown
	_queue_fit_to_viewport()


## Build mode's line (kind, cost, level, or the refusal). "" hides it. `why` is the refusal alone,
## "" when the ghost can stand there.
func set_build(text: String, why: String = "") -> void:
	if _build_label == null:
		return
	var shown: String = PlayerText.glue(text)
	if _build_label.text == shown and _build_label.visible == (text != ""):
		return
	_build_label.visible = text != ""
	_build_label.text = shown
	# Build mode's line follows the cursor. Each refusal is told once until the line clears, so
	# moving over rough ground does not repeat them.
	if shown == "":
		_build_told.clear()
	elif put_away and why != "" and not _build_told.has(shown):
		_build_told.append(shown)
		_news(why, true, "BUILD")
	_queue_fit_to_viewport()


## The storm badge (StormForecast.badge_text), "" to hide the row. Display only.
func set_storm_badge(text: String) -> void:
	var shown: String = PlayerText.glue(text)
	if _storm_badge_label.text == shown and _storm_badge_label.visible == (text != ""):
		return
	_storm_badge_label.visible = text != ""
	_storm_badge_label.text = shown
	_forecast()
	_refresh_strip()
	_queue_fit_to_viewport()


## The rover's headlights row, shown in the tunnels. ON is amber and LOW green, so they differ.
func set_lights(on: bool, shown: bool = true) -> void:
	_lights_label.visible = shown
	_lights_label.text = "LIGHTS: " + ("ON" if on else "LOW")
	_lights_label.add_theme_color_override("font_color", COLOR_WARN if on else COLOR_OK)
	_refresh_strip()


func set_ore(ore: int) -> void:
	_ore_label.visible = ore > 0
	_ore_label.text = "ORE %d   " % ore


## Bram's panel while the rover is parked in his bay.
func show_bram(line: String, cost: int, ore: int, owned: bool) -> void:
	_bram_panel.show()
	_bram_scroll.show()
	# The job list steps aside for his shop so the dispatch log stays on screen.
	_show_jobs()
	_show_readings()
	# His stock needs the room; the log gives way as it did before jobs.
	_log_scroll.custom_minimum_size.y = scaled(SCROLL_MIN_HEIGHT)
	_bram_label.text = PlayerText.glue("BRAM: " + line)
	_trade_cost = cost
	_trade_owned = owned
	_trade_told = true
	_draw_trade()
	_trade_button.disabled = owned or ore < cost
	if _trade_button.disabled: finish_offer(&"trade")
	_refresh_strip()


## A parked tractor can still have a warning or a lesson.
func set_driving(driving: bool) -> void:
	if _driving != driving:
		_driving = driving
		_watch_readings()
		_show_readings()


func _show_readings() -> void:
	if _drift_card == null:
		return
	var compact: bool = _linked and size.y < ROOMY_PX
	if compact != _compact:
		_compact = compact
		_drift_value.add_theme_font_size_override("font_size", 28 if compact else scaled_font(64))
		_zero_button.custom_minimum_size.y = 32.0 if compact else scaled(72)
	var driving: bool = _driving and GameSettings.phone_card("tractor")
	if _readings.visible: _speed_label.visible = driving and not _speed_label.text.ends_with("--")
	var signals: bool = _linked and (driving or _link_warning)
	_relay_label.visible = signals
	_link_label.get_parent().visible = signals
	_lag_label.visible = signals
	_relay_status_label.visible = driving or _silk_warning or not _slot_spool_button.disabled
	_slot_spool_button.visible = driving or not _slot_spool_button.disabled
	_spool_label.visible = _has_spools and (_slot_spool_button.visible or _silk_warning)
	var room: bool = not _bram_scroll.visible or get_viewport_rect().size.y >= ROOMY_PX
	# Pulling to Starboard explicitly asks for this key, even with a different pin.
	var lesson: Dictionary = GameState.quest_state.get("masa_pulling_to_starboard", {})
	var zero: bool = not lesson.is_empty() and int(lesson.get("done", -1)) < 0 and not "zero" in lesson.get("steps_done", [])
	_drift_card.visible = zero or _status_color != COLOR_OK or (driving and room)


func _draw_trade() -> void:
	if _trade_owned:
		_trade_button.text = "WIDE TREADS FITTED"
	else:
		_trade_button.text = "TRADE %d ORE: WIDE TREADS  [%s]" % [_trade_cost, Controls.short_prompt(&"interact")]


## Bram's wheel service, under his trade: one press when the nuts are due.
func show_wheel_service(text: String, due: bool) -> void:
	var grade: String = GameState.rover_grade(GameState.rover_for())
	_wheels_text = "Tractor grade: " + grade + "\n" + text
	_wheels_due = due
	_draw_wheels()
	_wheels_button.disabled = not due
	if not due: finish_offer(&"wheels")
	_refresh_strip()


func _draw_wheels() -> void:
	_wheels_button.text = _wheels_text + ("  [%s]" % Controls.short_prompt(&"wheel_service") if _wheels_due else "")


## Bram's fuel can, inside the scrolling bay panel.
func show_fuel_can() -> void:
	if _fuel_can_button == null:
		return
	_fuel_can_button.show()
	_refresh_strip()
	_draw_fuel_can()


func _draw_fuel_can() -> void:
	_fuel_can_button.text = "FUEL CAN  %d CR  [%s]" % [RoverFuel.CAN_PRICE_CR, Controls.short_prompt(&"fuel_can")]


## Bram's Tier 1 stock. Each offer is { "id", "text", "disabled" }; `note`
## shows instead of buttons when there are none (still locked).
func show_standards(offers: Array[Dictionary], note: String) -> void:
	if _offer == &"buy" and not offers.any(func(row: Dictionary) -> bool: return row.id == _offer_id and not row.disabled):
		finish_offer(&"buy")
	var ids: PackedStringArray = []
	for offer: Dictionary in offers:
		ids.append(str(offer["id"]))
	# Same offers: change the buttons in place, so a click in flight still lands.
	if not ids.is_empty() and ids == _standard_ids and _standards_box.get_child_count() == ids.size():
		for i: int in offers.size():
			var existing := _standards_box.get_child(i) as Button
			existing.text = PlayerText.glue(str(offers[i]["text"]))
			existing.disabled = bool(offers[i]["disabled"])
		return
	_standard_ids = ids
	_refresh_strip()
	for child: Node in _standards_box.get_children():
		_standards_box.remove_child(child)
		child.queue_free()
	if offers.is_empty():
		if note != "":
			var label := Label.new()
			label.text = PlayerText.glue(note)
			label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			label.add_theme_font_size_override("font_size", scaled_font(14))
			label.add_theme_color_override("font_color", ScopeTheme.INK_MUTED)
			_standards_box.add_child(label)
		return
	for offer: Dictionary in offers:
		var button := Button.new()
		button.text = PlayerText.glue(str(offer["text"]))
		button.disabled = bool(offer["disabled"])
		button.focus_mode = Control.FOCUS_NONE
		button.theme_type_variation = ScopeTheme.PHONE_KEY
		button.custom_minimum_size = Vector2(0, scaled(40.0))
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_size_key(button, 15)
		var id: String = str(offer["id"])
		button.pressed.connect(func() -> void: buy_standard_pressed.emit(id))
		_standards_box.add_child(button)


func job_offer_id(index: int) -> String:
	return str(_jobs_offers[index].get("id", "")) if index >= 0 and index < _jobs_offers.size() else ""


## The key's tag on an offer's ACCEPT button: "  [,]" on the keyboard, nothing on a pad
## (the actions menu lists the offers), as for Bram's standards.
func _job_tag(index: int) -> String:
	if Controls.shown_pad() or index >= ActionsMenuUI.JOB_ACTIONS.size():
		return ""
	return "  [%s]" % Controls.key_label(ActionsMenuUI.JOB_ACTIONS[index])


## Accepted jobs as lines, today's offers as ACCEPT buttons. Each offer is
## { "id", "text", "disabled" }; `note` shows when there are no offers.
func show_jobs(active: PackedStringArray, offers: Array[Dictionary], note: String, slot_note: String = "") -> void:
	if _offer == &"job" and not offers.any(func(row: Dictionary) -> bool: return row.get("id", "") == _offer_id and not row.disabled):
		finish_offer(&"job")
	_job_requested = _job_requested and (_offer == &"job" or offers == _jobs_offers)
	# A job is news once: a new id, or a newly accepted job. The board as first seen is not. An id
	# told already stays known while it is listed, so a shut offer that opens again is not new.
	var ids: PackedStringArray = []
	for row: Dictionary in offers:
		if not row.disabled or _jobs_known.has(str(row.get("id", row.get("text", "")))):
			ids.append(str(row.get("id", row.get("text", ""))))
	if put_away and _jobs_seen:
		for row: Dictionary in offers:
			var id: String = str(row.get("id", row.get("text", "")))
			if not row.disabled and not _jobs_known.has(id):
				_news(PlayerText.glue(str(row.text)), false, "Job board")
		for job: String in active:
			if not _jobs_active.has(job):
				_news(PlayerText.glue(("%d jobs: " % active.size() if active.size() > 1 else "") + job), false, "Job board")
	_jobs_known = ids
	_jobs_seen = true
	_jobs_told = true
	_jobs_active = active
	_jobs_offers = offers
	_jobs_note = note
	_jobs_slot_note = slot_note
	_job_buttons.clear()
	_refresh_strip()
	for child: Node in _jobs_box.get_children():
		_jobs_box.remove_child(child)
		child.queue_free()
	# Accepted jobs are a plain readout (ink); the note is a muted caption.
	if not active.is_empty():
		_add_jobs_label("
".join(active), false)
	if offers.is_empty() and note != "":
		_add_jobs_label(note, true)
	# Offers you can accept come first; `index` stays the board's own.
	var order: Array[int] = []
	for i: int in offers.size():
		if not bool(offers[i]["disabled"]):
			order.append(i)
	for i: int in offers.size():
		if bool(offers[i]["disabled"]):
			order.append(i)
	for i: int in order:
		var button := Button.new()
		button.text = PlayerText.glue("ACCEPT " + str(offers[i]["text"])) + _job_tag(i)
		button.disabled = bool(offers[i]["disabled"])
		button.tooltip_text = str(offers[i].get("tooltip", ""))
		button.focus_mode = Control.FOCUS_NONE
		button.theme_type_variation = ScopeTheme.PHONE_KEY
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_size_key(button, 13)
		var index: int = i
		button.pressed.connect(func() -> void: accept_job_pressed.emit(index))
		_job_buttons[i] = button
		_jobs_box.add_child(button)
	# When the next board slot opens: a muted caption under the offers.
	if slot_note != "":
		_add_jobs_label(slot_note, true)
	_show_jobs()


func _add_jobs_label(text: String, muted: bool) -> void:
	var label := Label.new()
	label.text = PlayerText.glue(text)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", scaled_font(14))
	if muted:
		label.add_theme_color_override("font_color", ScopeTheme.INK_MUTED)
	_jobs_box.add_child(label)


## As tall as the job list, up to JOBS_MAX_HEIGHT; it scrolls beyond that.
func _fit_jobs_scroll() -> void:
	_jobs_scroll.custom_minimum_size.y = _whole_rows(_jobs_box, minf(scaled(JOBS_MAX_HEIGHT), _jobs_cap))
	_queue_fit_to_viewport()


## playtest.md #4: when every row is filled (Trusted), the panel must still fit the
## viewport. The job list or Bram's shop shrinks while the dispatch log remains scrollable.
func _queue_fit_to_viewport() -> void:
	if put_away or _fit_queued or not is_inside_tree():
		return
	var frame: int = Engine.get_process_frames()
	if frame != _fit_frame:
		_fit_frame = frame
		_fits_this_frame = 0
	# A fit changes sizes, and a changed size asks for a fit. Where the two never agree the
	# last fit stands: asked again and again within one frame, the game would never draw another.
	if _fits_this_frame >= MAX_FITS_A_FRAME:
		return
	_fits_this_frame += 1
	_fit_queued = true
	_fit_to_viewport.call_deferred()


func _fit_to_viewport() -> void:
	_fit_queued = false
	if put_away or not is_inside_tree() or _bezel == null:
		return
	_fit_once()
	# The fit makes the rows tall, then cuts them: where the glass ends up as low as before,
	# the engine sees no change and leaves the rows as tall as they were in between, with the
	# log out of the case's foot. So the glass lays them out again.
	(_bezel.get_node("Screen") as Container).queue_sort()
	# Wrapped text settles over a frame or two after a width change; measure again.
	var settled: float = _bezel.get_combined_minimum_size().y
	if absf(settled - _last_fit_height) > 1.0 and _fit_passes < 4:
		_fit_passes += 1
		_last_fit_height = settled
		_queue_fit_to_viewport()
	else:
		_fit_passes = 0
		_last_fit_height = settled


func _fit_once() -> void:
	_fit_runs += 1
	_jobs_cap = INF
	_show_readings()
	var roomy: VBoxContainer = _bezel.get_node("Screen/Content")
	roomy.add_theme_constant_override("separation", roundi(scaled(14.0)))
	for path: NodePath in TRIMMINGS:
		(roomy.get_node(path) as Control).show()
	_jobs_scroll.custom_minimum_size.y = _whole_rows(_jobs_box, scaled(JOBS_MAX_HEIGHT))
	if _bram_scroll.visible:
		_bram_scroll.custom_minimum_size.y = _bram_panel.get_combined_minimum_size().y
	# Bram's stock needs the room, so the log starts at its floor beside his shop.
	_log_scroll.custom_minimum_size.y = scaled(SCROLL_MIN_HEIGHT if _bram_scroll.visible else LOG_MIN_HEIGHT)
	var avail: float = size.y - _bezel.offset_top + _bezel.offset_bottom
	if avail <= 0.0:
		return
	var over: float = _bezel.get_combined_minimum_size().y - avail
	if over <= 0.0:
		return
	# Tighten the gaps between rows first; this alone often covers a Trusted phone.
	var content: VBoxContainer = _bezel.get_node("Screen/Content")
	content.add_theme_constant_override("separation", roundi(scaled(float(TIGHT_SEPARATION))))
	over = _bezel.get_combined_minimum_size().y - avail
	if over <= 0.0:
		return
	# Keep the log legible on a busy board. A healthy link needs only its lag.
	if _linked:
		content.add_theme_constant_override("separation", 1)
		for path: NodePath in [^"Title", ^"Sep1", ^"Sep2"]:
			(content.get_node(path) as Control).hide()
		if not _link_warning:
			_relay_label.hide()
			_link_label.get_parent().hide()
		over = _bezel.get_combined_minimum_size().y - avail
		if over <= 0.0:
			return
	# Then the job list or Bram's shop (whichever is open), then the log: each gives up
	# only what is still over, down to SCROLL_MIN_HEIGHT. All three scroll.
	# The first of them ends after a whole line or key, so nothing in it is cut through.
	var scroll_min: float = scaled(SCROLL_MIN_HEIGHT)
	for scroll: ScrollContainer in [_bram_scroll, _jobs_scroll, _log_scroll]:
		if not scroll.visible: continue
		# Give the log its reading room before keeping a healthy dial on a full board.
		if scroll == _log_scroll and _linked and _jobs_scroll.visible and _drift_card.visible and _status_color == COLOR_OK and not GameState._quest_open("masa_pulling_to_starboard"):
			_drift_card.hide()
			over = _bezel.get_combined_minimum_size().y - avail
			if over <= 0.0:
				return
		var scroll_now: float = scroll.custom_minimum_size.y
		var cut: float = minf(over, maxf(scroll_now - scroll_min, 0.0))
		if cut > 0.0 and scroll != _log_scroll:
			cut = scroll_now - _whole_rows(scroll.get_child(0) as VBoxContainer, scroll_now - cut)
		if cut <= 0.0:
			continue
		scroll.custom_minimum_size.y = scroll_now - cut
		if scroll == _jobs_scroll:
			_jobs_cap = scroll.custom_minimum_size.y
		over -= cut
		if over <= 0.0:
			return
	# Every optional line at once on the smallest screen: the last gaps go too.
	content.add_theme_constant_override("separation", 0)
	for path: NodePath in TRIMMINGS:
		if _bezel.get_combined_minimum_size().y <= avail:
			return
		(content.get_node(path) as Control).hide()
	# On the shortest screens the readout yields before a warning or a choice.
	if _bezel.get_combined_minimum_size().y > avail and _status_color == COLOR_OK and not GameState._quest_open("masa_pulling_to_starboard"):
		_drift_card.hide()


## How much of `box` fits in `room` px from its top with no line of text and no key cut through: all of
## it, or as many whole lines and keys as there is room for. At least the first one.
static func _whole_rows(box: VBoxContainer, room: float) -> float:
	var all: float = box.get_combined_minimum_size().y
	if all <= room:
		return all
	var fits: float = 0.0
	for end: float in _row_ends(box, 0.0):
		if fits > 0.0 and end > room:
			break
		fits = end
	return fits


## Where each line and key in `box` ends, px from the top that `box` has at `top`.
static func _row_ends(box: VBoxContainer, top: float) -> Array[float]:
	var ends: Array[float] = []
	for child: Node in box.get_children():
		var part := child as Control
		if part == null or not part.visible:
			continue
		var height: float = part.get_combined_minimum_size().y
		if part is VBoxContainer:
			ends.append_array(_row_ends(part as VBoxContainer, top))
		elif part is Label and (part as Label).get_line_count() > 1:
			var lines: int = (part as Label).get_line_count()
			var gap: float = part.get_theme_constant(&"line_spacing")
			for i: int in lines:
				ends.append(top + ceilf((height + gap) / lines * (i + 1) - gap))
		else:
			ends.append(top + height)
		top += height + box.get_theme_constant(&"separation")
	return ends


func hide_bram() -> void:
	if _offer in [&"trade", &"buy", &"can", &"wheels"]:
		finish_offer(_offer)
	_bram_panel.hide()
	_bram_scroll.hide()
	_job_requested = false
	_refresh_strip()
	_show_readings()
	_show_jobs()
	_log_scroll.custom_minimum_size.y = scaled(LOG_MIN_HEIGHT)
	_queue_fit_to_viewport()


## Maximum scroll offset in whole pixels, shared by input eligibility and clamping.
func _log_scroll_limit() -> int:
	var bar := _log_scroll.get_v_scroll_bar()
	return maxi(roundi(bar.max_value - bar.page), 0)


## True while the phone is on screen, no panel is open over it, and the log can
## move at least one pixel. The skills list is the other reader of this stick: it
## polls the axis only while its own panel is open, and that panel makes this
## false. The camera does not look with the stick. The set point is the bracket
## keys and the shoulders. The controls guide scrolls on ui_up and ui_down.
func _phone_log_listening() -> bool:
	if _log_scroll == null or not _log_scroll.is_visible_in_tree():
		return false
	if QuestsUI.other_panel_open(get_tree(), self):
		return false
	return _log_scroll_limit() > 0


## One page, minus a line, so the line that was at the bottom of the card stays in view.
func _log_page_step() -> int:
	var line: int = maxi(_log_label.get_line_height(), 1)
	return maxi(roundi(_log_scroll.get_v_scroll_bar().page) - line, 1)


func _scroll_log_by(pixels: int) -> void:
	var before: int = _log_scroll.scroll_vertical
	_log_scroll.scroll_vertical = clampi(before + pixels, 0, _log_scroll_limit())
	# _restore_log_scroll puts the reader back from _log_scroll_kept once the new
	# line has its height. A key or the stick in that window has to live in the
	# kept value, or the restore wipes it and the log jumps.
	if _log_scroll.scroll_vertical == 0:
		# Back at the newest line, even if the reader scrolls down again before restore.
		_log_scroll_anchor = 0
	elif _log_scroll_anchor > 0:
		_log_scroll_kept += _log_scroll.scroll_vertical - before


## Page Up and Page Down move one page. A held key repeats, because key echo is a
## press. Godot's ui_page_* actions use the same keys; a focused text field takes
## them in the GUI, before this runs. The right stick is held, so it scrolls in
## _process instead. Mouse motion never asks whether the log is listening.
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"phone_toggle") and is_visible_in_tree() and not VerbPrompt.screen_held(get_tree()) and not PlaytestNotes.is_typing():
		get_viewport().set_input_as_handled()
		_toggle()
		return
	var motion := event as InputEventJoypadMotion
	var key := event as InputEventKey
	if motion != null:
		if motion.axis != JOY_AXIS_RIGHT_Y:
			return
		if not event.is_action(&"phone_scroll_up") and not event.is_action(&"phone_scroll_down"):
			return
	elif key == null or not key.pressed:
		return
	elif not event.is_action_pressed(&"phone_scroll_down", true) and not event.is_action_pressed(&"phone_scroll_up", true):
		return
	if not _phone_log_listening():
		return
	if motion != null:
		get_viewport().set_input_as_handled()
		return
	var direction: int = 1 if event.is_action_pressed(&"phone_scroll_down", true) else -1
	_scroll_log_by(direction * _log_page_step())
	get_viewport().set_input_as_handled()


## The stick scrolls while it is held. Input.get_axis applies the action deadzone
## and rescales the rest of the throw onto 0..1.
## The fraction int() would drop is kept, so a light push still moves and does not jitter.
## While Page Up or Page Down is held, key echo owns the log and the stick waits,
## so a held key and the stick do not add. The check is the key, not the action:
## the action is also this stick.
func _scroll_log_stick(delta: float) -> void:
	if PlaytestNotes.is_typing() or not _phone_log_listening() or Pads.is_key_down(KEY_PAGEUP) or Pads.is_key_down(KEY_PAGEDOWN):
		_log_stick_carry = 0.0
		return
	var axis: float = Input.get_axis(&"phone_scroll_up", &"phone_scroll_down")
	if is_zero_approx(axis):
		_log_stick_carry = 0.0
		return
	_log_stick_carry += axis * LOG_STICK_SPEED * delta
	var whole: int = int(_log_stick_carry)
	_log_stick_carry -= float(whole)
	if whole != 0:
		_scroll_log_by(whole)


## Newest first, with the full text available by scrolling the log: the mouse wheel,
## a touch drag, Page Up and Page Down, or the right stick. A reader who has
## scrolled down keeps their place; at the top the newest line is in view as it lands.
func _draw_log() -> void:
	_show_log()
	var newest_first: PackedStringArray = []
	for line: String in _log_lines:
		newest_first.append(GameState.phone_card_line(line))
	newest_first.reverse()
	if _log_scroll_anchor > 0:
		_log_scroll_anchor += newest_first[0].length() + 1
	elif _log_scroll.scroll_vertical > 0 and not _log_label.text.is_empty():
		_log_scroll_kept = _log_scroll.scroll_vertical
		_log_scroll_origin = _log_label.get_character_bounds(0).position.y
		_log_scroll_anchor = newest_first[0].length() + 1
		if not _log_scroll_restore_pending:
			_restore_log_scroll()
	_log_label.text = "\n".join(newest_first)


## Follow the previous first character after the wrapped label and scrollbar settle.
## Several pushes in the same frame share the anchor, even if the oldest line is evicted.
func _restore_log_scroll() -> void:
	_log_scroll_restore_pending = true
	await get_tree().process_frame
	await get_tree().process_frame
	_log_scroll_restore_pending = false
	if _log_scroll_anchor == 0 or _log_scroll.scroll_vertical == 0:
		_log_scroll_anchor = 0
		return
	if _log_scroll_anchor < _log_label.text.length():
		var shifted: float = _log_label.get_character_bounds(_log_scroll_anchor).position.y - _log_scroll_origin
		_log_scroll.scroll_vertical = _log_scroll_kept + roundi(shifted)
	else:
		_log_scroll.scroll_vertical = roundi(_log_scroll.get_v_scroll_bar().max_value)
	_log_scroll_anchor = 0


## The initial unread backlog must remain accessible in this HUD, even when it
## exceeds the usual rolling log capacity.
func replay_log(lines: PackedStringArray) -> void:
	_log_capacity = maxi(MAX_LOG_LINES, lines.size())
	_replaying = true
	for line: String in lines:
		push_log(line)
	_replaying = false


const DUPLICATE_LOG_MSEC: int = 1500 # [PLACEHOLDER]
## The same "press E" line again inside this window is dropped. [PLACEHOLDER]
const PROMPT_COOLDOWN_MSEC: int = 8000
## LOS must hold this long before the log says lost or restored. A flap logs nothing. [PLACEHOLDER]
const LOS_HOLD_MSEC: int = 2000
var _last_log_msec: int = -100000
var _prompt_at: Dictionary = {}
## The LOS state already written to the log. Starts true so a scene that opens in contact stays quiet.
var _los_logged: bool = true
var _los_want: bool = true
var _los_want_at: int = 0
var _los_pending: bool = false


func note_los(has_los: bool) -> void:
	if has_los == _los_logged:
		_los_pending = false
		return
	if _los_pending and has_los == _los_want:
		return
	_los_want = has_los
	_los_want_at = Time.get_ticks_msec()
	_los_pending = true


func _commit_los() -> void:
	if not _los_pending or Time.get_ticks_msec() - _los_want_at < LOS_HOLD_MSEC:
		return
	_los_pending = false
	_los_logged = _los_want
	push_log("SYS: LOS %s" % ("restored" if _los_want else "lost; uplink lag rising"))


## A "press E" style line: the whole word "press", then a key (a capital, a digit or
## a glyph, as Controls.prompt writes them). Not "compress", "pressure" or "the press
## is down", and not LOS lines: their 2 s hold is their only limit, so the log always
## ends on the link's true state.
static func _is_prompt(line: String) -> bool:
	var lower: String = line.to_lower()
	var at: int = lower.find("press ")
	while at >= 0:
		var before: int = lower.unicode_at(at - 1) if at > 0 else 32
		var key: int = line.unicode_at(at + 6) if at + 6 < line.length() else 32
		if not (before >= 97 and before <= 122) and key != 32 and not (key >= 97 and key <= 122):
			return true
		at = lower.find("press ", at + 1)
	return false


## Notices that must reach the player even with the log card off.
static func _is_urgent_notice(line: String) -> bool:
	for start: String in ["AUDIT DAY", "TOTAL FINE", "VANCE:", "LAB LEVEL UP", "STORM TODAY", "TRACTOR: Fuel"]:
		if line.begins_with(start):
			return true
	return line.begins_with("ROBOT:") and line.contains("Holding")


## Older dispatches arrive as bare words. Keep their refusal wording intact.
static func _refusal(line: String) -> bool:
	var lower: String = line.to_lower().replace("’", "'")
	for word: String in ["refus", "failed", "not accepted", " first.", "cannot", "can't", "need ", "not enough", "no fuel", "not open", "passenger", " locked", "too far", "no room", "not ready", "not allowed", "denied"]:
		if lower.contains(word):
			return true
	return false


## News the watch tells that is not a log line of its own: it joins the phone log too, so what the
## badge counts is what the log shows once the phone is out.
func _news(words: String, urgent: bool = false, who: String = "") -> void:
	if not put_away or _replaying or words == "": return
	var line: String = (who + ": " if who != "" else "") + words
	_log_lines.append(PlayerText.glue(PlayerText.clean(line)))
	_keep_unread()
	strip.post(line, urgent)


## Put away, the log grows with the unread lines, up to MAX_UNREAD_LINES.
func _keep_unread() -> void:
	_log_capacity = maxi(_log_capacity, mini(_log_lines.size(), MAX_UNREAD_LINES))
	while _log_lines.size() > _log_capacity:
		_log_lines.remove_at(0)


func push_log(line: String, refused: bool = false) -> void:
	var clean: String = PlayerText.glue(PlayerText.clean(line))
	# The same line twice in a row within a moment (a signal firing twice) shows once.
	var now_msec: int = Time.get_ticks_msec()
	if not _log_lines.is_empty() and _log_lines[-1] == clean and now_msec - _last_log_msec < DUPLICATE_LOG_MSEC:
		return
	# A hub prompt repeats whenever the rover fidgets. Keep the last one for a few seconds.
	if _is_prompt(clean):
		for old: String in _prompt_at.keys():
			if now_msec - int(_prompt_at[old]) >= PROMPT_COOLDOWN_MSEC:
				_prompt_at.erase(old)
		if _prompt_at.has(clean):
			return
		_prompt_at[clean] = now_msec
	_last_log_msec = now_msec
	_log_lines.append(clean)
	var urgent: bool = refused or _refusal(clean)
	# A scene's old lines replayed on load are not new.
	if not _replaying and not GameSettings.phone_card("log") and (urgent or _is_prompt(clean) or GameState.is_quest_or_job_notice(clean) or _is_urgent_notice(clean)):
		_attention.start(Strip.SECONDS)
	if put_away:
		_keep_unread()
		if not _replaying:
			strip.post(clean, urgent or _is_urgent_notice(clean))
		return
	while _log_lines.size() > _log_capacity:
		_log_lines.remove_at(0)
	_draw_log()
	_queue_fit_to_viewport()


func _set_status(text: String, color: Color) -> void:
	_status_label.text = text
	# The state is the chip (dark pill, state colour); the reading stays dark ink.
	# Restyled only when the band changes: set_drift runs every frame while driving.
	if _status_color != color:
		_status_color = color
		_show_readings()
		_refresh_strip()
		_status_label.add_theme_color_override(&"font_color", color)
		_status_chip.add_theme_stylebox_override(&"panel", _chip_styles[color])
