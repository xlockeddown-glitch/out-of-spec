# The Larder: the level-60 story beat on Phobos (design proposal)

Status: **design, 2026-11-30. Nothing here is decided until Ryan answers §9.** This PR changes no code and no data. Every number, name and rule below is a [PLACEHOLDER] or an [ASSUMPTION] until Ryan sets it.

Slice 43. The Larder is the one story beat that needs a zone (`docs/design/quests_levels_story.md` §3.4, row 60). The unlock table calls it "NEW" and gives it no design. This doc fills that row.

Markers, as in `biomes.md` and `zones.md`:

- **[ASSUMPTION]**: a design guess for Ryan to confirm or replace.
- **[PLACEHOLDER]**: a number or name with no source.
- **NEW**: something the game does not have today.
- **[RISK]**: technical or design risk.

Rules this doc keeps:

- **Nothing is a wall.** Zone and lab gates warn; they do not lock (`docs/design/zones.md` §10, `docs/decisions.md` "Zone gate rows marked built"). The Larder follows that.
- **No story beat above 60** (`quests_levels_story.md` §3.4). The Larder is the last one. Levels 61 to 72 stay free play.
- **The farm stays first.** The Larder is a visit, not a move. The base keeps running while the party is away.
- **Reuse before inventing.** The shuttle, the Phobos deck, the quest engine and the intrinsic standard exist. The first slice leans on them.
- **Host decides.** Co-op commands run on the host (`scripts/autoload/FarmCommands.gd`).

## 1. What the Larder is

In the fiction, the Larder is the robot greenhouse on Phobos that BNH built for settlers and never finished. It is run by station robots that still tend an empty bed rack. It needs two things shipped up from Mars: a Silk-Spinner colony, and substrate. Without the colony the robots have nothing to certify against. [ASSUMPTION: the robots are not alive in any sense; they follow a stale schedule.]

Why Phobos:

- The deck is already the story zone for Odalys ("The Station's Last Log", `zones.md` §10.2). The Larder is the working half of that station.
- Low gravity is on the books for Phobos (`scripts/world/moon_gravity.gd`, `MoonGravity`). Orbital Silk-Spinner silk is zero-expansion reticle silk (`data/tarantula_species.json`, `orbital_silk_spinner`), so Phobos is the one place the colony makes sense.
- The relay dish and Gossamer link are built (slice 29, `data/quests.json` `gossamer_link`). The link already runs between the farm and orbit. The Larder is where the link pays off.

What the Larder is for. The story drafts leave this open (`docs/story/drafts/fable.md`, question 3): feeding settlers, or a premium export brand. The main-line story says the Larder's first harvest comes down and the first OIRM-passed Mars export goes up, certified silk with the crops beside it (`docs/story/story.md`, Act IV; Project Sunsetting is cancelled). So the beat is both. Which one the player feels is Question 1.

The intrinsic silk standard already exists. Slice 34 built the `intrinsic_silk` quest and the `intrinsic_standard` flag, and the traceability chain already ends at "Intrinsic silk standard (your conservatory)". So the Larder cannot be what first grants it without a rewrite. §5 and Question 2 deal with that.

## 2. How the player gets there

Gates, all soft:

| Gate | Where | Level | Source |
|---|---|---|---|
| Lab gate `larder` | `data/skills.json`, row `larder` (`built: false`, `beat: true`) | lab 60 | `GameState.lab_gate_open` |
| Phobos deep station | `data/skills.json`, row `phobos_deep` (`built: false`) | lab 40 | `enter_phobos_deep` |
| Shuttle licence | `GameState.shuttle_licensed` | zone-level 20 | `zones.md` §8.2 |

Today the deck opens with the licence at 20. The deep station at 40 is not enforced. The `larder` gate is not enforced either. Slice 43's first code slice flips `built: true` on `larder` only if Ryan wants the warning (Question 7).

Getting there:

