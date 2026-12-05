# Story Acts II to IV: three concepts compared

*For Ryan, 2026-12-05. Three models designed the mostly unbuilt later story: the rogue lab and its glitches, the Long Recal and the "Returned to Spec" stamp, Certainty Plus and Chet, Jig-2's propose/accept tap, Sora-7's credential, breeding and the endings, and Odalys's transfer request. This page compares them, lists the open choices, and proposes one combined path in small slices. Nothing here is built. Names, numbers and texts are drafts. Ryan picks the path.*

Checked against `docs/story/story.md`, `docs/decisions.md`, `data/quests.json`, `data/skills.json` and `scripts/` (mostly `GameState.gd`). The task named `docs/design/quests_levels_story.md`, but the § numbers it gave (§5, §7, §9, §11) are those of `docs/story/story.md`, so this page uses that file.

## TL;DR

- **All three agree on the core.** Rogue is a derived score (overdue × how far off × how much depends on it), never a switch, with four tiers. The way back is a top-down recalibration chain and an audit with no grace. Breeding is deterministic: a cross narrows the climate band the egg sac must be held in, and the Standard-Bearer needs a band only a well-calibrated lab can hold. Endings are not exclusive and the farm runs on.
- **Fable has the most metrology.** Its best ideas are the "tag out" rule (using an overdue instrument is rogue; owning one is not), a pairing window equal to the band overlap minus the dome's own uncertainty, and Jig-3 using real acceptance sampling. Its plan has 20 slices.
- **Neon has the most play.** It puts Certainty Plus into the world (an "approx." canteen scale, an airlock that opens onto a mop closet, colony rovers driving in circles), and it gives Chet an errand queue. It spots a real data conflict: the master audit needs ACCREDITED in code, but story.md has it award ACCREDITED.
- **Hydrogen has the tightest plan** (10 slices). It adds a predictive sticker the player buys to mask a due date, a Sora-7 that suspends its own credential the moment it goes overdue, a fixed four-cross recipe tree, and a fix for the lab-99 mug once Odalys has moved in.
- **Recommended path:** 16 slices, 13 of them PROTOCOL Y, batched into four save versions. Start with the proposal tap (slice 1 to 3): it is self-contained and the robots are already built. Rogue and the Long Recal come next, as one block.
- **Six questions for Ryan.** The biggest: is Jig-N a robot slot or a trust grade, and may Certainty Plus touch the player's own instruments?

## Side-by-side

| | **Gemini 4 Neon** | **Claude Fable 5.2** | **Gemini 4 Hydrogen** |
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

### Claude Fable 5.2

**Strengths.** The most honest metrology. Tag out separates "owning an overdue instrument" from "using one", which makes rogue a choice rather than a punishment. Glitches belong to instruments, so each glitch is a clue to its cause. The breeding window and Jig-3 sampling plans are real quality-control ideas. The Long Recal is generic, so the same chain later recalibrates the colony in Act III. Odalys's epilogue (calibrate her old thermometer, find it in tolerance, "Put the kettle on") is the quietest and best scene in the set.

**Weaknesses.** The largest plan (20 slices). The Certainty Plus mask on your own items conflicts with Neon's rule and needs Ryan's call. Its "Jig-N is a trust grade" idea fixes the gate conflict but changes what `robot_2` and `robot_3` mean. The irrevocable Sora-7 credential is defensible but is the one place a player choice cannot be undone by the player.

### Gemini 4 Hydrogen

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

