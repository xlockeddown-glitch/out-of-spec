# Starter quests: four concepts compared

*For Ryan, 2026-12-05. Four models wrote a starter quest series that arrives as phone texts from a Mars space agency. This page compares them, lists the open choices, and proposes one combined path. Nothing here is built. Names, numbers and texts are drafts.*

Checked against `docs/canon.md`, `docs/design/quests_levels_story.md`, `data/quests.json` and `data/skills.json`.

## TL;DR

- All four make the agency a friendly third party beside BNH and OIRM. It reads your numbers and cannot fine you. They differ on name, voice and how much new tech they need.
- **Fable** is the best base. It is the only one with correct XP math and a clean fit with the existing quests. **Opus** has the best voice and the best teaching line (the as-found reaches back to past data).
- **Neon** has the best structure for hazards and the best lore joke. **Hydrogen** adds the least. Its XP math is wrong and some steps only ask the player to acknowledge a text.
- Every concept pays lab XP badly. The existing quests already pay a lot: a clean first audit gives 250 (audit) + 250 (`every_sticker_counts`) + 100 (`warmly_dispatch`). Without tuning, a clean path reaches about L12 in the first hour.
- The recommended path below is 10 quests plus one epilogue. It needs one tuning edit and a few counters. Phone threads can wait.

## Side-by-side

| | **Gemini 4 Neon** | **Claude Fable 5.2** | **Claude Opus 5.5** | **Gemini 4 Hydrogen** |
|---|---|---|---|---|
| Read the repo? | Yes | Yes | No | No |
| Agency name(s) | MASA; ARSA; MSO | MSA; ARES; TSO | MARSA; TSO; PGTD | MASA; ARES; MARSCOM |
| Relation to BNH / OIRM | Built the station; BNH took the lease under a 2036 charter. OIRM keeps the truth. | BNH's client for your readings; BNH is its habitat contractor. OIRM is independent. Cannot fine you. | BNH's customer. Your station is its reference station PSS-01. OIRM sits above both. Cannot fine, certify or audit. | Built the station, outsourced it to BNH. In the middle, rolls its eyes at BNH. |
| Voice | Warm, nerdy, apologetic civil servants. "Desk 4B". | Dry. Every number has a unit and an uncertainty. No exclamation marks. | Mission control. One persona, CAPCOM. GO/HOLD calls and numbered Flight Rules. | Earnest, apologetic bureaucracy. "Desk 4". Texts run long. |
| Quests | 10 | 10 (quest 9 is a side door) | 11 | 10 |
| Lab level at end | L10 (681 XP). L11 on a clean audit. | L7 before the audit, L10 clean or L8 forgiven. | L9, 4 XP short of L10, "by design" | L8 forgiven, L10+ clean (math unreliable) |
| How calibration is taught | Quest 2 (hygrometer) and 3 (probe), then 4 (zero vs bench) | Quest 2 (cup, then hygrometer), 4 (chain, TUR), 8 (intervals) | Quests 3 and 4 (cup, then as-found), 5 (zero vs bench), 9 (TUR) | Quests 2 (probe), 3 (cup), 4 (zero vs bench), 7 (TUR) |
| Finale | Sign off Form 104-B: buy Tier 1, one traceable calibration. Keepsake: expired steel rule. | Audit morning. Operator Card lists 5 standing notices. Thread becomes a forecast. | "Nominal": a "What's next" page, a patch keepsake, "you are 4 XP from L10". | A memo about flare nights, credibility and OIRM. Keepsake: expired lanyard. |
| [NEW] items | 4 items, 9 parts: sender, hint line, 5 counters, sender label plus thread tab | 8 items. Mostly data, counters, templates, one step group. | 10 items. 4 checks, text variants, 3 hints, a static page, quest-chain gate. | 4 items. One is big: phone-triggered quest delivery. |
| Best idea | MASA as the sympathetic third corner who slips you the real manual | The receipt: MSA was using your reading, and the text is built from the real bench log | MARSA reads your as-found. The past data is now "vibes" or "stands". | MASA as translator, with the pre-expired hygrometer as the aha |

