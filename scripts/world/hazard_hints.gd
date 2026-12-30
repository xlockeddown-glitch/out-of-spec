class_name HazardHints
extends RefCounted
## One short hint the first time this PC's player meets each kind of zone hazard
## (docs/design/zones.md section 5; slice 173). It names what helps. Local to this PC
## only, like QuestSeen: one ConfigFile in the player's own user folder, never in the
## farm save and never sent, so a guest is told on its own screen and the host is not
## told about a guest's contact. A hint is keyed by the farm's seed, the player and the kind.

const SECTION: String = "seen"

## The hazard kinds a scene may tell, and their lines. [PLACEHOLDER] wording, for Ryan.
const WORDS: Dictionary = {
	&"heat": "TIP: a hot vent drifts the pack. Wait for its cool half, or take the long way.",
	&"cold": "TIP: the cold drains cells and drifts the pack. A heater cartridge from the hub crate resets it.",
	&"slick": "TIP: slick ice skids the rover. Ice studs from Bram keep it straight.",
	&"whiteout": "TIP: a white-out hides far finds. Wait it out, the way back stays in view.",
	&"water": "TIP: deep water stops the rover and wets the pack. The hub sells a pump.",
	&"seal": "TIP: an open seal floods the low rooms. Shut the valve before you go on.",
	&"rockfall": "TIP: a rockfall shuts a side room. Shore it with a prop from the crate.",
	&"dust": "TIP: dust clogs the lens and cuts what finds and crates pay. The wipe stop by the hatch clears it.",
	&"drift": "TIP: a missed catch puts you on the tether and costs time. The anchor line from the outpost shop cuts that cost.",
	&"basalt": "TIP: loose basalt shuts a passage and knocks the steering. Drill it clear with crystal ore, or take the other way round.",
	&"bad_air": "TIP: bad air dims the lamp and turns you back from the finds in its room. A fan from the hub crate clears it for the day.",
	&"charge": "TIP: an old charge guards the finds beside it. Make it safe first. That is free, and the spent detonator pays.",
	&"suit_heat": "TIP: the hot tube uses up the suit's cooling, and with none left you lose this trip's finds. Drive out to the farm before then to keep them.",
	&"thin_air": "TIP: thin air drains the suit faster, and an empty suit takes no more finds. Time out at the farm fills it again.",
	&"polar_cold": "TIP: the cold uses up the pack's warmth, and a cold pack takes no more finds. Time out at the farm warms it again.",
	&"belt_air": "TIP: the claims use up your suit air, and an empty suit takes no more finds. An hour at the outpost refills it.",
	&"debris": "TIP: a debris pass can knock an instrument in your pack. The shielded bag from the outpost shop stops it.",
	&"moon_cold": "TIP: the ice uses up the suit's heat, and a cold suit takes no more finds. An hour at the base warms you, or its shop sells a heater cartridge.",
	&"dose": "TIP: radiation adds to your dose and drifts the pack, most of all near the surface. It is lower further down, and the base shelter clears it. A full dose takes no more finds.",
	&"crawl_air": "TIP: watch the AIR count. With none left you climb back up. An air tank or station fills it.",
	&"crawl_cold": "TIP: the cold uses up your suit's warmth, and with none left you climb back up. Doors you have opened stay open for the next try.",
	&"crawl_fall": "TIP: a ledge drops you back at the start. Go round it, or work a winch or ladder to cross.",
	&"crawl_blast": "TIP: a vent blast throws you out of its corridor. Wait for one to end, then cross before the next.",
	&"glow_gnats": "TIP: those are glow gnats, and you need a jar to catch them. Jars are at the GLOW GNATS tree by the farm.",
}

## Overridable so a test writes elsewhere.
static var path: String = "user://hazards_seen.cfg"

static var _loaded_from: String = ""
static var _file: ConfigFile


## The key a hint is remembered by.
static func key_of(kind: StringName, player_id: String) -> String:
	return "%s|%s|%s" % [GameState.world_seed, player_id, kind]


## Forgets the cached file (the path changed, or a test starts clean).
static func reset() -> void:
	_file = null
	_loaded_from = ""


static func is_seen(kind: StringName, player_id: String) -> bool:
	return seen_key(key_of(kind, player_id))


static func seen_key(key: String) -> bool:
	return _config().has_section_key(SECTION, key)


## The hint for `player_id` meeting `kind`, or "" when it was told before, the kind is
## unknown, or the player is not this PC's own (another player's contact marks nothing).
## Marks it seen and keeps the file.
static func tell(kind: StringName, player_id: String) -> String:
	if not WORDS.has(kind) or player_id == "" or player_id != GameState.local_player_id:
		return ""
	return str(WORDS[kind]) if first_time(key_of(kind, player_id)) else ""


## Local hints can also belong to the player across farms.
static func first_time(key: String) -> bool:
	if seen_key(key):
		return false
	_config().set_value(SECTION, key, true)
	_config().save(path)
	return true


static func _config() -> ConfigFile:
	if _file == null or _loaded_from != path:
		_file = ConfigFile.new()
		_file.load(path)
		_loaded_from = path
	return _file
