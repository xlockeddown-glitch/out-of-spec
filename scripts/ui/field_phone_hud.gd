class_name FieldPhoneHUD
extends Control
## Right-side handheld field phone. Presentation only: renders state handed to
## it and emits intent signals. No gameplay rules live here.
## Its own device in the Meridiani Scope family (ScopeTheme): a putty case with a
## terracotta band around dark glass, the same rows and keys as before.

signal idea_changed
signal zero_steering_pressed
signal slot_spool_pressed
signal wrap_encoder_pressed
signal enter_dome_pressed
signal loom_pressed
signal trade_pressed
## Slice 1071-D: the SELL button at the top of Bram's bay.
signal sell_pressed
signal wheel_service_pressed
signal fuel_can_pressed
## A Tier 1 standard's buy button (milestone 3a).
signal buy_standard_pressed(standard_id: String)
## An ACCEPT button on the job board (paid calibration jobs).
signal accept_job_pressed(index: int)

## How big the phone is, as a fraction of its original size. Fonts, fixed
## sizes, margins and the width all follow this one number.
const PHONE_SCALE: float = 0.8 # [PLACEHOLDER] Ryan: 20 % smaller
## Until the cards are laid out again without being asked, s.
const READINGS_S: float = 0.25
## The phone's width on the screen before PHONE_SCALE (0.32 of the screen).
const BASE_WIDTH_FRACTION: float = 0.32
## Where the phone starts, as a fraction of the width of a 16:9 screen (left_anchor() for others).
const LEFT_ANCHOR: float = 1.0 - BASE_WIDTH_FRACTION * PHONE_SCALE
enum Page { DRIVE, TASKS, COMMS }
const PAGE_NAMES: Array[String] = ["DRIVE", "TASKS", "COMMS"]
const MAX_LOG_LINES: int = 99
## The most lines kept on COMMS and while put away; the badge stops counting at 99 too. [PLACEHOLDER]
const MAX_UNREAD_LINES: int = 99
const MAX_OPEN_QUESTS_SHOWN: int = 3
const PAGE_TURN_SECONDS: float = 0.15


class _PageIcon extends Control:
	var kind: int = 0
	var active: bool = false

	func _init(page_kind: int) -> void:
		kind = page_kind
		custom_minimum_size = Vector2(14, 14)
		mouse_filter = MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var col: Color = ScopeTheme.CARD_INK if active else ScopeTheme.INK
		var c: Vector2 = size * 0.5
		match kind:
			0:
				draw_arc(c, 5.5, 0.0, TAU, 16, col, 1.8, true)
				draw_line(c, c + Vector2(3.5, -3.5), col, 1.8, true)
				draw_circle(c, 1.4, col)
			1:
				for y: float in [-4.0, 0.0, 4.0]:
					draw_circle(Vector2(c.x - 4.5, c.y + y), 1.3, col)
					draw_line(Vector2(c.x - 1.5, c.y + y), Vector2(c.x + 5.5, c.y + y), col, 1.6, true)
			2:
				draw_rect(Rect2(c.x - 5.5, c.y - 4.5, 11.0, 8.0), col, false, 1.6)
				draw_polyline(PackedVector2Array([Vector2(c.x - 5.0, c.y - 4.0), Vector2(c.x, c.y + 0.5), Vector2(c.x + 5.0, c.y - 4.0)]), col, 1.5, true)


## The bar under the open page's word, so the page shows without telling colours apart.
class _PageMark extends Control:
	func _init() -> void:
		custom_minimum_size = Vector2(0, 4)
		mouse_filter = MOUSE_FILTER_IGNORE

	func _draw() -> void:
		draw_rect(Rect2(size.x * 0.14, 0.0, size.x * 0.72, size.y), ScopeTheme.TERRA_DARK)


class _UnreadDot extends Control:
	func _init() -> void:
		custom_minimum_size = Vector2(10, 10)
		mouse_filter = MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c: Vector2 = size * 0.5
		draw_circle(c, 4.5, ScopeTheme.GLASS_DEEP)
		draw_circle(c, 3.2, ScopeTheme.AMBER)
## [PLACEHOLDER] What the phone's terms mean, for a tooltip (a mouse) and the controls
## guide's TERMS group (a pad cannot hover). Each is one short line.
const DRIFT_TERM: String = "Steering drift: how far the steering reads from true. %s zeroes it."
const MPE_TERM: String = "LIMIT: the most the steering may be wrong. A lab calls it the MPE."
const ACCEPT_TERM: String = "JOBS: the tighter limit a job needs to pass."
const CRED_TERM: String = "CRED: the lab's credibility. It opens jobs and contracts."
## What can change the Drift Exposure line: its tier, or a rover, tank, plot, robot or standard
## that counts towards it. So a host's phone and a joining guest's say the same.
const EXPOSURE_SIGNALS: Array[StringName] = [&"drift_exposure_changed", &"farm_loaded", &"rovers_changed",
	&"crops_changed", &"robots_changed", &"upgrades_changed", &"oirm_changed", &"quests_changed", &"certainty_changed"]
## [PLACEHOLDER] Before an opening quest that is guided with nothing pinned, where a pin says PINNED.
const NEXT: String = "NEXT"
const EXPOSURE_TERM: String = "DRIFT: how much of the farm rests on instruments that are overdue or recalled."
## Logged when a job key is pressed with nobody at the wheel.
const BOARD_ONLY: String = "Take jobs at the job board."
const LOG_MIN_HEIGHT: float = 188.0 # [PLACEHOLDER]
## [PLACEHOLDER] A full right-stick push scrolls the active page this fast, px per second.
const LOG_STICK_SPEED: float = 600.0
const COLOR_BAR_OFF := ScopeTheme.ENAMEL_LIP
const COLOR_OK := DriftingSensor.COLOR_IN_BAND
const COLOR_WARN := DriftingSensor.COLOR_GUARDBAND
const COLOR_FAIL := DriftingSensor.COLOR_OUT_OF_TOLERANCE

var _log_lines: PackedStringArray = []
var _log_capacity: int = MAX_LOG_LINES
## The fraction of a pixel the stick scroll has not applied yet.
var _log_stick_carry: float = 0.0
## Bram's Tier 1 buttons, built in code under the trade button.
var _standards_box: VBoxContainer
## The offer ids the standard buttons were built for.
var _standard_ids: PackedStringArray = []
var _wheels_button: Button
var _fuel_can_button: Button
var _fuel_can_cr: int = RoverFuel.CAN_PRICE_CR  # the price on the button
var _loom_button: Button
## Lab credibility band, a row under the clock, built in code.
var _credibility_label: Label
var _exposure_label: Label
## What Certainty Plus says, over the exposure line and never in place of it.
var _certainty_label: Label
## The Long Recal's one line (RecoveryChain.phone_text), under Drift Exposure; hidden with none.
var _recal_label: Label
var _recal_title: Label
var _recal_step: Label
var _recal_short: String = ""
var _fuel_seen: Array = []
## The pinned open quest's title and current step under the clock row; hidden when none.
var _pinned_label: Label
## The molt, once Husbandry shows it on the phone; hidden until then.
var _molt_label: Label
## "STORM TOMORROW" / "STORM TODAY" (StormForecast.badge_text); hidden when no storm is near.
var _storm_badge_label: Label
var _forecast_day: int = -1
## "BUILD MODE: ..." while structures are being placed. Hidden when build mode is off.
var _build_label: Label
## Amber, like the other warnings on the phone [PLACEHOLDER].
const STORM_BADGE_COLOR := Color(0.85, 0.52, 0.10) # [PLACEHOLDER]
## Rover lights or suit lamp in the tunnels; hidden elsewhere.
var _lights_label: Label
var _battery_label: Label
var _fuel_label: Label
## "GAUGE SET n/81" once a reference block is found; hidden until then.
var _gauge_label: Label
## Accepted jobs and today's offers, under the credibility row.
var _jobs_box: VBoxContainer
## Holds _jobs_box inside TasksPage (non-scrolling; PageScroll scrolls the page body).
var _jobs_scroll: ScrollContainer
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
var _map_key: Button
var _message := ScopeTheme.label("", ScopeTheme.INK, 15)
var _weather_label := ScopeTheme.label("Clear", ScopeTheme.CARD_INK_MUTED, 14)
var _attention := Timer.new()
var _shortcuts := HBoxContainer.new()
var _readings := VBoxContainer.new()
var _compact: bool = false
var _driving: bool = true
var _wrap_open: bool = false
var _link_warning: bool
var _silk_warning: bool
var _has_spools: bool
var _linked: bool
var _low_battery: bool
var _low_fuel: bool
## The fuel gauge is tagged out: its row reads "--" and stays up with the power card on.
var _fuel_tagged: bool
var _readings_wait: float = READINGS_S
var _battery_color: Color
var _fuel_color: Color
var _slide: Tween
var _page_tween: Tween
var _pulse_tween: Tween
var _replaying: bool
var _replay_unread: bool = false
var _replay_time: String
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
var _dome_tanks: int = -1
var _molt_seen: bool
var _molt_told: String
var _build_told: PackedStringArray = []
## The way back in the Olympus tube. It changes with every metre, so it is a reading and never news.
var _way: String

## Every phone on screen, so the actions menu can hand the keys to it.
const PHONE_GROUP: StringName = &"field_phone"
## Keys or a pad are turning the phone's pages. The phone is then an open panel to everybody
## else, so the rover and the walkers wait. Nothing on it takes focus at any other time.
var _keys_in: bool = false
## Stick axes that already made their one move in this push.
var _stick_spent: Dictionary[int, bool] = {}
const STICK_PUSH: float = 0.5
const STICK_REST: float = 0.3

## Three-page layout state (DRIVE, TASKS, COMMS).
var _page: Page = Page.DRIVE
var _page_bar: HBoxContainer
var _page_buttons: Array[Button] = []
var _page_icons: Array[_PageIcon] = []
var _comms_dot: _UnreadDot
## The entry a scrolled reader is on while new ones settle in above it, while `_place_held`.
var _place_box: Control
var _place_held: bool = false
var _place_kept: int = 0
var _place_origin: float = 0.0
var _place_pending: bool = false
var _warning_banner: PanelContainer
var _warning_label: Label
var _page_scroll: ScrollContainer
var _page_stack: VBoxContainer
var _drive_page: VBoxContainer
var _idea_buttons: Array[Button] = []
var _idea_hint: Label
var _ideas: Array[Dictionary] = []
var _choice: Dictionary = {}
## The top idea that stands in when nothing else leads, as it was last shown, so it also goes when
## those days (early_days) are over.
var _led: Dictionary = {}
var _led_line: String = ""
var _has_pin: bool = false
var _idea_day: int = -1
var _idea_wait: float = 0.0
## The quest and place that led a second ago (_watch_lead).
var _lead_seen: Array = []
var _lead_wait: float = 0.0
var _tasks_page: VBoxContainer
var _comms_page: VBoxContainer
var _footer_bar: HBoxContainer
var _telemetry_card: PanelContainer
var _way_label: Label
var _drift_meter: BandMeter
var _goal_card: PanelContainer
var _goal_button: Button
var _way_chip: Label
var _stop_map_button: Button
var _map_wait: float = 0.0
var _credibility_card: PanelContainer
var _quests_card: PanelContainer
var _tasks_pinned_label: Label
var _daily_ask_label: Label
var _open_quests_box: VBoxContainer
var _tanks_card: PanelContainer
var _tanks_caption: Label
var _extra_tanks_box: VBoxContainer
var _jobs_card: PanelContainer
var _letters_card: PanelContainer
var _comms_list: VBoxContainer
var _comms_empty_label: Label
var _comms_entries: Array[Dictionary] = []
var _entry_id: int = 0
var _bay_page: VBoxContainer
var _bay_title_label: Label
var _bay_back_button: Button
var _sell_key: SellKey
var _bay_banner_button: Button
var _bay_present: bool = false
var _bay_open: bool = false
var _open_quest_signature: PackedStringArray = []


func _shortcut(words: String, act: Callable) -> Button:
	var key: Button = ScopeTheme.button(words, 16)
	key.theme_type_variation = ScopeTheme.PHONE_KEY
	key.add_theme_font_override(&"font", ScopeTheme.body_font())
	key.focus_mode = FOCUS_NONE
	key.pressed.connect(act)
	PhoneZoom.tall(key)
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
	_map_key = _shortcut("MAP", FarmMapUI.open_for.bind(self))
	_message.max_lines_visible = 2
	_message.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_attention.one_shot = true
	add_child(_attention)
	_attention.timeout.connect(_show_log)
	GameSettings.bus().cards_changed.connect(_cards)
	_on_letters = _latest.bind(true)
	GameState.letters_changed.connect(_on_letters)
	GameClock.day_started.connect(_forecast.unbind(1))
	GameClock.guest_time_shown.connect(_guest_forecast)
	GameClock.day_started.connect(_refresh_pinned.unbind(1))
	GuestMorning.watch(self, _refresh_pinned)
	_cards()
	add_child(strip)
	strip.opened.connect(_toggle)
	GameSettings.bus().phone_changed.connect(_switch)
	_switch(false)


## Runs before any row is read again, so the new farm is not measured against the old one.
func _calendar_label(said: String, muted: bool) -> Label:
	var label := Label.new()
	label.text = said
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.add_theme_font_size_override(&"font_size", scaled_font(14))
	_ink(label, ScopeTheme.CARD_INK_MUTED if muted else ScopeTheme.CARD_INK)
	return label


func _forget_farm() -> void:
	_ideas.clear()
	_choice = {}
	QuestGuide.stop_leading()
	_idea_day = -1
	_alerts.clear()
	_recal_short = ""
	_letter = {}
	_jobs_seen = false
	_jobs_known = PackedStringArray()
	_exposure_seen = -1
	_molt_seen = false
	_molt_told = ""
	_build_told.clear()
	_forget_unread()


