# Story Acts II to IV: three concepts compared, Fable chosen

*For Ryan, 2026-12-05. Three models designed the mostly unbuilt later story: the rogue lab and its glitches, the Long Recal and the "Returned to Spec" stamp, Certainty Plus and Chet, Jig-2's propose/accept tap, Sora-7's credential, breeding and the endings, and Odalys's transfer request. This page compares them, lists the open choices, and proposes one combined path in small slices. Nothing here is built. Names, numbers and texts are drafts.*

Checked against `docs/story/story.md`, `docs/decisions.md`, `data/quests.json`, `data/skills.json` and `scripts/` (mostly `GameState.gd`). The task named `docs/design/quests_levels_story.md`, but the § numbers it gave (§5, §7, §9, §11) are those of `docs/story/story.md`, so this page uses that file.

## TL;DR

- **Decided (Ryan, 2026-12-05).** Fable is the spine; Neon adds ideas. Hydrogen is not used. The path below follows Fable's mechanics, slice order and answers, with Neon's world gags, error modes, scene controller and master-audit fix folded in.
- **All three agree on the core.** Rogue is a derived score (overdue × how far off × how much depends on it), never a switch, with four tiers. The way back is a top-down recalibration chain and an audit with no grace. Breeding is deterministic: a cross narrows the climate band the egg sac must be held in, and the Standard-Bearer needs a band only a well-calibrated lab can hold. Endings are not exclusive and the farm runs on.
- **Fable has the most metrology.** Its best ideas are the "tag out" rule (using an overdue instrument is rogue; owning one is not), a pairing window equal to the band overlap minus the dome's own uncertainty, and Jig-3 using real acceptance sampling. Its plan has 20 slices.
- **Neon has the most play.** It puts Certainty Plus into the world (an "approx." canteen scale, an airlock that opens onto a mop closet, colony rovers driving in circles), and it gives Chet an errand queue. It spots a real data conflict: the master audit needs ACCREDITED in code, but story.md has it award ACCREDITED.
- **Hydrogen has the tightest plan** (10 slices). It adds a predictive sticker the player buys to mask a due date, a Sora-7 that suspends its own credential the moment it goes overdue, a fixed four-cross recipe tree, and a fix for the lab-99 mug once Odalys has moved in.
- **Path:** Fable's 20 slices plus one (the master-audit gate), 17 of them PROTOCOL Y, batched into four save versions. Start with names, Drift Exposure and tag out.
- **Ryan's answers (2026-12-05):** the master audit awards ACCREDITED (question 2). The lab-99 mug (question 6) takes the recommended default for now. The others take Fable's answer.

## Side-by-side

*Decision (Ryan, 2026-12-05): Fable is the spine, Neon adds ideas, Hydrogen is not used. The comparison below is kept as it was written.*

