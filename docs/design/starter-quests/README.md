# Starter quests: four concepts compared

*For Ryan, 2026-12-05. Four models wrote a starter quest series that arrives as phone texts from a Mars space agency. This page compares them, lists the open choices, and proposes one combined path. Nothing here is built. Names, numbers and texts are drafts.*

Checked against `docs/canon.md`, `docs/design/quests_levels_story.md`, `data/quests.json` and `data/skills.json`.

## TL;DR

- **Decided (Ryan, 2026-12-05).** Hydrogen is the spine: MASA, Desk 4, its voice, quest order and texts. Neon and Fable add a few ideas. Opus is not used. The game is not changed.
- The path is 10 quests, all data-only entries in `data/quests.json` plus a new `masa` giver. It wraps Lin's starters and the Vance, Odalys and Bram quests.
- Hydrogen's flaws are fixed: real XP math, real actions in place of acknowledge-only steps, and the real audit timing (the morning of day 5, pod leaves at 18:00).
- XP: the forgiven path is L8 at the day-5 audit. A clean path is L10 there and about L13 at the end, and a forgiven path about L12. This uses Ryan's decision (2026-12-05) to set `every_sticker_counts` lab XP to 0; that change is made in this PR.

## Side-by-side

*Decision (Ryan, 2026-12-05): Hydrogen is the spine, Neon and Fable add ideas, Opus is not used. The comparison below is kept as it was written.*

| | **Gemini 4 Neon** | **Claude Fable 5.2** | **Claude Opus 5.5 (not used)** | **Gemini 4 Hydrogen** |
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

### Claude Opus 5.5 (not used, Ryan, 2026-12-05)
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

Answered on 2026-12-05 unless marked open.

1. **Agency name.** Decided: MASA, Desk 4 (Hydrogen). It is a third party with no authority to fine.
2. **Relation to BNH.** Decided: Hydrogen's. MASA built the station and outsourced it to BNH.
3. **Voice.** Decided: Hydrogen's earnest, apologetic desk staff. Opus's voice is not used. Fable's units and Neon's sign-off slip may be mixed in.
4. **Replace or wrap Lin's starters?** Decided: wrap. `first_water` and `read_the_probe` are offered only up to day 2, so quest 1 opens on day 1.
5. **Phone threads or contacts.** Decided: none for now. Later and optional.
6. **Target end level.** Decided by the retune in question 8: L8 (forgiven) or L10 (clean) at the day-5 audit, about L13 (clean) or L12 (forgiven) at the end. See the XP math below.
7. **The expired hygrometer and catch cup.** Decided: quest 3, as in Hydrogen, opened early on day 2.
8. **Tune `every_sticker_counts`?** Decided (Ryan, 2026-12-05): lab XP 250 → 0. Made in this PR (`data/quests.json`).
9. **Do quests depend on the audit?** Decided: quest 7 needs `tier1_unlocked`, and quest 10 needs a second audit on file, which gives a forgiven player the day-10 window.
10. **Key names in text.** Decided: none in phone text. On-screen step prompts may show keys.
11. **Texts per hazard.** Decided: once, one quest ahead (the Sentinel rule is in quest 3). A forecast line is optional later.

## Recommended combined path

*Decided by Ryan on 2026-12-05.* Hydrogen is the spine: MASA, Desk 4, its voice, its quest order and its texts. Neon and Fable add a few good ideas. Opus is not used. The game is not changed. The series is data first.

### Ground rules

- **Data first.** Each quest is a new entry in `data/quests.json` that uses check types the engine already has. Texts go through `GameState.post_phone`. The offer text is the quest's `offer_line`, and the lines live under a new `npcs.masa` block in `data/dialogue_dispatches.json`. The agency is a new `giver` id, `masa`. The engine prefixes the text with "MASA:" (no code change, since `giver_name` upper-cases an unknown id).
- **No phone threads, no contacts, no inbox.** They are a later, optional idea. Texts share the existing phone log.
- **No existing quest, number or system changes** (one exception, the tuning note below). Lin's starters and the Vance, Odalys and Bram quests are wrapped by pointing at them. The series pays small lab XP of its own: 0 for quests 1 to 6, 10 each for quests 7 to 10.
- **Pacing.** Offers open only each morning, so a chain of `quest_done` gates opens one quest per day. A day is 12 minutes. To fit before the day-5 audit, quests open in parallel on `day_at_least` or on state gates. Scope is farm for all ten, so any player's action counts. Farm quests cannot pay keepsakes (engine rule: a keepsake is for a player's own quest). The series pays none.
- **Audit timing.** The audit runs on the morning of every 5th day, so the first is the morning of day 5. Vance and AUD-1T land that morning and the pod leaves at 18:00. Texts say that, never "06:00". The audit is held if everyone is away on a trip.
- **Rules kept.** Honest metrology, no permanent failure, no key names in phone text, SP 811 formatting, and comedy aimed at the paperwork.