## Per-model summaries

### Gemini 4 Neon
Sender MASA, Desk 4B. Quests: Welcome to Pavonis Shelf (L1), The Sticker That Expired at 03:00 (L2), Trust the Turnip (L3), Pulling to Starboard (L3), Eight Legs, Lower Latency (L4), Before the Drone Lands (L6), Shop Talk & Buried Steel (L7), Neighbors, Livestock & Future Hands (L7), Into the Dark (L8), Sign-Off on Form 104-B (L10).

**Strengths.** It reads the repo and says so. It replaces Lin's starters with a single thread. It tells the Sentinel rule before the first bolt. It has a good ending logic: a grace audit and a clean audit get different texts. The 2036 charter joke is the best lore in the set.

**Weaknesses.** It replaces Lin's three starters, so their 100 lab XP vanishes and the farm board loses its first notices. It invents lore (a 99-year charter, "MASA built the outpost", a 03:00 expiry). Its own tuning note admits a clean audit lands at L11. Its Tier 1 figure (113 lab XP) is right; the code scales it by 1.5. Texts of 40 to 50 words are too long for a phone. Its "smallest" new item is the thread tab, which is not small.

### Claude Fable 5.2
Sender MSA Surface Desk. Quests: Signal Check (L1), Headcount (L3), Pulls to the Left (L4), Ground Truth (L5), Your Lag Is Our Lag (L6), Survey Marks (L6), Lights Off, Walk Slow (L6), Sticker Survey (L7), Other Duties as Assigned (side), Audit Morning (L8 or L10).

**Strengths.** The only correct XP math. It keeps Lin's, Odalys's, Vance's and Bram's quests and wraps them. It found the over-pay problem and suggests the fix. It puts hazards one quest ahead, and a missed Sentinel step costs nothing. The receipt idea turns calibration into something someone relied on.

**Weaknesses.** Quest 5's "210 ms" is wrong. By canon a Curlyhair spool gives about 170 ms. Quest 3 wraps `to_the_click`, which is only offered after 1500 m of driving, not on day 2. "Anything past half its interval is fair to calibrate" is an invented rule. The counters were not checked against the code. Its list of new triggers is thin (the "20 s after first move" trigger is not listed).

### Claude Opus 5.5
Sender MARSA, voice CAPCOM. Quests: Acquisition of Signal (L1), Read Back (L2), The Empty Cup (L2), As Found (L3), Pull to the Left (L4), Ground Truth, Literally (L4), Launch Readiness Review (L8 or L5), Link Budget (L8 or L6), Better Than the Thing (L9), Loss of Signal (L9), Nominal (finale).

**Strengths.** The best voice, with a persona and a neat rule: a hold is not a scrub. The as-found texts branch on the real result. The teaching is the most honest: zeroing is an adjustment, a block is only steel until it is traced, a certificate is only as good as its chain. The silent phone in the tunnel is a good joke.

**Weaknesses.** The XP tally leaves out every wrapped quest, so "4 XP short of L10, by design" is false. The real clean path passes L12. It is the longest list of new items (10). "You're cleared" for the Lava Tubes is wrong: the tunnels are open to all, and L5 is only a warning. Its `[sent 50 ms ago]` ignores the real lag after one spool. It saw no repo, so some `[NEW]` items may already exist (a quest-done gate does).

### Gemini 4 Hydrogen
Sender MASA, Desk 4. Quests: Public-Lease Orientation (L2), As-Found, Not As-Wished (L3), The Sticky Catch (L4), Pulling to Starboard (L5), Silk in the Uplink (L5), Audit Eve (L6 or L9), Torque, Tires & Tier 1 (L6 or L10), Below the Shelf (L7 or L10), Hens, Goats & Quiet Steps (L7 or L10), The Gray Frequency (L8 or L10+).