| | **Gemini 4 Neon** | **Claude Fable 5.2 (spine)** | **Gemini 4 Hydrogen (not used)** |
|---|---|---|---|
| Rogue measure | "Drift Debt": overdue days + out-of-tolerance, × dependents, + suspect units | "Drift Exposure": severity × dependents over the recall graph, tiers with hysteresis | "Drift Debt": overdue severity × dependency weight + suspect count |
| Rogue tiers | 0 to 3: Creative Interpretation, Statistically Adventurous, Rogue | IN SPEC, WOBBLY, WONKY, ROGUE | 0 to 3: Nominal, Quirky, Wonky, Rogue |
| First glitches | Hedging phone clock, rotating stickers, AUD-1T chime | Same, plus tag out: a DO NOT USE tag switches an instrument off | Hedging clock, rotating stickers, robot stickering a rock |
| Spiders | Sulk, stop spinning, webs on gauges, Curlyhair hoards stickers | Spiders feel the true climate while the display is wrong: sulk, fade, squat, hoard | Sulk, molt pause, webs you brush off, sticker hoard |
| Long Recal | Form 88-R, 3 to 5 d, bottom-up tree, zero-grace audit | Generic recovery chain worked top-down, strict audit on request | Persistent phone option (rest of design in the concept) |
| Stamp does | Streak insurance once, plaque | Printed on certificates, unlocks recovery jobs; also earnable by recalibrating the colony | Seal on certificates, +1 streak bonus once per act, restores one credibility band |
| Certainty Plus | 4 phases. Never touches your own farm. World gags. Vance's evidence bag | A subscription that masks your overdue items as green and does pass audits for a while. Evidence quest "Presumed Innocent" | Kiosk sells a predictive sticker that masks a due date; collapse strips all masks; bay scale and airlock gags |
| Chet after | Errand queue, wrong distances | Courier jobs, "4 kg give or take 4 kg" | Errand runner, 3 presets, confident wrong weights |
| Jig-2 tap | 4-line card, 4 error modes (guard-band cliff, expired reference, premature read, decimal gag) | Card with cause-based errors and visible tells | Card at bench and on phone; 4 traps (guard band, suspect standard, cherry-picked scatter, wrong range) |
| Jig-3 | Batch manifest, one tap | Acceptance sampling: normal, tightened, reduced | Auto-approves high-TUR clean work, routes borderline cases to the tap |
| Jig-N is | A robot slot (`robot_1..4` → Jig-1, Jig-2, Jig-3, Sora-7); move `robot_3` to lab 46 | A trust grade on the Trellis frame (open question) | A robot (Jig-1 used in rogue gags) |
| Sora-7 | Exam crate; reversible by Form S-7R after 5 d | En-score proficiency test; then Sora reviews you; player cannot revoke | Form 77-R; sponsored Sora suspends itself when overdue; reversible by amendment (credits + one clean cycle) |
| Breeding | 5-bit trait mask, band narrows per trait, 4 crosses | Window = overlap − sensor uncertainty, midpoint-and-shrink, pedigree in chain view, 4 crosses | Fixed recipe tree of 4 named hybrids, bands intersect, 4 crosses |
| Endings | Reusable diorama + 3 postscript cards, `endings_seen` | Four "Certificates of Record" frames on the wall | 90 s scenes, ledger plaques, "Continue on Mars" |
| Odalys | "Bench for Two" quest, 06:00 arrival, resident with a morning digest | Form T-4, you calibrate her 6-year-old thermometer, 05:40 mug on the ring, night-bench signatory | 06:00 courier pod, mug on the ring, co-sign; resident with a pre-drift forecast; lab-99 mug becomes a gold-trimmed edition |
| Slices | 12 (11 PROTOCOL Y) | 20 (16 PROTOCOL Y) | 10 (all PROTOCOL Y) |
| Best idea | Each trait narrows the pairing band; the Standard-Bearer needs ±0.3 °C | The breeding window is the overlap minus the dome's own uncertainty | Every act's complication turns a real metrology concept into dry physical comedy |

## Per-model summaries

### Gemini 4 Neon

**Strengths.** The most playable. Certainty Plus is met in the world, not only in texts, and its rule "never corrupt the player's own sensors" keeps the green-island payoff clean. The Jig-2 error modes are concrete, and the guard-band cliff teaches real guard banding. Endings use one reusable controller. It found the master-audit prerequisite conflict and the `robot_3` gate conflict. Its open questions are sharp.

**Weaknesses.** Steering inversion at Tier 2 needs the cap it suggests. The stamp perk (streak insurance) is a mechanical reward for having gone rogue; Neon argues it is too small to farm, which is likely but untested. Moving `robot_3` to lab 46 changes the gate table. Some lines run long. Odalys as a resident NPC needs a new NPC model and a daily assist, which is more than the epilogue needs.

### Claude Fable 5.2 (spine, Ryan, 2026-12-05)

**Strengths.** The most honest metrology. Tag out separates "owning an overdue instrument" from "using one", which makes rogue a choice rather than a punishment. Glitches belong to instruments, so each glitch is a clue to its cause. The breeding window and Jig-3 sampling plans are real quality-control ideas. The Long Recal is generic, so the same chain later recalibrates the colony in Act III. Odalys's epilogue (calibrate her old thermometer, find it in tolerance, "Put the kettle on") is the quietest and best scene in the set.

**Weaknesses.** The largest plan (20 slices). The Certainty Plus mask on your own items conflicts with Neon's rule and needs Ryan's call. Its "Jig-N is a trust grade" idea fixes the gate conflict but changes what `robot_2` and `robot_3` mean. The irrevocable Sora-7 credential is defensible but is the one place a player choice cannot be undone by the player.

### Gemini 4 Hydrogen (not used, Ryan, 2026-12-05)

**Strengths.** The most buildable plan: 10 slices in a sensible order (robots, rogue, recovery, then story). Its predictive sticker makes Certainty Plus a real temptation the player chooses, and the Long Recal strips every mask at once. Sora-7 suspending its own credential when overdue is honest and funny, and makes the sponsor path a real trade, not free automation. It catches the lab-99 mug clash with the epilogue and fixes it. It asks the one question nobody else did: how long the Project Sunsetting deadline runs.