### The ten quests

Format: giver and scope, gate, opening text, steps, teaching beat, reward, running lab XP, fun moment, hook, source. All giver `masa`, scope farm.

**1. Public-Lease Orientation.** Gate: `day_at_least 1`. Source: Hydrogen.
- Opening: "Welcome to Pavonis Shelf. BNH's lease says you're 'self-orienting', so here is the cheat sheet. Start at the farm board. Dr. Lin left your first water and soil-probe notices there. - Desk 4, MASA"
- Steps: counter `till` or `plant_crop` (prompt `rover_till`), then counter `read_probe`. Hydrogen's "open the controls guide" step is dropped, because nothing can check it. The guide and quest log are named in the text only.
- Teaching: you do the first jobs by doing them.
- Reward: 40 CR. Lab XP 0. Running total: Lin's `first_water` and `read_the_probe` pay 25 each, so 50 XP, L2.
- Fun: the lease calls a rover "self-orienting equipment".
- Hook: wraps `first_water` and `read_the_probe`.

**2. As-Found, Not As-Wished.** Gate: `day_at_least 2`. Source: Hydrogen, with Fable's "as-found" idea.
- Opening: "Saw your soil-probe log. If that probe is out of spec, your crops can grow dry or waterlogged and sell to Dr. Lin for less. Take it to the cal bench. Freeze the as-found reading first. Never guess what an instrument was doing before you touched it. - Desk 4, MASA"
- Step: `count cal_log where {instrument_id: soil_probe, traceable: true}` at least 1. The gravimetric kit is owned from the start, so this is open on day 1 to 2.
- Teaching: the as-found reading is written down before any change.
- Reward: 60 CR. Lab XP 0 (the bench pays 25, Lin's `first_calibration` 50). Running total 125, L3.
- Hook: wraps `first_calibration`.

**3. The Sticky Catch.** Gate: `day_at_least 2`. Source: Hydrogen, Neon (the rule before the bolt), Fable (hazard one quest ahead).
- Opening: "One BNH feature we inherited: the Hygrometer's sticker was already expired when you arrived. If the catch cup fails to collect water, don't kick the cup. Bring the hygrometer to the bench with the humidity generator. - Desk 4, MASA"
- Steps: (1) `count cal_log where {instrument_id: hygrometer, traceable: true}`; (2) `caught_species cobalt_sentinel`. The cup sits over the Cobalt Sentinel in the basalt tunnels, so the text says "in the tunnels", not the dome. The catch is the one try: close the cup at the humidity the hygrometer reads.
- Teaching: a bad sticker gives a bad number, and the cup shows it. This is the series' best lesson (Ryan's playtest).
- Reward: 80 CR. Lab XP 0. Running total 150, L3.
- Fun: "BNH regrets that the expired sticker is 'within the spirit of the lease'."
- Hook: the Sentinel rule is stated here, one quest ahead: lights off, move slow, it bolts if startled. The text costs nothing if it bolts. Do not retry-shame.

**4. Pulling to Starboard.** Gate: `day_at_least 3`. Source: Hydrogen, Fable ("A field zero is not a calibration").
- Opening: "Rover pulling? The Steering Encoder drifts with distance. You can run ZERO STEERING on your phone for a quick fix, but BNH doesn't count a field zero as a calibration. Bring it to the rotary table when you're back. - Desk 4, MASA"
- Steps: (1) `count cal_log where {instrument_id: rover_steering_encoder, traceable: false}` at least 1; (2) the same with `traceable: true`.
- Teaching: a zero adjusts, a bench calibration traces.
- Reward: 80 CR. Lab XP 0. Running total 175, L4 (first calibration of the encoder pays 25).
- Fun: "A field zero is a courtesy, not a calibration. Please file accordingly."

