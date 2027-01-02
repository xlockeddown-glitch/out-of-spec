extends Node3D
## Composition root for the dome interior: wires clickables to GameState,
## the bench UI, and the scene switcher, and refreshes the status panel.

## The standing shortcuts stay available after the first walking hint.
static func default_hint() -> String:
	if Controls.shown_pad():
		return "%s  ·  %s  ·  %s: leave" % [
			Controls.prompt(&"open_skills"), Controls.prompt(&"open_coop"), Controls.prompt(&"swap_scene")]
	return "%s: skills  ·  %s: co-op  ·  Airlock or %s: back to farm" % [
		Controls.prompt(&"open_skills"), Controls.prompt(&"open_coop"), Controls.prompt(&"swap_scene")]


const TOAST_SECONDS: float = 3.0
## Between the plan board and the show tanks, above the certificate sign. It is a little smaller to fit there,
## and all tanks and lamps hang clear of it.
const SETS_SHELF := Vector3(5.2, 2.78, -3.2)
## Long messages (dispatches, audit lines) stay up longer.
const TOAST_SECONDS_PER_CHAR: float = 0.04

@onready var _bench: Clickable = %BenchClick
@onready var _airlock: Clickable = %AirlockClick
@onready var _terrarium_click: Clickable = %TerrariumClick
@onready var _substrates := SubstratePanel.new()
@onready var _spool: Clickable = %SpoolPickup
@onready var _sentinel_tank: Terrarium = %SentinelTank
@onready var _sentinel_click: Clickable = %SentinelClick
@onready var _spinner_tank: Terrarium = %SpinnerTank
@onready var _terracotta_tank: Terrarium = %TerracottaTank
@onready var _terracotta_click: Clickable = %TerracottaTank/Inspect
@onready var _terracotta_stand: Node3D = %TerracottaStand
## Kestrel's two slings, each with its stand: out of sight until bought.
@onready var _kestrel_tanks: Dictionary[Terrarium, Node3D] = {
	%SilkSpinnerTank: %SilkSpinnerStand,
	%CrystalWeaverTank: %CrystalWeaverStand,
}
@onready var _bench_ui: CalBenchUI = %CalBenchUI
@onready var _plan_board: Clickable = %PlanBoardClick
@onready var _plan_board_ui: PlanBoardUI = %PlanBoardUI

@onready var _kestrel: Node3D = %Kestrel
@onready var _kestrel_click: Clickable = %KestrelClick
@onready var _kestrel_ui: KestrelUI = %KestrelUI
## Slice 372: the walking figures (NpcView).
var _npc_view: NpcView
## The coffee ring on the bench (quest S2): there once the audit's one-time
## warning has been used. It says only that a mug stood here: the warning can
## come from a fault the bench has no part in.
@onready var _mug_ring: Node3D = %MugRing
@onready var _mug_ring_click: Inspectable = %MugRingInspect
## Odalys's mug on the bench (lab level 99, once only): reuses the mug-ring spot.
var _odalys_mug: Node3D
var _odalys_mug_click: Clickable
## Form T-4, the night bench and Odalys (TransferSpot).
var _transfer: TransferSpot
## The line under a reading whose tool has never been calibrated on this farm.
const CAME_EXPIRED: String = "The %s arrived out of date, which is normal."
## Once she is here her own mug has the ring, and the lab-99 one stands this far to your side.
const YOUR_SIDE := Vector3(-0.2, 0.0, 0.02)

@onready var _clock_label: Label = %ClockLabel
@onready var _species_label: Label = %SpeciesLabel
@onready var _hygro_label: Label = %HygroLabel
@onready var _hygro_band_label: Label = %HygroBandLabel
@onready var _temp_label: Label = %TempLabel
@onready var _temp_band_label: Label = %TempBandLabel
@onready var _molt_label: Label = %MoltLabel
@onready var _molt_bar: ProgressBar = %MoltBar
@onready var _silk_label: Label = %SilkLabel
@onready var _hint_label: Label = %HintLabel
@onready var _status_card: PanelContainer = $UI/StatusPanel
## The dark reading card, put back when the page over the dome closes.
var _status_style: StyleBox
var _status_on_paper: bool = false
var _status_ink: Dictionary[Label, Color] = {}
## The "[E] verb" label over the clickable the pad has picked.
var _verb_prompt: VerbPrompt
const Walk := preload("res://scripts/dome/dome_walk.gd")
var walk: Walk

var _toast_left: float = 0.0
## Frame the last toast was shown; another the same frame is added under it.
var _toast_frame: int = -1
## True while the audit summary is showing; phone lines don't replace it.
var _holding_audit: bool = false
## Pad selection pointer for dome Clickables.
var _pad_pointer: DomePadPointer
## The closer look at a tank.
var closeup: TankCloseup
var _house_wing: HouseWing
var _was_close: bool = false
## The clickable the pad has picked; delegates to DomePadPointer.
var _pad_pick: Clickable:
	get:
		return _pad_pointer.selected if _pad_pointer != null else null
	set(value):
		if _pad_pointer != null:
			_pad_pointer.selected = value
## The toast's own text (the pick is named under it).
var _toast_text: String = ""
## The default line and the "use" words, built for the settled device.
var _hint_pad: bool = false
const HINT_MARGIN := Vector2(14.0, 6.0)
var _hint_plate: Panel
var _plate_text: String = ""
var _plate_for := Vector2.ZERO
var _plate_font: int = 0
var _default_text: String = ""
var _use_text: String = ""


## [PLACEHOLDER] What the interact key does at the dome's clickables. The Loom and
## fast-travel consoles, the certificate wall, the keepsake shelf and the triple-point
## cell name their own (none reads "Use").
const VERB_BENCH: String = "Calibrate"
## [PLACEHOLDER] The bench's own sign, and where it hangs from the station: on the front of its table, below the name
## on the hygrometer's CAL DUE sticker beside it.
const BENCH_SIGN: String = "CALIBRATION BENCH"
const BENCH_SIGN_AT := Vector3(0.0, -0.46, 0.68)
const VERB_AIRLOCK: String = "Go outside"
const VERB_PLAN_BOARD: String = "Plan the lab"
const VERB_SPOOL: String = "Pick up"
## The tanks and the terrarium.
const VERB_INSPECT: String = "Inspect"
const VERB_KESTREL: String = "Talk to Kestrel"
## Props, the mug ring and Odalys's mug.
const VERB_LOOK: String = "Look"


## Talking to Kestrel (the click that opens her shop) counts for Relationships,
## once a day (GameState.talk_to_npc). The shop opens at once; the talk has its own
## wait flag (FarmCommands.SIDE_ACTIONS), so it never holds up a purchase.
func _talk_to_kestrel() -> void:
	if not GameState.talked_today("kestrel", GameState.local_player_id):
		await FarmCommands.request(&"talk_to_npc", ["kestrel"])


## Slice 372: a click on a walking figure. Kestrel's does what her crate does (the shop
## and the talk; the shop has its own Talk button); Dr. Lin's opens her conversation.
func _on_npc_talk(npc_id: String) -> void:
	if npc_id == "kestrel":
		_kestrel_click.activate()
	else:
		NpcTalk.talk(self, npc_id)


## A larger text size (GameSettings) grows the card with its words, over the signs of the
## calibration station. So its spare room goes: it covers what it always did, or its words.
const CARD_PX := Vector2(560.0, 306.0)


func _fit_card() -> void:
	var card: Control = $UI/StatusPanel
	card.size = CARD_PX / get_window().content_scale_factor if _card_whole else Vector2.ZERO


## Folded, the card keeps the day, the two readings with their due days, and the molt while its silk
## waits. It is whole while the pointer or the pad is on the main tank. [PLACEHOLDER]
var _card_whole: bool = true


func _fold_card(whole: bool) -> void:
	for part: Control in [$UI/StatusPanel/VBox/Title, _species_label, _molt_bar, _silk_label]:
		part.visible = whole
	_molt_label.visible = whole or _spool.enabled
	if whole != _card_whole:
		_card_whole = whole
		_molt_label.autowrap_mode = TextServer.AUTOWRAP_OFF if whole else TextServer.AUTOWRAP_WORD_SMART
		_fit_card()
	elif not whole and not _card_fits():
		_fit_card()