1. **Jig-N: robot slot or trust grade?** The Jig-3 self-quarantine text runs inside the master audit (lab 52), but `robot_3` unlocks at lab 65 (`data/skills.json`). Neon moves `robot_3` to lab 46. Fable makes Jig-1/2/3 trust grades on any Trellis robot. *Recommended:* trust grade. It needs no gate change and lets one robot "graduate".
2. **Master audit: needs ACCREDITED, or awards it?** Code gates it on ACCREDITED (`data/quests.json` `master_audit` gates, `skills.json` "needs Accredited credibility"). story.md Act III reads "TRUSTED to ACCREDITED" with the audit as the climax. *Recommended (Neon):* gate on TRUSTED plus a clean streak; passing awards ACCREDITED. This touches built code, so it is its own slice.
3. **May Certainty Plus touch the player's own instruments?** Neon: never. Fable: yes, an opt-in subscription that masks overdue items as green and passes audits until Act III. *Recommended:* Fable's opt-in subscription, because the temptation is the point, but only as a choice the player makes, never by default.
4. **Can the player undo Sora-7's credential?** Neon: yes, by Form S-7R after one audit cycle. Fable: no, only OIRM suspension or Sora-7's own surrender. *Recommended:* Neon's form. "No permanent failure" applies to choices too.
5. **Do fines stop when the spiders run the dome?** Fable: yes; the ACCREDITED lock is the cost. *Recommended:* yes.
6. **Odalys: visitor or resident, and what happens to the lab-99 mug?** Neon and Hydrogen make her a resident with a morning forecast; Fable makes her a night-bench signatory. Hydrogen keeps the lab-99 reward as a gold-trimmed mug. *Recommended:* Fable's scene, a morning forecast line, and Hydrogen's gold-trimmed lab-99 mug.

Not asked by Neon or Fable, raised by Hydrogen: how long the Project Sunsetting deadline runs (story.md leaves it [PLACEHOLDER]). Hydrogen suggests 20 d with a 10 d extension while a Long Recal is open. Worth deciding before slice 11.

## Recommended combined path

### Ground rules

- Reuse what is built: the recall graph (`suspect_units`, `recall()`), drifting sensors, guard bands, `_apply_audit_grace`, the safety interlock override and its fine, the master audit beats, the molt pause, quests in `data/quests.json`.
- One derived rogue score, computed by the host. Only the tier and a few counters are saved.
- Funny first. Every glitch can be ended by fixing or tagging the instrument behind it.
- New quests use existing check types where they can; a new check type is code.

### The pieces

- **Rogue.** Fable's Drift Exposure with hysteresis, Neon's tier names on the phone. Tag out from day one. Glitch order: hedging clock and rotating stickers (Tier 1), rover inversion capped to short spikes, square turnips, bench rain (Tier 2), webs and sticker hoard (Tier 3). Spiders feel the true climate (Fable).
- **Long Recal.** Fable's generic top-down chain with Neon's Form 88-R framing and phone tree header. Strict audit on request; it neither uses nor burns the one-time grace. Stamp: printed on certificates and unlocks recovery jobs (Fable). No streak insurance.
- **Certainty Plus.** Neon's four phases and world gags, the opt-in mask (Fable's subscription or Hydrogen's sticker, if question 3 is yes), Vance's peel at the master audit, Chet's courier jobs with guessed distances.
- **Jig-2/3.** Neon's 4-line card and four error modes; Fable's visible tells. The interlock override auto-accepts (already fined in code). Jig-3 uses Fable's sampling plans.
- **Sora-7.** Fable's proficiency exam and reversed review, Hydrogen's self-suspension when overdue; reversible by Neon's or Hydrogen's form.
- **Breeding.** Fable's window and pedigree, Neon's 5-bit trait mask and one `hybrid` archetype (not 32 species).
- **Endings.** One controller (Neon), shown as four certificate frames (Fable), not exclusive.
- **Odalys.** Fable's Form T-4 and thermometer, the mug on the ring, then Neon's morning digest line.

### Minimal [NEW] list, smallest first

1. Texts: Jig and Sora-7 names, Certainty Plus and Chet lines, phone tier lines. Data.
2. Stamp sprite, certificate frames, DO NOT USE tag decal.
3. Square turnip variant, bench rain emitter, gauge web overlay.
4. Certainty Plus sticker and evidence bag, canteen scale.
5. Proposal card UI.
6. Pairing terrarium, hybrid tint, Standard-Bearer look.
7. Sora-7 humanoid model, Odalys model.