**5. Silk in the Uplink.** Gate: `day_at_least 3`. Source: Hydrogen.
- Opening: "Our telemetry piggybacks on BNH's relay dish, and that dish runs on tarantula silk. Collect a spool from your Curlyhair and seat it at the dish. - Desk 4, MASA"
- Steps: counter `collect_spool`, then counter `slot_spool`.
- Teaching: the link is only as good as its silk.
- Reward: 80 CR. Lab XP 0 (spools pay 25 + 25, wrapped `a_clean_line` 100). Running total 325, L6.
- Hook: wraps `a_clean_line`.

**6. Audit Eve.** Gate: `day_at_least 4`. Source: Hydrogen, Neon (mug ring).
- Opening: "Heads-up. Inspector Vance and AUD-1T land the morning of day 5, and the pod leaves at 18:00. Every overdue instrument costs 50 CR and credibility. Check your Hanging Field Scale, azimuth, balance and dose badge. If you slip once, the Manager usually covers it. - Desk 4, MASA"
- Step: `count cal_log where {traceable: true}` at least 2 (two in-service units calibrated). Hydrogen's atmosphere gauge and thermometer are dropped here: they are not in service until a Tier 1 standard is bought, so an audit never inspects them.
- Teaching: the audit reads your log, and the first slip is forgiven once.
- Reward: 100 CR. Lab XP 0. Running total 375, L6 (L7 needs 386).
- Fun: Neon's mug ring on the Manager's note.
- Hook: wraps `warmly_dispatch` (100) and `every_sticker_counts` (0 lab XP after the retune; was 250).

**7. Torque, Tires and Tier 1.** Gate: `quest_done` quest 6 and flag `tier1_unlocked`. Source: Hydrogen.
- Opening: "Now that you've survived an audit, swing by Bram's bay. Your rover wheels need re-torquing every 1500 m, and Bram sells Tier 1 standards once your lab is cleared for them. Watch how a tighter standard improves your TUR. - Desk 4, MASA"
- Steps: `owns_standard reference_gauge`, then `count cal_log where {instrument_id: rover_tire_pressure, traceable: true}`.
- Teaching: a better standard shrinks the uncertainty (TUR).
- Reward: 120 CR, lab XP 10. Running total from the XP math below.
- Hook: wraps `to_the_click` (100) if wheels are due. Fable's receipt idea can be added later (small code).

**8. Below the Shelf.** Gate: `quest_done` quest 7. Source: Hydrogen, Fable (block stamp).
- Opening: "Field Ops memo: there are crystal-ore fissures and buried reference gauge blocks out past the shelf. Dig with care. - Desk 4, MASA"
- Steps: counter `mine_fissure`, counter `dig`, then `found_blocks` at least 1. The block find rate has not been checked: playtest it, or drop the last step and let Orin's `missing_blocks` carry it.
- Reward: 120 CR, lab XP 10.
- Hook: points at Orin's `missing_blocks`, which stays gated on Earthworks 5 or two found blocks. The Lava Tubes step is dropped: no counter exists for entering them. The 02:00 tunnel recall stays as a text warning.

**9. Hens, Goats and Quiet Steps.** Gate: `quest_done` quest 8. Source: Hydrogen.
- Opening: "Two quick items before we close your file: the Hanging Field Scale weighs animals too, and robot cards can automate watering, spools and bench work. - Desk 4, MASA"
- Step: counter `weigh_animal`. The "acknowledge the bulletin" step is dropped. The Sentinel text moved to quest 3.
- Reward: 120 CR, lab XP 10.

**10. The Gray Frequency.** Gate: `quest_done` quest 9. Source: Hydrogen, Neon ("Warmly, no, sorry" sign-off slip).
- Opening: "That wraps Desk 4's onboarding. Watch for solar flare nights, push your credibility to 30 for the Job Board, and aim for lab level 12 to open your OIRM account. Warmly, no, sorry. Regards. - Desk 4, MASA"
- Step: `count audit_log` at least 2 with `ever: true`. This replaces Hydrogen's "review standing" step with a real event: a second audit on file. A forgiven player gets the day-10 audit as their window.
- Reward: 150 CR, lab XP 10.
- Hook: Kestrel's flare nights (`first_flare_night`, 50), the credibility 30 job board, OIRM at L12.

### XP math

All numbers use the real data, minigames skipped, a small lab. Levels: L2 50, L3 105, L4 166, L5 232, L6 305, L7 386, L8 474, L9 572, L10 679, L11 797, L12 927, L13 1069, L14 1226.