## A folded card is no larger than its words, which come and go.
func _card_fits() -> bool:
	var card: Control = $UI/StatusPanel
	return card.size.is_equal_approx(card.get_combined_minimum_size())


func _on_main_tank() -> bool:
	var picked: Clickable = _pad_pointer.active_selection()
	if picked == null:
		picked = Clickable.hovered if closeup.is_away() and Clickable.hovered != null else walk.hovered()
	if picked == null:
		picked = walk.target
	return picked in [_terrarium_click, _spool]


## [PLACEHOLDER] The airlock's sign, on the lintel of its door.
const AIRLOCK_SIGN: String = "AIRLOCK"
const AIRLOCK_SIGN_AT := Vector3(0.0, 2.72, -3.5)


func _ready() -> void:
	$UI/StatusPanel.add_to_group(ZoomLabel.COVER)
	$UI/StatusPanel.add_to_group(LevelCard.KEEP_CLEAR)
	PhoneZoom.over_world(_hint_label)
	for words: Node in $UI/StatusPanel/VBox.get_children():
		if words is Label:
			PhoneZoom.over_world(words as Label)
	add_child(LabFloor.station_sign(AIRLOCK_SIGN, AIRLOCK_SIGN_AT, ScopeTheme.INK))
	LabFloor.dress($PlanBoard/Title, LabFloor.TEAL)
	_fit_card()
	get_viewport().size_changed.connect(_fit_card)
	get_viewport().physics_object_picking = true
	# Others at the bench show their game over it.
	var watch_board := WatchBoard.new()
	watch_board.setup({CoopWatch.BENCH: [_bench, 0.9, WatchBoard.DOME_PIXEL]})
	add_child(watch_board)
	GlitchStickers.attach(self, self)
	BenchRain.attach($CalStation)
	_bench.verb = VERB_BENCH
	_airlock.verb = VERB_AIRLOCK
	_plan_board.verb = VERB_PLAN_BOARD
	_spool.verb = VERB_SPOOL
	_sentinel_tank.spool_pickup.verb = VERB_SPOOL
	_spinner_tank.spool_pickup.verb = VERB_SPOOL
	_terracotta_tank.spool_pickup.verb = VERB_SPOOL
	_terrarium_click.verb = VERB_INSPECT
	_sentinel_click.verb = VERB_INSPECT
	_terracotta_click.verb = VERB_INSPECT
	_kestrel_click.verb = VERB_KESTREL
	_mug_ring_click.verb = VERB_LOOK
	DomePropArt.dress(self)
	_build_fish_tank()
	_build_pairing_tank()
	_verb_prompt = VerbPrompt.new()
	$UI.add_child(_verb_prompt)
	_pad_pointer = DomePadPointer.new()
	_pad_pointer.name = "DomePadPointer"
	add_child(_pad_pointer)
	_bench.clicked.connect(_bench_ui.open)
	$CalStation.add_child(LabFloor.station_sign(BENCH_SIGN, BENCH_SIGN_AT, ScopeTheme.INK))
	FabBenchUI.place_bench($CalStation, $UI)
	HydroTrayUI.place_trays($CalStation, $UI)
	TraderUI.place_stall($CalStation, $UI)
	_plan_board.clicked.connect(_plan_board_ui.open)
	_kestrel_click.clicked.connect(_kestrel_ui.open)
	_kestrel_click.clicked.connect(_talk_to_kestrel)
	# Slice 372: Dr. Lin and Kestrel walking their rounds; their own clicks, on the
	# clickable layer only (no bodies), off while one stands in front of a console.
	_npc_view = NpcView.make(NpcRounds.DOME)
	_npc_view.stands_for["kestrel"] = _kestrel_click
	add_child(_npc_view)
	_npc_view.talk_requested.connect(_on_npc_talk)
	_npc_view.sync(0.0)
	$UI.add_child(SkillsUI.new())
	$UI.add_child(TagOutUI.new())
	GameState.drift_exposure_changed.connect(_refresh_status)
	RedTag.hang($HygrometerModel, GameState.HYGROMETER_ID, Vector3(0.0, 0.2, -0.16), 0.7, 180.0)
	$UI.add_child(ToolRollUI.new())
	$UI.add_child(NotebookUI.new())
	$UI.add_child(PickerUI.new())
	$UI.add_child(ChapterWatch.new())
	$UI.add_child(ControlsGuideUI.new())
	$UI.add_child(QuestsUI.new())
	$UI.add_child(CoopUI.new())
	var actions := ActionsMenuUI.PANEL_ACTIONS.duplicate()
	actions.append(&"ping_wave")
	actions.append(&"open_pets")
	actions.append(NotebookUI.ACTION)
	$UI.add_child(ActionsMenuUI.new(actions))
	$UI.add_child(PetsUI.new(_enclosure_pet))
	var travel_ui := FastTravelUI.new()
	$UI.add_child(travel_ui)
	var console := FastTravelConsole.new()
	console.position = Vector3(-5.6, 0, -2.4)
	add_child(console)
	console.clicked.connect(travel_ui.open)
	var robots_ui := RobotsUI.new()
	robots_ui.name = "LoomRobotsUI"
	robots_ui.cards_only = true
	$UI.add_child(robots_ui)
	var loom_ui := LoomUI.new()
	loom_ui.name = "LoomUI"
	loom_ui.robots_ui = robots_ui
	loom_ui.bench_ui = _bench_ui
	$UI.add_child(loom_ui)
	var loom := LoomConsole.new()
	loom.name = "LoomConsole"
	loom.position = Vector3(-3.95, 0, -2.4)
	add_child(loom)
	loom.clicked.connect(func() -> void:
		var note: String = GameState.lab_gate_note(LoomUI.GATE)
		if note == "":
			loom_ui.open()
		else:
			_toast("Loom " + note))
	var cooking_ui := CookingUI.new()
	cooking_ui.name = "CookingUI"
	$UI.add_child(cooking_ui)
	var kitchen := CookingStation.new()
	kitchen.name = "CookingStation"
	kitchen.position = Vector3(-2.3, 0, -2.4)
	add_child(kitchen)
	kitchen.clicked.connect(cooking_ui.open)
	kitchen.follow(cooking_ui)
	var old_standards := OldStandardsStand.new()
	old_standards.name = "OldStandardsStand"
	old_standards.position = Vector3(3.53, 0.0, 3.35)  # [PLACEHOLDER] spot, clear of the tanks and the rounds
	add_child(old_standards)
	old_standards.clicked.connect(func() -> void: OldStandardsUI.open_for(self))
	var chet_radio := ChetRadio.new()
	chet_radio.name = "ChetRadio"
	chet_radio.position = Vector3(4.5, 0.0, 3.4)  # [PLACEHOLDER] spot, beside the old standards
	add_child(chet_radio)
	chet_radio.clicked.connect(func() -> void: WrongStoneQuest.open_radio(self) or CertaintyUI.open_for(self) or ChetRadioUI.open_for(self))
	var refractometer := RefractometerStand.new()
	refractometer.name = "RefractometerStand"
	refractometer.position = Vector3(5.55, 0.0, 3.4)  # [PLACEHOLDER] spot, beside the radio
	add_child(refractometer)
	refractometer.clicked.connect(func() -> void: RefractometerUI.open_for(self))
	var balance := CaratBalanceStand.new()
	balance.name = "CaratBalanceStand"
	balance.position = Vector3(6.4, 0.0, 3.4)  # [PLACEHOLDER] spot, beside the refractometer
	add_child(balance)
	balance.clicked.connect(func() -> void: CaratBalanceUI.open_for(self))
	var gem_wheel := GemWheelStand.new()
	gem_wheel.name = "GemWheelStand"
	gem_wheel.position = Vector3(6.4, 0.0, 4.4)  # [PLACEHOLDER] spot, by the east wall in front of the other gem stands
	add_child(gem_wheel)
	gem_wheel.clicked.connect(func() -> void: GemCuttingUI.open_for(self))
	var forge := SmithForgeStand.new()
	forge.name = "SmithForgeStand"
	forge.position = Vector3(-3.2, 0.0, 4.9)  # [PLACEHOLDER] spot, at the front left, clear of the tanks and the rounds
	add_child(forge)
	forge.clicked.connect(func() -> void:
		if not GameState.is_in_service(Smithing.ID):
			_toast(Smithing.NOT_OWNED)
		else:
			SmithForgeUI.open_for(self))
	var tester := HardnessTesterStand.new()
	tester.name = "HardnessTesterStand"
	tester.position = Vector3(-4.85, 0.0, 4.9)
	add_child(tester)
	tester.clicked.connect(func() -> void:
		if not GameState.is_in_service(Smithing.TESTER_ID):
			_toast(Smithing.TEST_NOT_OWNED)
		else:
			HardnessTesterUI.open_for(self))
	var gem_case := GemCaseStand.new()
	gem_case.name = "GemCaseStand"
	gem_case.position = Vector3(1.76, 0.0, -2.94)
	add_child(gem_case)
	gem_case.clicked.connect(func() -> void: GemCaseUI.open_for(self))
	var house_ui := HouseUI.new()
	house_ui.name = "HouseUI"
	$UI.add_child(house_ui)
	_house_wing = HouseWing.new()
	_house_wing.name = "HouseWing"
	add_child(_house_wing)
	house_ui.wing = _house_wing
	_house_wing.opened.connect(house_ui.open)
	var old_panel := HygrometerPanel.new()
	old_panel.name = "HygrometerPanel"
	old_panel.position = Vector3(-2.4, 2.45, -3.72)  # [PLACEHOLDER] spot, on the back wall left of the airlock
	add_child(old_panel)
	old_panel.clicked.connect(func() -> void: HygrometerCaseUI.open_for(self))
	var cork_board := CorkBoard.new()
	cork_board.name = "CorkBoard"
	cork_board.position = Vector3(2.03, 2.72, -3.72)  # [PLACEHOLDER] spot, on the back wall between the airlock and the plan board
	add_child(cork_board)
	cork_board.clicked.connect(func() -> void: FormC1UI.open_for(self))
	_airlock.clicked.connect(func() -> void:
		if not FastTravel.pending:
			SceneSwitcher.airlock_to(SceneSwitcher.exit_path()))
	$UI.add_child(_substrates)
	_substrates.inspected.connect(_toast)
	_terrarium_click.clicked.connect(_on_terrarium_clicked)
	_spool.clicked.connect(_on_spool_clicked)
	_sentinel_click.clicked.connect(_on_sentinel_clicked)
	_sentinel_tank.spool_pickup.clicked.connect(_on_sentinel_spool_clicked)
	_spinner_tank.spool_pickup.clicked.connect(_on_spinner_spool_clicked)
	_terracotta_click.clicked.connect(_on_terracotta_clicked)
	_terracotta_tank.spool_pickup.clicked.connect(_on_terracotta_spool_clicked)
	GameState.enclosures_changed.connect(_refresh_terracotta_tank)
	_refresh_terracotta_tank()
	for tank: Terrarium in _kestrel_tanks:
		tank.spool_pickup.verb = VERB_SPOOL
		tank.spool_pickup.clicked.connect(_on_kestrel_spool_clicked.bind(tank.species_id))
		(tank.get_node("Inspect") as Clickable).verb = VERB_INSPECT
		(tank.get_node("Inspect") as Clickable).clicked.connect(_on_kestrel_tank_clicked.bind(tank.species_id))
	GameState.enclosures_changed.connect(_refresh_kestrel_tanks)
	_refresh_kestrel_tanks()
	GameState.enclosures_changed.connect(_refresh_sentinel_hint)
	_refresh_sentinel_hint()
	for prop: Inspectable in get_tree().get_nodes_in_group(Inspectable.GROUP):
		prop.verb = VERB_LOOK
		prop.inspected.connect(_on_spinner_inspected if prop == _spinner_tank.get_node("Inspect") else _toast)
	($KeepsakeShelf as KeepsakeShelf).inspected.connect(_toast)
	var sets := SetsShelf.new()
	sets.name = "SetsShelf"
	sets.position = SETS_SHELF
	sets.scale = Vector3.ONE * 0.88
	sets.inspected.connect(_toast)
	add_child(sets)
	($CertificateWall as CertificateWall).inspected.connect(_toast)
	var cell := TriplePointCell.new()
	cell.name = "TriplePointCell"
	# On the lit back wall, under the loose panel: any nearer the keepsake shelf and its last keepsake cannot be picked on foot.
	cell.position = Vector3(-2.6, 1.78, -3.57)
	cell.scale = Vector3.ONE * 1.5
	add_child(cell)
	cell.inspected.connect(_toast)
	add_child(DomeSounds.build(self))
	GameState.calibration_recorded.connect(_on_calibration_recorded)
	GameState.phone_message.connect(_on_phone_message)
	add_child(BuiltWheels.Watch.new(_toast, _toast))
	GameState.skill_leveled.connect(_on_skill_leveled)
	SaveGame.save_failed.connect(_toast)
	# An audit posts several phone lines in one frame; this fires after them,
	# so the toast ends on a summary that names the failing instruments.
	GameState.audit_completed.connect(_on_audit_completed)

	var species: Dictionary = GameState.get_dome_species()
	_species_label.text = "%s  (%s)" % [_field(species, "common_name", "Unknown"), _field(species, "scientific_name", "Unclassified")]
	# The inspect box and both mug anchors still use the original sunken slot.
	var ring := _mug_ring as ModelSlot
	if ring.has_model():
		ring.raise_model(0.021)
	_build_odalys_mug()
	_transfer = TransferSpot.new()
	_transfer.name = "TransferSpot"
	_transfer.ring_at = _mug_ring.position
	add_child(_transfer)
	_transfer.opened.connect(func() -> void: TransferUI.open_for(self))
	_transfer.said.connect(_toast)
	_show_mug_ring()
	_watch_moods()
	_hang_guest_tanks()
	_build_feeder()
	_watch_closeups()
	ShowTanks.hang(self, _toast, closeup)
	walk = Walk.new()
	add_child(walk)
	var bath := BotBathView.new()
	walk.add_child(bath)
	bath.click.clicked.connect(func() -> void:
		if not walk.blocked():
			var page := BotBathUI.new()
			$UI.add_child(page)
			page.start(bath.day))