## A loaded farm has no unread news from the previous one and starts back on DRIVE.
func _on_farm_loaded() -> void:
	finish_offer(_offer)
	_attention.stop()
	_bay_present = false
	_bay_open = false
	set_page(Page.DRIVE, false)
	_forget_unread()
	_cards()
	strip.clear()


func _part_line(words: String) -> void:
	strip.notify_line("Workbench", words)


func _cards() -> void:
	_refresh_pinned()
	_refresh_tanks_card()
	_forecast()
	_latest()
	_show_jobs()
	_show_log()
	if _map_key != null:
		_map_key.visible = GameSettings.phone_card("map")
	_battery_label.visible = not _battery_label.text.ends_with("--") and (_low_battery or GameSettings.phone_card("power"))
	# A level that ends in "?" (the gauge is overdue) stays up even with the power card off:
	# a reading the player cannot trust is not one to hide.
	_fuel_label.visible = (_fuel_tagged and GameSettings.phone_card("power")) or not _fuel_label.text.ends_with("--") and (_low_fuel or GameSettings.phone_card("power") or _fuel_label.text.ends_with("?"))
	_show_readings()
	_see_comms()


func _guest_forecast() -> void:
	if _forecast_day != GameClock.get_day_index():
		_forecast()


func _forecast() -> void:
	_forecast_day = GameClock.get_day_index()
	var season_name: String = String(Weather.season_for_day(_forecast_day)).capitalize()
	var dusty: bool = Weather.storm_on(GameState.world_seed, _forecast_day)
	_weather_label.visible = GameSettings.phone_card("weather")
	var sky: String = "Dust storm" if dusty else "Clear"
	if _storm_badge_label != null and _storm_badge_label.visible:
		sky = _storm_badge_label.text
	_weather_label.text = "%s · %s" % [season_name, sky]
	_weather_label.add_theme_color_override(&"font_color", ScopeTheme.CARD_ALERT if dusty else ScopeTheme.CARD_INK_MUTED)


func _latest(arrived: bool = false) -> void:
	var letters: Array[Dictionary] = Letters.of(GameState, GameState.local_player_id)
	var latest: Dictionary = letters[0] if not letters.is_empty() else {}
	if arrived and not latest.is_empty() and latest != _letter:
		# A line that waits for its turn comes up on the watch when it rings.
		if put_away and not MorningPost.is_quiet(latest.text):
			strip.notify_line(latest.who, PlayerText.glue(latest.text))
		if not _comms_seen() or not GameSettings.phone_card("messages"):
			GameState.phone_unread_letter = true
		_keep_place()
	_letter = latest
	_messages_key.visible = GameSettings.phone_card("messages")
	_message.visible = _messages_key.visible and not letters.is_empty()
	if _message.visible:
		_message.text = PlayerText.glue("%s: %s" % [letters[0].who, letters[0].text])
	if _letters_card != null:
		_letters_card.visible = _message.visible
	_update_comms_dot()


func _show_jobs() -> void:
	var choices: bool = _jobs_offers.any(func(job: Dictionary) -> bool: return not job.disabled)
	var board: bool = GameSettings.phone_card("jobs") or choices or not _jobs_active.is_empty()
	var has_rows: bool = _jobs_box.get_child_count() > 0
	var show_it: bool = has_rows and (_job_requested or board)
	_jobs_scroll.visible = show_it
	if _jobs_card != null:
		_jobs_card.visible = show_it


## With the log card off, the entries come back for a moment when one needs an answer.
func _log_on() -> bool:
	return GameSettings.phone_card("log") or not _attention.is_stopped()


