# 358 cute creatures

Cute redraws (0.05 m voxels, half-scale GLB root so world size is unchanged) of hen, goat, rabbit and live tarantula in `assets/voxels_cute/`.
`wild_animals.gd` now routes through `CuteLook.model_path`, so OFF is unchanged.
Regenerate: `python tools/voxgen/gen_cute_sheets.py && python tools/voxgen/build_cute_creatures.py`.
Close-up: `tools/cute_creature_closeup.gd` -> `before.png` / `after.png`.

## Rating (creatures only, Astra rubric /50, target 42)
Round 2, **Astra 6.3 (router job 1219-105832-c291, pinned pair incumbent gpt-6.3-astra): BEFORE 25, AFTER 40.**
Geometry 3->7, appeal 4->9, colour 6->8, identity 5->8, readability 7->8. Misses 42 by 2; no criterion below 7.
Astra next pass is subtractive: fewer micro-blocks (goat wool, hen forehead), tapered rounded rabbit ears with pink inside, continuous horns, wider tarantula leg fan, softer contact shadows.
Round 1 (stand-ins, not Astra): Grok 4.7 19->31, Fable 5.2 20->35.

## Still missing
- Cobalt/redknee/brazilian/curlyhair tarantula rigs not redone; no models for Banded Regolith Runner or crew (left alone by request).
- Astra's subtractive polish list above.

## Round 3 (Astra 6.3, job 1219-121839-896e)
- Four creatures: 25 -> 41/50 (geometry 8, appeal 9, colour 8, identity 8, readability 8). Target 42 missed by one.
- Five spiders (tarantula, curlyhair, redknee, brazilian black, cobalt rig at 4x): 22 -> 38/50.
- Changes: tapered rabbit ears with pink insides, smoother goat horns, simpler hen comb, wider spider leg fan, cute redraws of curlyhair, redknee, brazilian black and the cobalt rig parts (`before_spiders.png` / `after_spiders.png`).
- Still missing (Astra): fewer micro-blocks on goat wool and hen forehead, rounded rabbit-ear tips, distinct silhouettes for curlyhair (fluffier) and brazilian (smoother, darker), cobalt face and cyan accents, contact shadows (357's code).

## Round 4 (built by Astra 6.3 via router pin; scored by Astra, job 1219-130131-76d6)
- Four creatures: 42/50 (PASS; geometry 9, appeal 9, colour 8, identity 7, readability 9).
- Five spiders: 41/50 (geometry 8, appeal 9, colour 9, identity 7, readability 8), one short.
- Still missing: sharper spider silhouettes (shaggier curlyhair, domed Brazilian back, angular redknee), facial contrast on Brazilian/tarantula muzzles, cobalt cyan concentrated at the eyes, soft contact shadows (357's code), more spacing in the lineup.