## Builds Odalys's ceramic mug on the bench at the mug-ring spot using primitives
## and ScopeTheme constants only [PLACEHOLDER].
func _build_odalys_mug() -> void:
	_odalys_mug = Node3D.new()
	_odalys_mug.name = "OdalysMug"
	_odalys_mug.position = _mug_ring.position + Vector3(0.0, 0.055, 0.0)
	_odalys_mug.visible = false
	var cup := MeshInstance3D.new()
	cup.name = "Cup"
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.045
	cyl.bottom_radius = 0.042
	cyl.height = 0.095
	cup.mesh = cyl
	var cup_mat := StandardMaterial3D.new()
	cup_mat.albedo_color = ScopeTheme.ENAMEL_TOP
	cup_mat.roughness = 0.45
	cup.material_override = cup_mat
	_odalys_mug.add_child(cup)
	var handle := MeshInstance3D.new()
	handle.name = "Handle"
	var hbox := BoxMesh.new()
	hbox.size = Vector3(0.03, 0.05, 0.015)
	handle.mesh = hbox
	handle.position = Vector3(0.05, 0.0, 0.0)
	var handle_mat := StandardMaterial3D.new()
	handle_mat.albedo_color = ScopeTheme.TERRA
	handle_mat.roughness = 0.5
	handle.material_override = handle_mat
	_odalys_mug.add_child(handle)
	var coffee := MeshInstance3D.new()
	coffee.name = "Coffee"
	var ccyl := CylinderMesh.new()
	ccyl.top_radius = 0.038
	ccyl.bottom_radius = 0.038
	ccyl.height = 0.008
	coffee.mesh = ccyl
	coffee.position = Vector3(0.0, 0.045, 0.0)
	var coffee_mat := StandardMaterial3D.new()
	coffee_mat.albedo_color = ScopeTheme.SHADOW
	coffee_mat.roughness = 0.3
	coffee.material_override = coffee_mat
	_odalys_mug.add_child(coffee)
	# Seat the ceramic on the mat without moving its click box.
	for piece: Node3D in [cup, handle, coffee]:
		piece.position.y += 0.013
	_odalys_mug_click = Clickable.new()
	_odalys_mug_click.name = "OdalysMugClick"
	_odalys_mug_click.collision_layer = 8
	_odalys_mug_click.collision_mask = 0
	_odalys_mug_click.hint = Cosmetics.ODALYS_MUG_HINT
	_odalys_mug_click.verb = VERB_LOOK
	_odalys_mug_click.enabled = false
	var shape := CollisionShape3D.new()
	var hit := BoxShape3D.new()
	hit.size = Vector3(0.14, 0.12, 0.12)
	shape.shape = hit
	_odalys_mug_click.add_child(shape)
	_odalys_mug_click.clicked.connect(func() -> void: _toast(TransferCase.line("mug_inspect") if TransferCase.is_here(GameState) else Cosmetics.ODALYS_MUG_INSPECT))
	_odalys_mug.add_child(_odalys_mug_click)
	add_child(_odalys_mug)