- **Before the audit (end of day 4):** Lin's starters 100, five first calibrations 125, spool 25 + slot 25, `a_clean_line` 100. Total 375, L6.
- **Day-5 audit, forgiven:** `warmly_dispatch` +100 = 475, **L8** (474, so one XP of margin).
- **Day-5 audit, clean:** +100 +0 (`every_sticker_counts`, retuned) +250 (clean audit award) = 725, **L10**. (Before the retune it was 975, L12.)
- **Tier 1 (quest 7):** the 400 CR buy pays 113, the tire gauge calibration 38, own 10. About +161, or +261 with `to_the_click`. Quests 8 to 10 add 30.
- **End of series, clean path:** quest 10 needs a second audit, so the clean day-10 audit pays another +250. About 1166 (**L13**) before any other recalibrations, or about 1266 (L14) with `to_the_click`.
- **End of series, forgiven path:** quest 7 waits for the day-10 clean audit (+250), which also counts as quest 10's second audit. That is about 916, plus the recalibrations done between the audits (25 or more each), so about **L12** (927).

**Tuning (decided by Ryan, 2026-12-05, made in this PR).** Without a change, a clean path overshoots the 7 to 10 target. The cause is `every_sticker_counts` (250) plus the clean audit award (250), not the series. The smallest change is one number: `every_sticker_counts` lab XP to 0. Then a clean path is 725 at the audit (L10), about 886 after Tier 1 (L11), and about 1166 at the end (L13, with the day-10 audit). The forgiven path is L8 at day 5 and about L12 at the end. Ryan accepted these end levels (follow-up 132). The 7 to 10 target now describes the day-5 audit only; staying at L10 to the end would need changes to the second audit's award as well as the Tier 1 buy. The series itself needs no other retune.

### Minimal [NEW] list, smallest first

1. **Data-only.** Giver `masa`, the `npcs.masa` dialogue block, and the ten quest entries.
2. **Data-only.** Offer gates on `day_at_least` and state checks, with `quest_done` chains for quests 7 to 10.
3. **Data-only (one number, done in this PR).** `every_sticker_counts` lab XP to 0.
4. **Small code (`scripts/quests/quest_engine.gd`).** A `GIVER_NAMES` entry, only if "MASA" must render differently from the default (not needed).
5. **Small code (`scripts/autoload/GameState.gd`, optional).** The bench-log receipt text (Fable), built from the real `cal_log`.
6. **Small code (optional).** A "controls guide opened" counter, if Ryan wants Hydrogen's first step back.
7. **Larger (optional, later).** A morning forecast line (Fable). Phone threads, contacts and an inbox.

### Slices

1. **Slice A: quests 1 to 5.** `masa` giver, dialogue block, five entries, tests for the data checks. Data-only.
2. **Slice B: quests 6 to 10.** Five entries, the audit-on-file step, the optional XP tuning. Data-only.
3. **Slice C (optional).** The receipt text and the forecast line. Small code.

### What this does not change

- Lin's starters, `thirsty_probe`, Vance's, Odalys', Bram's and Orin's quests, and their rewards.
- The audit schedule, the grace rule and the Tier 1 gate.
- The XP curve, the lab gates, the lab XP sources.
- The phone app and its 40-line log.
- The catch cup, and every other minigame.

## Rule check on the concepts

- **Honest metrology.** No concept fakes a reading. Fable's receipt and Opus's as-found texts must be built from the real bench log, as both say.
- **No permanent failure, no key names in phone text.** All four pass. Keys appear only in on-screen step prompts, which is allowed.
- **SP 811.** The concepts use the right format. Number errors: Fable's "210 ms" (canon gives about 170 ms) and Opus's "50 ms".
- **Invented, unmarked mechanics.** Fable: the 20 s trigger, the "half its interval" rule. Opus: "you're cleared" for Lava Tubes. Neon: the 03:00 expiry. Hydrogen: the 06:00 audit time, acknowledge-only steps.
- **XP math.** Fable and Neon are right. Opus and Hydrogen leave out wrapped quests.

## Sources

- [Gemini 4 Neon](concept-gemini-neon.md)
- [Claude Fable 5.2](concept-fable.md)
- [Claude Opus 5.5](concept-opus.md) (not used, Ryan, 2026-12-05)
- [Gemini 4 Hydrogen](concept-gemini-hydrogen.md)