- By shuttle. Phobos has a window of 1 h every 11 h, a 6 h day trip, a 02:00 recall, a party of at most 4, and a fare of 40 CR (`data/economy.json`, shuttle block; `scripts/world/shuttle.gd`).
- Only Deimos has an expedition camp today. Phobos does not. A 6 h trip is short for a multi-step beat. This is the main design pressure in this doc (Question 3).
- [RISK] The Larder sits above the Phobos band (21 to 40, `zones.md` §10.2). A level-60 player walks a zone that was tuned for level 21. The Larder wing should be a new area at the end of the deep station, tuned for 60, not a re-use of deck 1.

Where in the deep station. [ASSUMPTION] The Larder is a sealed wing past depth 1 ("Station deck 1", `scripts/world/phobos_depth.gd`). It opens when the player brings the colony. Before that the door reads as a locked bulkhead.

## 3. The beat, step by step

This is a proposal. It assumes a quest in `data/quests.json`, scope `farm`, giver Odalys, run through `QuestEngine.CHECKS` with `any_order` steps where order does not matter. Steps use checks that already exist wherever possible.

1. **Odalys calls at lab 60.** A phone line in `data/dialogue_dispatches.json`: the Larder robots pinged the relay, and they are asking for a colony. [PLACEHOLDER: wording.]
2. **Raise a colony.** Have an Orbital Silk-Spinner colony in your conservatory at a size [PLACEHOLDER: 6 animals] with all of them inside tolerance. The species has null climate numbers and a 0.8 C tolerance today, so the check needs real numbers first [PLACEHOLDER: set point and range for the species; see §8].
3. **Crate it.** Lin seals the crates (the story names Lin for the export). A new crate item [PLACEHOLDER: `larder_colony_crate`] is made at the bench. [NEW]
4. **Fly it up.** Book the shuttle in the Phobos window with the crate. Kestrel is the courier voice on the way (story: Kestrel takes slings off-world).
5. **Open the wing.** On arrival the party walks the deep station to the sealed bulkhead and releases the crate at the Larder dock. The door opens.
6. **Calibrate the Larder.** The robots' beds need three instruments checked against your own references (a gauge, a thermometer, a scale). This is the metrology beat: you certify the greenhouse. The checks reuse the zone-calibration quests ("Window Dressing" style) [ASSUMPTION].
7. **Release the colony.** A final interact seeds the bed. The robots start the schedule.
8. **Flight home.** The recall at 02:00 still applies. If the beat is not done, the party is dropped home and the state stays (§6).
9. **The first harvest.** After [PLACEHOLDER: 3 game days] the Larder sends a crate down. Collect it at the farm landing pad. That is the pay (§4).
10. **The first export.** Lin and Kestrel ship certified silk with the crops on the same rocket. Project Sunsetting is cancelled in a phone line from Odalys. End of the story line.

Steps 2 to 7 are one trip or several, depending on Question 3. Steps 9 and 10 happen at the farm and need no zone.

## 4. What it unlocks and pays

Candidates. Question 2 picks.

- **A one-off credit and lab XP reward.** Quests already pay credits and `lab_xp` (`data/quests.json`). Cheapest. [PLACEHOLDER: amounts.]
- **The first export.** A new sell route for certified silk, sold in a lump with crops. Pays more than a normal sale. [ASSUMPTION] It is one event, not a standing market.
- **A standing Larder harvest.** A weekly crate down, small but steady. A late-game trickle. Needs a tick and a state field (§6).
- **The intrinsic standard.** Already granted at 56 by `intrinsic_silk`. The Larder should not grant it again. A softer link: the first export is the first sale that carries "Intrinsic silk standard (your conservatory)" on its chain. [ASSUMPTION]

Fit with the lab XP curve. The curve is geometric (B=50, G=1.10 in `data/skills.json`). Total XP to reach level 60 is 137 901. Lab XP is multiplied by lab size: small x1, medium x3, large x8. At level 60 one level costs about 13 840 XP on the base curve. So a reward in lab XP should be thought of as a fraction of a level, not a jump. [ASSUMPTION] One level at 60 (about 13 840 base XP) is a fair size for the beat's lab XP. Question 5 sets it.

