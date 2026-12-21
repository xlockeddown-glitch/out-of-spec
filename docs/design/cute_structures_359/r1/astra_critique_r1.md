job 1219-093536-ba53 · Everyday_Coding (route_daily_code) · done · 248s

[ai-router: daily_code → tier 0 chatgpt:cli@gpt-6.3-astra (pinned pair incumbent, effort medium, model gpt-6.3-astra)]

# Art direction review — B / Farm machines

**Verdict: 5/10. Iterate before shipping.**

The AFTER pass is slightly friendlier, but it still feels like industrial Minecraft machinery with softened edges. The biggest missing ingredient is **a change in proportions and primary shapes**. The machines need to feel like little manufactured toys.

I inspected the actual comparison PNG in the `s359` worktree and checked the voxel generator.

## Scorecard

| Category | BEFORE | AFTER | Verdict |
|---|---:|---:|---|
| Geometry | 4 | 5 | Some clipped corners, predominantly rectangular construction |
| Appeal | 3 | 5 | More personality, especially the dryer and cistern |
| Colour and lighting | 5 | 4 | Muddier, darker, less vibrant |
| Identity | 4 | 5 | Beginning to develop a shared visual language |
| Readability | 8 | 6 | Extra edge noise and reduced material separation |
| **Overall** | **4.8** | **5.0** | **Marginal improvement** |

## What looks worse than BEFORE?

- **Chiller:** The previously clean, graphic silhouette has become cluttered. Its roof looks chipped, and the cyan display has less visual authority.
- **Solar skid:** The panel has lost its attractive blue colour. It now looks like a dark, corrugated reclining chair.
- **Air dryer:** The mint cylinders are an improvement, but the base looks busier and heavier.
- **Tripod:** The bright red collar has faded into brown. The legs look more fragile and disconnected.
- **Cistern:** The new eyes are promising, but the tank still resembles a shipping container with two dark bolts.
- **Tractor:** Biggest regression. The distinctive orange has become dusty salmon, almost matching the soil. The wheels and roof edges look fuzzier.

The entire AFTER row has a slightly dirty, dark-fringed appearance. The BEFORE row has cleaner colour blocking.

One capture discrepancy: the tripod in B is actually `portable_core_drill`. I also inspected the weather mast in `ba_C_small.png`, which remains quite angular and mechanically busy.

## Numbered fix list for the voxel generator

### 1. Replace nearest-colour remapping with material-based remapping

**Highest priority.** In `tools/voxgen/cute_structures.py`, `remap_color()` currently blends 55% toward the nearest RGB anchor. Dark machinery ends up staying dark, and orange equipment drifts toward the soil palette.

Give equipment explicit material assignments.

| Material | Target colour | Application |
|---|---|---|
| Warm cream | `#FFE4AC` | Main housings, roofs, trim |
| Sage | `#A8BE78` | Tanks, machinery shells |
| Clay | `#CD8065` | Secondary panels, brackets |
| Tangerine | `#FF8748` | Tractor, safety accents |
| Instrument teal | `#4DDFCB` | Lenses, displays, glass |
| Deep blue-teal | `#355E70` | Solar cells |
| Soft ink | `#303447` | Tyres, recesses, joints |
| Honey yellow | `#FFC857` | Lamps, handles, caps |

Target roughly **60% light body, 25% secondary colour, 10% dark mechanical parts, 5% bright accents** on enclosed machines.

Exclude soil and rock anchors from equipment recolouring. Preserve the tractor's saturated orange.

### 2. Generate rounded primary volumes

The current `soften()` approach produces chipped corners. Build rounded shapes directly in the model constructors.

- Width 5–7 voxels → radius 1.
- Width 8–13 voxels → radius 2.
- Width 14–20 voxels → radius 3.
- Larger housings → radius approximately 20% of width.

Use rounded-box and cylindrical primitives. Carry the radius consistently along the whole vertical edge.

Keep rails, axles, thin supports and panel surfaces intact.

### 3. Make everything squatter and chunkier

- Increase enclosure width and depth by 10–15%.
- Reduce tall housing heights by approximately 10%.
- Increase narrow structural members from one voxel to two where space permits.
- Introduce oversized lids, caps and feet.
- Give housings a slight overhanging cream top.