**Weaknesses.** Its first long answer came back cut off; the full one was a rerun with Hydrogen pinned. Four named hybrids in a fixed tree is more art and data than a trait mask. It claims one hybrid "natively satisfies" the intrinsic standard, which the code does not support. The stamp restores a credibility band, which rewards having gone rogue more than the others do. Its Breeder ending needs 15 d at TRUSTED without the master audit, which a slow player can hit while trying for the main ending (it gates it behind Kestrel's charter, which helps). It adds three new quest check types.

## Strongest individual ideas

1. **Breeding window = band overlap minus measurement uncertainty** (Fable), with **each trait narrowing the band** (Neon). Breeding becomes a metrology puzzle, and the Standard-Bearer is proof of a good lab.
2. **Tag out** (Fable). A DO NOT USE tag switches an instrument off. Rogue counts instruments in use, so a player can always stop the slide by tagging.
3. **Rogue as a derived score over the recall graph** (all three). No new "rogue" button. Tiers with hysteresis (Fable) so a farm does not flicker between tiers.
4. **The guard-band cliff** (Neon). Jig-2's wrong proposal is inside spec, but the value plus its uncertainty crosses the limit. The tap teaches guard banding.
5. **Certainty Plus in the world** (Neon): the "approx." canteen scale, the polite airlock to the mop closet, rovers in circles, crates at your intake bay.
6. **Top-down Long Recal with no grace and no burned grace** (Neon and Fable). Root standards first; locked branches say why. Failed steps redo only what failed.
7. **Jig-3 acceptance sampling** (Fable): normal, tightened, reduced plans. It cuts tap fatigue honestly.
8. **Odalys calibrates nothing; you calibrate her thermometer** (Fable), then the mug goes on the ring with no words (all three).
9. **Sora-7 suspends its own credential when overdue** (Hydrogen). The sponsor path is fast but brittle; the locked path is slower but steady.
10. **The predictive sticker** (Hydrogen): the player chooses to mask a due date. Drift keeps running underneath, and the collapse strips every mask at once.

## Open design questions for Ryan

*Decision (Ryan, 2026-12-05): Fable is the spine and Neon adds ideas, so where the two differ the recommendation below is Fable's. Questions 2 and 6 are still open.*

1. **Jig-N: robot slot or trust grade?** The Jig-3 self-quarantine text runs inside the master audit (lab 52), but `robot_3` unlocks at lab 65 (`data/skills.json`). *Recommended (Fable):* Jig-1/2/3 are trust grades on any Trellis robot; `robot_1..4` stay the robot count, so no gate changes.
2. **Master audit: needs ACCREDITED, or awards it?** Code gates it on ACCREDITED (`data/quests.json` `master_audit` gates; `skills.json` says "needs Accredited credibility"). story.md Act III reads "TRUSTED to ACCREDITED" with the audit as the climax. **Decided (Ryan, 2026-12-05): passing awards ACCREDITED.** Gate on TRUSTED plus a clean streak (Neon), the streak length [PLACEHOLDER]. This touches built code, so it is its own slice (13).
3. **May Certainty Plus touch the player's own instruments?** *Recommended (Fable):* yes, as an opt-in subscription that masks overdue items as green and passes routine audits until Act III. The temptation only means something if it works for a while, and the collapse is the bill. Neon's in-world gags stay on colony props, not your farm.
4. **Can the player undo Sora-7's credential?** *Recommended (Fable):* no. Only OIRM suspension or Sora-7's own surrender undoes it, and a Long Recal plus a retake restores it. The game state is never stuck; the player's signature just can't be taken back.
5. **Do fines stop when the spiders run the dome?** *Recommended (Fable):* yes. The ACCREDITED lock is the cost.
6. **What happens to the lab-99 mug once Odalys has arrived?** *Default until Ryan decides (Neon):* she hands you her original chipped mug in person, and only the text of the lab-99 reward changes. Ryan was unsure on 2026-12-05; cheap to change later because it is text only.

## Recommended combined path

*Fable is the spine: its mechanics, its slice order and its answers. Neon adds the pieces marked (Neon). Hydrogen is not used.*

### Ground rules

- Reuse what is built: the recall graph (`suspect_units`, `recall()`), drifting sensors, guard bands, `_apply_audit_grace`, the safety interlock override and its fine, the master audit beats, the molt pause, quests in `data/quests.json`.
- One derived rogue score, computed by the host. Only the tier and a few counters are saved.
- Funny first. Every glitch can be ended by fixing or tagging the instrument behind it.
- New quests use existing check types where they can; a new check type is code.

### The pieces

- **Rogue.** Fable's Drift Exposure (severity × dependents over the recall graph) with tiers IN SPEC, WOBBLY, WONKY, ROGUE and hysteresis. Tag out from day one: using an overdue instrument counts, owning one does not. Glitches belong to instruments, so each is a clue. Spiders feel the true climate while the display is wrong: sulk, fade, squat, hoard. Rover inversion comes in short capped spikes (Neon).
- **Long Recal.** Fable's generic recovery chain, worked top-down (a child can't be calibrated until its parent is clean), then a strict audit on request that neither uses nor burns the one-time grace. Neon's Form 88-R name and pinned tree header on the phone (Neon). The stamp is printed on certificates and unlocks recovery jobs; it can also be earned by running the chain on the colony in Act III. No streak insurance.
- **Certainty Plus.** Fable's opt-in subscription that masks overdue items, the evidence quest "Presumed Innocent", the collapse through the existing recall, walk-in customers. Neon's world gags: the "approx." canteen scale, the airlock to the mop closet, colony rovers in circles, crates at your intake bay (Neon). Vance peels the sticker at the master audit.
- **Chet.** Fable's courier jobs and "4 kg give or take 4 kg". Wrong guessed distances in his texts (Neon).
- **Jig-2/3.** Fable's proposal card with cause-based errors and visible tells, plus Neon's four error modes as the first set: guard-band cliff, expired reference, premature read, decimal gag (Neon). The interlock override auto-accepts (already fined in code). Jig-3 uses Fable's acceptance sampling: normal, tightened, reduced.
- **Sora-7.** Fable's proficiency exam on the En score; once sponsored, Sora-7 reviews you. Only OIRM or Sora-7 can withdraw it.
- **Breeding.** Fable's window (band overlap minus the dome's sensor uncertainty), midpoint-and-shrink inheritance, pedigree in the chain view, four crosses to the Standard-Bearer. Stored as a trait mask on one `hybrid` archetype, not 32 species (Neon).
- **Endings.** Fable's four Certificates of Record on the lab wall, not exclusive; the wildlife zone stops fines. One reusable scene controller (Neon).
- **Odalys.** Fable's Form T-4: you calibrate her 6-year-old thermometer and find it in tolerance; at 05:40 she sets her mug on the ring and the only prompt is "Put the kettle on". She becomes a night-bench signatory and Dispatch is automated. Lab-99 mug handed over in person (Neon).

