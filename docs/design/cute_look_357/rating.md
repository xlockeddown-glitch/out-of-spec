# Astra 6.3 rating: round 1 (superseded by round 2 below) (gpt-6.3-astra, router job 1218-230039-6d57)

Rubric from direction.md, target 42/50, none below 7.

| Criterion | Before | After | Delta |
|---|---:|---:|---:|
| Distinctive geometry | 3 | 4 | +1 |
| Character appeal | 5 | 6 | +1 |
| Colour and lighting | 6 | 4 | -2 |
| Environmental identity | 6 | 5 | -1 |
| Readability and humour | 8 | 7 | -1 |
| **Total** | **28** | **26** | **-2** |

Verdict: AFTER slightly worse overall. Operator helmet bevel helps; world is washed out (peach soil on peach surroundings, tunnels lost darkness/glow, terrain over-outlined, tilt-shift imperceptible, proportions not convincing, no ground shadow under operator). Phone unchanged (excellent).

Next changes: (1) restore lighting depth: less lavender ambient, keep contact shadows, darken tunnels; (2) remodel mascots harder (bigger helmet, shorter legs, wider boots, oversized rover tyres, twin lenses); (3) terrain: sage grass and clay-brown soil, no terrain outlines, softer seams.

# Round 2 (shipped in the PR; router job 1218-232413-fc8a, gpt-6.3-astra)

| Criterion | Before | After | Delta |
|---|---:|---:|---:|
| Distinctive geometry | 3 | 4 | +1 |
| Character appeal | 5 | 6 | +1 |
| Colour and lighting | 6 | 7 | +1 |
| Environmental identity | 6 | 6 | 0 |
| Readability and humour | 8 | 8 | 0 |
| **Total** | **28** | **31** | **+3** |

Target 42/50 not reached. Astra: "Keep round 2's lighting. Stop tweaking shaders. The remaining problem is overwhelmingly geometry and silhouette."
Next: (1) make the rover the mascot (oversized rounded tyres, taller shell, twin lenses, zoom farm 20%); (2) finish the astronaut (round limbs, big boots, antenna silhouette, stronger ground contact); (3) break terrain repetition (terracotta soil, half seam contrast, merged irregular rock formations, bevelled corners).

# Round 3 "reshape" (router job 1219-093414-0397, gpt-6.3-astra, pinned)

| Criterion | Before | Round 2 | Round 3 | Delta vs before |
|---|---:|---:|---:|---:|
| Distinctive geometry | 3 | 4 | 6 | +3 |
| Character appeal | 5 | 6 | 7 | +2 |
| Colour and lighting | 6 | 7 | 7 | +1 |
| Environmental identity | 6 | 6 | 6 | 0 |
| Readability and humour | 8 | 8 | 8 | 0 |
| **Total** | **28** | **31** | **34** | **+6** |

Target 42/50 not reached (8 short). Astra: the operator is "genuinely cute now"; the farm is cleaner. Still missing: the rover (stepped bonnet reads as a staircase, eyes compete with roof instruments, smile nearly invisible, a detached grey cube; "still machinery" at gameplay zoom); farm colour patches form a symmetric cross ("ceramic flooring"); Olympus and tunnels are still brick geology.
Next: (1) rebuild the rover with the operator's smooth geometry (rounded shell, cylindrical tyres, huge paired lenses, clear smile; zoom farm 20%); (2) merge terrain into irregular formations and asymmetric soil patches; (3) stronger soft contact shadows under boots and tyres, fix detached parts.

# Round 4 (router job 1219-110507-163d, gpt-6.3-astra, pinned)

| Criterion | Before | Round 3 | Round 4 | Delta vs before |
|---|---:|---:|---:|---:|
| Distinctive geometry | 3 | 6 | 7 | +4 |
| Character appeal | 5 | 7 | 9 | +4 |
| Colour and lighting | 6 | 7 | 8 | +2 |
| Environmental identity | 6 | 6 | 6 | 0 |
| Readability and humour | 8 | 8 | 8 | 0 |
| **Total** | **28** | **34** | **38** | **+10** |