func _show_log() -> void:
	if _comms_list == null:
		return
	var on: bool = _log_on()
	_comms_list.visible = on and not _comms_entries.is_empty()
	_comms_empty_label.visible = not _comms_list.visible
	_comms_empty_label.text = "No messages yet." if on else "The log is off in Settings."
	_update_comms_dot()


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
	if put_away:
		leave_keys()
	_bezel.visible = not put_away
	$Band.visible = not put_away
	_shortcuts.visible = not put_away
	mouse_filter = MOUSE_FILTER_IGNORE if put_away else MOUSE_FILTER_STOP
	strip.visible = put_away
	_job_requested = false
	_show_jobs()
	_refresh_footer_buttons()
	# Old slips go first, so an alert that began while the phone was out still shows on the watch.
	strip.clear()
	_refresh_strip()
	if not put_away:
		if _tasks_page.visible:
			_refresh_ideas(true)
		_see_comms()
		if _page == Page.COMMS:
			# The news of the time away is on top.
			_page_scroll.scroll_vertical = 0
			_place_held = false
		_draw_log()
		_queue_fit_to_viewport()
	_update_zero_pulse()
	if _slide:
		_slide.kill()
		_slide = null
	_slide_by(0.0)
	# On a small window PhoneZoom places the phone.
	if animate and not GameSettings.reduced_effects() and not PhoneZoom.is_small():
		_slide = create_tween()
		_slide.tween_method(_slide_by, 22.0, 0.0, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


## A small window and a large one each keep their own choice.
func _switch_for_the_window() -> void:
	if put_away != GameSettings.put_away():
		_switch(false)


# Keep the original insets while the glass settles to its new minimum size.
func _slide_by(px: float) -> void:
	position.x += px - offset_left


func _collect_alerts() -> PackedStringArray:
	var alerts: PackedStringArray = []
	if _storm_badge_label == null:
		return alerts
	# Most urgent first: what goes wrong under the wheels now, then what is due, then the forecast.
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
	if _exposure_label != null and _exposure_label.visible and GameState.exposure_tier > 0:
		alerts.append(_exposure_label.text)
	if _molt_label != null and _molt_label.visible and _way == "":
		var molt_low: String = _molt_label.text.to_lower()
		if molt_low.contains("empty") or molt_low.contains("paused") or molt_low.contains("dry") or molt_low.contains("cold"):
			alerts.append(_molt_label.text)
	if storm_later: alerts.append(storm)
	return alerts


func _update_warning_banner(alerts: PackedStringArray) -> void:
	if _warning_banner == null or _warning_label == null:
		return
	if alerts.is_empty():
		_warning_banner.hide()
		return
	var line: String = alerts[0]
	if alerts.size() > 1:
		line = "%d warnings: %s" % [alerts.size(), line]
	_warning_label.text = PlayerText.glue(line)
	# The colour is for the alert that is written out, not for one waiting behind it.
	var severe: bool = alerts[0] in ["Steering out of tolerance", "Link blocked", "Low battery", "Low fuel"]
	_warning_label.add_theme_color_override(&"font_color", COLOR_FAIL if severe else COLOR_WARN)
	_warning_banner.show()


func _refresh_strip() -> void:
	if _storm_badge_label == null:
		return  # the rows are not built yet
	var alerts: PackedStringArray = _collect_alerts()
	_update_warning_banner(alerts)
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
	if _wrap_open and not _wrap_encoder_button.disabled: offers.append("Wrap")
	var key: String = Controls.short_prompt(&"phone_toggle")
	if key == Controls.SHORT_MENU: key = ActionsMenuUI.CHORD_TEXT
	var job: String = ""
	if not _jobs_active.is_empty():
		job = PlayerText.glue(("%d jobs: " % _jobs_active.size() if _jobs_active.size() > 1 else "") + _jobs_active[0])
	var pinned: String = _pinned_label.text if _pinned_label != null and _pinned_label.visible else ""
	# The idea that stands in when nothing else leads keeps its own small line on the watch, as every idea does.
	if pinned == _led_line: pinned = ""
	# One line for the goal: the pinned step, or else the job under way. The second line takes turns.
	var next: String = pinned if pinned != "" else job
	# The Long Recal's own short line, whole, and only while it is the quest that leads the way.
	var recal: bool = pinned != "" and _recal_short != "" and QuestGuide.guided(GameState, GameState.local_player_id) == RecoveryChain.QUEST
	if recal: next = _recal_short
	var others: PackedStringArray = []
	if pinned != "" and job != "": others.append(job)
	if _driving and _steering_near() and zero_steering_pressed.has_connections(): others.append(_zero_button.text.replace("  ", " "))
	if not _dome_button.disabled and enter_dome_pressed.has_connections(): others.append(_dome_button.text.replace("  ", " "))
	var lights: String = _lights_label.text if _lights_label != null and _lights_label.visible else ""
	var warning: String = alerts[0] if not alerts.is_empty() else ""
	if alerts.size() > 1:
		warning = "%d warnings: %s" % [alerts.size(), warning]
	var dusty: bool = Weather.storm_on(GameState.world_seed, GameClock.get_day_index())
	if _way != "" and lights != "": others.append(lights)
	# The arrow and watch follow one order: QuestGuide.active_target.
	var lead: String = ""
	if GameSettings.phone_card("step"):
		var active: Dictionary = _active_target()
		match str(active.get("source", "")):
			"errand":
				lead = QuestGuide.errand_words()
			"map":
				lead = _map_lead_line(str(active.get("place", "")))
			"idea":
				if not _has_pin:
					lead = _choice.text
			"pin", "opening", "quest":
				if PhoneZoom.is_small() and not recal and pinned != "": next = step_only(next)
	strip.fit_priority = (recal or lead != "") and warning == ""
	var fallback: String = ""
	if lead != "":
		if next == "":
			fallback = NEXT + ": " + lead
		else:
			next = NEXT + ": " + lead
			if pinned == "": others.append(job)
	elif next == "" and warning == "" and not _ideas.is_empty() and GameSettings.phone_card("step"):
		fallback = NEXT + ": " + str(_ideas[0].text)
	strip.tell(_clock_label.text, _credits_label.text, dusty, next, warning, ", ".join(offers), key, _way if _way != "" else lights, others, _way != "")
	strip.suggest(fallback)
	_watch_readings()


## "NEXT: Title - step" without the title. A phone-size screen has room for one of the two, and what to do helps more.
static func step_only(line: String) -> String:
	var cut: int = line.find(" - ")
	return line if cut < 0 else line.left(line.find(": ") + 2) + line.substr(cut + 3)


func _watch_readings() -> void:
	if not put_away: return
	var level: int = [COLOR_OK, COLOR_WARN, COLOR_FAIL].find(_status_color)
	# The words stay as the phone shows them: EMPTY, +CAN, an overdue "?" and the tagged-out "--".
	var volts: String = _battery_label.text.trim_prefix("BATTERY  ")
	var liters: String = _fuel_label.text.trim_prefix("FUEL  ")
	strip.drive(_driving, _status_label.text if _steering_near() else "", level, volts, liters)


## On the first days good steering is nothing to think about yet. Steering that has drifted always shows.
func _steering_near() -> bool:
	return _status_color != COLOR_OK or WithinReach.open(GameState, &"steering")


## Jobs are taken from the phone by a driver only; everyone else uses the job board.
func takes_jobs() -> bool:
	return _driving


## The scene has resolved shared keys (especially E) before asking to reveal a row. A key brings
## the phone out only for a row that can be pressed now; otherwise the key does what it always did.
## With the phone out, a job or shop row on another page or scrolled out of the window is shown
## first too: no key takes a job or spends credits on a row the player cannot see.
func reveal(kind: StringName, index: int = 0) -> bool:
	if not is_visible_in_tree() or PlaytestNotes.is_typing() or QuestsUI.other_panel_open(get_tree()):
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
	if target == null or target.disabled:
		return false
	if not put_away and (kind in [&"spool", &"wrap"] or _row_in_view(target)):
		return false
	if kind == &"wrap" and not _wrap_open:
		return false
	if kind != &"spool" and kind != &"wrap" and not target.visible:
		return false
	var shop: bool = kind in [&"trade", &"wheels", &"can", &"buy"]
	if shop and not _bay_present:
		return false
	if shop:
		open_bay(false)
	elif kind == &"job":
		set_page(Page.TASKS, false)
	elif kind in [&"spool", &"wrap"]:
		set_page(Page.DRIVE, false)
	_show_offer(kind, job_offer_id(index) if kind == &"job" else _standard_ids[index] if kind == &"buy" else "")
	_refresh_footer_buttons()
	if kind == &"job":
		_job_requested = true
		_show_jobs()
	if kind in [&"job", &"trade", &"wheels", &"can", &"buy"]:
		_focus_row(_page_scroll, target)
	return true


## The one rule for every key that acts on a row, a shortcut or the focused one: the whole row is
## inside the page window, or fills it when the row is the taller one. What does not scroll is in view.
## On a small window the phone is higher than the screen, so the row has to be on the screen too.
func _row_in_view(row: Control) -> bool:
	if not row.is_visible_in_tree():
		return false
	var scrolls: bool = _page_scroll.is_ancestor_of(row)
	if not scrolls and not PhoneZoom.is_small():
		return true
	var window: Rect2 = _page_scroll.get_global_rect() if scrolls else get_viewport_rect()
	var box: Rect2 = row.get_global_rect()
	# Measured before the window is cut off at the edge of the screen, or half a row would do.
	var needed: float = minf(box.size.y, window.size.y)
	if PhoneZoom.is_small():
		needed = minf(needed, get_viewport_rect().size.y - PhoneZoom.EDGE * 2.0)
		window = window.intersection(get_viewport_rect())
		if not window.has_area():
			return false
	var seen: float = minf(box.end.y, window.end.y) - maxf(box.position.y, window.position.y)
	return seen >= needed - 2.0


func _focus_row(scroll: ScrollContainer, row: Control) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if is_instance_valid(row) and row.is_visible_in_tree():
		scroll.ensure_control_visible(row)
		PhoneZoom.bring(row)


func _process(delta: float) -> void:
	if put_away or _idea_may_lead() or (not _led.is_empty() and not _idea_days()) or _tasks_page.is_visible_in_tree() or not _choice.is_empty():
		_idea_wait -= delta
		if _idea_wait <= 0.0:
			_refresh_ideas()
			_refresh_strip()
	_lead_wait -= delta
	if _lead_wait <= 0.0:
		_lead_wait = 1.0
		_watch_lead()
	if QuestGuide.map_target() != "":
		_map_wait -= delta
		if _map_wait <= 0.0:
			_map_wait = 0.25
			_find_step()
			_refresh_strip()
	if _keys_in:
		_mind_the_keys()
	if not _keys_known or Controls.shown_pad() != _keys_pad:
		_refresh_keys()
	_commit_los()
	_scroll_log_stick(delta)
	# A lesson, the day or a level can bring out the steering card or the Loom's key with no word to the phone.
	_readings_wait -= delta
	if _readings_wait <= 0.0:
		_show_readings()


func _refresh_keys() -> void:
	_keys_known = true
	_keys_pad = Controls.shown_pad()
	_zero_button.text = "ZERO STEERING  [%s]" % Controls.short_prompt(&"rover_zero_steering")
	_dome_button.text = _dome_words()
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
	mouse_force_pass_scroll_events = false
	add_to_group(PHONE_GROUP)
	_keep_width()
	get_viewport().size_changed.connect(_keep_width)
	get_viewport().size_changed.connect(_switch_for_the_window)
	# On a small window an open phone is made larger all the time, and not only while the keys are in it.
	add_to_group(PhoneZoom.GROUP)
	set_meta(PhoneZoom.AT_RIGHT, true)
	set_meta(PhoneZoom.NO_CLOSE, true)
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
	_slot_spool_button.size_flags_stretch_ratio = 1.25
	for button: Button in [_slot_spool_button, _wrap_encoder_button, _dome_button]:
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for button: Button in [_slot_spool_button, _dome_button]:
		button.add_theme_font_override(&"font", ThemeDB.fallback_font)
	_drift_value.mouse_filter = Control.MOUSE_FILTER_PASS
	_tolerance_label.mouse_filter = Control.MOUSE_FILTER_PASS
	_tolerance_label.tooltip_text = MPE_TERM + "\n" + ACCEPT_TERM
	_zero_button.pressed.connect(func() -> void: zero_steering_pressed.emit())
	_slot_spool_button.pressed.connect(func() -> void: slot_spool_pressed.emit())
	_wrap_encoder_button.pressed.connect(func() -> void: wrap_encoder_pressed.emit())
	_dome_button.pressed.connect(func() -> void: enter_dome_pressed.emit())
	_dome_button.gui_input.connect(func(event: InputEvent) -> void:
		if _dome_button.disabled and ((event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT) or event.is_action_pressed(&"ui_accept")):
			QuestGuide.lead_to(QuestGuide.DOME_DOOR)
			enter_dome_pressed.emit())
	_loom_button = Button.new()
	_loom_button.name = "LoomButton"
	_loom_button.focus_mode = Control.FOCUS_NONE
	_loom_button.theme_type_variation = ScopeTheme.PHONE_KEY
	_loom_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_loom_button.custom_minimum_size = Vector2(0, scaled(40.0))
	_size_key(_loom_button, 15)
	_loom_button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_loom_button.pressed.connect(func() -> void: loom_pressed.emit())
	_trade_button.pressed.connect(func() -> void: trade_pressed.emit())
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
	_credibility_label.add_theme_font_size_override("font_size", scaled_font(15))
	_credibility_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var clock_row: Node = _credits_label.get_parent()
	clock_row.get_parent().add_child(_credibility_label)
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
	_pinned_label.add_theme_font_size_override("font_size", scaled_font(17))
	clock_row.add_sibling(_pinned_label)
	_credibility_label.hide()
	_exposure_label = _credibility_label.duplicate()
	_exposure_label.name = "ExposureLabel"
	_exposure_label.tooltip_text = EXPOSURE_TERM
	_credibility_label.add_sibling(_exposure_label)
	_certainty_label = _credibility_label.duplicate()
	_certainty_label.name = "CertaintyLabel"
	_certainty_label.tooltip_text = CertaintyCase.line("phone_term")
	_certainty_label.add_theme_color_override(&"font_color", CertaintyUI.GREEN_ON_PAPER)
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
	_jobs_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_jobs_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_jobs_scroll.add_child(_jobs_box)
	_bram_panel.minimum_size_changed.connect(_queue_fit_to_viewport)
	resized.connect(_show_readings)
	resized.connect(_queue_fit_to_viewport)
	_bezel.get_node("Screen/Content").minimum_size_changed.connect(_queue_fit_to_viewport)
	_ink(_link_label, ScopeTheme.CARD_INK_MUTED)
	_card_the_drift()
	_card_the_header()
	_build_pages()
	_make_strip()
	add_child(BuiltWheels.Watch.new(push_log, _part_line))
	_jobs_scroll.hide()
	if _jobs_card != null:
		_jobs_card.hide()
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
	GameState.fuel_changed.connect(_check_dip)
	GameState.farm_fuel_changed.connect(_refresh_exposure)
	GameState.credits_changed.connect(_check_credits)
	GameClock.day_started.connect(_refresh_exposure.unbind(1))
	GameState.calibration_recorded.connect(_on_calibration_recorded)
	GameState.tractor_job_changed.connect(_refresh_pinned)
	GameState.enclosures_changed.connect(_refresh_tanks_card)
	GameState.farm_loaded.connect(_refresh_loom)
	GameState.farm_loaded.connect(_on_farm_loaded)
	QuestPin.add_listener(_refresh_pinned)
	QuestGuide.add_map_listener(_on_map_changed)
	_refresh_pinned()
	_refresh_tanks_card()
	_refresh_loom()
	_refresh_exposure()
	set_page(Page.DRIVE, false)


func _exit_tree() -> void:
	leave_keys()
	if GameSettings.bus().offer_phone == self:
		GameSettings.bus().offer_phone = null
	QuestPin.remove_listener(_refresh_pinned)
	QuestGuide.remove_map_listener(_on_map_changed)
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
	if GameState.fuel_changed.is_connected(_check_dip):
		GameState.fuel_changed.disconnect(_check_dip)
		GameState.farm_fuel_changed.disconnect(_refresh_exposure)
		GameState.credits_changed.disconnect(_check_credits)
		GameClock.day_started.disconnect(_refresh_exposure.unbind(1))
	if GameState.recal_changed.is_connected(_refresh_exposure):
		GameState.recal_changed.disconnect(_refresh_exposure)
	if GameState.calibration_recorded.is_connected(_on_calibration_recorded):
		GameState.calibration_recorded.disconnect(_on_calibration_recorded)
	if GameState.enclosures_changed.is_connected(_refresh_tanks_card):
		GameState.enclosures_changed.disconnect(_refresh_tanks_card)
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
	_refresh_footer_buttons()


func _on_credibility_changed(_points: int) -> void:
	_refresh_pinned()


## A new pin releases a chosen idea before the phone and TASKS read the active goal.
func _refresh_pinned() -> void:
	var pin: String = QuestPin.pinned()
	_has_pin = pin != "" and QuestGuide._is_open(GameState, GameState.local_player_id, pin)
	_refresh_ideas()
	var now: Array = _lead_now()
	if now != _lead_seen:
		_lead_seen = now
		idea_changed.emit()
	_find_step()
	_refresh_quests_card()
	_show_readings()
	_refresh_strip()


func _on_map_changed() -> void:
	if QuestGuide.map_target() != "" and not _choice.is_empty():
		_choice = {}
		_keep_choice()
		_draw_ideas()
		idea_changed.emit()
	_find_step()
	_refresh_quests_card()
	_refresh_strip()


func _map_lead_line(place_id: String) -> String:
	var where: Dictionary = QuestGuide.where_is(place_id)
	if where.is_empty():
		return ""
	var label: String = str(where.get("name", place_id))
	var pose: Dictionary = FarmMapUI.local_player_pose()
	if where.has("at") and pose.has("at"):
		var dist_m: int = roundi((pose["at"] as Vector2).distance_to(where["at"] as Vector2))
		return "%s (%s m)" % [label, SP811.integer(dist_m)]
	return label


## Whether the top idea may stand in when nothing else leads: through the farm's first forty days,
## and in a new guest's first days on an older farm.
func _idea_days() -> bool:
	return GameClock.get_day_index() <= int(DataManager.get_number(QuestGuide.TABLE, "idea_days", 0.0)) or FirstDays.is_newcomer(GameState, GameState.local_player_id)


## Whether the top idea is what the phone is left with, so it has to stay fresh. While a quest or
## anything else leads (_watch_lead), the ideas cost nothing.
func _idea_may_lead() -> bool:
	return _idea_days() and (_lead_seen.is_empty() or _lead_seen[0] in ["", "early"])


## Through those days the top WHAT NOW? idea stands in when nothing else leads, so the
## phone always names a next thing to do. {} later on, and with "Show the way" off.
func early_idea() -> Dictionary:
	if not _idea_days() or not GameSettings.show_the_way() or _ideas.is_empty() or _ideas[0].id == "rest":
		return {}
	return _ideas[0]


## The quest that leads by itself changes with the hour too, when its step starts or stops waiting
## (QuestLead.waits), and nothing else tells the phone and its arrow of that.
func _watch_lead() -> void:
	var now: Array = _lead_now()
	if now == _lead_seen:
		return
	_lead_seen = now
	_find_step()
	_refresh_quests_card()
	_refresh_strip()
	idea_changed.emit()


func _lead_now() -> Array:
	var active: Dictionary = _active_target()
	return [active.source, active.place, active.get("quest", "")]


func _active_target() -> Dictionary:
	return QuestGuide.active_target(GameState, GameState.local_player_id, _choice, early_idea())


func _find_step() -> void:
	if _pinned_label == null:
		return
	var active: Dictionary = _active_target()
	var line: String = ""
	var map_id: String = QuestGuide.map_target()
	if GameSettings.phone_card("step"):
		match active.source:
			"errand":
				line = "NOW: " + QuestGuide.errand_words()
				if map_id != "":
					line += ". After that: " + _map_lead_line(map_id)
			"map":
				line = "MAP: " + _map_lead_line(map_id)
			"idea":
				line = NEXT + ": " + str(active.idea.text)
			"early", "crop":
				var idea: Dictionary = active.idea
				line = "%s: %s - %s" % ([NEXT, idea.why, idea.text] if idea.kind == "Goal" else [NEXT, idea.text, idea.why])
			"pin", "opening", "quest":
				for row: Dictionary in QuestLog.open_of(GameState, GameState.local_player_id):
					if row.id == active.quest:
						var step: String = _recal_short if row.id == RecoveryChain.QUEST else QuestLog.step_text(row)
						line = "%s: %s%s" % ["PINNED" if active.source == "pin" else NEXT, row.title, "" if step == "" else " - " + step]
						break
	_pinned_label.visible = line != ""
	if _goal_card != null:
		_goal_card.visible = _pinned_label.visible
	if _stop_map_button != null:
		_stop_map_button.visible = map_id != "" and _pinned_label.visible
		if _stop_map_button.visible:
			_stop_map_button.text = FarmMapUI.stop_text()
	if line != "":
		_pinned_label.text = PlayerText.glue(line)
		_led_line = _pinned_label.text if active.source == "early" else ""
		_update_goal_way_chip()


func _update_goal_way_chip() -> void:
	if _way_chip == null:
		return
	var on: bool = GameSettings.show_the_way()
	_way_chip.text = "GUIDE ARROW: ON (press to hide)" if on else "GUIDE ARROW: OFF (press to show)"
	_ink(_way_chip, ScopeTheme.CARD_OK if on else ScopeTheme.CARD_INK_MUTED)


func _on_goal_pressed() -> void:
	GameSettings.set_show_the_way(not GameSettings.show_the_way())
	QuestPin.refresh()
	_update_goal_way_chip()


## Keep the same controls under the mouse and the same focus across a refresh.
func _make_ideas() -> void:
	var rows: VBoxContainer = _make_card("WhatNow")
	_tasks_page.add_child(rows.get_parent())
	_idea_hint = _card_caption("")
	_idea_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rows.add_child(_idea_hint)
	for i: int in 3:
		var line := HBoxContainer.new()
		rows.add_child(line)
		var button := Button.new()
		button.name = "Idea%d" % i
		button.theme_type_variation = ScopeTheme.PHONE_KEY_OUTLINE
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.size_flags_horizontal = SIZE_EXPAND_FILL
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.focus_mode = FOCUS_NONE
		_size_key(button, 16)
		FieldPanel.says_why(button)
		button.pressed.connect(_choose.bind(i))
		line.add_child(button)
		_idea_buttons.append(button)


func _choose(index: int) -> void:
	if index >= _ideas.size() or _has_pin:
		return
	var idea: Dictionary = _ideas[index]
	_choice = {} if _choice.get("id") == idea.id or idea.kind == "Rest" else idea
	if not _choice.is_empty():
		QuestGuide.stop_leading()
	_keep_choice()
	_draw_ideas()
	_find_step()
	_refresh_quests_card()
	_refresh_strip()
	idea_changed.emit()


## The next scene has a phone of its own: it takes the choice up from here.
func _keep_choice() -> void:
	GameState._idea_choice = {} if _choice.is_empty() else {"row": _choice, "day": GameClock.get_day_index()}


func _refresh_ideas(reopen: bool = false) -> void:
	if _idea_hint == null:
		return
	_idea_wait = 1.0
	var previous: String = _choice.get("text", "")
	var led: Dictionary = _led
	var day: int = GameClock.get_day_index()
	if _idea_day < 0 and GameState._idea_choice.get("day") == day:
		_choice = GameState._idea_choice.row
		_idea_day = day
		idea_changed.emit()
	var turned: bool = day != _idea_day
	var keep: Array[String] = []
	if not turned and not reopen and _tasks_page.is_visible_in_tree():
		for row: Dictionary in _ideas:
			keep.append(row.id)
	var chosen: String = "" if turned or _has_pin else _choice.get("id", "")
	var fresh: Array[Dictionary] = WhatNow.shortlist(GameState, GameState.local_player_id, keep, chosen)
	_idea_day = day
	if not _choice.is_empty():
		var gone_out: bool = str(_choice.id).begins_with("talk/") and not GameState.talked_today(_choice.place, GameState.local_player_id) and not GameState.npc_present(_choice.place)
		var match_at: int = fresh.find_custom(func(row: Dictionary) -> bool: return row.id == _choice.id)
		if not turned and not _has_pin and match_at >= 0:
			_choice = fresh[match_at]
		elif chosen != "" and (gone_out or WhatNow.waits(GameState, GameState.local_player_id, _choice)):
			if gone_out:
				_choice.text = QuestGuide.NOT_HERE % NpcFigure.NAMES[_choice.place]
			_choice.why = "Choose again to let go."
			fresh = fresh.filter(func(row: Dictionary) -> bool: return row.kind not in [_choice.kind, "Rest"])
			fresh.resize(mini(2, fresh.size()))
			fresh.append(_choice)
		# A full list can hide today's game while the player is walking there.
		elif not chosen.begins_with(TodaySpots.PREFIX) or WhatNow._done(GameState, GameState.local_player_id, _choice):
			_choice = {}
			idea_changed.emit()
		_keep_choice()
	if not reopen and not turned and _tasks_page.is_visible_in_tree():
		# Keep an unfinished row in its slot when a new, higher priority job arrives.
		for i: int in mini(_ideas.size(), fresh.size()):
			if str(_ideas[i].id).begins_with(TodaySpots.PREFIX) or str(fresh[i].id).begins_with(TodaySpots.PREFIX):
				break
			var at: int = fresh.find_custom(func(row: Dictionary) -> bool: return row.id == _ideas[i].id)
			if at >= 0:
				var swap: Dictionary = fresh[at]
				fresh[at] = fresh[i]
				fresh[i] = swap
	_ideas = fresh
	_led = early_idea()
	_draw_ideas()
	if previous != _choice.get("text", "") or _led != led:
		_find_step()
		_refresh_quests_card()
	if _led.get("place", "") != led.get("place", ""):
		idea_changed.emit()


## A row that does nothing (a pin leads, or it is the rest) is only there to be read.
func _set_idea_stop(button: Button) -> void:
	var works: bool = _keys_in and not button.disabled and button.get_parent().visible
	button.focus_mode = FOCUS_ALL if works else FOCUS_NONE


func _draw_ideas() -> void:
	var held: Control = _held_stop()
	const PICTURES: Dictionary = {"Goal": &"star", "Farm": &"house", "Today": &"log", "Little": &"paw", "Rest": &"heart"}
	var hint: String = "Unpin your quest to choose." if _has_pin else "[%s] Choose or let go" % Controls.short_prompt(&"ui_accept")
	_idea_hint.text = "WHAT NOW?     " + hint
	for i: int in _idea_buttons.size():
		var button: Button = _idea_buttons[i]
		var line: Control = button.get_parent()
		line.visible = i < _ideas.size()
		if not line.visible:
			_set_idea_stop(button)
			continue
		var row: Dictionary = _ideas[i]
		button.disabled = _has_pin or row.kind == "Rest"
		_set_idea_stop(button)
		if button.get_meta("kind", "") != row.kind:
			button.set_meta("kind", row.kind)
			if line.get_child_count() > 1:
				line.get_child(0).free()
			var picture := NotebookSticker.new(PICTURES[row.kind], true, row.kind, scaled(34))
			picture.size_flags_vertical = SIZE_SHRINK_CENTER
			line.add_child(picture)
			line.move_child(picture, 0)
		var title: String = "Little things" if row.kind == "Little" else row.kind
		var mark: String = "Chosen · " if _choice.get("id") == row.id else ""
		button.text = "%s%s · %s\n%s" % [mark, title, row.text, row.why]
		if mark != "":
			var way: String = _way_words(str(row.get("place", "")))
			if way != "":
				button.text += "\n" + way
	_say_pinned()  # with the rows, so the distance stays true while the player walks
	if held in _idea_buttons and not held.has_focus():
		_mind_the_keys()


## The goal line on the TASKS page. A quest that leads says which way it is, as a chosen idea does.
func _say_pinned() -> void:
	if _tasks_pinned_label == null:
		return
	var line: String = _pinned_label.text if _pinned_label.visible else "No pinned goal."
	var active: Dictionary = _active_target()
	if _pinned_label.visible and active.source in ["pin", "opening", "quest"]:
		var way: String = _way_words(str(active.place))
		if way != "":
			line += "\n" + way
	_tasks_pinned_label.text = line
	_tasks_pinned_label.show()


## Which way the chosen task is. Only the farm has an arrow (QuestGuide), so only there.
func _way_words(place: String) -> String:
	var guide := get_tree().get_first_node_in_group(QuestGuide.GROUP) as QuestGuide if is_inside_tree() else null
	return "" if guide == null else guide.way_words(place)


func _refresh_quests_card() -> void:
	if _quests_card == null:
		return
	var lists: Dictionary = QuestLog.of(GameState, GameState.local_player_id)
	var open_rows: Array = lists.get(QuestLog.OPEN, [])
	var active: Dictionary = _active_target()
	# A quest that leads by itself keeps its row, so it can still be pinned here.
	var guided_id: String = "" if active.source == "quest" else str(active.get("quest", ""))
	var pinned_id: String = QuestPin.pinned()
	_say_pinned()
	var ask: Dictionary = QuestEngine.daily_ask(GameState, GameState.local_player_id)
	if not ask.is_empty():
		var ask_title: String = str(ask.get("title", "Daily ask"))
		var ask_done: bool = QuestEngine.daily_done(GameState, GameState.local_player_id)
		_daily_ask_label.text = PlayerText.glue("DAILY ASK: %s%s" % [ask_title, " (done)" if ask_done else ""])
		_daily_ask_label.show()
	else:
		_daily_ask_label.hide()
	var entries: Array[Dictionary] = []
	var sig: PackedStringArray = []
	for row: Dictionary in open_rows:
		var qid: String = str(row.get("id", ""))
		if qid == "" or qid == guided_id:
			continue
		if entries.size() >= MAX_OPEN_QUESTS_SHOWN:
			break
		var title: String = str(row.get("title", qid))
		var step: String = _recal_short if row.id == RecoveryChain.QUEST else QuestLog.step_text(row)
		var label_text: String = PlayerText.glue(("PINNED · " if qid == pinned_id else "PIN · ") + title + ("" if step == "" else " - " + step))
		entries.append({"id": qid, "text": label_text})
		sig.append(qid + "|" + label_text)
	if sig != _open_quest_signature:
		_open_quest_signature = sig
		# A pin pressed by key is redrawn with new words: the keys stay on it.
		var held: Control = _held_stop()
		var held_name: StringName = held.name if held != null else &""
		var held_at: int = held.get_index() if held != null and held.get_parent() == _open_quests_box else -1
		var held_y: float = held.get_global_rect().get_center().y if held != null else 0.0
		for child: Node in _open_quests_box.get_children():
			_open_quests_box.remove_child(child)
			child.queue_free()
		for entry: Dictionary in entries:
			var qid: String = str(entry["id"])
			var btn := Button.new()
			btn.name = "PinQuest_" + qid
			btn.theme_type_variation = ScopeTheme.PHONE_KEY_OUTLINE
			btn.focus_mode = Control.FOCUS_ALL if _keys_in else Control.FOCUS_NONE
			btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
			btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_size_key(btn, 13)
			btn.text = str(entry["text"])
			btn.pressed.connect(func() -> void: QuestPin.pin(qid))
			_open_quests_box.add_child(btn)
			if _keys_in and btn.name == held_name:
				btn.grab_focus()
		# The guided quest has no row here, so a pin takes its own row away: the keys go to the next one.
		if _keys_in and held_at >= 0 and _held_stop() == null and not entries.is_empty():
			(_open_quests_box.get_child(mini(held_at, entries.size() - 1)) as Control).grab_focus()
			_settle_on_quest(held_y)
	_quests_card.visible = _pinned_label.visible or _daily_ask_label.visible or not entries.is_empty()


## Once the new rows have their places: a quest out of the window passes the keys to the one in it
## that is nearest to `y`, where the player was looking. The page scrolls only when there is none.
func _settle_on_quest(y: float) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	var held: Control = _held_stop()
	if not _keys_in or held == null or held.get_parent() != _open_quests_box or _row_in_view(held):
		return
	var nearest: Control = null
	for row: Control in _open_quests_box.get_children():
		if _row_in_view(row) and (nearest == null or absf(row.get_global_rect().get_center().y - y) < absf(nearest.get_global_rect().get_center().y - y)):
			nearest = row
	if nearest != null:
		nearest.grab_focus()
	else:
		_show_stop(held)


func _refresh_tanks_card() -> void:
	if _tanks_card == null or _extra_tanks_box == null:
		return
	var extra_count: int = 0
	for id: String in GameState.enclosures.keys():
		if not GameState.is_caught(id) or StringName(id) in GameState.NO_DOME_TANK:
			continue
		var line: String = GameState.enclosure_text(id)
		if line == "":
			continue
		# The webbing percent brings this here all day long, so a row is kept and only its words change.
		if extra_count == _extra_tanks_box.get_child_count():
			var fresh := Label.new()
			fresh.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			fresh.add_theme_font_size_override(&"font_size", scaled_font(14))
			_ink(fresh)
			_extra_tanks_box.add_child(fresh)
		(_extra_tanks_box.get_child(extra_count) as Label).text = PlayerText.glue(line)
		extra_count += 1
	while _extra_tanks_box.get_child_count() > extra_count:
		var old: Node = _extra_tanks_box.get_child(-1)
		_extra_tanks_box.remove_child(old)
		old.queue_free()
	# Drift counts the extra dome tanks, not their progress. The first draw already reads it.
	if _dome_tanks != extra_count:
		var first: bool = _dome_tanks < 0
		_dome_tanks = extra_count
		if not first:
			_refresh_exposure()
	# The way back uses the same line of words but is on DRIVE.
	var main_tank: bool = _molt_label != null and _molt_label.text != "" and _way == ""
	if _molt_label != null:
		_molt_label.visible = main_tank
	_tanks_card.visible = main_tank or extra_count > 0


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
	rows.add_theme_constant_override(&"separation", roundi(scaled(5.0)))
	card.add_child(rows)
	return rows


func _card_caption(text: String) -> Label:
	var lbl := Label.new()
	lbl.text = text
	lbl.add_theme_font_size_override(&"font_size", scaled_font(12))
	_ink(lbl, ScopeTheme.CARD_INK_MUTED)
	return lbl


## Writes `label` only when its words change, and says whether they did.
func _say(label: Label, words: String) -> bool:
	if label.text == words:
		return false
	label.text = words
	return true


## Setting a color again restyles the label even when it is the same one, and some rows ask every frame.
func _ink(label: Label, color: Color = ScopeTheme.CARD_INK) -> void:
	if label.has_theme_color_override(&"font_color") and label.get_theme_color(&"font_color") == color:
		return
	label.add_theme_color_override(&"font_color", color)


## The drift reading sits on a cream card: the number big in dark ink, the meter,
## the state a coloured chip, the zero key outlined.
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
	_drift_meter = BandMeter.new()
	_drift_meter.name = "DriftMeter"
	_drift_meter.custom_minimum_size = Vector2(0, scaled(26.0))
	_drift_meter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_child(_drift_meter)
	rows.move_child(_drift_meter, _drift_value.get_index() + 1)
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


## Day, time, weather and credits on one cream card.
func _card_the_header() -> void:
	var row: Node = _credits_label.get_parent()
	var content: Node = row.get_parent()
	var rows := _make_card("HeaderCard")
	var card: Node = rows.get_parent()
	content.add_child(card)
	content.move_child(card, row.get_index())
	row.reparent(rows, false)
	_weather_label.name = "WeatherLabel"
	_weather_label.add_theme_font_size_override(&"font_size", scaled_font(13))
	_weather_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rows.add_child(_weather_label)
	_ore_label.reparent(rows, false)
	_ink(_clock_label)
	_ink(_credits_label)
	_ink(_ore_label, ScopeTheme.CARD_INK_MUTED)


func _build_pages() -> void:
	var content: VBoxContainer = _bezel.get_node("Screen/Content")
	var header_card: Control = content.get_node("HeaderCard")
	for sep_name: String in ["Sep1", "Sep2", "LogCaption"]:
		if content.has_node(sep_name):
			(content.get_node(sep_name) as Control).hide()
	# 1. Page bar under the top strip: DRIVE, TASKS, COMMS (word + icon).
	_page_bar = HBoxContainer.new()
	_page_bar.name = "PageBar"
	_page_bar.add_theme_constant_override(&"separation", roundi(scaled(6.0)))
	content.add_child(_page_bar)
	content.move_child(_page_bar, header_card.get_index() + 1)
	_page_buttons.clear()
	_page_icons.clear()
	for i: int in PAGE_NAMES.size():
		var btn := Button.new()
		btn.name = "Page" + PAGE_NAMES[i].capitalize()
		btn.focus_mode = Control.FOCUS_NONE
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, scaled(46.0))
		btn.theme_type_variation = ScopeTheme.PHONE_TAB
		var inner := VBoxContainer.new()
		inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inner.alignment = BoxContainer.ALIGNMENT_CENTER
		inner.add_theme_constant_override(&"separation", 1)
		inner.set_anchors_preset(Control.PRESET_FULL_RECT)
		var icon := _PageIcon.new(i)
		icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		var word := Label.new()
		word.name = "Word"
		word.text = PAGE_NAMES[i]
		word.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		word.add_theme_font_size_override(&"font_size", scaled_font(12))
		word.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inner.add_child(icon)
		inner.add_child(word)
		var mark := _PageMark.new()
		mark.name = "Mark"
		mark.modulate.a = 0.0
		inner.add_child(mark)
		btn.add_child(inner)
		if i == Page.COMMS:
			_comms_dot = _UnreadDot.new()
			_comms_dot.name = "UnreadDot"
			_comms_dot.set_anchors_preset(Control.PRESET_TOP_RIGHT)
			_comms_dot.offset_left = -12
			_comms_dot.offset_right = -2
			_comms_dot.offset_top = 3
			_comms_dot.offset_bottom = 13
			_comms_dot.hide()
			btn.add_child(_comms_dot)
		var idx: int = i
		btn.pressed.connect(func() -> void: set_page(idx as Page))
		_page_bar.add_child(btn)
		_page_buttons.append(btn)
		_page_icons.append(icon)

	# 2. One-line warning banner under the page buttons, visible on all pages.
	_warning_banner = PanelContainer.new()
	_warning_banner.name = "WarningBanner"
	var warn_box := ScopeTheme.state_chip_box(COLOR_WARN)
	warn_box.content_margin_left = scaled(8.0)
	warn_box.content_margin_right = scaled(8.0)
	warn_box.content_margin_top = scaled(3.0)
	warn_box.content_margin_bottom = scaled(3.0)
	_warning_banner.add_theme_stylebox_override(&"panel", warn_box)
	_warning_label = Label.new()
	_warning_label.name = "WarningLabel"
	_warning_label.max_lines_visible = 1
	_warning_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_warning_label.add_theme_font_size_override(&"font_size", scaled_font(14))
	_warning_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_warning_banner.add_child(_warning_label)
	_warning_banner.hide()
	content.add_child(_warning_banner)
	content.move_child(_warning_banner, _page_bar.get_index() + 1)

	# 3. Single scrolling page body; strip, page buttons, warnings and bottom keys stay put.
	_page_scroll = ScrollContainer.new()
	_page_scroll.name = "PageScroll"
	_page_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_page_scroll.custom_minimum_size = Vector2(0, scaled(60.0))
	_page_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_page_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(_page_scroll)
	content.move_child(_page_scroll, _warning_banner.get_index() + 1)
	_log_scroll = _page_scroll

	_page_stack = VBoxContainer.new()
	_page_stack.name = "PageStack"
	_page_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_page_stack.add_theme_constant_override(&"separation", roundi(scaled(8.0)))
	_page_scroll.add_child(_page_stack)

	# --- DRIVE PAGE (max 4 blocks) ---
	_drive_page = VBoxContainer.new()
	_drive_page.name = "DrivePage"
	_drive_page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_drive_page.add_theme_constant_override(&"separation", roundi(scaled(8.0)))
	_page_stack.add_child(_drive_page)

	# Block 1: Compact telemetry card (signal, battery, fuel, speed).
	var telem_rows := _make_card("TelemetryCard")
	_telemetry_card = telem_rows.get_parent() as PanelContainer
	_drive_page.add_child(_telemetry_card)
	var signal_row: Node = _link_label.get_parent()
	# In the Olympus tube the way back is the first thing to read, on foot too.
	_way_label = Label.new()
	_way_label.name = "WayBackLabel"
	_way_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_way_label.add_theme_font_size_override(&"font_size", scaled_font(18))
	_ink(_way_label)
	_way_label.hide()
	telem_rows.add_child(_way_label)
	_relay_label.reparent(telem_rows, false)
	signal_row.reparent(telem_rows, false)
	_lag_label.reparent(telem_rows, false)
	_readings.reparent(telem_rows, false)
	_relay_status_label.reparent(telem_rows, false)
	_spool_label.reparent(telem_rows, false)
	_lights_label.reparent(telem_rows, false)
	_build_label.reparent(telem_rows, false)
	_ink(_relay_label, ScopeTheme.CARD_INK_MUTED)
	for caption: Node in signal_row.get_children():
		if caption is Label and caption != _link_label:
			_ink(caption as Label, ScopeTheme.CARD_INK_MUTED)
	_ink(_lag_label)
	_ink(_speed_label)
	_ink(_spool_label, ScopeTheme.CARD_INK_MUTED)
	_ink(_build_label)

	# Block 2: Steering card (BandMeter + ZERO STEERING).
	_drift_card.reparent(_drive_page, false)

	# Block 3: Pinned goal card with NotebookSticker (pressing toggles show-the-way).
	var goal_rows := _make_card("GoalCard")
	_goal_card = goal_rows.get_parent() as PanelContainer
	_drive_page.add_child(_goal_card)
	_goal_button = Button.new()
	_goal_button.name = "GoalToggleButton"
	_goal_button.flat = true
	_goal_button.focus_mode = Control.FOCUS_NONE
	_goal_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_goal_button.pressed.connect(_on_goal_pressed)
	var goal_hbox := HBoxContainer.new()
	goal_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	goal_hbox.add_theme_constant_override(&"separation", roundi(scaled(8.0)))
	goal_hbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	# A Button does not grow with a child, so it takes the row's height.
	goal_hbox.minimum_size_changed.connect(func() -> void:
		_goal_button.custom_minimum_size.y = goal_hbox.get_combined_minimum_size().y)
	var sticker := NotebookSticker.new(&"star", true, "pinned_goal", scaled(34.0))
	sticker.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	goal_hbox.add_child(sticker)
	var goal_text_col := VBoxContainer.new()
	goal_text_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	goal_text_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	goal_text_col.add_theme_constant_override(&"separation", 2)
	_pinned_label.reparent(goal_text_col, false)
	_pinned_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ink(_pinned_label)
	_way_chip = Label.new()
	_way_chip.name = "WayChip"
	_way_chip.add_theme_font_size_override(&"font_size", scaled_font(12))
	_way_chip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	goal_text_col.add_child(_way_chip)
	goal_hbox.add_child(goal_text_col)
	_goal_button.add_child(goal_hbox)
	goal_rows.add_child(_goal_button)
	_stop_map_button = Button.new()
	_stop_map_button.name = "StopMapButton"
	_stop_map_button.text = FarmMapUI.STOP_TEXT
	_stop_map_button.theme_type_variation = ScopeTheme.PHONE_KEY_OUTLINE
	_stop_map_button.focus_mode = FOCUS_NONE
	_size_key(_stop_map_button, 14)
	_stop_map_button.pressed.connect(QuestGuide.stop_leading)
	_stop_map_button.hide()
	goal_rows.add_child(_stop_map_button)
	_update_goal_way_chip()
	_goal_card.hide()

	# Quick re-entry button on DRIVE when parked in Bram's bay after pressing BACK.
	_bay_banner_button = Button.new()
	_bay_banner_button.name = "OpenBayButton"
	_bay_banner_button.text = "OPEN BRAM'S BAY"
	_bay_banner_button.theme_type_variation = ScopeTheme.PHONE_KEY
	_bay_banner_button.focus_mode = Control.FOCUS_NONE
	_bay_banner_button.custom_minimum_size = Vector2(0, scaled(36.0))
	_size_key(_bay_banner_button, 14)
	_bay_banner_button.pressed.connect(func() -> void: open_bay())
	_bay_banner_button.hide()
	_drive_page.add_child(_bay_banner_button)
	_drive_page.move_child(_bay_banner_button, 0)

	# --- BRAM'S BAY PAGE AREA (parked rows only; own title + BACK, no nested scrollbar) ---
	_bay_page = VBoxContainer.new()
	_bay_page.name = "BayPage"
	_bay_page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bay_page.add_theme_constant_override(&"separation", roundi(scaled(8.0)))
	_bay_page.hide()
	_page_stack.add_child(_bay_page)
	var bay_head_rows := _make_card("BayHeaderCard")
	_bay_page.add_child(bay_head_rows.get_parent())
	var bay_head := HBoxContainer.new()
	bay_head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bay_title_label = Label.new()
	_bay_title_label.name = "BayTitleLabel"
	_bay_title_label.text = "BRAM'S BAY"
	_bay_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bay_title_label.add_theme_font_size_override(&"font_size", scaled_font(16))
	_ink(_bay_title_label)
	bay_head.add_child(_bay_title_label)
	_bay_back_button = Button.new()
	_bay_back_button.name = "BayBackButton"
	_bay_back_button.text = "BACK"
	_bay_back_button.theme_type_variation = ScopeTheme.PHONE_KEY_OUTLINE
	_bay_back_button.focus_mode = Control.FOCUS_NONE
	_size_key(_bay_back_button, 13)
	_bay_back_button.pressed.connect(close_bay)
	bay_head.add_child(_bay_back_button)
	bay_head_rows.add_child(bay_head)
	_sell_key = SellKey.new()
	_sell_key.name = "SellButton"
	_sell_key.theme_type_variation = ScopeTheme.PHONE_KEY
	_sell_key.custom_minimum_size.y = scaled(92.0)
	_size_key(_sell_key, 24)
	_sell_key.pressed.connect(func() -> void: sell_pressed.emit())
	PhoneZoom.tall(_sell_key)
	_bay_page.add_child(_sell_key)
	var bay_body_rows := _make_card("BayBodyCard")
	_bay_page.add_child(bay_body_rows.get_parent())
	_bram_scroll.reparent(bay_body_rows, false)
	_bram_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_bram_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_bram_scroll.custom_minimum_size = Vector2.ZERO
	_bram_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ink(_bram_label)

	# --- TASKS PAGE (max 4 blocks) ---
	_tasks_page = VBoxContainer.new()
	_tasks_page.name = "TasksPage"
	_tasks_page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tasks_page.add_theme_constant_override(&"separation", roundi(scaled(8.0)))
	_tasks_page.hide()
	_page_stack.add_child(_tasks_page)
	_make_ideas()

	# Block 1: Credibility, contract, exposure, gauge set.
	var cred_rows := _make_card("CredibilityCard")
	_credibility_card = cred_rows.get_parent() as PanelContainer
	_tasks_page.add_child(_credibility_card)
	cred_rows.add_child(_card_caption("LAB & CONTRACT"))
	_recal_title = _card_caption("")
	_recal_step = ScopeTheme.label("", ScopeTheme.CARD_INK, scaled_font(16))
	cred_rows.add_child(_recal_title)
	cred_rows.add_child(_recal_step)
	_recal_label.add_theme_font_size_override(&"font_size", scaled_font(13))
	for node: Label in [_recal_label, _credibility_label, _certainty_label, _exposure_label, _gauge_label]:
		node.reparent(cred_rows, false)
		if node != _certainty_label:
			_ink(node)

	# Block 2: Pinned quest, daily ask, and up to 3 open quests (press to pin).
	var quests_rows := _make_card("QuestsCard")
	_quests_card = quests_rows.get_parent() as PanelContainer
	_tasks_page.add_child(_quests_card)
	quests_rows.add_child(_card_caption("QUESTS"))
	_tasks_pinned_label = Label.new()
	_tasks_pinned_label.name = "TasksPinnedLabel"
	_tasks_pinned_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tasks_pinned_label.add_theme_font_size_override(&"font_size", scaled_font(15))
	_ink(_tasks_pinned_label)
	quests_rows.add_child(_tasks_pinned_label)
	_daily_ask_label = Label.new()
	_daily_ask_label.name = "DailyAskLabel"
	_daily_ask_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_daily_ask_label.add_theme_font_size_override(&"font_size", scaled_font(14))
	_ink(_daily_ask_label, ScopeTheme.CARD_OK)
	_daily_ask_label.hide()
	quests_rows.add_child(_daily_ask_label)
	_open_quests_box = VBoxContainer.new()
	_open_quests_box.name = "OpenQuestsBox"
	_open_quests_box.add_theme_constant_override(&"separation", roundi(scaled(4.0)))
	quests_rows.add_child(_open_quests_box)

	# Block 3: Dome tanks.
	var tanks_rows := _make_card("TanksCard")
	_tanks_card = tanks_rows.get_parent() as PanelContainer
	_tasks_page.add_child(_tanks_card)
	_tanks_caption = _card_caption("DOME TANKS")
	tanks_rows.add_child(_tanks_caption)
	_molt_label.reparent(tanks_rows, false)
	_ink(_molt_label)
	_extra_tanks_box = VBoxContainer.new()
	_extra_tanks_box.name = "ExtraTanksBox"
	_extra_tanks_box.add_theme_constant_override(&"separation", roundi(scaled(4.0)))
	tanks_rows.add_child(_extra_tanks_box)
	_tanks_card.hide()

	# Block 4: Jobs (driver takes from phone; on foot takes at the job board).
	var jobs_rows := _make_card("JobsCard")
	_jobs_card = jobs_rows.get_parent() as PanelContainer
	_tasks_page.add_child(_jobs_card)
	jobs_rows.add_child(_card_caption("JOBS"))
	jobs_rows.add_child(_jobs_scroll)

	# --- COMMS PAGE (max 2 blocks) ---
	_comms_page = VBoxContainer.new()
	_comms_page.name = "CommsPage"
	_comms_page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_comms_page.add_theme_constant_override(&"separation", roundi(scaled(8.0)))
	_comms_page.hide()
	_page_stack.add_child(_comms_page)

	# Block 1: Latest letter card.
	var letters_rows := _make_card("LettersCard")
	_letters_card = letters_rows.get_parent() as PanelContainer
	_comms_page.add_child(_letters_card)
	letters_rows.add_child(_card_caption("LETTER"))
	_message.add_theme_font_size_override(&"font_size", scaled_font(14))
	_ink(_message)
	letters_rows.add_child(_message)
	_letters_card.hide()

	# Slice 567: the eclipse calendar, once the Society's flag stood in the middle.
	var calendar_rows := _make_card("CalendarCard")
	_comms_page.add_child(calendar_rows.get_parent())
	calendar_rows.add_child(_card_caption(UmbraCalendar.words("title")))
	calendar_rows.add_child(UmbraCalendar.new(_calendar_label))

	# Block 2: Past messages feed (newest first, sender + game time, max 99).
	var comms_rows := _make_card("LogCard")
	_comms_page.add_child(comms_rows.get_parent())
	comms_rows.add_child(_card_caption("COMMS"))
	_comms_empty_label = Label.new()
	_comms_empty_label.name = "CommsEmptyLabel"
	_comms_empty_label.text = "No messages yet."
	_comms_empty_label.add_theme_font_size_override(&"font_size", scaled_font(14))
	_ink(_comms_empty_label, ScopeTheme.CARD_INK_MUTED)
	comms_rows.add_child(_comms_empty_label)
	_comms_list = VBoxContainer.new()
	_comms_list.name = "CommsList"
	_comms_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_comms_list.add_theme_constant_override(&"separation", roundi(scaled(6.0)))
	comms_rows.add_child(_comms_list)
	_log_label.reparent(comms_rows, false)
	_log_label.hide()
	_ink(_log_label)
	_log_label.add_theme_font_size_override("font_size", scaled_font(14))

	# 4. Fixed bottom keys: ENTER DOME + one context button (wrap / spool / loom).
	var old_action_row: Node = _dome_button.get_parent()
	_footer_bar = HBoxContainer.new()
	_footer_bar.name = "FooterBar"
	_footer_bar.add_theme_constant_override(&"separation", roundi(scaled(6.0)))
	content.add_child(_footer_bar)
	_dome_button.reparent(_footer_bar, false)
	_wrap_encoder_button.reparent(_footer_bar, false)
	_slot_spool_button.reparent(_footer_bar, false)
	_footer_bar.add_child(_loom_button)
	if old_action_row != null and old_action_row != content:
		old_action_row.hide()
	_keep_unique_names()
	_refresh_footer_buttons()


