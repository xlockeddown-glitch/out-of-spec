class_name NpcTalk
extends RefCounted
## The figures use the conversation screen and the moods of slice 371.

## Each mood of data/character_*.json as the pose and icon a figure has for it.
const FIGURE_MOODS: Dictionary = {
	"steady": "neutral",
	"cheerful": "happy",
	"grumpy": "grumpy",
	"pleased": "happy",
	"frazzled": "worried",
	"upbeat": "excited",
	"wary": "worried",
	"sure": "happy",
	"beaming": "happy",
	"bursting": "excited",
	"hushed": "neutral",
	"grand": "excited",
	"rueful": "worried",
	"cozy": "happy",
	"delighted": "excited",
	"sharp": "neutral",
	"sunny": "happy",
	"dry": "neutral",
	"watchful": "neutral",
}


## The pose a figure holds for its character's mood of the day; "neutral" for an unknown one.
static func mood_of(npc_id: String) -> String:
	return str(FIGURE_MOODS.get(GameState.npc_mood(npc_id).get("mood", ""), "neutral"))


## The verb over a figure: "Talk to Bram".
static func verb(npc_id: String) -> String:
	return "Talk to %s" % NpcMoods.definition(npc_id).get("name", "")


## Opens the conversation screen, which also counts the day's talk with the host.
## False when refused; the reason goes out on GameState.phone_message.
static func talk(from: Node, npc_id: String) -> bool:
	if npc_id == "lin" and WrongStoneQuest.open_lin(from):
		return true
	if npc_id == DownstreamCase.NPC and RiverSpeedQuest.open_rick(from):
		return true
	return ConversationUI.open_for(from, npc_id)