**Strengths.** It wraps the existing quests by name, keeps the structure simple and says the hygrometer is the aha. The expired lanyard keepsake is a fine joke.

**Weaknesses.** The XP math does not hold. Quest 3 is labelled L4 at 165 XP (L4 needs 166). Quest 4 then starts from 166. It leaves out all wrapped lab XP, so the clean path is far past L10. Several steps are "acknowledge a bulletin", which checks nothing. It names the audit time as 06:00 (not in the game). It treats `missing_blocks` as open at that point (it needs Earthworks 5 or two blocks found). Its "smallest" new item list hides a big one: phone-triggered quest delivery.

## Strongest individual ideas

1. **The receipt.** After the hygrometer bench run, the text is built from the real log: "As-found: 6 % high. We have corrected 4 days of bulletins." (Fable)
2. **The as-found reaches back.** "Your as-found was out. So our last 9 days of Pavonis humidity are now 'vibes'." And "Your as-found was in. Our 9 days stand." (Opus)
3. **The cup trusts the hygrometer.** "The cup trusts the hygrometer. The hygrometer's sticker expired before you landed." Name the lead, not the verdict. (Fable, Opus)
4. **Expired means unknown, not wrong.** The first calibration teaches that an expired sticker only means nobody knows. (Fable)
5. **A zero is not a calibration.** Field zero stops the pull. Only the bench earns a sticker. (all four; Opus ends the quest with the bench run)
6. **"Red is a message, not weather."** One line the first time the steering goes red, so red stops being noise. (Opus)
7. **"A hold is not a scrub."** The "nothing is a wall" rule in agency language, with HOLD instead of NO-GO. (Opus)
8. **Hazards one quest ahead.** Every danger gets one text before it can first happen. A bolt costs nothing and the step stays open: "It does that. Try tomorrow. Nothing is lost." (Fable, Opus)
9. **A message that arrives faster.** The text after the spool reads as quicker, with the live lag shown. (Fable, Opus: "[sent 450 ms ago] This message feels older than it is.")
10. **"We are not on the chain."** The traceability view shows the agency nowhere. "Correct. We are not on the chain. We just believe it." (Fable)
11. **A found block is just steel.** "A standard is a number plus a chain, not an object." (Opus)
12. **Block stamp.** "PROPERTY OF MSA. IF FOUND, KEEP. WE CANNOT AFFORD POSTAGE." (Fable)
13. **The charter.** A 2036 law forces a tiny agency to send you an onboarding packet. "There are two of us, and one was holding a mug." (Neon)
14. **Mug ring shared.** On a grace audit: "Wait, is that Odalys's mug ring on your bench? Do not mention it to BNH." (Neon); "We did not see who. We have a guess." (Fable)
15. **Phone goes silent underground.** On exit: "AOS. Welcome back. We were extremely calm the entire time." (Opus)
16. **The sign-off slip.** "Warmly, no, sorry, that is BNH's thing. Sincerely, Desk 4B." (Neon)
17. **"Your chain is now one link shorter and two links more honest."** On the first Tier 1 buy. (Opus)
18. **The Operator Card.** The finale keepsake holds five standing notices, and the thread turns into a morning forecast. (Fable)

## Open design questions for Ryan