### Minimal [NEW] list, smallest first

1. Texts: Jig grades and Sora-7, Certainty Plus and Chet lines, phone tier lines. Data.
2. DO NOT USE tag decal, stamp sprite, four certificate frames.
3. Square turnip variant, bench rain emitter, gauge web overlay.
4. Certainty Plus sticker and evidence bag, canteen scale, airlock and rover props.
5. Proposal card and sampling-plan UI.
6. Pairing tank, hybrid tint, Standard-Bearer look.
7. Sora-7 humanoid model, Odalys model.

### Slices

Fable's 20 slices, with Neon's additions folded in and one added slice (13).

| # | Slice | Adds | Kind | PROTOCOL |
|---|---|---|---|---|
| 1 | Names and voices | Jig-1/2/3 grades and Sora-7 naming, monotone lines, Certainty Plus texts | Data | N |
| 2 | Drift Exposure | Derived score, phone line, tiers with hysteresis | Code | Y |
| 3 | Tag out | DO NOT USE tag and function switch-off | Code | Y |
| 4 | Glitch pack A | Hedging clock, rotating stickers, capped rover inversion (Neon) | Code | N (derived) |
| 5 | Spider stages 1 and 2 | True vs shown climate, sulk, spool fade | Code | Y |
| 6 | Glitch pack B | Square turnips and novelty sale, bench rain, webs, hoard | Code | Y |
| 7 | Recovery chain | Top-down rule, tag-all, pinned Form 88-R tree (Neon); generic over an instrument set | Code | Y |
| 8 | Strict audit and stamp | Audit on request with no grace, stamp, recovery jobs | Code plus data | Y |
| 9 | Proposal tap | Queue, card, teaching, cause-based errors incl. Neon's four modes, interlock hook | Code | Y |
| 10 | Sampling plan | Jig-3 review plan with switching rules | Code | Y |
| 11 | Certainty Plus stickers | Sticker source, subscription, phone mask, withdrawn jobs | Code plus data | Y |
| 12 | The collapse | Recall from Certainty Plus, Neon's world gags, walk-ins, colony recovery (slice 7), evidence quest, Vance's peel | Code plus data | Y |
| 13 | Master audit gate | TRUSTED plus streak gates it; passing awards ACCREDITED (decided) (Neon) | Code plus data | N |
| 14 | Chet's errands | Courier jobs, guess log, the uncertainty payoff | Data, small code | N |
| 15 | Breeding core | Trait mask on spider instances, pairing tank, guard-banded window, sac | Code | Y |
| 16 | Lineage | One species bred true: a card per raised spider, hidden thread diameter inherited (midparent, pulled to the middle, plus chance), measured with (value ± U), pedigree in chain view | Code | Y |
| 17 | Standard-Bearer | First adult of generation 3 or later with its whole line measured and its thread inside the window by a guard-banded decision; code-made look; `line_stage` check | Code plus data | Y |
| 18 | Frames and vignettes | Scene controller (Neon), four certificates, triggers, Silk Standard and Ultimate Breed scenes | Code plus data | Y |
| 19 | Breeder and wildlife zone | Dealer agreement, zone state with fines off, Lin's note | Code plus data | Y |
| 20 | Sora-7's credential | Form, En exam, reverse review, suspension | Code | Y |
| 21 | Form T-4 | Odalys quest, thermometer, 05:40 scene, night bench, lab-99 text (Neon) | Data plus code | Y |

