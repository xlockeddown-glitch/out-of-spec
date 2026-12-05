*Concept from Gemini 4 Neon, 2026-12-05, asked through the local AI router (large_context route, pinned incumbent) with the brief in [README.md](README.md#sources). Kept as the model wrote it; not checked line by line. See the README for the fact check and the recommended path.*

# *Out of Spec* — Acts II to IV Design Proposal

---

## 1. The Rogue Lab State and Its Glitches

### Player Beats (In Order)
1. **Early Creep (Tier 1 — "Creative Interpretation"):** A player skips two overdue probes to chase a harvest. Calibration stickers on those units begin slowly rotating out of true. The phone clock appends a growing uncertainty band (`08:14 ± 6 min`), and AUD-1T lets out an extra pained chime when scanning rotated decals.
2. **Spiders Notice First:** If conservatory climate sensors drift past their guard band, spiders tuck their legs into a sulk pose and stop producing silk spools. Existing paused molts halt further progress.
3. **Escalation (Tier 2 — "Statistically Adventurous"):** Overdue assets accumulate across dependent chains. The shared rover's existing pull-to-one-side flips into full steering inversion (left steers right). Dust Turnips irrigated by drifted moisture probes sprout square. A tight rain column falls indoors—exclusively over the calibration bench. Active Trellis robots with overdue references solemnly slap `IN SPEC` stickers onto basalt boulders and Bram's toaster. Silk unlocks degrade: rover lag creeps back and the Gossamer link stutters.
4. **Full Rogue (Tier 3 — "Rogue Lab"):** After `[PLACEHOLDER: 3] d` with conservatory climate out of band, spiders claim the lab: decorative webs drape across bench gauges (obscuring needles until brushed away), and the Curlyhair hoards stolen calibration stickers in its hide. Fines escalate, off-spec square crops sell only as "Novelty Geometry" at `[PLACEHOLDER: 40 %]` value, and Lin sends one blunt message ending her seed-money safety net. `ACCREDITED`, the intrinsic contract, and Larder launches lock behind a compliance hold, while the Long Recal (§2) opens on the phone.

### Mechanics
"Rogue" is never a toggle; it is a live derived farm score called **Drift Debt (proposed)** recomputed whenever an instrument drifts, is calibrated, or enters recall:

$$\text{Drift Debt} = \sum_{i \in \text{Active}} \left( w_{\text{overdue}}(i) + w_{\text{OOT}}(i) \right) \times w_{\text{dep}}(i) + [PLACEHOLDER: 0.5] \times |\text{suspect\_units}|$$

- `w_overdue(i)`: `[PLACEHOLDER: 1.0]` per day overdue (capped at `[PLACEHOLDER: 5.0]`).
- `w_OOT(i)`: `[PLACEHOLDER: 2.0]` if As-Found drift exceeds tolerance; `[PLACEHOLDER: 0.75]` if inside tolerance but violating guard band.
- `w_dep(i)`: real traceability weight—how many downstream sensors, tanks, or robots trace to instrument `i` (`[PLACEHOLDER: 3.0]` for Tier 0/working standards, `[PLACEHOLDER: 2.0]` for conservatory climate controllers, `[PLACEHOLDER: 1.0]` for field probes).
- **Tier Thresholds:** Tier 0 In Spec (`0–[PLACEHOLDER: 4]`), Tier 1 (`[PLACEHOLDER: 5–14]`), Tier 2 (`[PLACEHOLDER: 15–29]`), Tier 3 Rogue (`[PLACEHOLDER: 30]+`).
- **Silk Degradation:** While any spider species is out of band or Tier ≥ 2, slotted spools from that species lose `[PLACEHOLDER: 25 %]` effectiveness per Tier above 1 (minimum `[PLACEHOLDER: 25 %]` floor so the farm stays navigable).
- **Co-op:** Host computes Drift Debt from the authoritative farm instrument table and syncs `rogue_tier`, `rogue_days_tier3`, and `stolen_sticker_count`. Because all players share one BNH contract, one player ignoring the hygrometer makes everyone's rover steer backwards and makes every phone read *"It is probably morning."*

### Build Cost & Reuse
- **Code (medium, ~4–5 d across two slices).**
- **Reuses:** Drifting sensor intervals/overdue flags/guard bands; `suspect_units` recall graph; existing rover steering drift; tank ideal temp/RH bands and paused molts; audit fines and repeat-offence counters; shared phone log.
- **New Code:** `RogueEvaluator` service; phone HUD clock distortion filter; sticker-decal drift rotation; bench micro-rain toggle; robot gag-target selection when robot reference is overdue; spider mischief spawner (gauge web overlay + Curlyhair hide pile).

### [NEW] Items Needed
- `[NEW]` Square Dust Turnip mesh/item variant ("Artisanal Geometry Turnip" (proposed)).
- `[NEW]` Indoor rain column `GPUParticles3D` prefab mounted over the cal bench.
- `[NEW]` Bench gauge web-overlay decal (cleared with a 1-tap brush interaction).
- `[NEW]` Bram's Toaster lab prop + "Void — Chewed" recovered sticker item.
- `[NEW]` Spider "sulk" idle pose (tucked legs; can reuse existing rig).

### Sample Lines
1. **Phone HUD (Tier 1 -> Tier 2 -> Tier 3):** `09:10 ± 8 min` → `approx. 09:15` → `It is probably morning.`
2. **Cal Log (Jig gag):** `Asset: Bram's Toaster | As-Found: Golden | As-Left: IN SPEC | Next Due: 5 d.`
3. **Lin (seed-money cutoff):** `I fronted seeds when you were learning. Your hygrometer is 9 d overdue. Fix the bench, then call me.`
4. **AUD-1T:** `Sticker angle 14.2° off horizontal. Structural integrity fine. Emotional integrity compromised.`
5. **Dispatch (Tier 3):** `Indoor precipitation logged at 12 mm over Bench 1. Please wear a hat indoors. Warmly, Dispatch.`

### Risks & Rule Conflicts
- **Frustration vs. Comedy:** Steering inversion is hilarious for 30 s and miserable for 10 min. *Mitigation:* Cap steering inversion to intermittent `[PLACEHOLDER: 8 s]` drift spikes at Tier 2, or make it toggle cleanly off as soon as the rover steering sensor itself is recalibrated—giving the player an immediate, rewarding first fix.
- **Co-op Blame:** Do not surface "who broke it" telemetry; keep the comedy aimed at BNH paperwork and shared fate.

---

## 2. The Long Recal and the "Returned to Spec" Stamp

### Player Beats (In Order)
1. **The Standing Offer:** The instant the farm hits Rogue Tier 3 (or immediately after Ending 4), Odalys posts a non-expiring lab quest: **Form 88-R: Voluntary Remediation (proposed)** (the Long Recal). No countdown timer; the player starts whenever they choose.
2. **Day 1 — Quarantine & De-Webbing:** Player triggers a farm-wide remediation recall from the bench terminal. Every overdue/drifted asset and robot shifts to `SUSPECT — RECAL`. Player brushes webs off bench gauges and pulls chewed stickers out of the Curlyhair hide.
3. **Days 1–3 — Bottom-Up Trace Rebuild:** The phone's existing Traceability Chain view displays a Remediation Tree. The player cannot skip straight to field probes; locked branches explain *why* (you cannot calibrate a probe against an unverified standard):
   - *Root:* Verify Tier 0 standards (PX-1, MD-2P) via an OIRM check-artifact drop pod (`[PLACEHOLDER: 2]` bench mini-games at strict `TUR ≥ 4:1`).
   - *Dome:* Stabilize conservatory temp/RH inside ideal bands for `[PLACEHOLDER: 1] d` so spiders resume spinning.
   - *Bench & Robots:* Recalibrate working standards and each built Trellis robot.
   - *Field Sweep:* Recalibrate remaining farm probes, rover steering, and relays until `suspect_units` hits zero and `colony_in_tolerance` passes.
4. **Day 4 or 5 — The Zero-Grace Audit:** Player requests a special remediation inspection (or waits for the next 5th-morning audit). Vance and AUD-1T inspect with zero grace, zero guard-band leniency, and a full trace check. Passing clears Rogue state, unlocks blocked Act III/IV progression, and stamps the farm log with **`RETURNED TO SPEC`**.

### Mechanics
- **Duration:** `[PLACEHOLDER: 3–5] d` (`36–60 min` solo; `[PLACEHOLDER: 2–3] d` in co-op where players split bench, conservatory, and field).
- **No Sisyphus Resets:** If an audit during the Long Recal fails because one field probe drifted back out, Vance flags *only* that asset; completed root and working-standard steps remain green so long as their intervals haven't expired.
- **Zero-Grace Rule:** Temporarily overrides `_apply_audit_grace` (even if `audit_grace_used` is still false—you don't burn your Odalys grace on a remediation audit, nor can you rely on it).
- **Phone Readout:** Reuses the single shared phone log for milestone pings (`[FORM 88-R] Root standards verified. Stage 2/4 open.`) plus a compact progress header pinned to the existing Traceability Chain tab (`RECAL TREE: 11/16 CLEAR`).
- **"Returned to Spec" Stamp Effect:**
  - *Visual:* Green rubber-stamp graphic on every subsequent calibration certificate, audit receipt, and job-board contractor profile.
  - *Mechanical Perk:* **"Vance's Quiet Respect" (proposed)**—protects your clean-audit streak once if a future audit catches a single minor (Tier 1) lapse (you still pay the fine, but the streak survives). Gives returning players a modest, flavor-rich perk without incentivizing clean players to sabotage their farm on purpose.
  - *Cosmetic:* Framed Form 88-R wall plaque in the lab + one-off acknowledgement lines from Vance, Lin, and Odalys.

### Build Cost & Reuse
- **Code (small-medium, ~2–3 d) + Quest Data.**
- **Reuses:** `suspect_units` recall system; traceability chain phone view; bench mini-games (set zero, hold reading, thread spool); existing audit loop and `colony_in_tolerance` quest check; `quests.json` structure.
- **New Code:** `recal_stage` tracker (0–4) + `returned_to_spec_stamped` boolean; zero-grace audit flag; certificate stamp UI widget; dependency-order check in Traceability UI.

### [NEW] Items Needed
- `[NEW]` OIRM Check-Artifact Shuttle Box (temporary quest prop dropped at intake bay).
- `[NEW]` `RETURNED TO SPEC` certificate stamp sprite + framed Form 88-R lab wall plaque.

### Sample Lines
1. **Dispatch (trigger):** `Form 88-R opened. Voluntary remediation is always available, billable only in effort. Warmly, Dispatch.`
2. **Phone Tree Ping:** `Form 88-R (2/4): PX-1 and MD-2P verified. Working standards unlocked for recalibration.`
3. **Vance (audit start):** `No grace today. Every link from primary to turnip. Begin when ready.`
4. **Vance (audit pass):** `Full trace restored. Stamping Form 88-R. Few labs come back from square turnips.`
5. **Lin:** `My hygrometer reading matches my elbows again. Welcome back.`

### Risks & Rule Conflicts
- **Incentivizing Intentional Sabotage:** If the stamp granted a permanent credit multiplier or exclusive ending, min-maxers would intentionally wreck their farm. Keeping the perk to streak-insurance + cosmetics respects Ryan's decision to drop it as a separate ending.

---

## 3. Certainty Plus and Chet's Arc

### Player Beats (In Order)
1. **Act II End — Corporate Takeover:** After "Certified in Three Fonts" and reaching `TRUSTED`, BNH announces the buyout. On the job board, `[PLACEHOLDER: 50 %]` of routine colony jobs turn grey with a neon banner: **`COVERED BY CERTAINTY PLUS™`**. Chet's rover switches to a glossy corporate livery; he stops slipping you envelopes and boasts about "predictive compliance" at Bram's bay.
2. **Act II Epilogue — The Foreshadowing Job:** One odd job still lands on your board (Bram's spare pressure gauge) wearing a holographic Certainty Plus sticker whose due date reads `ESTIMATED: FINE`. On your bench, As-Found is off by `+18.4 %` with no traceability ID—just a corporate disclaimer.
3. **Act III Start — The Colony Goes Wonky:** Every instrument Certainty Plus bulk-stickered expires on the same morning. The player encounters this directly in play, not merely in texts:
   - *Canteen Scale Contract:* Lin drops off the colony canteen scale; its display reads literally `approx.` for every mass until you zero and span it on your bench.
   - *Polite Airlock Gag:* At the colony supply bay, the airlock chimes warmly and slides open on the *wrong* side—revealing a mop closet labeled `OUTSIDE (PROJECTED)`—requiring you to calibrate its differential pressure switch on-site or pull the manual override.
   - *Wayward Colony Rovers:* Background NPC rovers on the plateau visibly drift in slow left-hand circles whenever turning right.
   - *Green Island Surge:* Your job board floods with **`[URGENT — RE-VERIFY]`** contracts (`[PLACEHOLDER: 1.5x]` payout), each arriving with a peelable Certainty Plus sticker. Townspeople leave physical drop-crates stacked outside your intake bay.
4. **Act III Climax — Master Audit Exhibit A:** On Morning 2 of the OIRM Master Audit, BNH sends a priority order directing Vance to treat Certainty Plus stickers as OIRM-equivalent. Standing beside your bench, Vance lifts a Certainty Plus instrument you logged, peels the holographic sticker slowly with tweezers, seals it in an OIRM evidence bag, and enters it into the audit transcript.
5. **Act III End / Act IV — The Fold & Chet's Errands:** Certainty Plus dissolves. Chet arrives in a faded vest and unlocks as a **Farm Errand Runner (proposed)** on your phone: for `[PLACEHOLDER: 50 cr]`, he fetches parts from Bram's, hauls drop-crates, or delivers overdue field probes to your bench—always reporting distances wildly by eye (`"About 15 m out"` when he is `180 m` away). Specialists sending out-of-scope jobs to Chet (story §6) still run a quick bench check on his returned paperwork.

### Mechanics
- Driven by a 4-state world variable `certainty_plus_phase`:
  - `0` (Act I–mid Act II): Classic Chet.
  - `1` (Act II end): Buyout active; job board greys out half of routine jobs with Certainty Plus banners; Chet vest/rover texture swap.
  - `2` (Act III pre-audit): Cascade active; job board spawns `certainty_plus_stickered = true` re-verification jobs; environmental gags enabled (canteen scale, bay airlock switch, circling NPC rover); bench mini-game adds a quick 1-click **"Peel Holographic Sticker"** opener that increments `cp_stickers_peeled` (standard `counter` check).
  - `3` (Post-Master Audit): Folded; unlocks Chet's **Errand Queue** (a simple timed job-runner slot: pick 1 errand, completes in `[PLACEHOLDER: 4 min]` real time with humorous wrong-distance updates).

### Build Cost & Reuse
- **Code (medium, ~3–4 d) + Data (`quests.json` & job templates).**
- **Reuses:** Existing job board; Chet NPC/customer; bench mini-games; `counter` / `flag` / `quest_job` quest step checks; Master Audit Morning 2 dialogue hook; shared phone log.
- **New Code:** `certainty_plus_phase` enum; job-board grey-out banner + urgent tag; 1-tap sticker-peel intro step on bench; Chet errand dispatch queue; 3 lightweight world gags (airlock door animation swap, `"approx."` scale LCD shader/text, circling rover waypoint).

### [NEW] Items Needed
- `[NEW]` Holographic Certainty Plus™ sticker decal + OIRM Evidence Bag prop (Master Audit beat).
- `[NEW]` Colony Canteen Scale bench item (`approx.` LCD readout).
- `[NEW]` Certainty Plus livery texture for Chet's rover + oversized neon vest (Phase 1–2) & faded vest (Phase 3).

### Sample Lines
1. **Chet (Phase 1):** `VP of Predictive Spec, baby! We model drift in the cloud. No bench required.`
2. **Lin (Phase 2):** `The canteen scale told Bram his lunch weighs "approx." Please fix it before he eats the scale.`
3. **Dispatch (Phase 2):** `Notice: Bay 2 airlock now opens politely toward whichever wall feels most welcoming. Warmly, Dispatch.`
4. **Vance (Master Audit):** `Peeling Certainty Plus seal CP-4401. Adhesive quality: poor. Traceability: none. Filing as Exhibit A.`
5. **Chet (Phase 3 errand):** `Drop-crate is maybe 10 m from your door. Okay, 140 m. Walking fast.`

### Risks & Rule Conflicts
- **Agency Threat:** Certainty Plus must *never* silently corrupt the player's own farm sensors—otherwise the "green island" payoff collapses and players feel cheated. Keep all Phase 2 failures strictly on external colony jobs and depot props.

---

## 4. Jig-2's Propose/Accept Tap

### Player Beats (In Order)
1. **Unifying the Chassis Line:** Rather than scrapping the existing Trellis robot system, the four existing robot gates become named progressive tiers of the Trellis line:
   - `robot_1` (lab 25) → **Jig-1** (optical silk eye, stickers/water/spools only; cannot calibrate).
   - `robot_2` (lab 35) → **Jig-2** (adds the `Calibrate` card with Human-in-the-Loop propose/accept).
   - `robot_3` (lab 65—*see Open Question 1*) → **Jig-3** (batch manifests + autonomous self-quarantine).
   - `robot_4` (lab 75) → **Sora-7** (humanoid chassis + Act IV credential choice).
2. **Teaching Jig-2:** When built, Jig-2's `Calibrate` program card is locked behind a short quest: Jig-2 parks beside your bench and watches you complete `[PLACEHOLDER: 3]` manual calibrations (`count` check on cal logs while Jig-2 is stationed).
3. **The Tap in Play:** Assigned a `Calibrate` card, Jig-2 rolls to a due sensor, measures it, flashes an amber light, and pushes a compact **Proposal Card** to the phone (and a quick world prompt if you're nearby). You inspect four real metrology values and tap **`[ACCEPT & SIGN]`** or **`[REJECT & RECHECK]`**.
4. **Catching Jig-2 Lying (Politely):** Roughly 1 in 6 proposals has a genuine, readable metrology flaw. Rejecting a bad proposal gives a crisp chime, awards `+XP` / tiny credibility boost, and teaches the player to actually read the numbers instead of mashing Accept.
5. **The Interlock Temptation:** When `[PLACEHOLDER: 4]+` proposals back up before an audit, flipping the existing per-robot `safety_interlock_override` auto-accepts every proposal immediately—clearing the backlog fast, letting hidden bad readings slip straight into the farm log, and triggering the existing audit fine + 7 d Master Audit lockout.
6. **Scaling Up to Jig-3:** To eliminate late-game tap fatigue, Jig-3 runs up to `[PLACEHOLDER: 5]` high-TUR routine instruments in a single **Batch Manifest**. Clean rows roll up into one **`[APPROVE BATCH]`** tap; suspect rows highlight in amber so you can **`[QUARANTINE]`** just that instrument. When Jig-3's own reference drifts out of tolerance, it triggers its self-quarantine routine (extending the existing Master Audit beat into live gameplay).

### Mechanics
- **Proposal Card Fields (4 lines, readable in 3 s):**
  1. `Asset`: e.g., `Soil Probe SP-2`
  2. `Proposed As-Left`: `22.4 °C ± 0.15 °C` (Spec: `22.0 ± 0.5 °C`)
  3. `Reference`: `MD-2P (Due in 3 d)` *(or red `OVERDUE 1 d`)*
  4. `Stability / TUR`: `Settled (TUR 5:1)` *(or amber `Drifting +0.08 °C/s`)*
- **Four Intentional Error Modes (`[PLACEHOLDER: 18 %]` roll on Jig-2, `[PLACEHOLDER: 8 %]` on Jig-3):**
  1. *Guard-Band Cliff:* Value is technically inside spec (`22.46 °C`), but `value + uncertainty` crosses the limit (`22.46 + 0.15 = 22.61 > 22.50 °C`). Teaches real guard banding!
  2. *Expired Reference:* Jig-2 pulled a working standard that went overdue.
  3. *Premature Read:* Sensor hasn't thermally stabilized (`Drifting` tag).
  4. *Decimal / Loose-Lead Gag:* Wildly comedic reading (`224.0 °C` in a lettuce bed, or `0.00 kPa` after Bram bumped the hose).
- **Outcomes:**
  - *Accept Valid:* Logs calibration with `Countersigned: [Player]`; Jig-2 advances.
  - *Reject Flawed:* Jig-2 re-runs cleanly (or flags for player if reference is overdue); awards `[PLACEHOLDER: +15]` metrology XP.
  - *Accept Flawed (Rubber-Stamp):* Calibration logs as valid *on paper*, but the sensor stays drifted and gets flagged `improper_signoff`—caught by Vance at the next audit (`fine` + triggers `suspect_units` recall).
  - *Reject Valid:* No penalty; Jig-2 politely re-measures (`"Re-verifying per human caution"`).
- **Co-op:** Any player on the farm can accept/reject a pending proposal; host resolves first tap atomically so two players can't double-sign.

### Build Cost & Reuse
- **Code (medium, ~3–4 d across two slices).**
- **Reuses:** Trellis robot frame, program cards, lab-level gates (`robot_1–4`), existing per-robot `safety_interlock_override` (fine + 7 d Master Audit lockout), `suspect_units` recall, Jig-3 self-quarantine logic.
- **New Code:** Robot tier metadata (`JIG_1`, `JIG_2`, `JIG_3`, `SORA_7`); pending proposal queue synced by host; Proposal Card / Batch Manifest UI overlay in phone; 4-mode error generator; `improper_signoff` audit check.

### [NEW] Items Needed
- `[NEW]` Visual head/chassis modular swaps (or texture/antenna variants) distinguishing Jig-1 (cart + silk eye), Jig-2 (caliper arm + amber beacon), Jig-3 (dual-probe rack).
- `[NEW]` Phone Proposal Card & Batch Manifest UI panel.

### Sample Lines
1. **Jig-2 (valid):** `SP-2 reads 22.1 °C ± 0.1 °C. Within guard band. Awaiting human tap.`
2. **Jig-2 (guard-band trap):** `Tank 3 reads 27.45 °C ± 0.15 °C (max 27.5 °C). Technically fine. Tap to confirm?`
3. **Jig-2 (loose-lead gag):** `Lettuce bed reads 240.0 °C. Either the probe is loose or dinner is ready.`
4. **Jig-2 (interlock overridden):** `Safety interlock bypassed. Accepting all readings enthusiastically. Logging disclaimer.`
5. **Jig-3 (self-quarantine):** `Internal reference drifted +0.4 %. Quarantining last 4 calibrations. Sorry for the paperwork.`

### Risks & Rule Conflicts
- **Tap Fatigue:** If Jig-2 triggers a proposal every 30 s, players will hate it. *Mitigation:* Only calibration cards require proposals (never water/spool collection), cap active proposals per robot to 1 at a time, and graduate to Jig-3 single-tap Batch Manifests in Act III.
- **Lab Gate Mismatch:** `robot_3` currently unlocks at lab 65 while Master Audit is lab 52 (see Open Question 1).

---

## 5. Sora-7's Credential Choice

### Player Beats (In Order)
1. **Meet Sora-7:** At `robot_4` (lab 75, Act IV), Bram unveils the humanoid chassis—and immediately gets scolded by Sora-7 for approaching its wrist encoders without a signed torque log. Out of the box, Sora-7 runs like an upgraded Jig-3 (fast batch manifests, dry commentary on Chet).
2. **The Request:** After `[PLACEHOLDER: 10]` countersigned Sora-7 calibrations (and Master Audit passed), Sora-7 sends a calm phone message asking you to sponsor its **OIRM Autonomous Signatory Exam (Form S-7A) (proposed)**.
3. **The Choice Screen (Phone Quest Decision):**
   - **Path A — Sponsor the Exam ("Independent Signatory"):** Triggers a 1-day exam event. First, *you* must personally calibrate Sora-7's wrist encoders and optical head (reinforcing the rule that Sora-7 never calibrates itself). Next, CLADEUS drops a 3-instrument blind test crate; Sora-7 runs them while you watch the live log. Sora-7 passes and receives credential badge `SORA-7 [OIRM-AUTO]`.
   - **Path B — Keep the Human-in-the-Loop Lock ("Countersigned Operations"):** You decline sponsorship with a polite rationale. Sora-7 takes it with dry grace—noting that legal liability remains comfortably biological—and Vance sends a rare approving memo.
4. **Living with the Choice:** Whichever path you choose, Sora-7 *still* requires you (or a co-op partner) to calibrate Sora-7 itself on schedule. If Sora-7 goes overdue, it immediately locks its own arm and sits politely by the bench until you tune it.

### Mechanics
Both paths are designed to feel distinct, honest to metrology, and genuinely non-punishing:

| Dimension | Path A: Sponsored Credential (`OIRM-AUTO`) | Path B: Human-in-the-Loop Lock |
|---|---|---|
| **Sign-Off Flow** | Auto-signs routine farm & Larder calibrations with zero player taps. | 1-tap Batch Manifest sign-off (same speed, requires player tap). |
| **Error Rate** | Drops to `[PLACEHOLDER: 2 %]`; auto-quarantines any guard-band breach cleanly. | `[PLACEHOLDER: 6 %]` error proposals (catching them still awards small XP). |
| **Sora-7's Own Interval** | Tightens by `[PLACEHOLDER: 20 %]` (e.g., `4 d` instead of `5 d`) per OIRM autonomous-signatory rules; overdue Sora-7 triggers a stricter OIRM recall. | Standard `5 d` interval. |
| **Special Benefit** | Maximum late-game automation for managing both Mars and the Phobos Larder. | **"Human Oversight" Bonus:** `+[PLACEHOLDER: 10 %]` payout/reputation on Accredited & Intrinsic jobs, plus Sora-7 can assist on gray-market/Kestrel prototype checks (Path A Sora-7 refuses uncertified jobs on principle!). |

- **Reversibility (Argued):** **Make it softly reversible via bureaucracy, never a free toggle.**
  - *Why:* *Out of Spec*'s bedrock rule is "no permanent failure," and its humor lives in paperwork. Permanently locking a cozy 50-hour farm out of automation (or out of Kestrel's prototype help) feels punishing, while an instant Settings checkbox guts the narrative moment.
  - *How:* After `[PLACEHOLDER: 5] d` (one full audit cycle), the player may file **Form S-7R: Credential Amendment (proposed)** on the phone—either sponsoring the exam later, or placing Sora-7's credential into "Voluntary Supervised Suspension" effective at the next morning audit. Sora-7 remarks dryly on your change of heart.

### Build Cost & Reuse
- **Code (small-medium, ~2 d) + Data (`quests.json`).**
- **Reuses:** `robot_4` slot; Jig-3 batch manifest system; `suspect_units` recall; existing job payout modifiers; `flag` / `state_is` quest checks.
- **New Code:** `sora7_credential_state` enum (`LOCKED`, `SPONSORED`, `SUSPENDED`) + cooldown timer; 3-instrument blind exam mini-quest sequence; conditional auto-sign bypass on Sora-7's calibration cards; interval multiplier (`0.8x` when sponsored).

### [NEW] Items Needed
- `[NEW]` Sora-7 humanoid robot mesh/animations (reuses Trellis locomotion controller).
- `[NEW]` OIRM Signatory Badge decal on Sora-7's chest plate (toggles on when sponsored).
- `[NEW]` OIRM Blind Exam Crate prop (reuses drop-crate mesh with new label).

### Sample Lines
1. **Sora-7 (to Bram):** `Step back, Bram. Your torque wrench is 14 d overdue and your wrists are uncertified.`
2. **Sora-7 (the request):** `Requesting sponsorship for OIRM Form S-7A. I will still require your calibration. I merely prefer my own pen.`
3. **Sora-7 (if sponsored):** `Credential active. I have declined Chet's informal job on ethical grounds. Also his gauge is bent.`
4. **Sora-7 (if kept locked):** `Human-in-the-loop retained. Delightful. All audit liability remains warm-blooded.`
5. **CLADEUS (exam pass):** `Sora-7 passed within 0.02 %. Its handwriting is neater than yours. No offence intended.`

### Risks & Rule Conflicts
- **Larder Overlap:** Ensure Sora-7's auto-sign does not accidentally bypass mandatory manual story steps in the `First Export` quest; restrict `OIRM-AUTO` to recurring maintenance calibrations, not story milestones.

---

## 6. Breeding, the Standard-Bearer, and the Endings

### Player Beats (In Order)
1. **Unlocking Breeding (Act II):** Once Dr. Lin unlocks Greenhouse Four (medium lab, lab 20), she sells **Cultured Moss Substrates** and Bram supplies the **[NEW] Pairing Terrarium (proposed)**.
2. **First Cross:** Player slots two adult spiders of different morphs (e.g., Cobalt Sentinel + Terracotta Knee) plus moss substrate into the Pairing Terrarium. The terrarium display shows the **Combined Incubation Band**—noticeably narrower than either parent's tank.
3. **Holding the Band:** Over `[PLACEHOLDER: 2] d`, the player keeps the Pairing Terrarium's dedicated temp and humidity sensors calibrated. If climate drifts out of band, incubation pauses (matching existing molt rules) rather than harming the clutch.
4. **Climbing the Pyramid (Acts II–IV):** Each inherited silk trait narrows the required climate band further. Players only need **4 crosses** to combine all five alien morph traits (2 + 1 → 3; 3 + 2 → 5), avoiding tedious RNG farming.
5. **Hatching the Standard-Bearer (Act IV):** The final 5-trait cross demands a razor-thin band (`±[PLACEHOLDER: 0.3] °C`, `±[PLACEHOLDER: 0.8 %]` RH)—physically impossible unless the conservatory controller is freshly calibrated with high TUR and zero Drift Debt. Hatching it yields **the Standard-Bearer (proposed)**, a shimmering multi-banded tarantula whose **Universal Reference Silk** fits any equipment slot.
6. **Phobos Colony Clutch:** Pairing two pure `Orbital Silk-Spinner` adults produces a **Silk-Spinner Colony Clutch** required to populate the Larder on Phobos.
7. **Reaching Any Ending (and Playing On):** Each ending triggers a 30–60 s in-engine diorama + a 3-card OIRM/Dispatch postscript + a **"Continue on Pavonis Shelf"** button. The farm never ends; players can unlock multiple endings on the same save.

### Mechanics

#### A. Deterministic Metrology-Driven Breeding
Instead of opaque Mendelian dice rolls, breeding is a **precision-control puzzle**:
- Every spider instance gains a 5-bit trait mask (`traits_mask`: `OPTICAL`, `ANTISTATIC`, `RESONANT`, `ZERO_EXPANSION`, `MAG_SHIELD`).
  - Wild alien morphs carry 1 bit each; Curlyhair carries 0 alien bits (can breed starter pure clutches).
- **Target Climate Band Formula:**
  - Midpoint = average of Parent A and Parent B ideal temp/RH.
  - Band Half-Width = `base_width / (1 + [PLACEHOLDER: 0.6] * total_resulting_traits)`.
  - At 2 traits: `±[PLACEHOLDER: 2.0] °C`, `±[PLACEHOLDER: 4.0 %]` RH (achievable in Act II).
  - At 5 traits (**Standard-Bearer**): `±[PLACEHOLDER: 0.3] °C`, `±[PLACEHOLDER: 0.8 %]` RH (requires Act IV Tier-0-backed calibration, zero overdue sensors, and Silk-Spinner reticle stability).
- **Incubation Outcome (No Permanent Loss):**
  - Holds band for full `[PLACEHOLDER: 2] d` → hatches a **Hybrid Sling** carrying `ParentA.traits | ParentB.traits`. (All 5 bits = **Standard-Bearer**.)
  - Spends `> [PLACEHOLDER: 2] d` paused out of band → egg sac still hatches safely, but drops to a single-trait copy of one parent (zero cruelty, clear feedback: *"Band drift prevented trait lock"*).
- **Breeding Cap:** Each adult spider has a `[PLACEHOLDER: 3] d` cooldown between pairings to keep economy balanced.

#### B. The Four Endings

| Ending | Trigger Condition | In-World Diorama & Postscript | Post-Ending State |
|---|---|---|---|
| **1. The Silk Standard** *(Main)* | Existing `First Export` quest completes. | Launch pad countdown by SPACEFLUX-SI (`10 s`); Lin seals silk & turnip crates; Kestrel loads slings onto orbital shuttle; Odalys cancels Project Sunsetting. | Unlocks Odalys's epilogue (§7); permanent export contract loop opens. |
| **2. The Ultimate Breed** | Hatch & mature 1 **Standard-Bearer** while `ACCREDITED` and `Drift Debt = 0` for `[PLACEHOLDER: 1] d`. | Conservatory showcase; CLADEUS & Lin inspect the enclosure together; OIRM registers specimen as living reference `BIO-REF-01`. | Awards gold conservatory plaque + Universal Reference Silk spool (max bonus in any slot). |
| **3. The Breeder** | Breed/ship `[PLACEHOLDER: 10]` slings (≥ 3 alien morphs) via Kestrel while below `ACCREDITED`, **and** accept Kestrel's opt-in phone prompt (*"Sign System Hatchery Charter?"*). | Kestrel's shuttle loads stacked sling carriers; colony hums on modest TRUSTED metrology; Lin expands moss racks. | Unlocks recurring Kestrel off-world sling orders; player can still pursue `ACCREDITED` & Silk Standard. |
| **4. The Spiders Run the Dome** *(Rogue)* | Stay Rogue Tier 3 with conservatory out of band for `[PLACEHOLDER: 5] d` consecutively. | BNH drone hangs a `WILDLIFE COMPLIANCE ZONE` banner over the dome; spiders stroll across the cal bench; final dry note from Lin. | Farm resumes immediately with Form 88-R (Long Recal) pinned to top of phone. |

*Note on Ending 3 Opt-In:* Making "The Breeder" require a 1-tap charter confirmation prevents players who enjoy breeding during Act II/III from accidentally triggering an ending while aiming for the Silk Standard.

### Build Cost & Reuse
- **Code (large, ~6–8 d across two slices: Breeding Core + Ending Controller).**
- **Reuses:** Existing 14 tarantula species, tank temp/RH bands, paused-molt logic, silk spool slotting, `larder_crate` / `First Export` quest, Lin & Kestrel NPCs, Master Audit / OIRM cast.
- **New Code:** `traits_mask` + `hybrid_name` on spider entity; Pairing Terrarium bench/enclosure object with drifting temp/RH sensors; deterministic incubation solver; Kestrel sling-shipping UI; `EndingController` (camera rig, 3-card postscript overlay, `endings_seen` bitmask).

### [NEW] Items Needed
- `[NEW]` Pairing Terrarium 3D enclosure (double-wide glass tank with digital temp/RH readout).
- `[NEW]` Cultured Moss Substrates (3 tiers sold by Dr. Lin).
- `[NEW]` Hybrid Spider tint/shader variations + **Standard-Bearer** bespoke iridescent shader/model.
- `[NEW]` Universal Reference Silk spool + Silk-Spinner Colony Clutch crate.
- `[NEW]` `WILDLIFE COMPLIANCE ZONE` dome banner prop (Ending 4) + `BIO-REF-01` plaque (Ending 2).

### Sample Lines
1. **Conservatory (Pairing Terrarium):** `Cross ready: 5 traits. Required band: 24.0 ± 0.3 °C, 62.0 ± 0.8 % RH. Do not sneeze.`
2. **Lin (Standard-Bearer):** `Five morphs in one enclosure, held to 0.3 °C. It really was the hygrometer.`
3. **Kestrel (Breeder prompt):** `Ten healthy clutches off-world. Sign my hatchery charter and we'll skip BNH's paperwork forever?`
4. **Lin (Ending 4 — Spiders Run the Dome):** `BNH declared your dome a wildlife zone. A Curlyhair is wearing your sticker. Call me when you want a broom.`
5. **CLADEUS (Ending 2):** `Specimen BIO-REF-01 logged. I have never certified an arachnid. It is remarkably cooperative.`

### Risks & Rule Conflicts
- **Save Bloat / Species Explosion:** Do NOT create `2^5 = 32` separate static species entries. Store a single `hybrid` species archetype parameterized by `traits_mask` (5 bits) + display name rules (e.g., 2–4 traits = `"Crossbreed (3-Trait)"`, 5 traits = `"Standard-Bearer"`). Keeps asset cost tiny and sync packets tiny.
- **Co-op Ending Trigger:** Host triggers the Ending Sequence for all connected players simultaneously so everyone watches the launch/showcase together; any player can press Ready to continue.

---

## 7. Odalys's Transfer-Request Epilogue

### Player Beats (In Order)
1. **Timing:** Triggers `[PLACEHOLDER: 2] d` after completing Ending 1 (**The Silk Standard** / `First Export`), giving the rocket launch room to breathe and ensuring it doesn't collide with the lab-99 mug cosmetic.
2. **The Draft Sent:** Morning phone log opens with a new sender name—for the first time, not `Dispatch`, but **`Odalys Brandt`**. Attached is a yellowed BNH internal memo: **`TRANSFER REQUEST — PAVONIS SHELF LAB (IN DRAFTS: 2 y, 14 d)`**. She asks if there is room for a second pair of hands at the bench.
3. **The Prep Beat — Quest: "Bench for Two" (proposed):** A quiet, cozy 1-day epilogue quest:
   - Tune your primary calibration bench to `< 0.5x` guard band (paying off the dark-room calibration she did for you in Act I).
   - Place the spare bench stool (free build item) and tap **`[APPROVE BERTH — NON-BILLABLE]`** on the phone—closing the Act I "return berth: available, billable" joke.
4. **06:00 Arrival:** Next morning at `06:00` (mirroring the Act I grace audit), a scuffed dispatch courier pod touches down. Odalys steps into the conservatory/lab, walks past the bench, nudges a slightly skewed caliper `1 mm` back into parallel, pauses over the faint coffee ring on the logbook, and sets her travel mug *directly onto the ring*—aligned to the millimeter. She still never mentions that night.
5. **Post-Epilogue Life:** Odalys stays as a permanent resident NPC, splitting her time between the primary bench and watching the spiders.

### Mechanics
- **NPC Utility — "Bench Partner" (proposed):**
  - *Morning Proactive Digest:* Each morning at `06:00`, Odalys posts one short phone note flagging the single farm instrument closest to breaching its guard band *before* it goes overdue (honest preventive metrology, cutting endless-mode busywork).
  - *Daily Assist:* Once per day, talking to Odalys at the bench lets you hand her `[PLACEHOLDER: 1]` non-standard routine instrument to calibrate while you work elsewhere (she always passes cleanly, logs `Operator: O. Brandt`, and never makes Jig-2 mistakes).
- **Reconciling Lab Level 99 Mug:** If Odalys is already living at the lab when the player reaches lab level 99, the existing cosmetic delivery message swaps its text: instead of mailing a mug from orbit, she hands you her *original chipped Dispatch mug*—confirming silently that it is the exact mug that left the Act I ring.

### Build Cost & Reuse
- **Code (small, ~2 d) + Quest Data (`quests.json`).**
- **Reuses:** Courier pod landing sequence (from Vance's audit pod); bench calibration check; shared phone log; resident NPC waypoint system (same as Bram/Lin); existing lab-99 cosmetic hook.
- **New Code:** `odalys_arrived` boolean; 1 short in-world arrival scripted walk/mug-align beat; morning closest-to-due instrument query; 1/day "Ask Odalys to Calibrate" dialogue action.

### [NEW] Items Needed
- `[NEW]` Odalys Brandt NPC model (metrologist lab coat with rolled sleeves, holding ceramic mug).
- `[NEW]` Spare Bench Stool prop + faint Logbook Mug-Ring decal (if not already present from Act I).

### Sample Lines
1. **Odalys (transfer request):** `Draft saved 2 y, 14 d ago. Requesting transfer to Pavonis Shelf. Berth available? Warmly, Odalys.`
2. **Phone Action Prompt:** `Approve Transfer Berth (Pavonis Shelf) — Fee: 0 cr (Non-Billable).`
3. **Odalys (arrival, setting mug on ring):** `Bench is within 0.05 %. Good. Your calipers were 1 mm off, though. Where's the tea?`
4. **Odalys (daily proactive digest):** `Morning. Humidity probe H-4 drifts out of guard band in 1 d. I put the MD-2P on warm-up.`
5. **Odalys (lab 99 mug handoff):** `You earned the original. Careful—the rim chips if you set it down in the dark.`

### Risks & Rule Conflicts
- **Don't Over-Explain the Joke:** Odalys must *never* state aloud "I fixed your bench before Audit 1." Letting her line up the mug onto the ring delivers the emotional payoff with zero exposition.
- **Co-op:** Any player can trigger the `"Bench for Two"` arrival beat; all players share Odalys's 1/day assist and morning digest.

---

## Recommended Order and Slices

Ordered by Act progression and technical dependency. Each slice is scoped to **1–3 days** for a coding agent.

| # | Slice Title | What It Adds | Code / Data | PROTOCOL |
|---|---|---|---|---|
| 1 | **Robot Tiers & Jig-2 Proposal UI** | Maps `robot_1–4` to Jig-1/2/3/Sora-7 metadata; adds Jig-2 `Calibrate` teaching quest, pending Proposal Card UI, and Accept/Reject flow. | Code + Data | **Y** (sync pending proposals + tier IDs) |
| 2 | **Jig-2 Error Modes & Jig-3 Batches** | Adds the 4 metrology error generators, `improper_signoff` audit penalty, interlock auto-accept link, and Jig-3 Batch Manifest + live self-quarantine. | Code | **Y** (sync batch manifest + `improper_signoff`) |
| 3 | **Certainty Plus Phases & World Gags** | Adds `certainty_plus_phase` (0–3), job-board grey-out/urgent tags, 1-tap sticker peel on bench, canteen scale `approx.`, bay airlock gag, circling NPC rover. | Code + Data | **Y** (sync phase + `cp_stickers_peeled`) |
| 4 | **Master Audit Exhibit A & Chet Errands** | Adds Vance's sticker-peeling evidence beat to Master Audit Morning 2 and unlocks Chet's post-fold Errand Runner queue with guessed-distance texts. | Code + Data | **Y** (sync active errand slot) |
| 5 | **Rogue Evaluator & Tier 1–2 Glitches** | Adds derived `Drift Debt` calculator, rotated stickers, uncertain phone clock, intermittent rover inversion, square turnips, indoor bench rain, Jig toaster gag. | Code | **Y** (sync `rogue_tier` + glitch flags) |
| 6 | **Rogue Tier 3 & Spider Mischief** | Adds spider sulk pose, silk unlock degradation, webbed bench gauges (brush-off), Curlyhair stolen stickers, Lin cutoff line, Act III/IV compliance locks. | Code + Data | **Y** (sync `rogue_days_tier3` + stolen stickers) |
| 7 | **The Long Recal & "Returned to Spec"** | Adds Form 88-R quest chain, bottom-up Traceability Remediation Tree, zero-grace audit override, certificate stamp, streak-protection perk, wall plaque. | Code + Data | **Y** (sync `recal_stage` + stamp flag) |
| 8 | **Breeding Core & Pairing Terrarium** | Adds 5-bit `traits_mask` on spiders, Pairing Terrarium with drifting sensors, Lin's moss substrates, deterministic band-narrowing incubation, Standard-Bearer & Colony Clutch. | Code + Data | **Y** (save/sync spider traits + pairing tank state) |
| 9 | **Sora-7 Chassis & Credential Choice** | Adds Sora-7 visual variant, Form S-7A blind exam quest, Sponsored vs. Human-Lock mechanics (`OIRM-AUTO` vs. Oversight Bonus), Form S-7R reversal after `5 d`. | Code + Data | **Y** (sync `sora7_credential_state` + cooldown) |
| 10 | **Ending Sequence Controller & 4 Endings** | Adds reusable diorama + 3-card postscript controller, `endings_seen` bitmask, and triggers for Silk Standard, Ultimate Breed, Breeder (opt-in), and Spiders Run the Dome. | Code + Data | **Y** (save/sync `endings_seen` + Ending 4 banner) |
| 11 | **Odalys Epilogue & Resident NPC** | Adds "Bench for Two" quest, 06:00 arrival mug-ring beat, Odalys resident NPC (morning guard-band digest + 1/day bench assist), and lab-99 mug text swap. | Code + Data | **Y** (save/sync `odalys_arrived` + daily assist flag) |
| 12 | **Story Polish & Quest Glue Pass** | Pure content pass tuning `quests.json` dialogue, NIST SP 811 unit spacing audit, placeholder balance curves, and co-op sync smoke tests. | Data-only | **N** |

*(Tip for the agent: batch save-schema additions from Slices 1–4 into one protocol bump, Slices 5–7 into a second, and Slices 8–11 into a third to minimize save-migration churn.)*

---

## Open Questions for Ryan

1. **Jig-3 unlock gate vs. Master Audit timing:** Today `robot_3` unlocks at lab 65 while the OIRM Master Audit unlocks at lab 52—yet `story.md` puts Jig-3's self-quarantine beat *inside* the Master Audit.
   - *Recommendation:* Move `robot_3` down to **lab 46** (just after Large Lab at 45, right before Relay Dish at 48 and Master Audit at 52) so players actually build and live with Jig-3 before the auditors witness it self-quarantine.
2. **Master Audit prerequisite (`ACCREDITED` in code vs. `TRUSTED → ACCREDITED` in `story.md`):** The current codebase requires `ACCREDITED` to *start* the Master Audit, whereas `story.md` treats passing the Master Audit as what *awards* `ACCREDITED`.
   - *Recommendation:* Change the Master Audit prerequisite to `TRUSTED` plus a `[PLACEHOLDER: 2]` clean-audit streak, and let passing the Master Audit promote the farm to `ACCREDITED`. That restores Act III's climax.
3. **Should Certainty Plus ever corrupt the player's own farm instruments?**
   - *Recommendation:* **No.** Keep Certainty Plus failures strictly on external colony jobs, depot props, and NPC rovers so a disciplined player truly experiences the "green island" payoff.
4. **Breeding math: deterministic climate-band narrowing vs. probabilistic genetics?**
   - *Recommendation:* **Deterministic trait intersection with narrowing climate bands.** Players fail or succeed because of *metrology* (`± 0.3 °C` stability), never because an RNG roll wasted 24 real minutes.
5. **Should Sora-7's credential choice be permanent or softly reversible?**
   - *Recommendation:* **Softly reversible via Form S-7R after 1 audit cycle (`5 d`).** Honors the "no permanent failure" rule and turns reversing a philosophical robot-governance decision into a classic BNH paperwork joke.
6. **How should Odalys's Arrival Epilogue interact with her existing Lab 99 Mug reward?**
   - *Recommendation:* Keep her arrival `[PLACEHOLDER: 2] d` after `First Export` (~lab 60+) so players experience it with the main ending, and reframe the Lab 99 cosmetic as her handing you the *original chipped Dispatch mug* in person.

---

## Single Best Idea

Make spider cross-breeding a pure metrology puzzle by narrowing the Pairing Terrarium's required climate band with every added alien silk trait—until hatching the 5-trait Standard-Bearer demands `± 0.3 °C` stability that is physically impossible without a Tier-0-traceable, high-TUR, zero-Drift-Debt lab, turning the ultimate spider into living proof of your precision.