1. **Agency name, and new or folded into OIRM?** Options: (a) a new agency, as all four propose (MSA, MASA, MARSA, TSO); (b) fold the voice into OIRM, so no new sender, but OIRM's account opens only at L12 and OIRM is the "truth" body, so early friendly texts would break its lofty role; (c) a new agency that claims no authority (Fable, Opus). I lean (c). The name is your call. MSA and MASA read as "Mars NASA" at a glance. TSO is the most modest.
2. **Which relation to BNH?** Options: it built the station and BNH leased it (Neon, Hydrogen), or it is BNH's customer who reads your numbers (Fable, Opus). The customer version has more game use because it gives a reason to care that the numbers are true.
3. **Voice.** Options: dry units and uncertainty (Fable), a mission-control persona with Flight Rules (Opus), or soft apologetic desk staff (Neon, Hydrogen). They mix: Fable's rules with Opus's "hold is not a scrub".
4. **Replace or wrap Lin's farm-board starters?** Options: wrap them unchanged (Fable, Opus, Hydrogen; keeps 100 lab XP and the board), or replace them with agency quests (Neon; one thread but the board is bare and the XP goes). I recommend wrap. Note `first_water` and `read_the_probe` are only offered up to day 2.
5. **Phone threads or contacts [NEW]: worth building?** Options: none (agency texts share the 8-line log), a sender label only (small, all four want it), or full threads with unread state (Neon's tab, big). I recommend the label now and threads later, only if the log fills up.
6. **Target end level: 7 or 10?** Options: L7 (grace path, ends before the Tier 1 quest), L10 (clean audit), or Opus's "4 XP short of L10" nudge. L10 opens the job board and L8 the certificate wall, so L10 ends on a real hand-off. The cost is a tuning edit (question 8).
7. **How hard to lean on the expired hygrometer and catch cup.** Options: (a) make it quest 3 and the whole series' proof, as Fable and Opus do; (b) mention it in a side text (Hydrogen's Q3 sits late); (c) fix the cup so it names the cause in the HUD, without a quest. Playtest called it "the game's best lesson", so I lean (a) plus a one-line hint on a failed cup.
8. **Tune `every_sticker_counts`?** It pays 250 lab XP and the clean audit pays another 250. Options: leave it (a clean path reaches about 950 XP, past L12 at about 927), set it to 0 (Fable), or trim it to 100 (Neon). The path below assumes 0.
9. **Do quests depend on the audit?** Options: gate the epilogue on the clean audit (Opus, forgiven players wait for the day 10 audit), or let it open for everyone. Tier 1 needs a clean audit anyway, so it cannot open for the grace path until the next audit.
10. **Do key names ever appear?** The brief bans them in sent text. On-screen step prompts may show keys (the tilling hint does). Confirm that rule.
11. **Texts per hazard: one or repeat?** Options: once, one quest ahead (all four), or a weekly forecast line after the finale (Fable). I recommend both.

## Recommended combined path

Base: Fable's structure and XP discipline. Voice: Fable's dry units plus Opus's "hold is not a scrub". Name in drafts: **MSA, Surface Desk** (placeholder). Quests overlap across days, and none has a timer. Quest 8 is a side door.

**XP rule used below.** 50 × 1.10^(n−1) per level, so L2 50, L3 105, L4 166, L5 232, L6 305, L7 386, L8 474, L9 572, L10 679. Each calibration at Tier 0 gives 25 lab XP. The existing quest rewards are counted. `every_sticker_counts` is tuned to 0 (question 8).

### 1. Signal Check (player)
- **Trigger:** day 1, shortly after the first move. (Fable)
- **Text:** "Good morning. This is the Mars Surface Administration. Please confirm your link: the controls guide, the quest log, the farm board. MSA Surface Desk"
- **Steps:** open the controls guide; open the quest log; visit the farm board [NEW counters].
- **Teaches:** where help lives, before it is needed.
- **Reward:** 20 CR. Lab XP 0. **Total 0, L1.**
- **Surprise:** "Link confirmed. Lag 450 ms. That is poor. It is also your job. Later." (Fable)

### 2. Read Back (player)
- **Trigger:** quest 1 done, day 1 or 2. Wraps Lin's `first_water` and `read_the_probe`, unchanged.
- **Text:** "Your soil probe sent us a number. Numbers come from instruments. Lin has two notices about this. MSA Surface Desk"
- **Steps:** till and plant a seed (the existing tilling hint stays); read the soil probe.
- **Teaches:** a reading is a number plus the instrument behind it. A false probe costs 15 % to 40 % at Lin's crate, and nothing warns you.
- **Reward:** 30 CR; Lin pays 25 + 25 lab XP. **Total 50, L2.**
- **Surprise:** "Soil moisture rising. We have it on a chart. We love the chart." (Opus)
- **From:** Opus, wrapping Fable-style.

