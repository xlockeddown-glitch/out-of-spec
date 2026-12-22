# What the marmalade is for

*Slice 404, 2026-12-22. **Ryan picked option 1, door grease, plus the crate seal from option 2.** Nothing is built yet. The option names are (proposed), and so are new facts, lines and numbers where marked.*

## What is already true

- Roz's claim office buys the first tank and Bram buys every later drum. Nobody says why he wants it (`docs/decisions.md`, slices 385 and 394).
- A drum's grade is the worse of its stamp error and its cloudy share, the wax pumped outside the green pressure band (`scripts/quest/marmalade_run.gd`). Only the cloudy share describes the wax, so the options say clear or cloudy.
- Nothing is sold off Mars unless its measurements trace to OIRM (`docs/story/story.md`, section 1). Certified silk is the first export to pass (section 3, Act IV).
- **Not found in the repo:** the wax's origin (old water on hot basalt), that it stays soft in the cold, and the grease and airlock pitch. They come from the slice brief.

## The five options

### 1. Door grease (chosen)
Clear wax keeps airlock seals soft, and grease from Earth is expensive. Bram thought everyone knew (proposed).
- **Who needs it:** Bram, then every door in the colony. The first colony widened a seal's tolerance until it passed (`data/colony_ruin_logs.json`).
- **Why grade matters:** cloudy wax carries grit and water, which hold a seal open (proposed).
- **You measure:** a pressure hold. Shut off a fixed space, read absolute pressure and temperature, wait, and read both again. Corrected to one temperature, the drop gives the pressure loss per hour. Turning that into a leak rate also needs the space's volume. A steady gauge offset nearly cancels. A longer hold shrinks the share from reading the gauge, but not the share from drift or temperature changes.
- **What changes:** doors stop hissing, one at a time.
- **Leaves Mars:** only as the seal on the first silk crate.
- **To build:** medium. The dome pressure gauge exists (`data/sensor_drift_config.json`); I found no dome leak to measure.
- **Weak point:** it's the expected answer.

### 2. The honest seal (only the crate seal is chosen)
A dab of clear wax goes over an instrument's trim screw after calibration, stamped with the lab's mark. If the mark is smeared, somebody may have been in there.
- **Who needs it:** you, and Vance, who may only check stickers (`docs/story/story.md`, section 4).
- **Why grade matters:** cloudy wax crumbles by itself and accuses innocent people (proposed).
- **You measure:** as found, trim, as left, then seal again. A whole seal is evidence that nobody turned the screw, not proof, and it says nothing about being in tolerance, so the due date stands.
- **What changes:** orange dots on honest instruments, and none on Certainty Plus's.
- **Leaves Mars:** yes, as the seal on the first silk crate, which Lin already seals.
- **To build:** medium. Each instrument needs a saved seal state.
- **Weak point:** it uses grams, and a drum is about 400 kg (`data/first_barrel.json`).

### 3. The melt point (not chosen)
Clear wax holds a steady temperature while it melts. Sealed in a cell, it gives thermometers a second check point inside their working range.
- **Who needs it:** Lin, and Tibby, whose eight thermometers agreed because all were set from one wrong one (`data/maybe_cases.json`).
- **Why grade matters:** impurities lower the melt and smear the flat part of the curve.
- **You measure:** the melting curve, with a calibrated thermometer. The cell's value traces through that thermometer. Its uncertainty also needs how well the flat part repeats, and how steady it stays over many melts. It's a check standard; the intrinsic standard stays silk.
- **What changes:** the colony's thermometers start to agree for a good reason.
- **Leaves Mars:** later, as a certified cell, after silk.
- **To build:** medium. The bench game has only 0 °C and 100 °C (`scripts/minigames/fixed_points.gd`), and the terrarium thermometer is scaled for 0 °C to 50 °C.
- **Weak point:** natural wax melts over a range, so it needs refining first. It also uses little wax.

### 4. The traveling coat (not chosen)
A jacket of wax soaks up heat as it melts, so a crate stays near one temperature until the wax is gone. Silk travels in a marmalade coat.
- **Who needs it:** Lin and Kestrel, who ship the crates. The Silk-Spinner's band is (14.0 ± 0.8) °C, a placeholder set point (`data/tarantula_species.json`).
- **Why grade matters:** cloudy wax melts over a wider range, so the crate leaves its band early.
- **You measure:** coat mass and hours in band. The band's ± 0.8 °C is only 1.6 times the terrarium thermometer's ± 0.5 °C error limit. You need a better thermometer, or a guard band sized from the measurement's uncertainty, which is not the same thing as that limit.
- **What changes:** crates in orange jackets on the landing pad.
- **Leaves Mars:** yes, around the silk.
- **To build:** large. The Larder quests work without it, and it must never block them.
- **Weak point:** it arrives at lab level 60 (`data/skills.json`), and it needs wax that melts near 14 °C.

### 5. Turnip wax (not chosen)
A thin clear coat keeps the water in a Dust Turnip, as shops on Earth do with rutabagas. Lin is still deciding about the wax (proposed).
- **Who needs it:** Lin and the canteen.
- **Why grade matters:** cloudy wax leaves pinholes and tastes of well (proposed).
- **You measure:** mass loss over several days, coated against uncoated, on one checked scale. The difference must beat its uncertainty.
- **What changes:** shiny turnips in the canteen between harvests.
- **Leaves Mars:** yes, on the crops that share the silk's rocket (`docs/story/story.md`, section 9).
- **To build:** large. I found no crop that ages after harvest.
- **Weak point:** a scale can't show that well wax is safe to eat.

## Side by side

| Option | You measure | Uses whole drums | First seen | Leaves Mars | Size |
|---|---|---|---|---|---|
| 1. Door grease | Pressure loss per hour | Yes | Early | On the silk crate, with the seal | Medium |
| 2. Honest seal | As found, as left | No | Early | On the silk crate | Medium |
| 3. Melt point | Melting curve | No | Middle | After silk | Medium |
| 4. Traveling coat | Hours in band | Yes | Late | Around the silk | Large |
| 5. Turnip wax | Mass loss | Partly | Early | On the crops | Large |

## Decision

**Ryan picked option 1 plus the crate seal from option 2 on 2026-12-22.** Bram buys the wax as door grease. Later, a wax seal goes on the first silk crate, so the wax leaves Mars on the crate and silk stays the first export. Seals over trim screws and options 3, 4 and 5 are not chosen. They stay here for reference.

**First slice (medium):** after your first drum sale to Bram, he asks you to test the dome door. Hold pressure, grease the door, hold again, and compare the two results with their uncertainties. The door stops hissing. One door, one screen, one saved result. The crate seal is a later slice.

## Still open for Ryan

The first slice uses a [PLACEHOLDER] answer for each, so it doesn't wait.

1. Are "old water met hot basalt" and "stays soft in the cold" canon?
2. May wax travel on the Silk-Spinner colony crate, which flies to Phobos before the first silk export?
3. Should cloudy wax do the job badly, or not at all?
4. Who tells the player: Bram, who uses it, or Roz, who sold it without asking (proposed)?