Target 42/50 not reached (4 short; environmental identity still below 7). Astra: "The rover is finally a mascot. The world is still catching up. Keep the mascot designs. Spend the next round on the world."
Still missing: Olympus and tunnels are overwhelmingly brick geology; soil still reads as terracotta bathroom tiles (too clean/geometric); contact shadows nearly invisible, tyres look partly buried; mint instrument overlaps the rover's eye; rover small in the farm composition.
Next: (1) rebuild geology (irregular outcrops, round exposed corners, connected mineral veins); (2) clay-like soil with mottling across tile boundaries, halve seam contrast; (3) zoom farm 20%, move the mint instrument, fix tyre grounding, stronger contact shadows.
Round 4 was built by a Claude Opus 5.5 subagent (router repo_build cannot pin a builder; Grok is not used for visual builds).

# Round 5 (router job 1219-124006-b572, gpt-6.3-astra, pinned)

| Criterion | Before | R3 | R4 | R5 |
|---|---:|---:|---:|---:|
| Distinctive geometry | 3 | 6 | 7 | 7 |
| Character appeal | 5 | 7 | 9 | 9 |
| Colour and lighting | 6 | 7 | 8 | 8 |
| Environmental identity | 6 | 6 | 6 | 7 |
| Readability and humour | 8 | 8 | 8 | 8 |
| **Total** | **28** | **34** | **38** | **39** |

Target 42 not reached (3 short). Still missing: geology still rectangular (veins look painted on paving stones); farm empty with straight seams; surrounding voxel machinery looks older than the rover. Next: break rock silhouettes; art-direct farm perimeter (tufts, pebbles, worn edges); unify machinery with rover's moulded look. "Stop iterating on the rover."
Round 5 built by a Claude Opus subagent. Unlisted: the losing Luna answer scored 42; ignored (pair loser).

# Round 6 (router job 1219-130343-fc0d, gpt-6.3-astra, pinned; built by Astra via repo_build pin)

| Criterion | Before | R3 | R4 | R5 | R6 |
|---|---:|---:|---:|---:|---:|
| Distinctive geometry | 3 | 6 | 7 | 7 | 8 |
| Character appeal | 5 | 7 | 9 | 9 | 9 |
| Colour and lighting | 6 | 7 | 8 | 8 | 8 |
| Environmental identity | 6 | 6 | 6 | 7 | 8 |
| Readability and humour | 8 | 8 | 8 | 8 | 8 |
| **Total** | **28** | **34** | **38** | **39** | **41** |

One point short of 42. Still missing: farm still an empty terracotta chessboard (seams, no tracks or multi-cell patches); dome/tower/lift/tunnel machinery look like the old game (lane 359); Olympus and tunnels share similar rock and checkered floors. Next: remodel machinery; finish farm surface (intermittent seam breaks, tyre tracks, multi-cell clay patches); differentiate biomes (rust strata for Olympus, purple shadows/crystals for tunnels).

# Round 7 (router job 1219-141955-1e9c, gpt-6.3-astra; farm-floor pass built by Astra, tree includes merged lanes 588-590)

| Criterion | Before | R3 | R5 | R6 | R7 |
|---|---:|---:|---:|---:|---:|
| Distinctive geometry | 3 | 6 | 7 | 8 | 9 |
| Character appeal | 5 | 7 | 9 | 9 | 9 |
| Colour and lighting | 6 | 7 | 8 | 8 | 8 |
| Environmental identity | 6 | 6 | 7 | 8 | 8 |
| Readability and humour | 8 | 8 | 8 | 8 | 8 |
| **Total** | **28** | **34** | **39** | **41** | **42** |

Target reached narrowly (Astra's own score; the Luna challenger said 41 and won the blind pair, 8.25 vs 7.0, so treat 42 as borderline). Still missing: farm seams still too continuous and tyre tracks barely register (make curved trails and broad clay stains unmistakable); Olympus and tunnels share geology/floor/light (rust strata vs violet crystal tunnels); lift/gantry/beacon rack still old-game. Next round: environmental art only.