### 3. Headcount (farm)
- **Trigger:** quest 2 done, or the cup fails. Wraps `first_calibration`.
- **Text:** "Census day. We believe you have 1 tarantula. Please confirm with the catch cup in the dome. MSA Surface Desk"
- **Steps:** try the cup (it fails) [NEW counter]; calibrate the Terrarium Hygrometer against the MD-2P (Hold the Reading is optional); use the cup again.
- **Teaches:** as-found, as-left, green/amber/red. An expired sticker means "unknown", not "wrong". Then the receipt (from the bench log) teaches that an out-of-tolerance as-found means the data since the last good calibration needs review.
- **Reward:** 40 CR, Calibration XP 40, keepsake *Census Form, 1 spider*. Lab: `first_calibration` 50 + calibration 25. **Total 125, L3** (daily asks open).
- **Surprise:** after the failed cup: "The cup trusts the hygrometer. The hygrometer's sticker expired before you landed. Nobody knows what it reads. Start at the bench." After calibration, the receipt branches on the real verdict [NEW template].
- **From:** Fable (frame, receipt), Opus (as-found text).

### 4. Pulls to the Left (player)
- **Trigger:** the steering encoder first goes amber, or day 2 [NEW trigger].
- **Text:** "Your steering encoder drifts as you drive. After about 130 m it will lie to you. Zero it from your phone. Then bring it to the bench. MSA Surface Desk"
- **Steps:** use ZERO STEERING [NEW counter]; calibrate the encoder against the PX-1.
- **Teaches:** drift from use against drift from time. A field zero is an adjustment, not a calibration, so it earns no sticker.
- **Reward:** 40 CR, Field Ops XP 20, Calibration XP 25. Lab: calibration 25. **Total 150, L3.**
- **Surprise:** the first red line: "Steering just went red. Red is a message, not weather." (Opus)
- **From:** Fable (trigger, wording), Opus (calibration after zero, red line).

### 5. Your Lag Is Our Lag (farm)
- **Trigger:** first spool ready, or day 3. Wraps `a_clean_line`.
- **Text:** "The relay runs on spider silk. We did not design this. Collect a spool and seat it. If she is molting, leave her alone. MSA Surface Desk"
- **Steps:** check the Curlyhair; collect a spool; seat it (Thread the Spool is optional); read the lag.
- **Teaches:** the spider, silk, uplink loop, and that a molt means waiting. Husbandry 3 puts the molt on the phone (the reward aims at it).
- **Reward:** 40 CR, Husbandry XP 50. Lab: `a_clean_line` 100. **Total 250, L5.**
- **Surprise:** the next text arrives visibly faster, with the live lag in it, about 170 ms for a Curlyhair spool.
- **From:** Fable. Opus's postmark gag.

### 6. Survey Marks (player)
- **Trigger:** quest 5 done.
- **Text:** "Old survey teams buried reference blocks near your farm. Survey the fissure before you swing. The controls guide lists the tools. MSA Surface Desk"
- **Steps:** each step shows its on-screen prompt: ore survey, mine one fissure, dig up one block, check an instrument against it.
- **Teaches:** the hidden tools. A block is a quick check between calibrations. It says whether to trust, not how to correct. "A standard is a number plus a chain, not an object."
- **Reward:** 40 CR, Earthworks XP 40, Field Ops XP 40. Lab 0. **Total 250, L5.**
- **Surprise:** the block is stamped "PROPERTY OF MSA. IF FOUND, KEEP. WE CANNOT AFFORD POSTAGE." The step counts toward Orin's `missing_blocks`.
- **From:** Fable, Opus.

