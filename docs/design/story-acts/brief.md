*The brief sent to all three models on 2026-12-05, with the full text of [docs/story/story.md](../../story/story.md) (as of main e969f4d) appended where it says so below. The Gemini copies also began with "Read-only task: do not edit files.", which the router needs for pair mode.*

# Brief: design concepts for the later story of Out of Spec (Acts II to IV)

You are one of several designers asked the same question. Your answer is compared side by side with the others and a human (Ryan, the game's owner) picks a path. Be concrete, original and honest about cost.

## The game

*Out of Spec* is a cozy 3D Godot farming game on Mars with a metrology (calibration) core. You run a calibration lab on a colony farm, keep instruments in tolerance, breed tarantulas whose silk improves equipment, and pass audits. Tone: dry corporate comedy aimed at paperwork, never at the player's misery. Rules: honest metrology (real concepts: as-found/as-left, traceability, uncertainty, intervals, guard bands, TUR), no permanent failure (every bad state has a way back), numbers marked [PLACEHOLDER] until tuned, player-facing text follows NIST SP 811 style (units with a space, "2 d", "25 °C"), short phone texts (under about 30 words). 1 to 4 player co-op on one shared farm. A game day is 12 real minutes. Audits run every 5th morning.

The full story outline is attached below (`docs/story/story.md`). Act I is largely built. Several Act III and IV systems are built too (see the fact sheet). What is mostly NOT built is listed in "Your scope".

## Your scope

Design these seven pieces. For each, give: what the player sees and does (beats, in order), how it works mechanically, what it costs to build (data-only vs new code; reuse the existing systems in the fact sheet wherever you can and say which), [NEW] items it needs, 3 to 5 sample lines, and risks or rule conflicts.

1. **The rogue lab state and its glitches (story.md §7).** How "rogue" is measured (it is not a button: it is how far overdue/out of tolerance instruments are and how much depends on them), how glitches scale, which glitches first, how the spiders react (sulk, stop spinning, silk unlocks degrade, then build where they shouldn't), co-op (rogue is a farm state). Keep it funny first.
2. **The Long Recal and the "Returned to Spec" stamp.** The always-open way back: a multi-day recalibration chain, rebuild the trace, a hard audit with no grace. Ryan dropped "Returned to Spec" as a separate ending; it survives only as a stamp/reward. How long, what steps, how it reads on the phone, what the stamp does.
3. **Certainty Plus and Chet's arc.** BNH buys Chet's outfit (Act II end), "predictive compliance" goes colony-wide, Act III it goes wonky (every instrument it touched overdue at once; airlocks open politely to the wrong side, canteen scale says "approx."), people come to your green-island farm, Vance peels a Certainty Plus sticker as evidence at the master audit, it folds, Chet runs errands. How the player meets it in play, not only in texts.
4. **Jig-2's propose/accept tap (story.md §5).** Jig-2 proposes each reading and waits for the player's accept/reject tap: the human in the loop. Overriding its safety interlock to clear a backlog gets the farm fined. How the tap works, when the robot is wrong on purpose so the tap matters, how it scales to Jig-3.
5. **Sora-7's credential choice (story.md §5).** Late Act IV, the humanoid asks for its own OIRM credential. Sponsor its exam (works without your sign-off) or keep the human-in-the-loop lock. Either way it never calibrates itself. Make the choice meaningful but not punishing, and reversible or not (argue it).
6. **Breeding, the Standard-Bearer and the endings (story.md §9, §11).** How crossing all five alien morphs into one line works mechanically (today there is no breeding code at all), how the four endings are reached and shown (main Silk Standard, Ultimate Breed, Breeder, Spiders Run the Dome), and that the farm runs on after any ending.
7. **Odalys's transfer-request epilogue.** Odalys Brandt (orbital dispatch, signs "Warmly, Dispatch", secretly fixed your bench before the first audit and left a mug ring, never mentioned it) ends with a transfer request she has had in drafts for two years and walks into the lab she once fixed in the dark. How and when it plays, what the player does, what it gives.

Then give:
- **Recommended order and slices:** split your design into small build slices (one job each, ideally 1 to 3 days of work for a coding agent). For each: title, what it adds, data-only or code, and whether it changes the save format or the farm-sync protocol (PROTOCOL Y/N).
- **Open questions for Ryan** (at most 6), each with your recommended answer.
- **Your single best idea** in one sentence.

Format: Markdown, headings per piece. About 3000 to 5000 words. Do not restate the story; build on it. Mark invented names (proposed). Mark numbers [PLACEHOLDER].

## Fact sheet: what the code already has (checked 2026-12-05 against main)

Use these; do not re-invent them. Anything not listed should be treated as not built.

- **Credibility bands**: PROVISIONAL, TRUSTED, ACCREDITED (top). Audits every 5th morning (Vance + AUD-1T), clean-audit streak, fines, repeat-offence counts.
- **One-time grace audit** (`_apply_audit_grace`, `audit_grace_used`): the first audit that would fine you is excused (Odalys's mug ring).
- **Drifting sensors** with intervals, overdue state, guard bands; a cal bench with as-found/as-left logs, traceability chains shown on the phone, uncertainty, TUR; bench mini-games (set the zero, hold the reading, thread the spool). Rover steering is a drifting sensor: drift makes the rover pull to one side (the only drift-driven "glitch" today).
- **Recall**: a standard found bad marks every calibration it touched since a day as "suspect" (`suspect_units`); redone calibrations clear it. Robots that fail trigger a recall.
- **Robots**: one frame ("Trellis"), build/release, program cards (water, collect spool, calibrate, triggers by hour/due), lab-level gates robot_1 (lab 25), robot_2 (35), robot_3 (65), robot_4 (75). A per-robot **safety interlock override** exists; overriding it costs credits at the next audit and blocks the master audit for 7 d. The **Jig-3 self-quarantine** beat exists inside the master audit (out-of-tolerance robot quarantines its own work, credited). There is NO Jig-1/2/3 or Sora-7 naming, NO propose/accept tap.
- **OIRM master audit** (lab 52, needs ACCREDITED, two mornings, four auditors CLADEUS, GEMINID, CHATTERLY-PT, SPACEFLUX-SI), **intrinsic silk standard** contract (lab 56), **Gossamer link** quest, **the Larder** on Phobos (lab 60) and **the First Export** quest, whose reward is Odalys's "Project Sunsetting is cancelled" call. Odalys sends her mug at lab level 99 (cosmetic). Lab levels go to 99 with gates (job board 10, first contract 15, medium lab 20, large lab 45, accredited jobs 45, relay dish 48, gold border 99).
- **Chet** exists only as a quest giver ("Certified in Three Fonts": fix a gauge for Chet's customer) and a job customer. No Certainty Plus, no rogue state, no glitches, no Long Recal, no stamp, no breeding, no endings, no Sora-7, no transfer request.
- **Tarantulas**: 14 species incl. Curlyhair, Cobalt Sentinel, Terracotta Knee, Crystal Weaver, Orbital Silk-Spinner, Basalt Thermal-Vent and others; each has an ideal temperature/humidity band; tanks, molts (a molt pauses when conditions are out of band), optical silk spools slotted into equipment, catching wild spiders, strays. No breeding or crossing.
- **Quests** are data in `data/quests.json` with kinds story/lab/personal/daily, a giver, offer lines and steps. Existing step check types: band, band_at_least, credibility, lab_level, lab_gate, quest_done, quest_points, skill, total_level, count (over logs with filters), counter, flag, state_is, stat_at_least, caught_species, animal_trust_reached, owns_standard, found_blocks, beacons_placed, colony_in_tolerance, silk_stock, relay_spool, larder_stage_at_least, larder_calibrated, larder_crate, master_audit_passed, quest_job, wheels_due, fissures_open, plot_untilled. Phone texts go through one shared phone log (no threads). A new check type or new state means code; new quests using existing checks are data-only.
- **Co-op**: host-authoritative farm sync. Any new saved state or synced state is "PROTOCOL Y" (save validation + sync changes).

## The story outline (docs/story/story.md, verbatim)


*[docs/story/story.md appended here]*