Fit with the late zones. The late zones overlap at 60: valles 50 to 62, olympus 55 to 70, polar caps 60 to 72 (`data/zones.json`; polar caps is "sketched only", empty `hub_scene`). A player at 60 has all three open at once. So the Larder must not compete with them for the same minutes. Two rules, both [ASSUMPTION]:

- The beat pays lab XP and credits, not zone XP. Zone XP stays with the zones.
- The standing harvest, if any, is small enough that skipping it never feels like a loss.

## 5. Where it sits in the existing docs

- `quests_levels_story.md` §3.4 row 60 lists the Larder with no owner and marks it NEW. This doc proposes the content.
- §3.2.1 (shortfall and provisional way through) says a player who is short of a gate gets a provisional way through. The Larder follows it: a player under 60 can still go, with a warning.
- `zones.md` §11 (late game) says the levels above 60 are free play. This doc keeps that.
- `docs/decisions.md` "Story path" says the story ends on the export. The Larder is the setup for that.

## 6. Co-op

2 to 4 players are one contractor: one wallet, one rating, one host farm (`docs/story/story.md`, co-op notes).

- **Who must be there.** The quest scope is `farm`, so no single player is required. The shuttle party is at most 4, and fits. For the on-site steps (5 to 7) [ASSUMPTION] at least one player must be in the Larder wing. Anyone present can do an interact; the result counts for the farm.
- **What guests see.** Guests see the same crate, bulkhead and robots, synced through `FarmSync.SHOWN_BY`, and the same quest log. A guest who stayed home sees the quest step change when the party acts.
- **Host authority.** Every action is a host-run command in `FarmCommands.ACTIONS` (for example `larder_crate`, `larder_release`), with `player_id` supplied by the connection, extra arguments refused. The host owns `larder_state`.
- **A split party.** Some at home, some on Phobos. Crew seats drop passengers on foot when a rover leaves for a zone (existing behaviour). The shuttle party uses `_fly_party` and `place_of`. The Larder adds no new rule: whoever is on Phobos at the 02:00 recall goes home.
- [RISK] A crate carried by a guest who disconnects. Proposed rule: the crate belongs to the farm (host state), not the player's pack, once sealed.

## 7. Saves

New state, proposal level. All of it is farm-scoped.

- `larder_state` (Dictionary) in `GameState`, listed in `SAVED_LATER` so old saves load with defaults. Keys [PLACEHOLDER]: `stage` (0 none, 1 colony raised, 2 crate sealed, 3 wing open, 4 calibrated, 5 released, 6 harvested, 7 exported), `released_day`, `harvests_taken`.
- `larder_dict_problem` validator, in the style of the other `farm_dict_problem` checks, so a bad file is refused cleanly.
- If the standing harvest is picked: `larder_last_harvest_day`.
- The sealed crate is an item with a count, not a new save system.
- `SaveGame.VERSION` stays 1. New fields load with defaults.
- `CoopSession.PROTOCOL` goes from 60 to 61 [PLACEHOLDER], because guests need the new synced state and the new commands. `FarmSync.SHOWN_BY` gets `larder_state`.
- No new autoload. [ASSUMPTION]

## 8. Build plan

Small slices. Each leaves the game playable.

1. **Slice 44, the quest shell (no new zone).** `larder` quest in `data/quests.json` with steps that reuse existing checks (colony size, shuttle trip). `larder_state`, the validator, and the crate item. Flip `built: true` on the `larder` gate. Phone lines. A test that an old save loads. This slice needs real numbers for the Silk-Spinner colony check, so it also fills the species climate numbers in `data/tarantula_species.json` [PLACEHOLDER].
2. **Slice 45, the wing.** The Larder wing scene past deck 1, the sealed bulkhead, the dock, the three calibrations, the release interact. Co-op commands and the `PROTOCOL` bump.
3. **Slice 46, the harvest and the export.** The harvest crate at the pad, the first-export sale, the Project Sunsetting call. If Question 3 picks a Phobos camp, that camp is its own slice before 45.

