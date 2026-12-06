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
	return _config().has_section_key(SECTION, key_of(kind, player_id))


## The hint for `player_id` meeting `kind`, or "" when it was told before, the kind is
## unknown, or the player is not this PC's own (another player's contact marks nothing).
## Marks it seen and keeps the file.
static func tell(kind: StringName, player_id: String) -> String:
	if not WORDS.has(kind) or player_id == "" or player_id != GameState.local_player_id:
		return ""
	if is_seen(kind, player_id):
		return ""
	_config().set_value(SECTION, key_of(kind, player_id), true)
	_config().save(path)
	return str(WORDS[kind])


static func _config() -> ConfigFile:
	if _file == null or _loaded_from != path:
		_file = ConfigFile.new()
		_file.load(path)
		_loaded_from = path
	return _file
