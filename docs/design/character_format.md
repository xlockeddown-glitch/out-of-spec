# Writing character moods and conversations

Each character has a separate text file in the `data` folder. You can edit your character's file in a plain text editor.

| File | Character |
|---|---|
| `character_bram.json` | Bram, scrapyard rover mechanic |
| `character_lin.json` | Dr. Lin, botanist and substrate dealer |
| `character_kestrel.json` | Kestrel, orbital trader |
| `character_tibby.json` | Dr. Tibby Overton, test engineer in The Maybe |
| `character_rill.json` | Rick Stewart, keeper of the river works |
| `character_ondine.json` | Captain Ondine Quill, navigator of the lost ship |
| `character_nana.json` | Nana Bea, Ondine's mother, who drives too fast |
| `character_bunting.json` | Bunting Okafor-Lund, town crier of Ta-Dah on Hullabaloo |
| `character_hester.json` | Hester Loveday, president of the Umbra Society |
| `character_desmond.json` | Desmond Oakes, treasurer of the Umbra Society |

Keep dialogue short, in the fine-print comedy tone of Out of Spec. Check [canon](../canon.md) before adding facts. Mark provisional dialogue and tuning `[PLACEHOLDER]`. All dialogue is written here in advance. Moods never prevent story progress, existing quests or shopping.

## Editing JSON

Text goes inside straight double quotes. Lists use square brackets `[]`, and groups of named fields use curly braces `{}`. Put a comma between entries, with no comma after the last entry. Numbers have no quotes. To put a quotation mark inside a line, write `\"`. JSON has no comments, so put writer notes in `_note`. Keep the spelling and case of field names exactly as shown. IDs are short, stable names (for example `ask_day`), and should stay the same when you revise the text.

## The main fields

| Field | What to put there |
|---|---|
| `_note` | Optional writer note, including the link to this guide. |
| `id` | The character's fixed ID, `bram`, `lin`, `kestrel`, `tibby`, `rill`, `ondine`, `nana`, `bunting`, `hester` or `desmond`. |
| `name` | Name the player sees. |
| `role` | Short description of the character's work. |
| `normal_mood` | ID of the character's ordinary mood. It must appear in `moods`. |
| `drift` | Whole number from 1 to 100. Every dawn, the current mood loses this much strength. At zero it returns to normal. |
| `moods` | The named mood descriptions, including the normal mood. There must be 2 to 6. |
| `daily` | List of possible moods when the character is normal at dawn. |
| `triggers` | List of reactions to things that happen in the game. |
| `choices` | List of conversation choices. |
| `gifts` | Crop and dish preferences, and replies. |
| `friend_at` | Whole number from 0 to 100. From this friendship onward, add `friend_lines` to the ordinary pool. |
| `after` | Optional list of remarks about completed quests or side quest stages. |
| `memory_lines` | Short remarks recalling recent gifts and quest outcomes. |
| `errand_lines` | Optional. What the character says in place of a mood line, and before any offer, while the host's tractor is still locked: `fetch` until the drive coupling is picked up, then `fit`. |
| `quests` | List of mood quest objects in the `data/quests.json` format. Use unique IDs across all quest files. See [quest design](quests_levels_story.md) for quest fields. |

## Moods

Inside `moods`, each mood has its own ID and the following fields. Use the same ID wherever the mood is referenced.

```json
"steady": {
  "label": "Steady",
  "icon": "=",
  "reason": "[PLACEHOLDER] Business as usual.",
  "price_scale": 1.0,
  "lines": ["[PLACEHOLDER] Within permissible limits."],
  "friend_lines": ["[PLACEHOLDER] The paperwork can wait a moment."]
}
```

- `label` is the mood's visible name.
- `icon` is a short symbol displayed beside it.
- `reason` is the default explanation for the mood.
- `price_scale` is a number between 0.95 and 1.05 inclusive. Use 1.0 for ordinary prices, 0.95 for the friendliest and 1.05 for the least friendly. Bram's repairs, Kestrel's standards and Lin's crop purchases use this scale. Lin pays more when the scale is below 1.0.
- `lines` is a list of ordinary greetings or remarks, with at least one.
- `friend_lines` is a list of greetings or remarks for a friend, with at least one. The game combines these with the ordinary lines, friend lines first. Keep each line unique.