Think **toy appliance, little garden robot, miniature enamel farm equipment**.

### 4. Redesign the eyes

`add_eyes()` currently places two 1×2 ink-coloured marks. At this scale, those read as slots or fasteners.

Use 3×3 stepped circular lenses where space permits.

```text
  ■
 ■●■
  ■
```

- Dark outer rim.
- Teal or honey centre.
- Single cream catchlight.
- Light-coloured surrounding faceplate.
- Position around 60–65% of body height.

Give each machine one intentional focal feature. Avoid scattering tiny decorative voxels everywhere.

### 5. Give each machine a distinctive silhouette

| Machine | Concrete generator change |
|---|---|
| **Chiller** | Rounded cream body, sage lower skirt, two oversized circular roof fans, continuous dark visor with two teal lenses. |
| **Solar skid** | Restore blue-teal cells, cream rounded perimeter frame, orange hinge caps, chunky curved sled feet. Preserve the clean panel grid. |
| **Air dryer** | Two genuinely cylindrical mint bottles with domed cream caps, orange connecting pipe and a central round pressure gauge. |
| **Core drill** | Restore orange collar, enlarge the rounded motor head, thicken tripod legs and add broad rubber feet. |
| **Weather mast** | Cream pole, oversized honey-yellow wind cups, teal sensor lens and rounded sage pedestal. Simplify the stacked bands. |
| **Cistern** | Replace square tank with a barrel-shaped sage cylinder, cream domed lid, orange fill cap, round teal inspection window and small tap. |
| **Tractor** | Restore vivid orange, round the bonnet, add a pill-shaped cream canopy, oversized rear wheels with cream hubs and two large circular headlights. |

### 6. Reduce edge noise

The AFTER models look overprocessed at their actual display size.

- Remove isolated one-voxel protrusions created by corner removal.
- Avoid alternating dark/light strips across every bevel.
- Limit each painted material to three tonal values.
- Inspect the dark doubled edges around the tractor and chiller for rendering or outline artifacts.
- Preserve large uninterrupted painted surfaces.

### 7. Lighten the shadow treatment

- Raise the brightness of shaded body faces by approximately 15–20%.
- Reduce contact-shadow darkness by 20–30%.
- Keep the deepest ink values inside recesses and underneath machines.
- Maintain a clear brightness difference between equipment and terracotta soil.

The current shadows reinforce the heavy industrial feeling.

### 8. Establish a silhouette acceptance test

Render each machine at gameplay size and at 50% scale, alongside the original. Include a flat black silhouette pass.

Require three things before accepting R2:

1. The machine remains identifiable without its colours.
2. Its friendly feature is visible without zooming.
3. Its primary shape looks substantially softer than BEFORE.

## Recommended R2 priority

Start with **cistern, tractor and chiller**. These offer the greatest opportunity to establish the visual language for the entire set.

The cistern should be the benchmark. If it looks like a charming little water barrel with a face, carry that construction language across the other machines.

**Keep the voxels. Lose the cube-first construction.** The cuteness needs to come from the silhouette before the eyes and paint are added.

No files modified.

[ai-router pair] (unlisted) (guarded, challenger read-only) · incumbent chatgpt:cli@gpt-6.3-astra 8.25 vs challenger chatgpt:cli@gpt-6-luna 3.5 · blind judge grok_build:grok-4.7 · winner incumbent
[applied_winner: incumbent · not applied (guarded tier, apply_winner off); patch saved only]
[scorecard: incumbent chatgpt:cli@gpt-6.3-astra (ran gpt-6.3-astra) -> GPT-6.3 Astra 8.25; challenger chatgpt:cli@gpt-6-luna (ran gpt-6-luna) -> gpt-6-luna 3.5]
--- challenger answer ---
I can’t score the image yet: `docs/design/cute_structures_359/r1/ba_B_machines.png` isn’t present in this checkout, and a search found no file with that name. The available design folders include `cute_look_357` and `wayfinding_349`, but not `cute_structures_359`.

Please attach the image or point me to its location; then I can compare the BEFORE and AFTER panels and give you the scored, specific fix list.

[orchestration: slice 1219-093536-ba53 · Grok Bot · reviewer Claude (rotation) · terms pending · deadline 2026-12-26T09:35:36-06:00]
