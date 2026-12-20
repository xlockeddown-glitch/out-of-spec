class_name NpcTalk
extends RefCounted
## Slice 372: the ONE way the scenes talk to Bram, Dr. Lin and Kestrel and read their
## mood, so a later slice (moods, quests, a conversation screen) swaps only this file.
## Views get a mood only through mood_of().

const DISPATCH_TABLE: StringName = &"dialogue_dispatches"
## The lines a talk picks from, under npcs/<id>/ in data/dialogue_dispatches.json.
const GREETINGS: String = "greetings"
## [PLACEHOLDER] For a character with no greeting lines yet: no words of theirs, only this.
const NO_LINE: String = "%s nods."


## The mood a figure shows to this player. Only "neutral" until moods are built.
static func mood_of(_npc_id: String, _player_id: String = "") -> String:
	return "neutral"


## The verb over a figure: "Talk to Bram".
static func verb(npc_id: String) -> String:
	return "Talk to %s" % NpcRounds.display_name(npc_id)


## Asks the host to count the talk (GameState.talk_to_npc, once a day each) and shows the
## player one short line from the character, or the refusal it gave, through `say`
## (a Callable taking the text). Returns the text shown, "" when the scene went away.
static func talk(npc_id: String, say: Callable = Callable()) -> String:
	var problem: Variant = await FarmCommands.request(&"talk_to_npc", [npc_id])
	var text: String = str(problem) if problem is String and problem != "" else line_of(npc_id)
	if say.is_valid():
		say.call(text)
	return text


## "BRAM: <one of his greetings>", or a nod for a character who has none.
static func line_of(npc_id: String) -> String:
	var name: String = NpcRounds.display_name(npc_id)
	if name == "":
		name = npc_id.capitalize()
	var lines: Variant = DataManager.get_value(DISPATCH_TABLE, "npcs/%s/%s" % [npc_id, GREETINGS])
	if typeof(lines) != TYPE_ARRAY or (lines as Array).is_empty():
		return NO_LINE % name
	var line: String = GameState.bram_line(GREETINGS) if npc_id == "bram" else str((lines as Array).pick_random())
	return "%s: %s" % [name.to_upper(), line]