### 7. Lights Off, Walk Slow (player)
- **Trigger:** the first evening after quest 6.
- **Text:** "Two notices for the tunnel mouth. The Sentinel bolts from lights and from hurry. Recall is at 00:00. A rescue at 02:00 has a fee. MSA Surface Desk"
- **Steps:** approach the Sentinel without it bolting [NEW check]; be home before 00:00.
- **Teaches:** the Sentinel's rules and the tunnel clock, before either bites.
- **Reward:** 30 CR, Field Ops XP 50, keepsake *Sentinel Sighting Form*. Lab 0. **Total 250, L5.**
- **Surprise:** if it bolts: "It does that. Try tomorrow. Nothing is lost." The step stays open. In the tunnel the phone goes quiet. On exit: "Welcome back. We were extremely calm the entire time." (cosmetic [NEW])
- **From:** Fable, Opus.

### 8. Other Duties as Assigned (player, side door)
- **Trigger:** from quest 5 on, any time (daily asks need L3).
- **Text:** "Your contract lists 'other duties'. We found three. Do any two: weigh an animal, give a robot a card, finish a daily ask. MSA Surface Desk"
- **Steps:** any two of the three [NEW "any 2 of 3" group].
- **Teaches:** animals, robots and daily asks exist, with no pressure to buy anything.
- **Reward:** 40 CR, 30 XP in each skill used. Lab 0. **Total 250, L5.**
- **Surprise:** "1.9 kg. Thank you. That hen is now the best-measured hen on Mars."
- **From:** Fable.

### 9. Sticker Survey (farm)
- **Trigger:** the day before the first audit.
- **Text:** "Audit tomorrow. Each overdue instrument costs 50 CR. Walk your stickers today. Calibrate what is due, not everything. MSA Surface Desk"
- **Steps:** calibrate two instruments that are due (the Hanging Field Scale is a good one).
- **Teaches:** intervals. A pass lengthens the interval, an out-of-tolerance as-found shortens it. Calibrating everything daily wastes bench minutes.
- **Reward:** 50 CR, Calibration XP 60. Lab: 2 × 25. **Total 300, L5.** (L6 needs 305.)
- **Surprise:** MSA forwards BNH's prep memo with one line highlighted: "Every Sticker Counts (stickers billed separately)."
- **From:** Fable, Opus (launch readiness).

### 10. Audit Morning (farm, finale)
- **Trigger:** the first audit. Wraps `warmly_dispatch` and `every_sticker_counts` (tuned to 0).
- **Text:** "Inspector Vance and AUD-1T are at your door. Whatever they find was already true yesterday. Good luck is not a metrological term, but good luck. MSA Surface Desk"
- **Steps:** have the audit on file.
- **Teaches:** an audit only reads what you already did. Credibility (Trusted 30, Accredited 60) is the long game.
- **Reward:** 100 CR, 25 lab XP, keepsake *Surface Operator Card* with five standing notices (audits every fifth morning, everything drifts, flare nights from day 10, recall at 00:00, Trusted 30 opens paid jobs). Lab: `warmly_dispatch` 100 + 25.
  - **Forgiven audit: 425, L7.**
  - **Clean audit: 425 + 250 = 675, L9, 4 XP short of L10.** The next calibration tips it over. (Opus)
- **Surprise:** clean: MSA texts before BNH does. Forgiven: "Someone recalibrated your bench overnight and left a mug ring. We did not see who. We have a guess." (Fable, Neon)