## Slice 326: the aquaponics tank you can fish in [PLACEHOLDER spot and look]. It stands at the front of
## the middle aisle, by itself (tests/test_dome_props.gd): nothing else is within 0.6 m of it.
func _build_fish_tank() -> void:
	var tank := Node3D.new()
	tank.name = "FishTank"
	tank.position = Vector3(0.1, 0.0, 4.27)
	var body := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(1.0, 0.6, 0.6)
	body.mesh = box
	body.position = Vector3(0.0, 0.3, 0.0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.30, 0.65, 0.95, 0.6)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	# Lit from inside, or it reads as a mat on the floor where Dr. Lin's shadow falls on it.
	mat.emission_enabled = true
	mat.emission = mat.albedo_color
	mat.emission_energy_multiplier = 0.35
	body.material_override = mat
	tank.add_child(body)
	DomePropArt.hang(tank, "fish_tank", [body])
	var sign: Label3D = LabFloor.station_sign("FISH TANK", Vector3(0.0, 0.75, 0.0), ScopeTheme.INK)  # [PLACEHOLDER]
	sign.pixel_size *= 0.7  # nearer to the camera than the others
	tank.add_child(sign)
	# The collision shape and click travel with the glass.
	var solid := StaticBody3D.new()
	solid.name = "FishTankSolid"
	solid.collision_layer = 1
	solid.collision_mask = 0
	var solid_shape := CollisionShape3D.new()
	var solid_box := BoxShape3D.new()
	solid_box.size = Vector3(1.0, 0.6, 0.6)
	solid_shape.shape = solid_box
	solid_shape.position = Vector3(0.0, 0.3, 0.0)
	solid.add_child(solid_shape)
	tank.add_child(solid)
	var click := Clickable.new()
	click.name = "FishTankClick"
	click.collision_layer = 8
	click.collision_mask = 0
	click.hint = "Aquaponics tank: fish in it."
	click.verb = "Fish"
	var shape := CollisionShape3D.new()
	var hit := BoxShape3D.new()
	hit.size = Vector3(1.0, 0.6, 0.6)
	shape.shape = hit
	shape.position = Vector3(0.0, 0.3, 0.0)
	click.add_child(shape)
	click.clicked.connect(func() -> void:
		var why: String = Fishing.cast_reason("farm_tank")
		if why != "":
			_toast(why)
		else:
			FishingUI.open_fishing($UI, "farm_tank"))
	tank.add_child(click)
	add_child(tank)


## The pairing tank under the plan board, clear of everyone's rounds, and its panel [PLACEHOLDER spot].
func _build_pairing_tank() -> void:
	var panel := PairingUI.new()
	panel.name = "PairingUI"
	$UI.add_child(panel)
	var tank := PairingTank.new()
	tank.name = "PairingTank"
	tank.position = Vector3(3.21, 0.0, -2.65)
	add_child(tank)
	tank.clicked.connect(panel.open)
	GameState.pairing_changed.connect(_show_who_is_home)
	_show_who_is_home()


## A tarantula in the pairing tank is not in its own.
func _show_who_is_home() -> void:
	var guests: Node = get_node_or_null(^"GuestTanks")
	for tank: Node in get_children() + (guests.get_children() if guests != null else []):
		if not tank is Terrarium or (tank as Terrarium).tarantula == null:
			continue
		var id: String = (tank as Terrarium).species_id
		var away: bool = Pairing.in_tank(GameState, id if id != "" else String(GameState.dome_species_id))
		for part: Node in (tank as Terrarium).tarantula.get_children():
			if part is Node3D and away and (part as Node3D).visible:
				(part as Node3D).visible = false
				part.set_meta(&"away", true)
			elif not away and part.has_meta(&"away"):
				(part as Node3D).visible = true
				part.remove_meta(&"away")


## The mug ring is on the bench, and can be inspected, once the audit's one-time
## warning has been used. A guest sees the host's farm, so the host's ring.
## Odalys's mug sits on the same bench spot once lab level 99 delivers it.
func _show_mug_ring() -> void:
	var mug_sent: bool = GameState.odalys_mug_sent
	var she_is_here: bool = TransferCase.is_here(GameState)
	var ring_active: bool = GameState.audit_grace_used and not mug_sent and not she_is_here
	_mug_ring.visible = GameState.audit_grace_used
	_mug_ring_click.visible = ring_active
	_mug_ring_click.monitorable = ring_active
	_mug_ring_click.input_ray_pickable = ring_active
	_mug_ring_click.collision_layer = 8 if ring_active else 0
	if _mug_ring_click.enabled != ring_active:
		_mug_ring_click.enabled = ring_active
		if Clickable.hovered == _mug_ring_click:
			Clickable.hovered = null
	if _odalys_mug != null:
		_odalys_mug.visible = mug_sent
		_odalys_mug.position = _mug_ring.position + Vector3(0.0, 0.055, 0.0) + (YOUR_SIDE if she_is_here else Vector3.ZERO)
		_odalys_mug_click.monitorable = mug_sent
		_odalys_mug_click.input_ray_pickable = mug_sent
		_odalys_mug_click.collision_layer = 8 if mug_sent else 0
		if _odalys_mug_click.enabled != mug_sent:
			_odalys_mug_click.enabled = mug_sent
			if Clickable.hovered == _odalys_mug_click:
				Clickable.hovered = null


var _pet_visitors: Dictionary[String, WalkerModel] = {}
var _pat_visits: Dictionary = {}
var _tank_heart: Node3D
var _showing_pet: bool