The world, character, mood and friendship tier set a fixed shuffle. The day picks a position in it. Each line gets one turn before the shuffle starts over. Changing the mood or crossing the friendship threshold switches pools immediately.

A shared mood has strength from 0 to 100. A reaction to the same mood adds strength up to 100. A competing mood reduces that strength and takes over with any excess after reaching zero. A reaction naming the normal mood calms the character toward zero. The reaction's reason appears whenever it changes the mood or strength.

## Remarks after a quest

```json
"after": [
  {"quest": "the_goat_ate_the_small_print", "stage": "home",
   "lines": ["I put a little goat in the margin where you turned her around."]},
  {"quest": "the_goat_ate_the_small_print",
   "lines": ["You got the moon back under the cheese. I was up to my elbows in scraps of sky."]}
]
```

Use a known quest ID and at least one nonblank line per entry. Without `stage`, the quest must be complete on this farm or for the player talking. Only a side quest can name a stage. Use a name from that quest’s `stages()` in the rules registered in `SideCase`. The entry applies at that stage and all later stages, including completion. Write for every possible ending.

All qualifying lines take turns together. On two days out of three, one can appear below small talk. Errands, station gifts and stories under way take priority. A line that a person keeps saying after a story is settled does not: the remark is shown below it. In `ConversationUI._story`, pass `live` as false for such a line.

## Small talk on the story pages

The people at the camp, at the bridge and in the Quiet House, and Odalys, have no `character_*.json`. Their pages keep a few daily lines in their own story's file. `data/everyday_talk.json` adds more for each of them:

```json
"tamsin": [
  {"lines": ["TAMSIN: I told everybody lunch was at noon, and then I was the one who was late."]},
  {"season": "winter", "lines": ["TAMSIN: It’s so cold in the mornings that I write my list with my gloves on."]},
  {"quest": "the_tank_that_wasnt_leaking", "lines": ["TAMSIN: The water tank’s been level ever since you helped Ferro with it."]}
]
```

