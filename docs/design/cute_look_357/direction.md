# Cute look test: Astra 6.3 critique and direction

Author: GPT-6.3 Astra (Codex `gpt-6.3-astra`, pinned through the AI router, router job 1218-224548-15fc). It looked at the five PNGs in `before/` (farm, Olympus, tunnels, operator close-up, phone). Text below is Astra's, lightly trimmed.

## A. Critique

- **04 operator:** the biggest Minecraft offender. Cubic head, rectangular limbs, rigid posture. The backpack and antenna are already adorable.
- **01 soil:** repeating high-contrast square flecks, identical tiles, deep black seams. "A chocolate wafer."
- **01 rover:** promising orange body, dark wheels and sensors, but reads as a lawnmower. It should be the mascot.
- **02 Olympus:** grey checkerboard, scattered orange pixels and square terraces look like a procedural test map.
- **03 tunnels:** strongest identity (mint crystals, broken lift, beacon rack, yellow safety details). The rocks are still bricks.
- **All world shots:** machinery, people, dirt and geology share razor-sharp 90 degree corners, so nothing reads cuddly versus excavated.
- **Lighting:** serviceable but joyless. Dark undersides, flat tops, grainy shadows. Keep the contact shadows.
- **05 phone:** already the art director (cream casing, orange trim, navy screen, mint telemetry). Bring that personality into the world.

## B. Direction: "the world's most overengineered toy farm"

Miniature injection-moulded scientific equipment, soft clay terrain, a little astronaut who takes calibration very seriously.

**Geometry:** bevel exposed convex edges only. Radius 0.10-0.14 voxel on machinery, 0.16-0.20 on helmet and suit, 0.06-0.09 on terrain; two segments for the prototype. Smooth normals across bevels, weighted to broad faces; keep large planes flat; merge coplanar faces before bevelling. Matte plastic roughness 0.65-0.8, visor 0.25. Cut soil fleck density about 70%, flecks within +-6% value, halve seam contrast, bigger connected colour patches on rocks.

**Lighting:** soft toon, three diffuse bands at about 55%, 78%, 100% brightness with 0.08-wide smooth transitions. Warm key, cool lavender ambient. Shaded faces lifted to 45-55% of lit. Soft shadows, 3-5 px penumbra at 900p. Gentle AO (radius 0.4-0.7 voxel, at most 15-20% darkening). Outlines 1.5-2 px dark plum on rover and operator, 1 px on interactables, none on terrain.

**Palette:** soil `#C99070`, grass `#A8BE78`, Martian ground `#D98268`, rock `#887581`, rock shadow `#594E66`, rover `#FF8748`, suit `#FFE4AC`, tyres/visor/ink `#303447`, instruments `#4DDFCB`, safety `#FFC857`. Ground 25-45% HSV saturation, rock 10-25%, rover 65-80%; values above 90% only for characters, equipment and signals.

**Proportions:** operator 2.3-2.5 heads tall, helmet 25% wider, legs 20% shorter, boots 30% wider, broad rounded visor with one cream reflection, keep the antenna. Rover wheels +30%, tyres +20% wider, body +15% taller, two front lenses like eyes.

**Camera:** keep orthographic, 45 degree yaw, 32-35 degree tilt. Zoom in 15-20% on the farm. Optional tilt-shift blur on the outer 12%, at most 2 px. UI stays sharp.

**Leave alone:** phone design, metrology wording, dry humour, mint wayfinding, chunky silhouettes, the functional farm grid.

Astra's advice: prototype operator, rover, one soil patch and one tunnel rock cluster; apply lighting globally; compare at gameplay zoom before any full terrain mesher rewrite.

## C. Rubric for the after-shots (1-10 each)

1. Distinctive geometry (Minecraft blocks = 1, cohesive moulded miniature = 10)
2. Character appeal (rover and operator)
3. Colour and lighting
4. Environmental identity
5. Readability and humour at gameplay scale

Target 42/50, no criterion below 7.
