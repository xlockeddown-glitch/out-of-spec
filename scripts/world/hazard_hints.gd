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
	&"heat": "TIP: heat from a vent makes the instruments in your pack drift. Each vent blows hot, then cool, so wait for the cool half or go around.",
	&"cold": "TIP: the cold drains your batteries and makes the instruments in your pack drift. A heater cartridge from the hub crate sets the cold back to zero.",
	&"slick": "TIP: the rover skids on slick ice. Bram sells ice studs that keep it straight.",
	&"whiteout": "TIP: you can't see distant finds in a white-out. Wait for it to pass. You can always see the way back.",
	&"water": "TIP: deep water stops the rover and gets your pack wet. You can buy a pump at the hub.",
	&"seal": "TIP: an open seal lets water into the low rooms. Shut the valve before you go on.",
	&"rockfall": "TIP: a rockfall has blocked a side room. Shore it up with a prop from the crate to get in.",
	&"dust": "TIP: finds and crates pay less while there's dust on your lens. Clean it at the wipe stop by the hatch.",
	&"drift": "TIP: if you miss a catch, your tether pulls you back and you lose time. From the fourth claim on, you lose less with an anchor line from the outpost shop.",
	&"basalt": "TIP: loose basalt blocks the passage and knocks your steering off. Drill through it with crystal ore, or go the other way round.",
	&"bad_air": "TIP: bad air dims your lamp and keeps you from the finds in that room. A fan from the hub crate clears it for the day.",
	&"charge": "TIP: there's an old explosive charge next to those finds. Make it safe first. It's free to do, and it pays you a few credits for the spent detonator.",
	&"suit_heat": "TIP: the hot tube uses up the suit's cooling, and with none left you lose this trip's finds. Drive out to the farm before then to keep them.",
	&"thin_air": "TIP: thin air drains the suit faster, and an empty suit takes no more finds. Time out at the farm fills it again.",
	&"polar_cold": "TIP: the cold uses up the pack's warmth, and a cold pack takes no more finds. Time out at the farm warms it again.",
	&"belt_air": "TIP: the claims use up your suit air, and an empty suit takes no more finds. An hour at the outpost refills it.",
	&"debris": "TIP: passing debris can knock an instrument in your pack and throw off its readings. A shielded bag from the outpost shop protects it.",
	&"moon_cold": "TIP: the ice uses up the suit's heat, and a cold suit takes no more finds. An hour at the base warms you, or its shop sells a heater cartridge.",
	&"dose": "TIP: radiation adds to your dose and makes the instruments in your pack drift. It's worst near the surface and gets weaker as you go deeper. With a full dose you can't pick up finds until the base shelter clears it.",
	&"crawl_air": "TIP: watch the AIR count. With none left you climb back up. An air tank or station fills it.",
	&"crawl_cold": "TIP: the cold uses up your suit's warmth, and with none left you climb back up. Doors you have opened stay open for the next try.",
	&"crawl_fall": "TIP: a ledge drops you back at the start. Go round it, or work a winch or ladder to cross.",
	&"crawl_blast": "TIP: a vent blast throws you out of its corridor. Wait for one to end, then cross before the next.",
	&"hero": "TIP: you can choose who you are now: Mika, Timo or Tuss. Open CHARACTER AND TRACTOR in the menu. It's free, and you can change it at any time.",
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