### Slices

| # | Slice | Adds | Kind | PROTOCOL |
|---|---|---|---|---|
| 1 | Names and voices | Jig grades and Sora-7 naming, Certainty Plus and Chet texts | Data | N |
| 2 | Proposal tap | Pending queue, 4-line card, accept/reject, teaching quest | Code | Y |
| 3 | Jig-2 errors and interlock | Four error modes, `improper_signoff` at audit, override auto-accepts | Code | Y |
| 4 | Rogue score | Derived score, tiers with hysteresis, phone tier line | Code | Y |
| 5 | Tag out | DO NOT USE tag; tagged instruments stop counting | Code | Y |
| 6 | Glitch pack A | Hedging clock, rotating stickers, capped rover inversion | Code | N (derived) |
| 7 | Spiders and glitch pack B | True vs shown climate, sulk, spool fade, square turnips, bench rain, webs, hoard | Code | Y |
| 8 | Long Recal | Top-down chain, Form 88-R phone tree, strict audit on request, stamp | Code plus data | Y |
| 9 | Jig-3 sampling | Batch review with normal/tightened/reduced plans | Code | Y |
| 10 | Certainty Plus phases | Phase state, job-board banners, sticker peel, world gags | Code plus data | Y |
| 11 | Collapse and Chet | Vance's peel at the master audit, colony recovery via slice 8, Chet's courier jobs | Code plus data | Y |
| 12 | Master audit gate | TRUSTED plus streak gates it; passing awards ACCREDITED (only if question 2 is yes) | Code plus data | N |
| 13 | Breeding core | Trait mask on spider instances, pairing terrarium, guard-banded window | Code | Y |
| 14 | Lineage and Standard-Bearer | Band shrink, pedigree in chain view, final cross | Code plus data | Y |
| 15 | Endings | Controller, four frames, triggers, wildlife zone | Code plus data | Y |
| 16 | Sora-7 and Odalys | Credential exam and form; Form T-4 epilogue and mug scene | Code plus data | Y |

Batch save changes into four versions: slices 2 to 3, 4 to 9, 10 to 11, 13 to 16. Slice 16 can split in two if it runs past 3 d.

### What this does not change

- The audit schedule, the one-time grace rule, credibility bands.
- The robot frame, the robot gates (if question 1 is "trust grade"), program cards.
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
- The "rover lag creeps back" and "Gossamer link stutters" effects (Neon, Hydrogen) need checking against the real silk bonuses (`scripts/rover/rover_controller.gd`) before slice 7.

## Rule check on the concepts

- **Honest metrology.** All three pass. Fable is strongest (tag out, guard-banded window, sampling plans).
- **No permanent failure.** All pass for game state. Fable's Sora-7 credential is the one choice the player cannot undo; question 4.
- **Funny first.** Rover inversion is the risk in all three; cap it.
- **SP 811 and short texts.** Mostly right. Some Neon and Hydrogen lines pass 30 words.
- **Marked inventions.** Mostly marked (proposed). Unmarked: Neon's 4-minute errand timer, Hydrogen's "OIRM Bylaw 12".

## Sources

- The brief all three models got: [brief.md](brief.md) (with `docs/story/story.md` appended at send time).
- [Gemini 4 Neon](concept-gemini-neon.md): local AI router, `large_context` route, pinned incumbent.
- [Claude Fable 5.2](concept-fable.md): local AI router, `hard_architect` route (Fable first in that route).
- [Gemini 4 Hydrogen](concept-gemini-hydrogen.md): local AI router, `large_context` route, pinned incumbent.
- Neon and Hydrogen ran as a pair, each pinned once as incumbent. The router's pair mode has a blind judge score the pair, and it picked chatgpt (gpt-6.1-sol) for that; in the rerun it scored Neon 6.0 and Hydrogen 5.75. Those scores were not used here. Hydrogen's first answer came back cut off as the challenger, so the file here is the rerun.