### 11. Better Than the Thing (epilogue and hand-off)
- **Trigger:** L5 and a clean audit on file. A forgiven player is told: "Holding for weather. The next audit is your window." (Opus)
- **Text:** "Bram sells Tier 1 standards. A standard should be much better than what it checks. The bench shows that ratio as TUR. MSA Surface Desk"
- **Steps:** buy a Tier 1 standard; recalibrate one instrument with it; compare the TUR and the chain with the Tier 0 run.
- **Teaches:** TUR and a shorter chain. A certificate is only as good as its chain (a nod to Chet's `certified_in_three_fonts`).
- **Reward:** 100 CR, Uncertainty XP 30. Lab: buy 113 + calibration 38 (checked in code: `buy_standard` and `lab_calibration` are scaled by `calibration_tier_xp` = 1.5 for Tier 1, `GameState.gd` `calibration_xp_scale`).
  - **Both paths: about 826, just into L11** (L11 is about 797). The forgiven path reaches the same number after its day 10 clean audit (+250).
  - To end on exactly L10, trim about 30 lab XP from an earlier quest (for example Sticker Survey), or accept L11. L12 (about 927, the OIRM account) stays out of reach either way.
- **Surprise:** "Your chain is now one link shorter and two links more honest." (Opus)
- **Hook:** "You are now a certified surface operator. We have nothing more to teach you that we can afford. OIRM will write to you when you matter to them." The thread becomes a short morning forecast (days to audit, instruments due, flare odds). (Fable)

**Also leave alone:** `to_the_click` is offered after 1500 m, so MSA only notes it once when it fires. `thirsty_probe`, Chet, Orin, Kestrel's first flare night and the dailies stay as they are.

### Minimal [NEW] list, smallest first

1. **Tuning:** `every_sticker_counts` lab XP 250 to 0. Data only. Ryan's call.
2. **Sender `msa`:** phone text files, 11 quest entries, 3 keepsakes. Data only.
3. **Sender label on dispatch lines** ("MSA ›"). Small UI. No threads.
4. **About 6 zero-XP counters:** controls guide opened, quest log opened, farm board visited, catch cup failed, zero steering, chain viewed. Some may exist.
5. **Step prompt ids** for ore survey, dig and spool. Uses the existing `prompt` field.
6. **Two offer triggers:** steering first amber; the evening before an audit. (The after-quest gate already exists: `gates.quest_done`.)
7. **Bench-log text templates** (`{as_found}`, `{verdict}`, `{lag}`) with one branch on verdict. Medium.
8. **"Any 2 of 3" step group.** Medium.
9. **Calm-approach Sentinel check.** Medium. Needs the Sentinel code.
10. **Morning forecast line.** Medium. Can follow the series.
11. **Later, only if needed:** phone threads, unread state, contacts.

### Suggested slices

1. **Voice and first hour.** Items 1 to 4 and quests 1 to 3, with the receipt template. This is the part that shows whether the agency works.
2. **Rover, spools and tools.** Items 5 and 6, plus the Sentinel check (item 9). Quests 4 to 7.
3. **Duties and audit.** Item 8, the audit branch texts, the Operator Card. Quests 8 to 10.
4. **Hand-off.** Quest 11, the forecast line (item 10). Threads only if Ryan asks.

## Rule check on the concepts

- **Honest metrology.** No concept fakes a reading. Fable's receipt and Opus's as-found texts must be built from the real bench log, as both say.
- **No permanent failure, no key names in phone text.** All four pass. Keys appear only in on-screen step prompts, which is allowed.
- **SP 811.** The concepts use the right format. Number errors: Fable's "210 ms" (canon gives about 170 ms) and Opus's "50 ms".
- **Invented, unmarked mechanics.** Fable: the 20 s trigger, the "half its interval" rule. Opus: "you're cleared" for Lava Tubes. Neon: the 03:00 expiry. Hydrogen: the 06:00 audit time, acknowledge-only steps.
- **XP math.** Fable and Neon are right. Opus and Hydrogen leave out wrapped quests.

## Sources

- [Gemini 4 Neon](concept-gemini-neon.md)
- [Claude Fable 5.2](concept-fable.md)
- [Claude Opus 5.5](concept-opus.md)
- [Gemini 4 Hydrogen](concept-gemini-hydrogen.md)