## Seat visitors beside the actual tank while the pet pose plays.
func _visit_pets(delta: float) -> void:
	if CoopWalkers.pet_poses.is_empty() and _pet_visitors.is_empty() and _pat_visits.is_empty() and not _showing_pet:
		return
	var pats: Dictionary = {}
	var showing: bool = false
	for who: String in _pet_visitors.keys():
		if not CoopWalkers.pet_poses.has(who) or GameState.place_of(who) != ZonePresence.DOME:
			_pet_visitors[who].hide()
			_pet_visitors[who].queue_free()
			_pet_visitors.erase(who)
	for who: String in CoopWalkers.pet_poses:
		if not walk.seated(who):
			continue
		var moment: PetMoment = CoopWalkers.pet_poses[who]
		var walker: WalkerModel
		if who == GameState.local_player_id:
			if not _pet_visitors.has(who):
				var actor := WalkerModel.new(who)
				add_child(actor)
				walk.dress(actor, who)
				_pet_visitors[who] = actor
			walker = _pet_visitors[who]
		else:
			walker = walk.friend(who)
		walker.visible = not closeup.is_away() and walk.camera.current
		walker.rotation.y = 0.0
		walker.speed_mps = 0.0
		if not moment.courting():
			walker.position = Vector3(-1.95 + pats.size(), 0, 1.55)
			pats[who] = walker
			continue
		walker.position = _sentinel_tank.position + Vector3(0.3, -0.6, 0.96)
		if moment != PetMoment.lead(CoopWalkers.pet_poses, moment.species):
			walker.position.x += 1.1
			continue
		showing = true
		var spider: Node3D = _sentinel_tank.tarantula
		_sentinel_tank._pose()
		moment.point = spider.global_position
		if not GameSettings.reduced_effects():
			var t: float = moment.clock()
			spider.rotation.y += 0.48 * sin(PI * t)
			if moment.rich and t >= 6 and t < 7:
				spider.rotation.x -= 0.4 * sin(PI * t)
			spider.position.y += (0.14 if moment.phase == "happy" else 0.045) * absf(sin(PI * t))
		if _tank_heart == null:
			_tank_heart = PetMoment.heart(_sentinel_tank, 1.1)
		_tank_heart.visible = moment.phase in ["home", "happy", "late"]
	if _showing_pet and not showing:
		_sentinel_tank._pose()
		_tank_heart.hide()
	_showing_pet = showing
	PetFollower.sync(self, _pat_visits, pats, null, delta)


func _process(delta: float) -> void:
	_visit_pets(delta)
	walk.pick()
	# Close to a tank the card stays as it was: the lens frames her beside it, so a change nudges the lens.
	_fold_card(_card_whole if closeup != null and closeup.tank_shown() != null else _on_main_tank())
	_refresh_status()
	_offer_silk()
	_kestrel.visible = GameState.kestrel_present()
	if _kestrel_click.enabled != _kestrel.visible:
		_kestrel_click.enabled = _kestrel.visible
		if Clickable.hovered == _kestrel_click:
			Clickable.hovered = null
	_show_mug_ring()
	# The house has the buttons while a piece is placed, and the pick waits as under its panel.
	if not _house_wing.placing():
		_pad_pointer.sync_state()
		if _was_close and not closeup.is_away():
			_pad_pointer.clear_selection()
		_was_close = closeup.is_away()
	_refresh_prompts()
	_update_verb_prompt()
	walk.clear_station_name(_verb_prompt)
	var active_pick: Clickable = _pad_pointer.active_selection()
	var picked: bool = active_pick != null
	var pick_line: String = "%s  ·  %s" % [_name_of(active_pick), _use_text] if picked else ""
	if _house_wing.placing():
		picked = true
		pick_line = _house_wing.words()
	var next_hint: String
	if _toast_left > 0.0:
		_toast_left -= delta
		# What A would use is always on screen, under the toast.
		next_hint = _toast_text + ("\n" + pick_line if picked else "")
	else:
		_holding_audit = false
		var shown: Clickable = Clickable.hovered if closeup.is_away() else walk.hovered()
		if picked:
			next_hint = pick_line + (closeup.pick_tail() if closeup != null else "")
		elif QuestsUI.other_panel_open(get_tree()) or _house_wing.placing():
			# What the pointer was on before is not what a click does now.
			next_hint = _plain_hint()
		elif shown == null or (closeup != null and closeup.click_steps_back(shown)):
			# With the cup in hand its own words win; up close the line says what a click does there.
			if _feeder.carrying:
				var cup: String = closeup.cup_hint() if closeup != null else ""
				next_hint = cup if cup != "" else SpiderCare.line("taken")
			else:
				next_hint = _plain_hint()
		else:
			next_hint = SILK_HINT if _gives_silk(shown) else shown.hint if shown.hint != "" else _plain_hint()
			if shown.name == &"FishTankClick" and not GameState.fishing_poles.has(GameState.local_player_id):
				next_hint = Fishing.NEED_POLE
	if _hint_label.text != next_hint:
		_hint_label.text = next_hint
	_fit_hint_plate()


## The dark glass behind the hint line's words, as wide as they are. Close to a tank TankCloseup
## has its own under the whole line.
func _fit_hint_plate() -> void:
	if _hint_plate == null:
		_hint_plate = Panel.new()
		_hint_plate.name = "HintPlate"
		_hint_plate.show_behind_parent = true
		_hint_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_hint_plate.add_theme_stylebox_override(&"panel", ScopeTheme.box(ScopeTheme.GLASS_DEEP, ScopeTheme.GLASS_LINE, 2))
		_hint_label.add_child(_hint_plate)
	_hint_plate.visible = _hint_label.text != "" and not _hint_label.has_theme_stylebox_override(&"normal")
	var font_size: int = _hint_label.get_theme_font_size(&"font_size")
	if not _hint_plate.visible or (_hint_label.text == _plate_text and _hint_label.size == _plate_for and font_size == _plate_font):
		return
	_plate_text = _hint_label.text
	_plate_for = _hint_label.size
	_plate_font = font_size
	var words: Vector2 = _hint_label.get_theme_font(&"font").get_multiline_string_size(_plate_text, HORIZONTAL_ALIGNMENT_CENTER,
		_plate_for.x, font_size)
	words.y = _hint_label.get_line_count() * _hint_label.get_line_height()
	_hint_plate.size = words + 2.0 * HINT_MARGIN
	_hint_plate.position = Vector2((_plate_for.x - words.x) / 2.0, 0.0) - HINT_MARGIN


## The line when nothing else has it: the room's, or the closer look's while the lens is at a tank. In
## the house it is what the house says while a piece is placed. Under any other panel there is none.
func _plain_hint() -> String:
	var close: String = closeup.hint_text() if closeup != null else ""
	if close != "":
		return close
	if _house_wing.placing():
		return _house_wing.words()
	if QuestsUI.other_panel_open(get_tree()):
		return ""
	if walk.hint_left > 0.0:
		return "Walk with %s. Press %s at a station." % [Controls.move_prompt(), Controls.prompt(&"interact")]
	if not _calibrated_once():
		if _came_expired(GameState.hygrometer):
			return "Calibrate the hygrometer at the calibration bench, the green table right of the round door.  ·  %s: back to farm" % Controls.prompt(&"swap_scene")
		return "The calibration bench is the green table right of the round door.  ·  %s: back to farm" % Controls.prompt(&"swap_scene")
	return _default_text


## A new farm's hygrometer arrives with its date already past (due day 0, GameState._set_up_farm), and
## keeps it until somebody calibrates it.
static func _came_expired(sensor: DriftingSensor) -> bool:
	return sensor.cal_due_day < 1


## Whether the log holds a calibration the First Calibration quest counts. The phone's steering zero is not one.
func _calibrated_once() -> bool:
	var counts: Dictionary = DataManager.get_record(&"quests", "first_calibration", "quests").steps[0].where
	return GameState.cal_log.any(func(row: Dictionary) -> bool: return QuestEngine._matches_row(row, counts))


## Rebuilds the prompt wording when the settled device (Controls.shown_pad, which
## a flipping device cannot change) differs from the one the words are for.
func _refresh_prompts() -> void:
	var pad: bool = Controls.shown_pad()
	if _default_text != "" and pad == _hint_pad:
		return
	_hint_pad = pad
	_default_text = default_hint()
	_use_text = "%s to use" % Controls.prompt(&"interact")