func _keep_unique_names() -> void:
	for node: Node in [_relay_label, _link_label, _lag_label, _speed_label, _drift_value,
			_tolerance_label, _status_label, _zero_button, _log_label, _relay_status_label,
			_spool_label, _slot_spool_button, _wrap_encoder_button, _dome_button,
			_clock_label, _credits_label, _ore_label, _bram_scroll, _bram_panel,
			_bram_label, _trade_button]:
		if node != null:
			node.owner = self
			node.unique_name_in_owner = true
	for bar: ColorRect in _bars:
		bar.owner = self
		bar.unique_name_in_owner = true


## Hands the keys and the pad to the phone: arrows or the stick turn its pages and move over
## its keys, B or Esc gives them back, and so does any key that drives. The first stop is a page
## name or BACK, never a key that pays or accepts.
func enter_keys() -> bool:
	if _keys_in:
		return true
	if not is_visible_in_tree() or PlaytestNotes.is_typing() or QuestsUI.other_panel_open(get_tree(), self):
		return false
	if put_away:
		GameSettings.toggle_phone()
		if put_away:
			return false
	_keys_in = true
	add_to_group(QuestsUI.MODAL_GROUP)
	remove_meta(PhoneZoom.NO_CLOSE)
	_stick_spent.clear()
	for axis: JoyAxis in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y]:
		if absf(Pads.left_stick()[axis]) >= STICK_REST:
			_stick_spent[axis] = true
	_set_stops(Control.FOCUS_ALL)
	_take_first_stop()
	return true