- An entry with only `lines` is always in the round. Don't give any later story away in it: it can be heard as soon as the person has daily lines.
- `quest`, with or without `stage`, works as in [Remarks after a quest](#remarks-after-a-quest).
- `season` is `spring`, `summer`, `autumn` or `winter`. The line is heard only in that season.

`NpcMoods.everyday_line` puts these lines and the page's own in one shuffle for this farm, and the day picks the line. On a day whose line can't be heard yet, another line takes its place, always the same one. So the same line never comes back within three days, a finished quest moves nothing else, and nothing has to be saved or sent to a guest. Keep at least twice as many lines without a condition as with one. `tests/test_everyday_talk.gd` checks all of this.

## Daily moods

Each entry has four fields.

```json
{"mood": "grumpy", "chance": 15, "strength": 40, "reason": "[PLACEHOLDER] A small discrepancy on the morning sheet."}
```

- `mood` is one of this character's mood IDs.
- `chance` is a whole number from 0 to 100. A value of 15 means a 15 % chance; the chances across the entire daily list must add up to at most 100. The remaining chance leaves the character normal.
- `strength` is a whole number from 0 to 100.
- `reason` describes today's mood.

The daily roll is fixed by the farm seed, day and character. After drift, only a character in their normal mood rolls. Storm and season reactions follow, then reactions to the other characters' moods. Those last reactions use a snapshot of everyone's mood before any of them runs.

## Triggers

Each entry describes one reaction.

```json
{"on": "calibration", "is": "good", "mood": "cheerful", "strength": 40,
 "friendship": 2, "reason": "[PLACEHOLDER] A favourable reading."}
```

- `on` is an event name from the tables below.
- `is` specifies which result to react to, when the event has one. For events with no result, omit `is` or use `""`.
- `npc` appears only for `npc_mood` and names the other character.
- `mood`, `strength` and `reason` are as in a daily mood.
- `friendship` is a whole number from −100 to 100. Positive values add friendship, negative values lose it, and zero changes no friendship. World events must use zero.

A trigger can move the shared mood once each day. Each player can receive that trigger's friendship change once that day. Total positive friendship gained per player per character is capped at 10 each day, and friendship itself is between 0 and 100. Losses do not reopen the daily gain allowance. A repeat of the same action gives no further movement or friendship from that trigger. Keep trigger entries in a stable order when editing a live game, since their list positions identify their daily history.

### Player events

Friendship belongs to the acting player. Managers and robots earn no friendship. Targeted events reach only the character involved. Broadcast events reach each character whose file has a matching trigger.

| `on` | `is` | When | Who |
|---|---|---|---|
| `talk` | omit | Talk to a character | Targeted |
| `choice` | A choice ID from this file, e.g. `ask_day` | Select a conversation choice | Targeted |
| `gift` | `liked`, `neutral`, `disliked` | Give a crop or a cooked dish to a character | Targeted |
| `trade` | omit | Successfully buy, sell or barter in trade | Broadcast |
| `sale` | omit | Sell at least one harvest entry to Lin | Broadcast |
| `repair` | omit | Successful mechanical repair | Broadcast |
| `purchase` | omit | Successful purchase from Kestrel | Broadcast |
| `calibration` | `good`, `poor` | Recorded calibration result | Broadcast |
| `case_wrong` | omit | Pick a wrong cause or fix and get a clue | Tibby |
| `quest_done` | omit | Complete a quest or pass a case retest | Quest giver or Tibby |
| `quest_declined` | omit | Decline a mood quest | Quest giver |
| `quest_ignored` | omit | A seen mood quest offer expires | Quest giver |

Tibby stays in The Maybe and has no daily round. Her mood follows the latest wrong card or successful retest, even if both episodes happen on the same day. The usual daily limits on friendship still apply.

### World events

| `on` | `is` | When |
|---|---|---|
| `storm` | omit | Dawn with a dust storm |
| `flare` | omit | Solar flare begins |
| `season` | `spring`, `summer`, `autumn`, `winter` | Dawn on the first day of the new season |
| `harvest` | omit | Successful crop harvest |
| `rescue` | omit | Successful rescue from the tunnels |
| `npc_mood` | A mood ID from the character named in `npc` | Dawn, after other mood changes |

For example, Lin could react to Bram's `grumpy` mood with this trigger, provided that both characters have the named moods.

```json
{"on": "npc_mood", "npc": "bram", "is": "grumpy", "mood": "frazzled",
 "strength": 20, "friendship": 0, "reason": "[PLACEHOLDER] A discrepancy at the next desk."}
```

## Choices

```json
{"id": "ask_day", "text": "[PLACEHOLDER] How is your day?",
 "replies": {"steady": "[PLACEHOLDER] Within tolerance.", "grumpy": "[PLACEHOLDER] Barely."},
 "moods": [], "min_friendship": 0}
```

- `id` is a unique choice ID within this character's file. `choice` triggers refer to it.
- `text` is the button text the player sees.
- `replies` maps mood IDs to reply text. Always include the normal mood reply so it can serve as the fallback for any mood without its own reply.
- `moods` lists the mood IDs in which this choice is available. An empty list means every mood.
- `min_friendship` is a whole number from 0 to 100. The choice appears at or above that friendship.

The conversation displays up to three choices, including the gift button when there is a gift available. Write choices that fit in this space.

## Gifts and memories

`gifts.liked` and `gifts.disliked` are lists of crop IDs. The lists may be empty, and a crop can appear only once between them. The current IDs from `data/crops.json` are `biscuit_reed`, `dust_turnip`, `bubble_pods`, `suncatch_squash` and `lensberry`. Crops absent from both lists are neutral.

`gifts.replies` must contain short texts for each of `liked`, `neutral` and `disliked`. The gift is one eligible crop from the farm's harvest bin or one cooked dish from the player's own hands, once per player per character per day. Use a gift trigger to set the mood and friendship changes. A dish and a crop use the same triggers.

`gifts.dishes` is optional and covers cooked dishes. `liked` and `disliked` map recipe IDs from `data/recipes.json` to a reply of their own, and `neutral` is the reply to every other dish. Without `dishes`, every dish is neutral and gets the ordinary neutral reply. The shipped characters each like two dishes and dislike one.

```json
"dishes": {
  "liked": {"reed_loaf": "[PLACEHOLDER] I've eaten, Doc. I'll only tidy the crust off for you."},
  "disliked": {"pod_mash": "[PLACEHOLDER] So somebody's already popped them."},
  "neutral": "[PLACEHOLDER] A whole dish? Set it down there."
}
```

The gift list says how a gift went only after this player has given this character that same thing once.

`memory_lines` must contain one line for each of these keys.

| Key | What the character recalls |
|---|---|
| `gift_liked` | A gift they liked |
| `gift_disliked` | A gift they disliked |
| `quest_done` | A completed quest |
| `quest_declined` | A declined quest offer |
| `quest_ignored` | A seen offer that expired |

Each player has their own history with each character. The game stores up to six memories, and displays the newest if it is at most three days old. Keep the line general enough that it works for any gift or quest of that kind.

## Mood quests

The `quests` list contains the character's non-repeatable mood quests (the shipped characters have 4 to 6). Every one is gated on a mood other than the normal mood, so nobody offers a quest on an ordinary day. Leave the list empty for Tibby, whose episodes start at the case board. The game offers the first quest in the list whose gates hold, so keep the quest the tests use (`<id>_mood_request`) first. Use only counters a new farm can reach (see `MOOD_QUEST_COUNTERS` in `tests/test_npc_moods.gd`). Use the existing quest format in `data/quests.json` and the [quest design](quests_levels_story.md#5-the-quest-system). The quest needs a stable `id`, a `title`, the character's fixed ID as `giver`, `scope` set to `"player"`, `accept` set to `true`, `steps` with checks the game already supports, and modest `rewards`. Use `kind` from the existing quest format. An offer is shown in conversation while its gates hold. Once the player accepts it, it stays accepted regardless of later changes to mood or friendship. A `repair_rover` counter step may add `"rover": "own"` to count only repairs of the quest taker's own rover.

The new gates go inside the quest's `gates` object. `mood` names the character in `npc` and lists permitted mood IDs in `in`. `friendship` names the character in `npc` and the minimum friendship in `at_least` (a whole number from 0 to 100). Both use the same character and mood IDs as the rest of this guide. For example, the following gates require Bram to be cheerful and have at least 20 friendship with the player.

```json
"gates": {
  "mood": {"npc": "bram", "in": ["cheerful"]},
  "friendship": {"npc": "bram", "at_least": 20}
}
```

Declining an offer hides it for the rest of the day. If an offer the player saw no longer holds at dawn, the game records a `quest_ignored` memory. Offers that still hold remain available. A declined offer can create `quest_declined` and a completed quest can create `quest_done`.

## Checking your work

From the repository folder, run these commands in a terminal. On Windows, use the path to your Godot console executable in place of `godot` if it is not on your PATH.

```sh
python -m json.tool data/character_bram.json
python tools/check_sp811.py
godot --headless --path . --script res://tests/run_tests.gd -- --only=npc
```

Replace the filename in the first command with your character's file. It prints the JSON if the punctuation is valid, or tells you where to fix it. The second command checks player-facing text against [SP 811](../sp811.md). The Godot test checks all the character files for missing fields, unknown keys, invalid mood references, event names, crop IDs and out-of-range numbers. Look for `PASS` and a final count with zero failures. The runner deliberately prints one script error as part of its guard probe. A failure names the character or field to correct. Ask a developer to run the checks if you do not have Godot installed.

The initial character files use provisional lines, mood IDs, triggers, gift preferences and numeric tuning. Conversation UI will use the mood quest offers and actions.