## The "[A] verb" label over the clickable the pad has picked (the mouse clicks, so
## it has no key to show); hidden when nothing is picked or a panel is open.
func _update_verb_prompt() -> void:
	if not closeup.is_away() and _pad_pointer.active_selection() == null:
		walk.show_target(_verb_prompt, $UI/StatusPanel, func(item: Clickable) -> String: return VERB_SILK if _gives_silk(item) else "")
		return
	walk.hide_name()
	# sync_state() has just cleared an invalid pick or paused for an open panel.
	var active_pick: Clickable = _pad_pointer.active_selection()
	var camera: Camera3D = get_viewport().get_camera_3d()
	if active_pick == null or camera == null or (active_pick == _airlock and (FastTravel.pending or SceneSwitcher.is_airlock_pending())):
		_verb_prompt.clear()
		return
	_verb_prompt.label_camera = camera
	_verb_prompt.point_at(camera.unproject_position(_pad_pointer.pick_point(active_pick)), VERB_SILK if _gives_silk(active_pick) else VerbPrompt.verb_of(active_pick))


func _name_of(item: Clickable) -> String:
	if item.name == &"FishTankClick" and not GameState.fishing_poles.has(GameState.local_player_id):
		return Fishing.NEED_POLE
	if _gives_silk(item):
		return SILK_NAME
	return item.hint if item.hint != "" else String(item.name)


# --- Pad selection (delegated to DomePadPointer) -----------------------------

## Every clickable that can be used now.
func usable_clickables() -> Array[Clickable]:
	return _pad_pointer.usable_clickables()


## The usable clickable nearest in `direction` (screen space) from the pick, or
## from the middle of the screen when nothing is picked yet.
func pad_step(direction: Vector2) -> void:
	_pad_pointer.step(direction)


func _input(event: InputEvent) -> void:
	if PlaytestNotes.is_typing():
		return
	if event is InputEventMouseMotion:
		walk.mouse_moved((event as InputEventMouseMotion).relative.length())
	_pad_pointer.handle_input(event)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventAction and event.action == &"ping_wave" and event.pressed and not QuestsUI.other_panel_open(get_tree()):
		get_viewport().set_input_as_handled()
		CoopPing.ping(CoopPing.WAVE)
	elif closeup.is_away():
		if closeup.tank_shown() != null:
			_pad_pointer.handle_unhandled_input(event)
	elif event.is_action_pressed(&"interact"):
		var item: Clickable = walk.use_named()
		if item != null:
			get_viewport().set_input_as_handled()
			item.activate()


func _stick_direction(motion: InputEventJoypadMotion) -> Vector2i:
	return _pad_pointer.stick_direction(motion)


func _refresh_status() -> void:
	_match_page_paper()
	_clock_label.text = "%s   %s CR" % [GameClock.format_now(), SP811.integer(GameState.credits)]
	var species: Dictionary = GameState.get_dome_species()
	_show_reading(GameState.hygrometer, species.get("ideal_humidity_pct"), " %",
		"HUMIDITY (hygrometer)", _hygro_label, _hygro_band_label)
	# The thermometer reads once the FM-3 is on the colony to calibrate it.
	var thermo_on: bool = GameState.is_in_service(GameState.THERMOMETER_ID)
	_temp_label.visible = thermo_on
	_temp_band_label.visible = thermo_on
	if thermo_on:
		_show_reading(GameState.get_sensor(GameState.THERMOMETER_ID), species.get("ideal_temp_c"), " °C",
			"TEMPERATURE (thermometer)", _temp_label, _temp_band_label)

	_molt_bar.value = GameState.molt_progress
	# On the same row: one more would push the panel over the bench signs. [PLACEHOLDER]
	var molt: String = GameState.molt_text() if GameState.silk_shelf_line("main") == "" else "SILK READY, silk shelf full: take it from the tank"
	_molt_label.text = molt + (GameState.substrate_line("main") if _card_whole else "")
	var relay_text: String = "STOCK" if not GameState.relay_slotted else "DAMAGED SILK" if GameState.slotted_spool_damaged else "OPTICAL SILK"
	if GameState.relay_silk_word() != "":
		relay_text += ", " + GameState.relay_silk_word().to_upper()
	var gossamer: String = GameState.gossamer_status_text()
	if gossamer != "":
		relay_text += " · " + gossamer
	_silk_label.text = "SILK SPOOLS %s   RELAY: %s" % [GameState.spool_count_text(), relay_text]


## Writes "<TITLE>  <ideal + observed error>" and its band and due day. The
## display shows what the instrument reads; the webbing goes by the true error.
func _show_reading(sensor: DriftingSensor, ideal: Variant, unit: String, title: String,
		value_label: Label, band_label: Label) -> void:
	if GameState.is_tagged(sensor.instrument_id):
		value_label.text = "%s  %s" % [title, TagOut.NO_READING]
		band_label.text = TagOut.TAG
		band_label.add_theme_color_override("font_color", _band_ink(DriftingSensor.Band.OUT_OF_TOLERANCE))
		return
	var reading: String = "--"
	if typeof(ideal) == TYPE_FLOAT or typeof(ideal) == TYPE_INT:
		reading = SP811.number(float(ideal) + sensor.observed_error, 1) + unit
	value_label.text = "%s  %s" % [title, reading]
	if _came_expired(sensor):
		band_label.text = CAME_EXPIRED % sensor.short_name.to_lower()
		band_label.add_theme_color_override("font_color", _band_ink(DriftingSensor.Band.GUARDBAND))
		return
	var band: int = sensor.get_observed_band()
	var due_text: String = ("CAL " + DriftingSensor.overdue_text(sensor.cal_due_day) if sensor.is_overdue(GameClock.get_day_index())
		else "cal due day %d" % sensor.cal_due_day)
	band_label.text = "%s  ·  %s" % [DriftingSensor.band_label(band), due_text]
	band_label.add_theme_color_override("font_color", _band_ink(band))


## The reading card shares the page's paper without changing the room it leaves the page and tank.
func _match_page_paper() -> void:
	var open: bool = QuestsUI.other_panel_open(get_tree())
	if open == _status_on_paper:
		return
	_status_on_paper = open
	if open:
		_status_style = _status_card.get_theme_stylebox(&"panel")
		var paper: StyleBoxFlat = PaperTheme.card_box(NotebookPaper.PAPER)
		for side: Side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
			paper.set_content_margin(side, _status_style.get_margin(side))
		_status_card.add_theme_stylebox_override(&"panel", paper)
		for node: Node in $UI/StatusPanel/VBox.get_children():
			var label := node as Label
			if label == null or label == _hygro_band_label or label == _temp_band_label:
				continue
			# A clear color means the label had no color of its own.
			_status_ink[label] = label.get_theme_color(&"font_color") if label.has_theme_color_override(&"font_color") else Color.TRANSPARENT
			label.add_theme_color_override(&"font_color", PaperTheme.INK)
		return
	_status_card.add_theme_stylebox_override(&"panel", _status_style)
	for label: Label in _status_ink:
		var ink: Color = _status_ink[label]
		if ink.a == 0.0:
			label.remove_theme_color_override(&"font_color")
		else:
			label.add_theme_color_override(&"font_color", ink)
	_status_ink.clear()


func _band_ink(band: int) -> Color:
	if not _status_on_paper:
		return DriftingSensor.band_color(band)
	match band:
		DriftingSensor.Band.IN_BAND:
			return PaperTheme.GOOD
		DriftingSensor.Band.GUARDBAND:
			return PaperTheme.WARN
		_:
			return PaperTheme.BAD


func _on_skill_leveled(player_id: String, skill_id: String, level: int) -> void:
	if not _holding_audit and (player_id == "" or player_id == GameState.local_player_id):
		_toast(GameState.skill_up_text(skill_id, level))


func _on_terrarium_clicked() -> void:
	var species: Dictionary = GameState.get_dome_species()
	_substrates.inspect("main", "%s: likes %s °C, humidity %s %%." % [
		_field(species, "common_name", "?"), _field(species, "ideal_temp_c", "?"), _field(species, "ideal_humidity_pct", "?")])


static func spool_pickup_text(farm: Node, species: String = "") -> String:
	var label: String = ", " + species if species != "" else ""
	return "Collected 1 optical silk spool%s." % label + (" Install it at the farm relay." if farm.can_slot_spool() else "")


func _on_spool_clicked() -> void:
	if await FarmCommands.request(&"collect_spool"):
		_toast(spool_pickup_text(GameState))