## Turns to the WHAT NOW? list with the keys on its first idea that does something.
func show_ideas() -> void:
	set_page(Page.TASKS)
	for button: Button in _idea_buttons:
		if button.is_visible_in_tree() and not button.disabled:
			button.grab_focus()
			_show_stop(button)
			return
	_take_first_stop()


func leave_keys() -> void:
	if not _keys_in:
		return
	_keys_in = false
	remove_from_group(QuestsUI.MODAL_GROUP)
	set_meta(PhoneZoom.NO_CLOSE, true)
	var held: Control = _held_stop()
	if held != null:
		held.release_focus()
	_set_stops(Control.FOCUS_NONE)


func has_keys() -> bool:
	return _keys_in


func _set_stops(mode: Control.FocusMode) -> void:
	var all: Array[Node] = _open_quests_box.get_children()
	all.append_array(_page_buttons)
	all.append_array([_goal_button, _stop_map_button, _bay_banner_button, _bay_back_button, _sell_key])
	for stop: Control in all:
		stop.focus_mode = mode
	for button: Button in _idea_buttons:
		_set_idea_stop(button)


func _first_stop() -> Control:
	return _bay_back_button if _bay_open else _page_buttons[_page]


## BACK is brought into view when the bay was scrolled past it.
func _take_first_stop() -> void:
	_first_stop().grab_focus()
	_show_stop(_first_stop())