Each slice follows the `oos-slice` pipeline. [ASSUMPTION] No new art is needed in slice 44.

## 9. Questions for Ryan

1. **What is the Larder for?**
   - a. Both, in order: settlers first, then the export (recommended: it is what Act IV already says, and it needs no extra scene).
   - b. Settlers only. A quiet ending with no export.
   - c. Export only. The Larder is a factory.

2. **What does it pay?**
   - a. A one-off credit and lab XP reward, plus the first export as a one-time lump sale (recommended: it is the cheapest set that still pays off the story, and the intrinsic standard is already built).
   - b. The same, plus a standing weekly harvest.
   - c. Re-grant the intrinsic standard here (needs a rewrite of slice 34's quest; not advised).

3. **How does the beat fit the 6 h Phobos trip?**
   - a. A multi-visit quest. Steps 1 to 4 at the farm, 5 to 7 on one trip, 9 to 10 at the farm (recommended: no new infrastructure, the state sits in `larder_state`).
   - b. Add a Phobos expedition camp like Deimos has, so one trip can take the day.
   - c. Lengthen the Phobos trip for Larder visits only.

4. **Where does the Larder sit on the map?**
   - a. A new sealed wing past deck 1, tuned for level 60 (recommended: Phobos deck 1 is tuned for level 21).
   - b. Inside the existing deck, re-scaled.
   - c. A separate new zone scene.

5. **How big is the lab XP reward?**
   - a. About one level at 60, about 13 840 base XP (recommended: noticeable, not a skip).
   - b. Half a level.
   - c. A flat bonus [PLACEHOLDER: 5 000] with no scaling to lab size.

6. **Does the Larder need the whole party?**
   - a. No. One player on site is enough; anyone can interact (recommended: it keeps the quest from stalling when someone is away).
   - b. Everyone on the shuttle must be in the wing for the release.
   - c. The host must be present.

7. **Is the level 60 gate enforced?**
   - a. A soft warning only, as in the other zone gates (recommended: "nothing is a wall").
   - b. Hard. The wing stays shut under 60.
   - c. No gate at all.

8. **What if the colony dies after the crate is sealed?**
   - a. The crate keeps its own count; the farm colony is separate (recommended: the player cannot lose the beat to a bad week).
   - b. The crate shares the farm colony; losing animals costs the beat.
   - c. A failed release sends the crate home and the player re-seals it.

9. **What does the Silk-Spinner colony check use?**
   - a. A size and a tolerance band for the species, numbers set in slice 44 (recommended: the species has null climate numbers today).
   - b. A count only, no climate rule.
   - c. A full calibration chain: the colony's silk must pass OIRM first.

10. **Who voices the end?**
    - a. Odalys on the phone for the call, Lin and Kestrel as the export crew (recommended: it matches the story drafts).
    - b. Vance, as the OIRM sign-off, in place of Odalys.
    - c. No new voice; plain log text.

## 10. Contradictions and gaps found in existing docs

- `data/skills.json` has the `larder` gate at lab 60 and `phobos_deep` at lab 40, but `zones.md` §10.2 keeps Phobos at 21 to 40 and opens the deck with the shuttle licence at 20. The deep station and the Larder have no stated zone band.
- `quests_levels_story.md` §3.4 says "no story beat above 60", and the Larder is at exactly 60, so the beat's pay lands on the first free-play level.
- `docs/story/story.md` has the Larder harvest come down as the first export, but the intrinsic standard already exists (slice 34). The two are not tied in any doc.
- `data/tarantula_species.json` gives the Orbital Silk-Spinner null climate numbers, so no check on "colony in tolerance" is possible yet.
- Only Deimos has an expedition camp (`data/economy.json`), but a 6 h Phobos day trip is tight for a multi-step beat.