Slices 9, 12 and 15 are each at the upper edge of 3 d; slice 12 can split into "collapse and props" and "walk-ins and evidence". Batch save changes into four versions: slices 2 to 6, 7 to 12, 15 to 19, and 20 to 21.

**Start with slices 1 to 3.** Slice 1 is data only, and 2 and 3 are the base every later rogue and recovery slice reads.

### What this does not change

- The audit schedule, the one-time grace rule, credibility bands.
- The robot frame, the robot gates, program cards.
- The intrinsic contract, the Larder, the First Export and its Sunsetting call.
- The lab-99 mug stays; if Odalys has arrived, only its text changes.
- "Returned to Spec" stays a stamp, not an ending (decisions.md, 2026-11-22 story path).

## Fact check against the code

Built (used, not re-invented): credibility bands and audits every 5th morning; `_apply_audit_grace` / `audit_grace_used` (`scripts/GameState.gd`); recall and `suspect_units`; the Trellis frame and program cards; the per-robot interlock override (costs credits at the next audit, blocks the master audit for 7 d); the Jig-3 self-quarantine text inside the master audit; the master audit (lab 52), intrinsic standard (56), Gossamer link, Larder (60), First Export and its Sunsetting call; Odalys's mug at lab 99; Chet as `certified_in_three_fonts` giver and job customer; 14 species with bands and molt pause.

Not built (searched `scripts/` and `data/`): rogue, glitch, Long Recal, Returned to Spec, Certainty Plus, Sora, credential, breeding, Standard-Bearer, endings, transfer request, Jig naming, propose/accept.

Conflicts found:
- The Jig-3 beat fires at lab 52; `robot_3` unlocks at lab 65 (question 1).
- The master audit gates on ACCREDITED in code; story.md has it lead to ACCREDITED (question 2).
- Neon ties breeding to Greenhouse Four (the medium lab, lab 20). That matches story.md, but the code has no breeding hook there yet.
- The "rover lag creeps back" and "Gossamer link stutters" effects (Neon, Hydrogen) need checking against the real silk bonuses (`scripts/rover/rover_controller.gd`) before slice 5.

## Rule check on the concepts

- **Honest metrology.** All three pass. Fable is strongest (tag out, guard-banded window, sampling plans).
- **No permanent failure.** All pass for game state. Fable's Sora-7 credential is the one choice the player cannot undo; it is kept (question 4), since OIRM suspension and a retake still restore the state.
- **Funny first.** Rover inversion is the risk in all three; cap it.
- **SP 811 and short texts.** Mostly right. Some Neon and Hydrogen lines pass 30 words.
- **Marked inventions.** Mostly marked (proposed). Unmarked: Neon's 4-minute errand timer, Hydrogen's "OIRM Bylaw 12".

## Sources

- The brief all three models got: [brief.md](brief.md) (with `docs/story/story.md` appended at send time).
- [Gemini 4 Neon](concept-gemini-neon.md): local AI router, `large_context` route, pinned incumbent.
- [Claude Fable 5.2](concept-fable.md) (spine): local AI router, `hard_architect` route (Fable first in that route).
- [Gemini 4 Hydrogen](concept-gemini-hydrogen.md) (not used, Ryan, 2026-12-05): local AI router, `large_context` route, pinned incumbent.
- Neon and Hydrogen ran as a pair, each pinned once as incumbent. The router's pair mode has a blind judge score the pair, and it picked chatgpt (gpt-6.1-sol) for that; in the rerun it scored Neon 6.0 and Hydrogen 5.75. Those scores were not used here. Hydrogen's first answer came back cut off as the challenger, so the file here is the rerun.