func _show_stop(stop: Control) -> void:
	if _page_scroll.is_ancestor_of(stop):
		_page_scroll.ensure_control_visible(stop)
	PhoneZoom.bring(stop)


## The phone's own key that has the focus, if any.
func _held_stop() -> Control:
	if not is_inside_tree():
		return null
	var held: Control = get_viewport().gui_get_focus_owner()
	return held if held != null and is_ancestor_of(held) else null


## What up and down move over: the page names as one row, then the open page's keys.
func _stops() -> Array[Control]:
	var stops: Array[Control] = [_page_buttons[_page]]
	var rows: Array[Control] = [_bay_back_button, _sell_key, _bay_banner_button, _goal_button, _stop_map_button]
	rows.append_array(_idea_buttons)
	rows.append_array(_open_quests_box.get_children())
	for row: Control in rows:
		if row.is_visible_in_tree() and not (row in _idea_buttons and row.disabled):
			stops.append(row)
	return stops


## A panel that opened, or a phone that went away, takes the keys back. A stop that vanished
## (BACK, after the bay closed) passes them to the next safe one.
func _mind_the_keys() -> void:
	if put_away or not is_visible_in_tree() or QuestsUI.other_panel_open(get_tree(), self):
		leave_keys()
	elif get_viewport().gui_get_focus_owner() == null:
		_take_first_stop()
	elif _held_stop() == null:
		leave_keys()


func _input(event: InputEvent) -> void:
	if not _keys_in:
		return
	if event is InputEventMouseButton or event is InputEventScreenTouch:
		if event.is_pressed():
			leave_keys()
		return
	var stick := event as InputEventJoypadMotion
	if stick != null:
		_push_stick(stick)
		return
	var key := event as InputEventKey
	if not event.is_pressed() or key != null and key.keycode in [KEY_SHIFT, KEY_CTRL, KEY_ALT, KEY_META]:
		return
	if event.is_action_pressed(&"ui_cancel"):
		leave_keys()
	elif event.is_action_pressed(&"ui_left", true):
		_turn_page(-1)
	elif event.is_action_pressed(&"ui_right", true):
		_turn_page(1)
	elif event.is_action_pressed(&"ui_up", true) or event.is_action_pressed(&"ui_focus_prev", true):
		_move_stop(-1)
	elif event.is_action_pressed(&"ui_down", true) or event.is_action_pressed(&"ui_focus_next", true):
		_move_stop(1)
	elif event.is_action_pressed(&"ui_accept", true):
		var held: Control = _held_stop()
		if held == null or _row_in_view(held):
			return
		# Scrolled out of the window: this press only shows it, the next one acts.
		_show_stop(held)
	elif event.is_action(&"phone_scroll_up") or event.is_action(&"phone_scroll_down"):
		return
	else:
		# Any other key is the player going on with the game, and it still does its own job.
		leave_keys()
		return
	get_viewport().set_input_as_handled()


## One push of the stick is one move. A trigger is the throttle: the player drives on.
func _push_stick(stick: InputEventJoypadMotion) -> void:
	if stick.axis in [JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT]:
		if stick.axis_value >= STICK_PUSH:
			leave_keys()
		return
	if not stick.axis in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y]:
		return
	get_viewport().set_input_as_handled()
	if absf(stick.axis_value) < STICK_REST:
		_stick_spent.erase(stick.axis)
	elif absf(stick.axis_value) >= STICK_PUSH and not _stick_spent.has(stick.axis):
		_stick_spent[stick.axis] = true
		var way: int = 1 if stick.axis_value > 0.0 else -1
		if stick.axis == JOY_AXIS_LEFT_X:
			_turn_page(way)
		else:
			_move_stop(way)


func _turn_page(way: int) -> void:
	set_page(posmod(int(_page) + way, _page_buttons.size()) as Page)
	_page_buttons[_page].grab_focus()


## Past the last key, up and down scroll the page, so a page with nothing to press can be read.
func _move_stop(way: int) -> void:
	var stops: Array[Control] = _stops()
	var at: int = maxi(stops.find(_held_stop()), 0)
	var last: bool = at == stops.size() - 1
	if way > 0 and last:
		_scroll_log_by(_log_page_step() / 2)
		return
	if way < 0 and last and _page_scroll.scroll_vertical > 0 and (at == 0 or not _row_in_view(stops[at])):
		_scroll_log_by(-_log_page_step() / 2)
		return
	at = clampi(at + way, 0, stops.size() - 1)
	stops[at].grab_focus()
	if at == 0:
		_page_scroll.scroll_vertical = 0
		_place_held = false
	else:
		_show_stop(stops[at])


func current_page() -> Page:
	return _page


func is_bay_open() -> bool:
	return _bay_open


func open_bay(animate: bool = true) -> void:
	if not _bay_present:
		return
	var changed: bool = not _bay_open
	_bay_open = true
	_sync_pages(changed, animate)


func close_bay() -> void:
	if not _bay_open:
		return
	_bay_open = false
	_sync_pages(true, true)


func set_page(page: Page, animate: bool = true) -> void:
	var changed: bool = _page != page or _bay_open
	_page = page
	_bay_open = false
	_sync_pages(changed, animate)


func _sync_pages(changed: bool, animate: bool) -> void:
	if _drive_page == null:
		return
	_drive_page.visible = not _bay_open and _page == Page.DRIVE
	_tasks_page.visible = not _bay_open and _page == Page.TASKS
	if changed and _tasks_page.visible:
		_refresh_ideas(true)
	_comms_page.visible = not _bay_open and _page == Page.COMMS
	if _bay_page != null:
		_bay_page.visible = _bay_open and _bay_present
	if _bay_banner_button != null:
		_bay_banner_button.visible = _bay_present and not _bay_open
	_see_comms()
	_style_page_bar()
	if changed:
		_page_scroll.scroll_vertical = 0
		_place_held = false
		var active_node: Control = _bay_page if (_bay_open and _bay_present) else [_drive_page, _tasks_page, _comms_page][int(_page)]
		if animate and not GameSettings.reduced_effects() and is_inside_tree():
			if _page_tween != null:
				_page_tween.kill()
			active_node.modulate.a = 0.0
			_page_tween = create_tween()
			_page_tween.tween_property(active_node, "modulate:a", 1.0, PAGE_TURN_SECONDS).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		else:
			for p: Control in [_drive_page, _tasks_page, _comms_page, _bay_page]:
				if p != null:
					p.modulate.a = 1.0
	_queue_fit_to_viewport()


func _style_page_bar() -> void:
	for i: int in _page_buttons.size():
		var active: bool = i == int(_page) and not _bay_open
		var btn: Button = _page_buttons[i]
		btn.theme_type_variation = ScopeTheme.PHONE_TAB_OPEN if active else ScopeTheme.PHONE_TAB
		if i < _page_icons.size():
			_page_icons[i].active = active
			_page_icons[i].queue_redraw()
		(btn.find_child("Mark", true, false) as Control).modulate.a = 1.0 if active else 0.0
		var word := btn.find_child("Word", true, false) as Label
		if word != null:
			word.add_theme_color_override(&"font_color", ScopeTheme.CARD_INK if active else ScopeTheme.INK)


## Bram's bay covers the page it was opened from, so COMMS under it is not read.
func _comms_seen() -> bool:
	return _page == Page.COMMS and not _bay_open and not put_away


func _see_comms() -> void:
	if _comms_seen():
		_forget_unread(_log_on(), GameSettings.phone_card("messages"))


func _forget_unread(read_log: bool = true, read_letters: bool = true) -> void:
	GameState.phone_forget_unread(read_log, read_letters)
	if read_log:
		for entry: Dictionary in _comms_entries:
			entry.unread = false
	_update_comms_dot()


## The dot speaks only for what COMMS would show: a card turned off in Settings is quiet here too.
func _update_comms_dot() -> void:
	if _comms_dot == null:
		return
	_comms_dot.visible = GameState.phone_unread_log and _log_on() or GameState.phone_unread_letter and GameSettings.phone_card("messages")


func _refresh_footer_buttons() -> void:
	if _footer_bar == null:
		return
	# One key at a time, and one that works: a grey key shows only when none of the three can be used.
	var spool_ready: bool = not _slot_spool_button.disabled
	var wrap_ready: bool = _wrap_open and not _wrap_encoder_button.disabled
	var show_spool: bool = spool_ready and (_offer == &"spool" or not wrap_ready)
	var show_wrap: bool = not show_spool and (wrap_ready or _wrap_open and _loom_button.disabled)
	# A Loom that is still a long way off stays out of the footer.
	var show_loom: bool = not show_wrap and not show_spool and (not _loom_button.disabled or WithinReach.open(GameState, &"loom"))
	_wrap_encoder_button.visible = show_wrap
	_slot_spool_button.visible = show_spool
	_loom_button.visible = show_loom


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
	_tolerance_label.text = PlayerText.glue("LIMIT ±%s°   JOBS ±%s° (%d %%)" % [
		SP811.number(mpe_deg, 2), SP811.number(mpe_deg * acceptance_ratio, 2), roundi(acceptance_ratio * 100.0)])
	if _drift_meter != null:
		_drift_meter.mpe = mpe_deg
		_drift_meter.acceptance_ratio = acceptance_ratio