func _refresh_sentinel_hint() -> void:
	var id: String = _sentinel_tank.species_id
	_sentinel_click.hint = "Inspect " + _sentinel_name() if GameState.is_caught(id) else "Empty tank"


func _sentinel_name() -> String:
	return _field(DataManager.get_record(GameState.SPECIES_TABLE, StringName(_sentinel_tank.species_id)), "common_name", "?")


## The tank's humidity is as the dome's one hygrometer shows it.
func _on_sentinel_clicked() -> void:
	var id: String = _sentinel_tank.species_id
	if not GameState.is_caught(id):
		_toast("Empty tank, ready for a rare tarantula.")
		return
	var species: Dictionary = DataManager.get_record(GameState.SPECIES_TABLE, StringName(id))
	var reading: float = GameState.enclosure_humidity_reading(id)
	_substrates.inspect(id, "%s: likes humidity (%s ± %s) %%, now %s." % [_sentinel_name(),
		_field(species, "ideal_humidity_pct", "?"), _field(species, "humidity_tolerance_pct", "?"),
		"%s (hygrometer tagged %s)" % [TagOut.NO_READING, TagOut.TAG] if GameState.is_tagged(GameState.HYGROMETER_ID)
		else "not set" if is_nan(reading) else SP811.number(reading, 1) + " %"])


func _enclosure_pet() -> String:
	var species: String = _sentinel_tank.species_id
	return Pets.for_animal(species) if GameState.enclosures.has(species) else ""


func _on_sentinel_spool_clicked() -> void:
	if await FarmCommands.request(&"collect_enclosure_spool", [_sentinel_tank.species_id]):
		_toast(spool_pickup_text(GameState, _sentinel_name()))


func _on_spinner_inspected(text: String) -> void:
	_substrates.inspect(_spinner_tank.species_id, text)


func _on_spinner_spool_clicked() -> void:
	if await FarmCommands.request(&"collect_enclosure_spool", [_spinner_tank.species_id]):
		var spinner_name: String = _field(DataManager.get_record(GameState.SPECIES_TABLE, StringName(_spinner_tank.species_id)), "common_name", "?")
		_toast(spool_pickup_text(GameState, spinner_name))


func _refresh_terracotta_tank() -> void:
	var caught: bool = GameState.is_caught(_terracotta_tank.species_id)
	_terracotta_tank.visible = caught
	_terracotta_stand.visible = caught
	_terracotta_click.enabled = caught


func _on_terracotta_clicked() -> void:
	_substrates.inspect(_terracotta_tank.species_id, _climate_text(_terracotta_tank.species_id))


## "Terracotta Knee: likes (27 ± 2.5) °C, humidity (40 ± 6) %."
func _climate_text(id: String) -> String:
	var species: Dictionary = DataManager.get_record(GameState.SPECIES_TABLE, StringName(id))
	return "%s: likes (%s ± %s) °C, humidity (%s ± %s) %%." % [_field(species, "common_name", "?"),
		_field(species, "ideal_temp_c", "?"), _field(species, "temp_tolerance_c", "?"),
		_field(species, "ideal_humidity_pct", "?"), _field(species, "humidity_tolerance_pct", "?")]


func _on_terracotta_spool_clicked() -> void:
	if await FarmCommands.request(&"collect_enclosure_spool", [_terracotta_tank.species_id]):
		_toast("Collected 1 Terracotta Knee spool.")


func _refresh_kestrel_tanks() -> void:
	for tank: Terrarium in _kestrel_tanks:
		var owned: bool = GameState.is_caught(tank.species_id)
		tank.visible = owned
		_kestrel_tanks[tank].visible = owned
		(tank.get_node("Inspect") as Clickable).enabled = owned


func _on_kestrel_tank_clicked(species_id: String) -> void:
	_substrates.inspect(species_id, _climate_text(species_id))


func _on_kestrel_spool_clicked(species_id: String) -> void:
	if await FarmCommands.request(&"collect_enclosure_spool", [species_id]):
		_toast("Collected 1 %s spool." % Substrates.species_name(species_id))


func _on_calibration_recorded(record: Dictionary) -> void:
	var id: String = record.get("instrument_id", "")
	if (id == GameState.HYGROMETER_ID or id == GameState.THERMOMETER_ID) 			and not record.get("as_found_in_tolerance", true):
		var what: String = "Hygrometer" if id == GameState.HYGROMETER_ID else "Thermometer"
		_toast("%s back in tolerance. %s" % [what,
			"The webbing goes on." if not GameState.is_molt_paused()
			else "Webbing still paused: " + GameState.shown_pause_reason() + "."])


## Dictionary.get() only falls back when the key is missing; alien morphs carry
## explicit JSON nulls for undefined values, so treat null as missing too.
static func _field(record: Dictionary, key: String, fallback: String) -> String:
	var value: Variant = record.get(key)
	return fallback if value == null else str(value)


func _on_phone_message(text: String) -> void:
	if _holding_audit:
		if Engine.get_process_frames() == _toast_frame:
			# A cancellation the same morning stacks under the audit summary.
			if not text.begins_with("JOB BOARD:"):
				_toast(text)
			return
		# Later messages (the player acting) replace it as usual.
		_holding_audit = false
		_toast_left = 0.0
	# The board line comes last each morning; a cancellation or dispatch just
	# shown matters more. It is on the phone log either way.
	if text.begins_with("JOB BOARD:") and _toast_left > 0.0:
		return
	_toast(text)


func _on_audit_completed(report: Dictionary) -> void:
	_show_audit(report)
	_holding_audit = true


func _show_audit(report: Dictionary) -> void:
	if report.get("warning", false):
		_toast_fresh("AUDIT DAY %d: WARNING ONLY. Your manager %s before Vance got in. One time only." % [
			report.get("day", 0), report.get("waived_names", "")])
		return
	if report.get("passed", true):
		if report.has("stickered"):
			_toast_fresh(CertaintyCase.line("toast") % [SP811.integer(int(report.get("day", 0))), CertaintyCase.counted("count", (report["stickered"] as Array).size())])
			return
		var tagged: int = (report.get("tagged", []) as Array).size()
		_toast_fresh("AUDIT DAY %d: PASS. Vance is disappointed." % report.get("day", 0) if tagged == 0
			else "AUDIT DAY %d: PASS, with %d tagged %s. Not a clean audit." % [report.get("day", 0), tagged, TagOut.TAG]) # [PLACEHOLDER]
		return
	var failing: PackedStringArray = []
	for line: Dictionary in report.get("lines", []):
		if line.get("violation", false):
			var name_text: String = GameState.instrument_name(line["instrument_id"])
			var why: PackedStringArray = []
			if line.get("out_of_tolerance", false):
				why.append("out of tolerance")
			if line.get("overdue", false):
				why.append("overdue")
			if line.get("suspect", false):
				why.append("suspect calibration")
			failing.append("%s (%s)" % [name_text, ", ".join(why)])
	if report.get("tire_check", {}).get("violation", false):
		failing.append("rover tires (AUD-1T)")
	for finding: Dictionary in report.get("interlocks", []):
		failing.append("%s (interlock overridden)" % GameState.robots.get(finding["robot_id"], {}).get("name", finding["robot_id"]))
	_toast_fresh("AUDIT DAY %d: FINE %s CR. %s. Details in the audit report." % [
		report.get("day", 0), SP811.integer(int(report.get("total_fine", 0))), ", ".join(failing)])


## The audit summary replaces the morning's phone lines shown in the same
## frame (they are on the phone log); later lines stack under it.
func _toast_fresh(text: String) -> void:
	_toast_left = 0.0
	_toast(text)


func _toast(text: String) -> void:
	# Two messages in one frame (a dawn cancellation, then the bench result
	# after the same time jump) both stay on screen.
	var frame: int = Engine.get_process_frames()
	if frame == _toast_frame and _toast_left > 0.0:
		_toast_text += "\n" + text
	else:
		_toast_text = text
	_hint_label.text = _toast_text
	_toast_frame = frame
	_toast_left = maxf(TOAST_SECONDS, _toast_text.length() * TOAST_SECONDS_PER_CHAR)


