class_name PatchQuestProps
extends Node3D

const P := preload("res://scripts/quest/patch_quests.gd")
const Art := preload("res://scripts/world/maybe_yard_props.gd")
const ORANGE := Color("#ff781e")
var _night: bool
var _shown: Array = []

func _ready() -> void:
	for changed: Signal in [GameState.farm_loaded, GameState.well_changed, GameState.structures_changed,
			GameState.stone_changed, GameState.terrain_changed, GameState.side_changed, GameState.quests_changed]:
		changed.connect(refresh)
	GameClock.time_advanced.connect(_clock)
	GameClock.guest_time_shown.connect(_clock)
	refresh()

func _clock(_days: float = 0.0) -> void:
	if _night != GameState.forage_night(): refresh()

func refresh(farm: Node = GameState) -> void:
	var row: Dictionary = farm.side_state[P.ID]
	var stake: Vector2 = P.stake_at(farm) if farm.well_state.has("site") and farm.quest_state.has(P.ID) else Vector2.INF
	_night = farm.forage_night()
	var where: String = DipstickQuest.location(farm)
	var key: Array = [where, stake, farm.well_state.get("site"), row.stage, row.pick, farm.world_seed]
	if key == _shown: return
	_shown = key
	for child: Node in get_children(): child.free()
	_hatch(NumberNought.is_open(farm))
	if where in ["patch", "seat"]:
		var place := ClaimPatch._piece(self, "Fairweather", DipstickQuest.PATCH, ClaimPatch.FACE_VIEW_DEG)
		DipstickProps.figure(place, where)
	if not stake.is_finite(): return
	var site: Vector2 = ClaimCase._v(farm.well_state.site)
	var post := ClaimPatch._piece(self, "Stake", stake, -45)
	for i: int in 10:
		Art.drum(post, Vector3.UP * (0.12 + i * 0.24), 0.11, 0.25, Art.RED if i & 1 else Art.CREAM)
	Art.box(post, Vector3.UP * 0.64, Vector3(4, 0.034, 0.034), Art.CREAM, Vector3(0, 45 - rad_to_deg((stake - site).angle()), 0))
	Art.box(post, Vector3(0.19, 1.45, 0), Vector3(0.52, 0.06, 0.09), Art.BRASS)
	Art.drum(post, Vector3(0.33, 1.16, 0), 0.08, 0.52, Art.INK)
	for h: float in [0.91, 1.41]: Art.ball(post, Vector3(0.33, h, 0.06), Vector3(0.25, 0.2, 0.3), Art.TEAL)
	Art.box(post, Vector3(0, 2, 0.1), Vector3(3.5, 0.92, 0.2), Art.WOOD)
	var sign := ClaimPatch.label(P.sign(row).replace(" (", "\n(").replace(", OR", ",\nOR"), 52, 0.005)
	sign.position = Vector3(0, 2, 0.22)
	sign.name = "Sign"
	post.add_child(sign)
	if row.pick == "share":
		var jar := Art._group(post, "Jar", Vector3(0.7, 0, 0.38))
		Art.drum(jar, Vector3.UP * 0.24, 0.19, 0.5, ORANGE)
		Art.drum(jar, Vector3.UP * 0.5, 0.2, 0.08, Art.BRASS)
		for x: float in [-0.6, -0.32]:
			Art.drum(post, Vector3(x, 0.24, 0.25), 0.13, 0.5, Art.INK)
			Art.ball(post, Vector3(x, 0.1, 0.4), Vector3(0.27, 0.22, 0.49), Art.INK)
	elif row.pick == "back":
		var plate := ClaimPatch._piece(self, "Paint", site + Vector2(1.1, 1.1), -45)
		plate.position.y = ClaimPatch.ground(site).y + WellSite.PLATE_SIZE.y
		Art.box(plate, Vector3.UP * 0.3, Vector3(1.1, 0.6, 0.14), Art.TEAL)
		Art.words(plate, P.paint(), Vector3(0, 0.34, 0.08), Art.CREAM, 0.006)
	if row.stage in ["asked", "summed"]:
		var gauge := ClaimPatch._piece(self, "Tilt", P.gauge_at(farm), -45)
		gauge.basis = ClaimPatch.lean(P.gauge_at(farm), 0.55) * gauge.basis
		for i: int in 3:
			var leg := Art._group(gauge, "Leg%d" % i)
			leg.rotation.y = TAU * i / 3
			Art.drum(leg, Vector3(0.25, 0.59, 0), 0.055, 1.34, Art.BRASS, Vector3(0, 0, 22))
		Art.drum(gauge, Vector3.UP * 1.28, 0.28, 0.46, Art.TEAL, Vector3(90, 0, 0))
		for z: float in [-0.22, 0.22]: Art.drum(gauge, Vector3(0, 1.28, z), 0.36, 0.065, ORANGE, Vector3(90, 0, 0))

func _hatch(open: bool) -> void:
	var ring := ClaimPatch._piece(self, "Hatch", P.HATCH_AT, 0)
	ring.basis = ClaimPatch.lean(P.HATCH_AT, 1)
	Art.drum(ring, Vector3.ZERO, 1.15, 0.28, Color("#a79579"))
	Art.drum(ring, Vector3.UP * 0.14, 0.95, 0.02, Art.INK)
	var lid := Art._group(ring, "Lid", Vector3(0, 0.15, -0.94))
	Art.drum(lid, Vector3(0, 0, 0.94), 0.96, 0.1, Art.TEAL)
	for i: int in 12:
		Art.drum(lid, Vector3(0.81, 0.06, 0).rotated(Vector3.UP, i * TAU / 12) + Vector3.BACK * 0.94, 0.05, 0.08, Art.BRASS)
	if open:
		lid.rotation.x = -1.4
		for x: float in [-0.42, 0.42]: Art.drum(ring, Vector3(x, 0.51, -0.34), 0.06, 0.76, Art.WOOD)
		for y: float in [0.35, 0.69]: Art.drum(ring, Vector3(0, y, -0.34), 0.056, 0.94, Art.BRASS, Vector3(0, 0, 90))
		var glow := OmniLight3D.new()
		glow.position.y = 0.48
		glow.light_color = ORANGE
		glow.omni_range = 3
		ring.add_child(glow)