func set_uplink(has_los: bool, quality: float, lag_s: float) -> void:
	var lit: int = ceili(clampf(quality, 0.0, 1.0) * _bars.size())
	for i: int in _bars.size():
		_bars[i].color = ScopeTheme.CARD_OK if i < lit else COLOR_BAR_OFF
	if not _linked or _link_warning == has_los:
		_linked = true
		_link_warning = not has_los
		_show_readings()
		_refresh_strip()
	var link: String = "LINK OK" if has_los else "LINK BLOCKED"
	if _link_label.text != link:
		_link_label.text = link
		_ink(_link_label, ScopeTheme.on_card(COLOR_OK if has_los else COLOR_FAIL))
	_lag_label.text = "LAG  %d ms" % roundi(lag_s * 1000.0)


func set_speed(mps: float) -> void:
	var text: String = "SPEED  %.1f m/s" % absf(mps)
	if _speed_label.text != text:
		_speed_label.text = text
	var shown: Array[bool] = [_readings.visible, _speed_label.visible]
	_speed_label.visible = _driving and GameSettings.phone_card("tractor")
	if _speed_label.visible:
		_readings.show()
	if shown != [_readings.visible, _speed_label.visible]:
		_show_readings()


## The rover's battery sensor: `charge` is 0..1 (GameState.rover_charge). The pack's
## voltage is amber when low and red when nearly flat.
func set_battery(charge: float) -> void:
	# The farm calls this every frame. The row is written in one go, and the cards are laid out
	# again only when a row comes or goes.
	var shown: Array[bool] = [_readings.visible, _battery_label.visible]
	var volts: String = RoverBattery.text(RoverBattery.shown_voltage(charge))
	var changed: bool = _say(_battery_label, "BATTERY  " + volts + ("  EMPTY" if RoverBattery.is_empty(charge) else ""))
	var color: Color = COLOR_OK
	match RoverBattery.band(charge):
		RoverBattery.WARN:
			color = COLOR_WARN
		RoverBattery.FAIL:
			color = COLOR_FAIL
	if color != _battery_color:
		_battery_color = color
		_ink(_battery_label, ScopeTheme.on_card(color))
	_readings.show()
	_battery_label.visible = color != COLOR_OK or GameSettings.phone_card("power")
	if changed: _watch_readings()
	if _low_battery != (color != COLOR_OK):
		_low_battery = color != COLOR_OK
		_refresh_strip()
	if shown != [_readings.visible, _battery_label.visible]:
		_show_readings()


func _dome_words() -> String:
	return "ENTER DOME  [%s]" % Controls.short_prompt(&"swap_scene")


## Slice 443: ENTER DOME is gray while the airlock would refuse, as for someone too far away.
func set_dome_usable(usable: bool, away_line: String = "") -> void:
	if _dome_button.disabled == usable:
		_dome_button.disabled = not usable
	var want: String = _dome_words() if usable or away_line == "" else away_line
	if _dome_button.text != want:
		_dome_button.text = want
	var tip: String = "" if usable or away_line == "" else "Point arrow to dome door"
	if _dome_button.tooltip_text != tip:
		_dome_button.tooltip_text = tip


## No rover here to read.
func set_battery_away() -> void:
	_battery_color = Color.TRANSPARENT
	if _say(_battery_label, "BATTERY  --"):
		_watch_readings()
	_ink(_battery_label, ScopeTheme.CARD_INK_MUTED)
	var shown: bool = _battery_label.visible
	_battery_label.hide()
	if _low_battery:
		_low_battery = false
		_refresh_strip()
	if shown:
		_show_readings()


func set_fuel(liters: float, with_can: bool = false) -> void:
	if GameState.is_tagged(GameState.FUEL_GAUGE_ID):
		_no_fuel_reading(true)
		return
	_fuel_tagged = false
	var shown: Array[bool] = [_readings.visible, _fuel_label.visible]
	var gauge: DriftingSensor = GameState.get_sensor(GameState.FUEL_GAUGE_ID)
	var overdue: bool = gauge != null and gauge.is_overdue(GameClock.get_day_index())
	var changed: bool = _say(_fuel_label, RoverFuel.fuel_row(liters, with_can) + (" ?" if overdue else ""))
	var color: Color = COLOR_OK
	match RoverFuel.band(liters):
		RoverFuel.WARN:
			color = COLOR_WARN
		RoverFuel.FAIL:
			color = COLOR_FAIL
	if color != _fuel_color:
		_fuel_color = color
		_ink(_fuel_label, ScopeTheme.on_card(color))
	_readings.show()
	# The "?" stays up with the power card off, on purpose: an overdue gauge is not to be trusted.
	_fuel_label.visible = color != COLOR_OK or GameSettings.phone_card("power") or _fuel_label.text.ends_with("?")
	if changed: _watch_readings()
	if _low_fuel != (color != COLOR_OK):
		_low_fuel = color != COLOR_OK
		_refresh_strip()
	if shown != [_readings.visible, _fuel_label.visible]:
		_show_readings()


func set_fuel_away() -> void:
	_no_fuel_reading(false)


## "--" for the tank. A `tagged` gauge keeps its row, as the tag is something to see; a rover elsewhere has none.
func _no_fuel_reading(tagged: bool) -> void:
	_fuel_tagged = tagged
	_fuel_color = Color.TRANSPARENT
	if _say(_fuel_label, "FUEL  --"):
		_watch_readings()
	_ink(_fuel_label, ScopeTheme.CARD_INK_MUTED)
	var shown: bool = _fuel_label.visible
	_fuel_label.visible = tagged and GameSettings.phone_card("power")
	if _low_fuel:
		_low_fuel = false
		_refresh_strip()
	if shown != _fuel_label.visible:
		_show_readings()


## The rover is in the other scene, so there is no link or speed to show.
func set_rover_away() -> void:
	_los_pending = false
	_linked = false
	var was_blocked: bool = _link_warning
	_link_warning = false
	_readings.hide()
	set_driving(false)
	_link_label.text = "NO ROVER HERE"
	_ink(_link_label, ScopeTheme.on_card(COLOR_WARN))
	_lag_label.text = "LAG  --"
	_speed_label.text = "SPEED  --"
	set_battery_away()
	set_fuel_away()
	_show_readings()
	if was_blocked:
		_refresh_strip()


## band is a DriftingSensor.Band value.
func set_drift(drift_deg: float, band: int) -> void:
	_drift_shown = [drift_deg, band]
	if GameState.is_tagged(GameState.STEERING_ID):
		_drift_value.text = TagOut.NO_READING
		if _drift_meter != null:
			_drift_meter.show_needle = false
		_set_status(TagOut.TAG, ScopeTheme.INK_MUTED)
		return
	_drift_value.text = SP811.signed(drift_deg) + "°"
	if _drift_meter != null:
		_drift_meter.show_needle = true
		_drift_meter.value = drift_deg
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
	_ink(_relay_status_label, ScopeTheme.on_card(color))
	_spool_label.text = "SILK SPOOLS %s" % spools
	_slot_spool_button.disabled = not can_slot
	if not can_slot: finish_offer(&"spool")
	_silk_warning = color == COLOR_WARN or silk_word in ["tired", "nearly spent"]
	_has_spools = spools != "" and spools != "0"
	_show_readings()
	_refresh_footer_buttons()
	_refresh_strip()


func set_encoder_wrap(open: bool, has_spool: bool) -> void:
	_wrap_open = open
	_wrap_encoder_button.visible = open
	_wrap_encoder_button.disabled = not has_spool
	if not open or not has_spool: finish_offer(&"wrap")
	_refresh_footer_buttons()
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
		# Put first, over the morning's news: the clock has changed right now.
		push_log(Glitches.clock_note(GameState, cause), true)


## The steering glitch's line under the clock; "" hides it.
func set_glitch(text: String) -> void:
	if _glitch_label == null:
		_glitch_label = Label.new()
		_glitch_label.name = "GlitchLabel"
		_glitch_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_glitch_label.add_theme_font_size_override(&"font_size", scaled_font(16))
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
## `lab` is the lab's level and what opens next (GameState.lab_card_text()), on lines between them.
func set_credibility(text: String, contract: String = "", lab: String = "") -> void:
	_credibility_label.visible = text != ""
	_credibility_label.text = PlayerText.glue("CRED: %s" % text + ("" if lab == "" else "\nLAB: " + lab) + ("" if contract == "" else "\n" + contract))
	_update_credibility_card()


func _update_credibility_card() -> void:
	if _credibility_card == null:
		return
	_credibility_card.visible = _credibility_label.visible or _certainty_label.visible or _exposure_label.visible or _recal_label.visible or _gauge_label.visible


## A guest hears of a calibration this way: its tier may not have moved.
func _on_calibration_recorded(_record: Dictionary) -> void:
	_refresh_exposure()


## Fuel for the farm tank or a trip to OIRM may be in reach now, or no longer.
func _check_credits(_credits: int) -> void:
	if _fuel_can_button != null and _fuel_can_button.is_visible_in_tree():
		_draw_fuel_can()
	if RecoveryChain.is_running(GameState):
		_refresh_exposure()


## Driving changes fuel constantly. Only a dip or a can changes the guide.
func _check_dip() -> void:
	if RecoveryChain.is_running(GameState) and _fuel_seen != RecoveryChain.fuel_marks(GameState):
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
	_recal_title.visible = _recal_label.visible
	_recal_step.visible = _recal_label.visible
	var previous: String = _recal_short
	_recal_short = ""
	if recal != "":
		var step: Dictionary = RecoveryChain.next_step(GameState)
		_recal_title.text = "LONG RECAL  %d of %d" % [step.step, step.of]
		_recal_step.text = PlayerText.glue(step.text)
		_recal_short = PlayerText.glue(step.short)
		_fuel_seen = RecoveryChain.fuel_marks(GameState)
	if previous != _recal_short:
		_refresh_pinned()
	_update_credibility_card()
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
	_update_credibility_card()
	_queue_fit_to_viewport()


## The gauge set's progress (GaugeSet.text), "" to hide the row.
func set_gauge_set(text: String) -> void:
	_gauge_label.visible = text != ""
	_gauge_label.text = PlayerText.glue(text)
	_update_credibility_card()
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
	if _molt_label.text == shown and _way == (shown if way else ""):
		return
	_molt_label.text = shown
	var heading: String = shown if way else ""
	if _way != heading:
		_way = heading
	_way_label.text = _way
	_way_label.visible = _way != ""
	_show_readings()
	_refresh_tanks_card()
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
	_show_readings()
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


## The rover has low beams. The suit lamp switches off.
func set_lights(on: bool, shown: bool = true, on_foot: bool = false) -> void:
	_lights_label.visible = shown
	if on_foot:
		_lights_label.text = "SUIT LAMP: " + ("ON" if on else "OFF")
	else:
		_lights_label.text = "LIGHTS: " + ("ON" if on else "LOW")
	_ink(_lights_label, ScopeTheme.on_card(COLOR_WARN if on else COLOR_OK))
	_show_readings()
	_refresh_strip()


func set_ore(ore: int) -> void:
	_ore_label.visible = ore > 0
	_ore_label.text = "ORE %d   " % ore


## Bram's panel while the rover is parked in his bay.
func show_bram(line: String, cost: int, ore: int, owned: bool) -> void:
	var arrived: bool = not _bay_present
	_bay_present = true
	_bram_panel.show()
	_bram_scroll.show()
	if arrived:
		_bay_open = true
		_sync_pages(true, false)
	_show_jobs()
	_show_readings()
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
		if _jobs_told:
			show_jobs(_jobs_active, _jobs_offers, _jobs_note, _jobs_slot_note)


func _show_readings() -> void:
	_readings_wait = READINGS_S
	if _drift_card == null:
		return
	var compact: bool = _linked and size.y < ROOMY_PX
	if compact != _compact:
		_compact = compact
		_drift_value.add_theme_font_size_override("font_size", 40 if compact else scaled_font(56))
		_zero_button.custom_minimum_size.y = 32.0 if compact else scaled(56)
	var rover_here: bool = _driving or _linked
	var driving: bool = _driving and GameSettings.phone_card("tractor")
	if _readings.visible: _speed_label.visible = driving and not _speed_label.text.ends_with("--")
	var signals: bool = _linked and (driving or _link_warning)
	_relay_label.visible = signals
	_link_label.get_parent().visible = signals
	_lag_label.visible = signals
	_relay_status_label.visible = driving or _silk_warning or not _slot_spool_button.disabled
	_spool_label.visible = _has_spools and _relay_status_label.visible
	var has_readings: bool = _readings.visible and (_speed_label.visible or _battery_label.visible or _fuel_label.visible)
	if _telemetry_card != null:
		_telemetry_card.visible = _way != "" or signals or has_readings or _relay_status_label.visible or _spool_label.visible or _lights_label.visible or _build_label.visible
	# Pulling to Starboard explicitly asks for this key, even with a different pin.
	var lesson: Dictionary = GameState.quest_state.get("masa_pulling_to_starboard", {})
	var zero: bool = not lesson.is_empty() and int(lesson.get("done", -1)) < 0 and not "zero" in lesson.get("steps_done", [])
	_drift_card.visible = rover_here and (zero or _status_color != COLOR_OK or driving and _steering_near())
	_refresh_footer_buttons()


func _draw_trade() -> void:
	if _trade_owned:
		_trade_button.text = "WIDE TREADS FITTED"
	else:
		_trade_button.text = "TRADE %d ORE: WIDE TREADS  [%s]" % [_trade_cost, Controls.short_prompt(&"interact")]