# --- The Spiders Notice First: a look at a sulking spider, and Lin's one line ---

## Counted for the host in GameState.action_counts once Lin has said it, so a farm hears it once.
const TWO_SULKING_COUNT: String = "lin_two_sulking"
var _moody_tanks: Dictionary[Terrarium, Clickable] = {}


func _watch_moods() -> void:
	_moody_tanks = { $Terrarium: _terrarium_click, _sentinel_tank: _sentinel_click,
		_spinner_tank: _spinner_tank.get_node("Inspect"), _terracotta_tank: _terracotta_click }
	for tank: Terrarium in _kestrel_tanks:
		_moody_tanks[tank] = tank.get_node("Inspect")
	for tank: Terrarium in _moody_tanks:
		_moody_tanks[tank].clicked.connect(_say_mood.bind(tank))
		_moody_tanks[tank].clicked.connect(func() -> void: _silk_asked.erase(tank))
		tank.sulk_changed.connect(_on_sulk_changed)


## With what the click on the tank has just shown: in the toast as far as it fits, the most
## pressing first, or under the panel that offers a bed.
func _say_mood(tank: Terrarium) -> void:
	var care: String = SpiderCare.look_text(GameState, SpiderCare.MAIN if tank.species_id == "" else tank.species_id)
	var looks: Array[String] = [tank.molt_text(), tank.mood_text(), tank.hoard_text(), care, tank.habit_text()]
	if tank.species_id == "":
		looks.append("Keep both dials in tolerance." if GameState.is_in_service(GameState.THERMOMETER_ID) else "Keep the hygrometer in tolerance.")
	var text: String = " ".join(looks.filter(func(part: String) -> bool: return part != ""))
	if text == "":
		return
	if _substrates.visible:
		if not _substrates._description.ends_with(text):
			_substrates._description += "\n" + text
			_substrates._refresh_status()
	elif _toast_left > 0.0 and _toast_frame == Engine.get_process_frames():
		var plain: String = GameState.tank_card(_substrates._tank, _substrates._description)
		if _toast_text.contains(plain):
			# Why a robot left her spool comes before the last of her looks, where she sits.
			var shelf: String = GameState.silk_shelf_line(_substrates._tank).strip_edges()
			looks.insert(4, shelf + "." if shelf != "" else "")
			text = _toast_text.replace(plain, GameState.tank_card(_substrates._tank, _substrates._description, looks))
			_toast_text = ""
			_toast_left = 0.0
		_toast(text)


## The first time two spiders sulk at once, Lin calls. The host's phone goes to everyone.
func _on_sulk_changed(sulking: bool) -> void:
	if not sulking or FarmCommands.guest or GameState.action_count(TWO_SULKING_COUNT, GameState.local_player_id) > 0:
		return
	if _moody_tanks.keys().filter(func(tank: Terrarium) -> bool: return tank.is_sulking()).size() < 2:
		return
	GameState._count_quest_action(GameState.local_player_id, TWO_SULKING_COUNT)
	GameState.post_phone("LIN: " + str(DataManager.get_value(&"dialogue_dispatches", "npcs/lin/two_sulking", "")))


# --- A Home for Every Spider: the six caught away from the farm -------------------

## Their tanks work as Kestrel's two do: the same panel, the same pickup and the same moods.
func _hang_guest_tanks() -> void:
	var guests := GuestTanks.new()
	guests.name = "GuestTanks"
	guests.position = Vector3(0.0, 3.52, -1.8)  # [PLACEHOLDER] over everyone's heads, above the plan board
	add_child(guests)
	for tank: Terrarium in guests.tanks.values():
		var click: Clickable = GuestTanks.inspect_of(tank)
		click.verb = VERB_INSPECT
		tank.spool_pickup.verb = VERB_SPOOL
		tank.spool_pickup.clicked.connect(_on_kestrel_spool_clicked.bind(tank.species_id))
		click.clicked.connect(_on_kestrel_tank_clicked.bind(tank.species_id))
		_moody_tanks[tank] = click
		click.clicked.connect(_say_mood.bind(tank))
		click.clicked.connect(func() -> void: _silk_asked.erase(tank))
		tank.sulk_changed.connect(_on_sulk_changed)
	_show_who_is_home()


# --- A click on a tank whose silk is ready ------------------------------------------

## [PLACEHOLDER] The hint line with the mouse on such a tank, and the pad's name and verb for it.
const SILK_HINT: String = "Her silk is ready. Take it from the tank."
const SILK_NAME: String = "Silk ready"
const VERB_SILK: String = "Take the silk"
## The tanks whose silk was asked for and is still there: a friend's farm waits for the host, or the
## host said no. The next click on one looks closer, and the one after that may ask again.
var _silk_asked: Dictionary[Terrarium, bool] = {}


## The status lines say to take it from the tank, so a click or press on the tank takes what its
## spool holds. The cup in hand
## (FeederBox) comes first: it has the click then, and this leaves it alone.
func _offer_silk() -> void:
	for tank: Terrarium in _moody_tanks:
		var click: Clickable = _moody_tanks[tank]
		if not tank.spool_pickup.enabled:
			_silk_asked.erase(tank)
		if click.instead.is_valid() and not _gives_silk(click):
			continue
		var give: bool = tank.spool_pickup.enabled and not _silk_asked.has(tank)
		if give != click.instead.is_valid():
			click.instead = _take_silk.bind(tank) if give else Callable()


func _gives_silk(click: Clickable) -> bool:
	return click.instead.is_valid() and click.instead.get_object() == self


func _take_silk(tank: Terrarium) -> void:
	_silk_asked[tank] = true
	_moody_tanks[tank].instead = Callable()
	tank.spool_pickup.activate()


# --- Food and water -----------------------------------------------------------------

## The feeder box, the tap, and a dish in every tank (FeederBox).
var _feeder: FeederBox


func _build_feeder() -> void:
	_feeder = FeederBox.new()
	_feeder.name = "FeederBox"
	for tank: Terrarium in _moody_tanks:
		_feeder.clicks[SpiderCare.MAIN if tank.species_id == "" else tank.species_id] = _moody_tanks[tank]
	for shown: DisplayTank in [$RedkneeTank, $BrazilianBlackTank]:
		var click: Clickable = shown.get_node("Inspect")
		_feeder.clicks[shown.species_id] = click
		# Its own words come first, in the same frame, and this goes under them.
		click.clicked.connect(func() -> void:
			var care: String = SpiderCare.look_text(GameState, shown.species_id)
			if care != "":
				_toast(care))
	add_child(_feeder)
	_feeder.said.connect(_toast)


## The lens's fov as the scene has it, for 16:9.
var _room_fov: float = 0.0


## A taller screen shows more of the floor and the roof, not less of the walls.
func _fit_lens() -> void:
	closeup.set_room_fov(GameSettings.fov_for(_room_fov))


## A click on a tank also brings the camera up to its spider (TankCloseup). After everything
## above, so the panel that the same click opens is up before the lens picks its place.
func _watch_closeups() -> void:
	closeup = TankCloseup.new()
	closeup.name = "TankCloseup"
	add_child(closeup)
	closeup.setup($Camera3D, $UI, _pad_pointer, $UI/StatusPanel, %HintLabel)
	_substrates.decorate_asked.connect(closeup.decorate)
	_room_fov = $Camera3D.fov
	_fit_lens()
	get_viewport().size_changed.connect(_fit_lens)
	for tank: Terrarium in _moody_tanks:
		closeup.watch(_moody_tanks[tank], tank, [tank.tarantula, tank.exuvia], _substrates)
	for node: Node in find_children("*", "Node3D", true, false):
		if node is DisplayTank:
			closeup.watch(node.get_node("Inspect"), node, [node.get_node("SpiderModel")])
	var pairing: PairingTank = $PairingTank
	closeup.watch(pairing.click, pairing, [pairing._pair, pairing._shelf], $UI/PairingUI)