## Bram's wheel service, under his trade: one press when the nuts are due.
func show_wheel_service(text: String, due: bool) -> void:
	var grade: String = GameState.rover_grade(CoopWalkers.driven_rover(GameState.local_player_id))
	_wheels_text = "Rover grade: " + grade + "\n" + text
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
	_fuel_can_cr = GameState.fuel_can_price(GameState.local_player_id)
	var cost: String = "%d CR" % _fuel_can_cr if _fuel_can_cr > 0 else "FREE"
	_fuel_can_button.text = "FUEL CAN  %s  [%s]" % [cost, Controls.short_prompt(&"fuel_can")]


## The price the player can see on the can's button, or the one right now when it is out of sight.
func fuel_can_offer() -> int:
	return _fuel_can_cr if _fuel_can_button != null and _fuel_can_button.is_visible_in_tree() else GameState.fuel_can_price(GameState.local_player_id)


## After a refusal the button must show the new price, or the next press is refused too.
func refresh_fuel_can() -> void:
	if _fuel_can_button != null:
		_draw_fuel_can()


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
			_ink(label, ScopeTheme.CARD_INK_MUTED)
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
		_add_jobs_label("\n".join(active), false)
	if not _driving:
		if not offers.is_empty() or note != "":
			_add_jobs_label(BOARD_ONLY, true)
		_show_jobs()
		return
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
	_ink(label, ScopeTheme.CARD_INK_MUTED if muted else ScopeTheme.CARD_INK)
	_jobs_box.add_child(label)


## Kept for callers/tests; the outer PageScroll now scrolls TASKS without an inner bar.
func _fit_jobs_scroll() -> void:
	_queue_fit_to_viewport()


## Keeps the phone inside the viewport; only the page body scrolls.
func _queue_fit_to_viewport() -> void:
	if put_away or _fit_queued or not is_inside_tree():
		return
	var frame: int = Engine.get_process_frames()
	if frame != _fit_frame:
		_fit_frame = frame
		_fits_this_frame = 0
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
	(_bezel.get_node("Screen") as Container).queue_sort()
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
	_show_readings()
	var content: VBoxContainer = _bezel.get_node("Screen/Content")
	content.add_theme_constant_override("separation", roundi(scaled(8.0)))


func hide_bram() -> void:
	if _offer in [&"trade", &"buy", &"can", &"wheels"]:
		finish_offer(_offer)
	# Only a page that was covered by the bay starts at its top; one being read stays put.
	var uncovered: bool = _bay_open
	_bay_present = false
	_bay_open = false
	_bram_panel.hide()
	_bram_scroll.hide()
	_job_requested = false
	_sync_pages(uncovered, false)
	_refresh_strip()
	_show_readings()
	_show_jobs()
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
	PhoneZoom.push(_log_scroll, before + pixels - _log_scroll.scroll_vertical)
	# _restore_place puts the reader back from _place_kept once the new entry has its
	# height. A key or the stick in that window has to live in the kept value, or the
	# restore wipes it and the page jumps.
	if _log_scroll.scroll_vertical == 0:
		# Back at the newest entry, even if the reader scrolls down again before the restore.
		_place_held = false
	elif _place_held:
		_place_kept += _log_scroll.scroll_vertical - before


## A reader who has scrolled down COMMS stays on the same words when something new
## arrives above. Call it before the page changes: it remembers the entry at the top
## of the window. Entries that come before the page settles share one restore.
func _keep_place() -> void:
	if _place_held or not _comms_seen() or not is_inside_tree() or _page_scroll.scroll_vertical <= 0:
		return
	for box: Node in _comms_list.get_children():
		_place_box = box as Control
		_place_held = true
		if _entry_top(_place_box) + _place_box.size.y > _page_scroll.scroll_vertical:
			break
	if not _place_held:
		return
	_place_kept = _page_scroll.scroll_vertical
	_place_origin = _entry_top(_place_box)
	if not _place_pending:
		_restore_place()


## Where an entry starts, measured from the top of the scrolled page.
func _entry_top(box: Control) -> float:
	return box.global_position.y - _page_stack.global_position.y


func _restore_place() -> void:
	_place_pending = true
	await get_tree().process_frame
	await get_tree().process_frame
	_place_pending = false
	if not _place_held:
		return
	# An entry pushed out by the limit was the oldest one: the end is the nearest place left.
	var gone: bool = not is_instance_valid(_place_box) or not _place_box.is_inside_tree()
	var target: int = _log_scroll_limit() if gone else _place_kept + roundi(_entry_top(_place_box) - _place_origin)
	_place_held = false
	if _comms_seen():
		_page_scroll.scroll_vertical = target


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


## Key echo owns the log while a page key is held, even after a rebind.
func _log_key_down() -> bool:
	for action: StringName in [&"phone_scroll_up", &"phone_scroll_down"]:
		for event: InputEvent in InputMap.action_get_events(action):
			if event is InputEventKey:
				if event.physical_keycode != KEY_NONE and Pads.is_physical_key_down(event.physical_keycode):
					return true
				if event.keycode != KEY_NONE and Pads.is_key_down(event.keycode):
					return true
	return false


## The stick scrolls while it is held. Input.get_axis applies the action deadzone
## and rescales the rest of the throw onto 0..1.
## The fraction int() would drop is kept, so a light push still moves and does not jitter.
func _scroll_log_stick(delta: float) -> void:
	if PlaytestNotes.is_typing() or not _phone_log_listening():
		_log_stick_carry = 0.0
		return
	var axis: float = Input.get_axis(&"phone_scroll_up", &"phone_scroll_down")
	if is_zero_approx(axis) or _log_key_down():
		_log_stick_carry = 0.0
		return
	_log_stick_carry += axis * LOG_STICK_SPEED * delta
	var whole: int = int(_log_stick_carry)
	_log_stick_carry -= float(whole)
	if whole != 0:
		_scroll_log_by(whole)


func _parse_comms_entry(clean: String, stamp: String) -> Dictionary:
	var pair: PackedStringArray = Letters.read(clean)
	var sender: String = pair[0] if pair.size() > 0 else ""
	var body: String = pair[1] if pair.size() > 1 else clean
	if sender == "":
		var colon: int = clean.find(": ")
		if colon > 0 and colon <= 24:
			sender = clean.substr(0, colon)
			body = clean.substr(colon + 2)
		else:
			sender = "Alert"
			body = clean
	_entry_id += 1
	return {"id": _entry_id, "sender": sender, "time": stamp, "body": body, "raw": clean, "unread": _replay_unread}


func _trim_comms_capacity() -> void:
	var cap: int = mini(_log_capacity, MAX_LOG_LINES)
	while _log_lines.size() > cap:
		_log_lines.remove_at(0)
	while _comms_entries.size() > cap:
		_comms_entries.remove_at(0)


## Newest first, with sender name and game time (empty for old saves without times).
func _draw_log() -> void:
	_show_log()
	var newest_first: PackedStringArray = []
	for line: String in _log_lines:
		newest_first.append(GameState.phone_card_line(line))
	newest_first.reverse()
	_log_label.text = "\n".join(newest_first)
	if _comms_list == null:
		return
	_keep_place()
	# Entries only join at the end and leave at the start, so the rows still listed stay as they are.
	var kept: Dictionary[int, Control] = {}
	for child: Node in _comms_list.get_children():
		var id: int = child.get_meta(&"entry")
		if _comms_entries.is_empty() or id < int(_comms_entries[0].id) or id > int(_comms_entries[-1].id):
			_comms_list.remove_child(child)
			child.queue_free()
		else:
			kept[id] = child as Control
	for entry: Dictionary in _comms_entries:
		if not kept.has(int(entry.id)):
			var box := _entry_box(entry)
			_comms_list.add_child(box)
			_comms_list.move_child(box, 0)


func _entry_box(entry: Dictionary) -> Control:
	var box := VBoxContainer.new()
	box.set_meta(&"entry", int(entry.id))
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override(&"separation", 1)
	var head := HBoxContainer.new()
	head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var who := Label.new()
	who.text = str(entry.get("sender", ""))
	who.add_theme_font_size_override(&"font_size", scaled_font(12))
	who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ink(who, ScopeTheme.CARD_OK)
	head.add_child(who)
	var stamp: String = str(entry.get("time", ""))
	if stamp != "":
		var when := Label.new()
		when.text = stamp
		when.add_theme_font_size_override(&"font_size", scaled_font(11))
		_ink(when, ScopeTheme.CARD_INK_MUTED)
		head.add_child(when)
	box.add_child(head)
	var msg := Label.new()
	msg.text = str(entry.get("body", ""))
	msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	msg.add_theme_font_size_override(&"font_size", scaled_font(14))
	_ink(msg)
	box.add_child(msg)
	return box


## `times` is when each line came, "" where nobody knows: old saves replay lines without
## a time, and none is made up for them. `unread` is which lines the player has not looked at:
## the dot follows those that are listed here, not lines only the last scene's phone had.
func replay_log(lines: PackedStringArray, times: PackedStringArray = [], unread: Array[bool] = []) -> void:
	_log_capacity = MAX_LOG_LINES
	_replaying = true
	for i: int in lines.size():
		_replay_time = times[i] if i < times.size() else ""
		_replay_unread = i < unread.size() and unread[i]
		push_log(lines[i])
	_replay_time = ""
	_replay_unread = false
	_replaying = false
	GameState.phone_unread_log = _comms_entries.any(func(entry: Dictionary) -> bool: return entry.unread)
	_see_comms()
	_draw_log()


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
	for start: String in ["AUDIT DAY", "TOTAL FINE", "VANCE:", "LAB LEVEL UP", "STORM TODAY", "ROVER: Fuel"]:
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
	var clean: String = PlayerText.glue(PlayerText.clean(line))
	_log_lines.append(clean)
	_comms_entries.append(_parse_comms_entry(clean, GameClock.format_now()))
	_comms_entries[-1].unread = true
	_keep_unread()
	GameState.phone_unread_log = true
	_update_comms_dot()
	strip.post(line, urgent)


## Put away, the log grows with the unread lines, up to MAX_UNREAD_LINES.
func _keep_unread() -> void:
	_log_capacity = maxi(_log_capacity, mini(_log_lines.size(), MAX_UNREAD_LINES))
	_trim_comms_capacity()


## A line that rings later (MorningPost) is in the log at once, with the unread dot and nothing else.
func list_waiting(line: String) -> void:
	var clean: String = PlayerText.glue(PlayerText.clean(line))
	_log_lines.append(clean)
	_comms_entries.append(_parse_comms_entry(clean, GameClock.format_now()))
	if not _comms_seen() or not _log_on():
		_comms_entries[-1].unread = true
		GameState.phone_note_unread()
		_update_comms_dot()
	if put_away:
		_keep_unread()
		return
	_trim_comms_capacity()
	_draw_log()
	_queue_fit_to_viewport()


func push_log(line: String, refused: bool = false) -> void:
	var clean: String = PlayerText.glue(PlayerText.clean(line))
	# When a listed line rings, its entry moves up to now instead of showing twice.
	var listed: int = _log_lines.rfind(clean) if MorningPost.ringing else -1
	if listed >= 0:
		_log_lines.remove_at(listed)
		_comms_entries.remove_at(listed)
	# The same line twice in a row within a moment (a signal firing twice) shows once.
	var now_msec: int = Time.get_ticks_msec()
	if not _log_lines.is_empty() and _log_lines[-1] == clean and now_msec - _last_log_msec < DUPLICATE_LOG_MSEC:
		_same_line_is_unread(clean)
		return
	# A hub prompt repeats whenever the rover fidgets. Keep the last one for a few seconds.
	if _is_prompt(clean):
		for old: String in _prompt_at.keys():
			if now_msec - int(_prompt_at[old]) >= PROMPT_COOLDOWN_MSEC:
				_prompt_at.erase(old)
		if _prompt_at.has(clean):
			_same_line_is_unread(clean)
			return
		_prompt_at[clean] = now_msec
	_last_log_msec = now_msec
	_log_lines.append(clean)
	var stamp: String = _replay_time if _replaying else GameClock.format_now()
	_comms_entries.append(_parse_comms_entry(clean, stamp))
	var urgent: bool = refused or _refusal(clean)
	# A scene's old lines replayed on load are not new.
	if not _replaying and not GameSettings.phone_card("log") and (urgent or _is_prompt(clean) or GameState.is_quest_or_job_notice(clean) or _is_urgent_notice(clean)):
		_attention.start(Strip.SECONDS)
	if not _replaying and (not _comms_seen() or not _log_on()):
		_comms_entries[-1].unread = true
		GameState.phone_note_unread()
		_update_comms_dot()
	if put_away:
		_keep_unread()
		if not _replaying:
			strip.post(clean, urgent or _is_urgent_notice(clean))
		return
	_trim_comms_capacity()
	_draw_log()
	_queue_fit_to_viewport()


## A replayed line that is not listed twice still leaves its one entry unread.
func _same_line_is_unread(clean: String) -> void:
	if not _replay_unread:
		return
	for i: int in range(_comms_entries.size() - 1, -1, -1):
		if _comms_entries[i].raw == clean:
			_comms_entries[i].unread = true
			return


func _update_zero_pulse() -> void:
	if _pulse_tween != null:
		_pulse_tween.kill()
		_pulse_tween = null
	if _zero_button == null:
		return
	_zero_button.modulate.a = 1.0
	if _status_color == COLOR_FAIL and not put_away and not GameSettings.reduced_effects() and is_inside_tree():
		_pulse_tween = create_tween().set_loops()
		_pulse_tween.tween_property(_zero_button, "modulate:a", 0.78, 0.75).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_pulse_tween.tween_property(_zero_button, "modulate:a", 1.0, 0.75).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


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
		_update_zero_pulse()
