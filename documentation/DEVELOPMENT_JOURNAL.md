# Development journal

## Entry 1 — 2026-12-25: Conquest vertical slice

### Status
Playable: one map, Conquest, offline against AI. Godot 4.5.1, Compatibility renderer, GDScript.

### Implemented
| Area | State |
|---|---|
| Infantry | move, sprint, jump, crouch, roll, zoom, first/third person, ammo, reload, overheat, grenades, supply packs |
| Conquest | 5 posts, capture/contest/neutralise, reinforcements, majority bleed, respawn and class selection, victory, scoreboard, awards |
| Vehicles | tank, walker, hover, saucer, turret; seats, repair, destruction, respawn |
| AI | objectives, targeting with line of sight, grid pathfinding, vehicles, turrets, repair, supply, abilities, heroes |
| Factions | 5 x 7 classes, data-driven |
| Heroes | Moshe Reed, Aelion Vaelor, General Khar'Zevan |
| Content | Kaesong, 7 generated posters, synthesised music and effects, 15 codex entries |
| Modding | JSON weapons, factions, heroes, vehicle stats and maps; mod folders |

### Verification
- `tests/tests.tscn`: 103 checks, 0 failures on three consecutive headless runs, including real input events
  through the menu, deployment, controls, pause and quit, and an AI-only battle played to victory.
- `tools/screenshots.tscn`: images inspected under software OpenGL.

Run screenshots with `godot --path . res://tools/screenshots.tscn -- <output folder>`.

### Performance (cloud VM, 4 vCPU, headless, simulation only)
| Combatants | Average ms/tick | Worst ms/tick |
|---|---|---|
| 16 | 4.3 | 5.0 |
| 32 | 4.9 | 5.4 |
| 64 | 7.7 | 10.0 |
| 128 | 12.8 | 16.2 |

The budget at 60 Hz is 16.7 ms. **Rendering performance has not been measured**: there is no GPU here,
so nothing is known yet about frame rates on GTX 970M-class hardware.

### Not verified
Play by a human (feel, balance), sound by ear, physical gamepads, Windows.

### Known limitations
- Factions share body and vehicle shapes; they differ by colour, helmet, backpack and names.
- Death is a tumble animation, not a ragdoll. No walk cycles beyond leg swing.
- Navigation is a 2 m grid (AStarGrid2D), not a navigation mesh; bots cannot use rooftops or upper floors.
- Gamepads are bound, but menus do not take controller focus.
- One faction fights per side; alliances do not field mixed armies.
- AI-only matches are short (about 90 s at 90 reinforcements with 32 soldiers); balance needs playtesting.
- No exported executables; run from Godot.

### Canon decisions
Sources: the three supplied volumes of *The Black Cube of Mars* (CC BY-SA 4.0). The standalone
Monad–Logos and Min-Hapiism sources named in the brief were **not supplied**; doctrine is taken from
Vol. III App. F and the brief.
- Min-Hapi, her Commonwealth, the Korean Front and Moshe Reed as a combatant are game-specific.
  Neither "Min-Hapi" nor "Korea" appears in the three volumes.
- Pleiadians: "fair complexions, blond or silver hair, and blue or violet eyes", with variation.
- Vol. II ch. 91 shows an Earth with satellites and global networks. The 1957 setting is a deliberate
  alternate continuum, not a retelling of that chapter.
- Khar'Zevan is the southern hero because canon gives him a command and a conscience. In Vol. III he
  surrendered Phobos; here the timeline has diverged.
- Varkhul is defeated by Aelion in canon, so his use as a hero needs a placement decision.

### Remaining
1. Playtest and tune; export builds; measure frame rates on target hardware.
2. Distinct models and animation per faction; more heroes (Sir Jacob, Master Sean, Min-Hapi, others).
3. More maps, starting with Mount Paektu and Pyongyang; occult maps.
4. Authoritative multiplayer and dedicated server (the `Soldier` command fields are the input seam).
5. Campaign, Galactic Conquest, other modes, mod manager UI, localisation.

## Entry 2 — 2026-12-25: heroes, two battlefields, faction identity

### Added
- **Mount Paektu** (snow, crater lake, hills, temples, emerald monuments) and **Pyongyang** (monumental blocks,
  atomic monument, saucer pads, elevated train). Maps now carry theme, hills and roads as data.
- **11 heroes.** New: Sir Jacob, Master Sean, Goddess Min-Hapi, Kaelen Astravar, Seraya Elanthir,
  Varkhul, Zha'Rakk and a fictional Republic commander, Colonel Yun Tae-ho.
- Faction silhouettes and vehicle ornament; Min-Hapi's seven arms; resonance staff.
- Menus and deployment take controller focus; A confirms, and command posts can be cycled by button.

### Fixed
- A Kaesong hover tank spawned inside an obelisk. A test now checks every vehicle bay on every map.

### Verification
280 headless checks, 0 failures: routes, bays and an AI battle on all three maps, every hero ability,
and controller menu input via injected gamepad events. Line-ups and maps inspected with `tools/gallery.tscn`.
No physical gamepad has been used.

### Game-design decisions awaiting the author
- **Min-Hapi:** needs 30 score, lasts 45 s, manifests once per battle, takes double damage for 4 s after
  her sevenfold ability.
- **Heroes by faction:** KPA fields the three Min-Hapiist heroes; Min-Hapi herself only with the Commonwealth of Min-Hapi.
- **Varkhul** appears as a hero; in this continuum he has not yet met his canonical defeat.
- **Colonel Yun Tae-ho** is invented.

### Remaining
Playtest and balance; exports and frame-rate measurement; animation; more maps (Seoul, Incheon, Kumgang,
occult maps); independent heroes; multiplayer and dedicated server; campaign; Galactic Conquest; other modes.

## Entry 3 — 2026-12-25: graphics and model overhaul

Direction from the author: "improve graphics and models, make them more realistic". Taken as realism within
the brief's mid-2000s target, not modern photorealism.

### Changed
- Soldiers: skinned mesh with a 15-bone skeleton, faces, helmets, kit, boots, hands; two-bone IK holds the
  weapon with both hands; walk, run and crouch cycles. Replaces the box figures.
- A model per weapon; first-person forearms.
- Vehicles: track links, road wheels, hatches, lamps, lathed saucer hull.
- Tileable textures with normal maps, terrain shader with road blending, cloud sky, grass, rebuilt pines and
  rocks, hanok lattice doors, filmic tone mapping.

### Cost (64 combatants, 1280x720, software OpenGL; relative figures only)
| | Draw calls | Triangles | ms per frame |
|---|---|---|---|
| Before | 600–690 | 0.11 M | ~175 |
| High | 720–840 | 0.36–0.55 M | ~380 |
| Low | 470–480 | 0.25–0.35 M | 290–325 |

Soldiers switch to an 800-triangle copy (from 4,500) beyond 16 m and always cast shadows from it.
Frame rate on a real GPU is still unmeasured. Map load rose from about 0.15 s to 0.6–1.1 s.

### Still unrealistic
Faces do not animate; corpses tumble rather than ragdoll; hair and cloth are rigid; vehicles of one type share
a chassis; buildings are simpler than the infantry.

## Entry 4 — 2026-12-25: Campaign Act I

### Added
The five Act I missions from the brief, a data-driven mission director (seven objective types), briefings,
debriefs, subtitled dialogue, objective markers, sequential unlocking with saved progress, and covenant relays.

### Fixed
A bot put straight into a vehicle had no destination and raised a script error.

### Verification
339 headless checks, 0 failures on two consecutive runs: every mission driven objective by objective, objective
locations reachable, both failure conditions, and the menu-to-debrief flow through the real UI.
`tools/mission_probe.tscn` has a bot play each mission three times: 15 wins of 15, between 19 s and 5½ min.
The probe says a mission can be won, not that it is fun or well paced. No person has played them.

### Story decisions awaiting the author
- Captain Ri Sun-hui, Sergeant Pak and Major Baek Ji-ho are invented (listed as game lore in the codex).
- Khar'Zevan is the finale's opponent and withdraws to spare his guard, echoing Phobos in Vol. III.
- Moshe Reed speaks from mission 4; the Pleiadians are only heard, since first contact is mission 6.
- There is no voice acting and no cinematics; story is told in text.

### Remaining
Acts II–VI and the southern campaign; multiplayer and dedicated server; Galactic Conquest; other modes and maps;
localisation; playtesting.

## Entry 5 — 2026-12-25: PlayStation 2 presentation

Direction from the author: improve graphics and models and give the game a PS2 video game appearance.

### Changed
- New default style: 3D at 448 lines with ordered dithering and faint scanlines (the interface stays sharp),
  Gouraud (per-vertex) lighting, thicker haze, bloom, baked ground shading and blob shadows.
- Painted 512 px character atlas: faces, jacket seams and pockets, trouser folds, laced boots, scales,
  pouches and armour plates. Lofted heads, fingers, canteen and holster.
- Painted plate texture for vehicles; muzzle flash, fireball, smoke and spark sprites; glowing bolts.
- Lighter Republic, Kharzathi and People's Army colours so uniforms read on screen.
- The previous look remains as "Enhanced".

### Measured (64 combatants, 1280x720, software OpenGL; relative figures only)
| | Draw calls | Triangles | ms per frame |
|---|---|---|---|
| Previous build | 934 | 0.57 M | 323 |
| PS2 classic | 560–590 | 0.22 M | 106–110 |
| Enhanced | 870–980 | 0.55 M | 276–284 |

No real GPU has been measured.

## Entry 6 — 2026-12-25: ragdolls, roofs, tanks and wrecks

The author approved the PS2 look and asked to continue.

### Added
- Verlet ragdoll on the soldier skeleton; blasts throw bodies away from the explosion.
- Curved hip-and-gable tile roofs with upswept corners, ribs and ridge; ledges, mullions and porticoes on
  Pyongyang blocks.
- A tank design per faction: Chollima (cast turret, atomic drum), Republic (long boxy turret), Radiant
  (trackless hover hull), Obsidian (sloped, spined, twin guns), Emerald Sphinx (paws and headdress turret).
  Statistics and collision are unchanged.
- Destroyed vehicles leave a smoking wreck for ten seconds. Wrecks do not block movement or shots.

### Verification
352 headless checks, 0 failures. New checks: ragdoll stays finite, above ground, keeps limb lengths and lies
down; respawn restores the standing pose; wrecks appear and clear.
Kaesong with 64 combatants in PS2 mode (software OpenGL): 222k → 280k triangles, 110 → 131 ms per frame.

### Still shared or simple
(Faction chassis were added in Entry 7.) faces do not move; ragdolls ignore walls.

## Entry 7 — 2026-12-25: faction vehicles

Walker, hover transport and saucer now have a design per faction (15 models, in `vehicles/vehicle_models.gd`),
joining the five tanks. The Kharzathi walker has four legs. Statistics and collision are unchanged.

A new check builds all twenty faction vehicles and confirms each is distinct and in proportion to its collision
box; it caught the Obsidian hover craft's wings reaching past it. 376 checks, 0 failures.
The turret is still shared. An input test that sometimes walked into sandbags was moved to open road.

## Entry 8 — 2026-12-25: faces, weapon handling and scenery

Direction: keep upgrading graphics and make the models more realistic, within the PS2 style.

### Added
- Four soldier variants (recruit, veteran, woman, scarred trooper): painted face, skin tone, hair and height,
  chosen by shader so that one mesh serves all four.
- Weapon recoil and a reload animation in third and first person.
- Hazed mountain ranges around every map; broadleaf trees, bushes, trucks, barrels, crates and a wired
  telegraph line (`tools/dress_maps.py`, run after `gen_maps.py`; scenery entries carry `"dress": true`).
- Scorch marks from blasts; dust or snow thrown up by ground vehicles.

### Verification
380 headless checks. The mission probe, run after the scenery went in, won all 15 runs.

### Cost (Kaesong, 64 combatants, PS2 mode, software OpenGL)
| | Draw calls | Triangles | ms per frame | Load |
|---|---|---|---|---|
| Before | 500–620 | 0.26–0.28 M | 119–132 | 1.8 s |
| After | 735–780 | 0.29–0.35 M | 160–163 | 2.1 s |

Still no measurement on a real GPU.

## Entry 9 — 2026-12-25: grounded military models

Direction: make the models more realistic, as in *Mercenaries* on PS2. Taken as a style reference only;
all models and textures remain original and generated by this project.

### Changed
- Broader soldiers: deltoids, thicker limbs, baggy trousers bloused into larger boots, squarer jaws.
- Field kit for the People's Army and Republic: webbing, chest pouches, pack, bedroll, entrenching tool,
  deeper brimmed helmets. Larger hand weapons.
- Rifles are carried low until the soldier fights or aims.
- Cans, bedrolls, stowage, spare links and a roof machine gun on People's Army and Republic tanks and walkers.
- Field wear painted into the atlas; muted faction colours; harder, neutral daylight and grey haze.

### Verification
380 headless checks, 0 failures. Kaesong, 64 combatants, software OpenGL: about 5–10% more frame time than
the previous build (ground view 131 → 145 ms), load time unchanged.

### Not matched
No destructible buildings, facial movement or hand-authored animation; non-human factions keep their own style.

## Entry 10 — 2026-12-25: destructible battlefield

Direction: push the *Mercenaries* style further.

### Added
- Destructible structures (`maps/structure.gd`): hanok, city blocks, walls, laboratories, radar masts, trucks,
  barrels and crates. Explosives do the damage; small arms do 12%. Rubble replaces them, shots and soldiers
  pass through, and AI navigation is rebuilt.
- Fuel drums explode, hurt everyone nearby and can set off chains.
- Collapse effects: fire, thrown masonry, dust, scorched ground and camera shake.
- The gate pavilion, command posts and sacred monuments cannot be destroyed, so missions are unaffected.

### Verification
408 headless checks, 0 failures; `tools/mission_probe.tscn` won all 15 runs. `tools/destruction.tscn` renders
a before, during and after. Frame time is unchanged within measurement; load time rose about 0.4 s.

### Limits
Structures fall whole, not piece by piece. AI does not aim at buildings; damage to them is from fire aimed at
soldiers and vehicles. Damage is not yet synchronised, as there is no multiplayer.

## Entry 11 — 2026-12-25: stance, hands, faces and weapons

Direction: keep making the models more realistic.

### Changed
- Two hand bones with jointed fingers and thumbs that close on the grip and handguard, third and first person.
- A shouldered firing stance: bladed body, leading foot, head down to the sights; low ready when idle.
- Facial relief: rounder head, nose with nostrils, brow ridge, lips. Sloped shoulders, slimmer hips.
- Rifle rebuilt with shaped stock, grip, curved magazine, gas tube, connected sights and sling; shaped stocks
  on the marksman, heavy and scatter weapons.

### Verification
408 headless checks, 0 failures. Poses inspected with `tools/gallery.tscn` (`stance`, `hands`).
Rendering cost unchanged within measurement noise (Kaesong, 64 combatants, software OpenGL, ~131–138 ms).

## Entry 12 — 2026-12-25: slower pace, squad AI, field models

Direction: keep improving the models, and the enemy and friendly AI so that gameplay is slower.

### AI (both sides)
- Reaction delay before firing; short bursts with pauses; aim that settles while a target is held.
- Suppression from incoming fire, hits and blasts; soldiers break for cover, crouch there and rise to shoot.
- Squads of four move together and the leader waits for stragglers; they stop to shoot instead of firing on the run.
- **T** (gamepad misc button) orders up to four nearby friendlies to follow, and dismisses them.

### Pace
Tactical (default): movement ×0.78, health ×1.6, capture time ×1.6, respawn 8 s, vehicles ×0.82.
Arcade keeps the earlier values. Default reinforcements lowered from 250 to 150.

### Models
Sandbags as individual bags; plank crates; trucks with sloped bonnet, glazed cab, mudguards and hooped canvas;
tank tyres, hubs and headlamp guards.

### Measured
In the 32-soldier test battle, casualties per second roughly halved (about 1.6 to 0.8) and the match ran
164 s in place of about 90 s.

### Balance after the AI change
The first probe of the new AI stalled several missions. Traced causes: attackers halted at long range to trade
fire, and defenders respawned inside the contested circle. Attackers now advance between bursts, squads turn to a
new objective at once, AI avoids respawning into a post with two or more enemies on it, and mission 1 has 13
allies against 9. After the fixes the probe won all 15 runs, 45 s to 3½ min.

## Entry 13 — 2026-12-25: slower still

Direction: "Make it slower." Tactical pace only; Arcade is unchanged.

| | Before | Now |
|---|---|---|
| Infantry speed | ×0.78 | ×0.62 |
| Health | ×1.6 | ×2.2 |
| Capture time | ×1.6 | ×2.4 |
| Respawn | 8 s | 11 s |
| AI reaction / pause between bursts | ×1.0 / ×1.0 | ×1.6 / ×1.5 |
| Vehicle speed | ×0.82 | ×0.68 |

418 checks pass. The 32-soldier test battle ran 244 s (was 155–174 s) at about 0.5 casualties per second.
Mission probe: 14 wins of 15, 34 s to 3½ min; one loss in mission 2 when the held post was overrun.

## Entry 14 — 2026-12-25: trees, command posts, turrets, statue

Direction: keep improving models.

- Pines and broadleaf trees built from alpha-cut needle and leaf cards on real trunks and limbs.
- Command posts are sandbagged signals positions; a waving flag climbs the mast with capture progress.
- One turret design per faction, inside a sandbag ring.
- The shrine statue is now the Min-Hapi battlefield model itself, so her seven arms and regalia match. Her
  linen no longer borrows the uniform texture.

418 checks pass. Frame time unchanged within measurement (software OpenGL, ~105–118 ms for Kaesong, 64 units).

## Entry 15 — 2026-12-25: aliens and reptiles

- **Kharzathi:** broad flat skull, toothed hinged jaw, side-set slit eyes, gill frills with membranes, spined
  crest, clawed webbed hands, three-toed clawed feet and a finned tail.
- **Pleiadians:** long hair in four shades of gold and silver, glowing irises, a crystal circlet in place of the
  helmet on lighter classes (heavy and special troops keep it), white suits with gold trim, pale boots, and 5.5%
  taller, as the books describe. Appearance only; hit capsules are unchanged.

418 checks pass. Inspected with `tools/aliens.tscn`.

## Entry 16 — 2026-12-25: ruins and monuments

- Martian monoliths with carved, glowing script; the research works as a ribbed, rusting vault; two colossi of
  Martian explorers holding a star disc and a farming tool, after Vol. II ch. 92.
- The sanctuary as seven crystal pylons (two broken) about an inlaid floor; the Seven Star Temple as a tiered
  crystal pavilion; the Emerald Watch on a lotus footing with a solar crown.
- The Atomic Dawn monument with a fluted column, bronze reliefs and three bronze figures.

Collision footprints are unchanged apart from the two new colossi, so mission routes are unaffected (tested).

## Entry 17 — 2026-12-26: model quality pass

- Shading is baked into vertex colours: soft top-to-bottom light everywhere, crease darkening on soldiers,
  weapons and vehicles. Curved parts have more sides.
- Surface textures and the character atlas doubled in size, with grain, weave and scratches.
- Rebuilt: rocks (faceted boulders), bushes, barrels, banners (moving cloth), radar masts, supply pickups.
  Walkers, hovercraft and saucers gained rivets, hatches, hoses, lamps, rails and landing struts.
- The mesh builder now fills arrays directly instead of using SurfaceTool: in headless timing a soldier built in
  59 ms (was 75) and maps in 0.9–1.1 s (was 1.2–2.1). Vehicle meshes are cached, and soldier and vehicle
  meshes are built during loading.

Cost (software GL, Kaesong, 64 bots): about 20% more triangles, 7–10% longer frames. Not measured on a real GPU.

## Entry 18 — 2026-12-26: a Mercenaries (PS2, 2005) look

Original art aiming at that game's manner; none of its assets are used, and it was matched from memory, not
against screenshots.

- Character atlas repainted at 1024x2048: painted folds, pockets, seams, sweat and mud; faces with shaded
  sockets, lids, nose and mouth aligned to the head geometry.
- Harder sun with less fill, and a war-film grade with a soft bloom in the PS2 filter.
- Tanks (KPA, ROK) carry side plates with a star and a number, and road mud low on the hull.
- Removed the helmet straps that showed as black sticks.

## Entry 19 — 2026-12-26: heavier soldiers and army props

- Uniformed humans are thicker in trunk, limbs, neck and boots and carry a fuller pack. Pleiadians,
  Kharzathi and Min-Hapi keep their own proportions.
- Army truck rebuilt (treaded tyres, wings, glazed cab, door stars, fuel tank, spare wheel, sagging canvas);
  crates are banded and stencilled ammunition crates; sandbags sit askew. Darkest screen tones lifted.

## Entry 20 — 2026-12-26: the abstract style (new default)

- Every model is faceted solids in a small poster palette, untextured, with ink outlines.
- Soldiers are their own compositions: faction colour and head shape give the side, the shape on the back the
  class. Min-Hapi keeps emerald skin, seven arms, black hair, golden eyes, crown, linen and collar.
- Ground is broad colour blocks, trees are cones and gems, posters are constructivist shape compositions,
  mountains sharp flat peaks under a gradient sky.
- "PS2 classic" and "Enhanced" remain under Options > Graphics; older saved settings move to Abstract once.

## Entry 21 — 2026-12-27: Campaign Act II

- Missions 6–10: First Contact, The Northern Radiant Alliance, the Taedong River, The Celestial Harbor, The
  Forgotten Sanctuary. Story and dialogue are game lore; Vaelith Aranor's warning is quoted from Vol. II ch. 93.
- New maps: Taedong (river, three bridges), Wonsan (piers, ships, cranes), the sanctuary (infantry and heroes,
  underground).
- Water is impassable to soldiers and ground vehicles (collision layer 8 and navigation), open to shots,
  hovercraft and saucers.
- Missions can name an allied people (every other comrade) and a different enemy. The campaign menu shows one act
  at a time.

## Entry 22 — 2026-12-27: the abstract battlefield look (new default)

- Asked for the look of Battlefront II (2005), abstract. Original art only; matched from memory, not from
  screenshots, and none of that game's assets are used.
- Faceted shapes in muted colours, painted cloud skies, haze, hazy ridges, grass, a soft glow and warm grade.
- Soldiers gain helmets, visors, plates, shoulder and knee guards; side colour on helmet band and shoulders.
- Energy bolts are long, solid and coloured by side.
- "Abstract poster" keeps the previous look. Older saved settings move to the new default once.

## Entry 23 — 2026-12-27: back to PlayStation 2 realism

- Both abstract styles removed at the player's request (git history keeps them, up to commit 0fea210).
  Saved settings that named one move to PS2.
- River and sea get a rippled, drifting water shader; Wonsan's light was retuned and its ships sit lower.

## Entry 24 — 2026-12-27: better soldiers

- Stride now follows ground speed at any pace, with a fuller step; rifles are carried low unless engaged.
- Brown ankle boots, cargo pockets, knee patches and leg wraps; strands and a nape in the hair.
- Lighter uniforms; South Korea in steel blue-grey so the sides read apart.
- Engineer, support and heavy loads rebuilt; capes only on heroes.
- `tools/soldiers.tscn` renders soldiers from several sides and poses.

## Entry 25 — 2026-12-27: sound

- Effects rebuilt from layers (crack, body, tail, echo) with several takes each; distance muffles them.
- New: footsteps by ground type, reloads, bolt impacts and near misses, vehicle engines, map ambiences
  (wind, snow, water, cavern with reverb), brass capture calls, a dust puff where bolts strike.
- Music rewritten: a brass march, a southern ostinato and a menu air with theremin, plucked strings and
  hourglass drum; composed on worker threads.
- `tools/audio_reel.tscn` writes every sound to WAV. Checked for level and clipping and run in battle with a
  dummy audio driver; not listened to by the author.

## Entry 26 — 2026-12-27: a militant menu march

The menu's theremin air is replaced by an original sixteen-bar war march in D minor: snare cadence and rolls,
bass drum and timpani, low brass, trumpet theme and closing fanfare.

## Entry 27 — 2026-12-27: better buildings

- Houses: faced platform, stone column bases, bracket sets and rafter ends, windows and framing on all sides,
  storage jars, woodpile and flue.
- South gate: footing stones, corbelled arch, open gate leaves, crenellated parapet, balustrade, painted
  brackets and a name board.
- Courtyard walls: stone footing, set stones in clay and a tiled coping.
- Apartment blocks: framed windows on every face, balconies, plinth and cornice, entrance, roof tanks and aerials.

Collision is unchanged. Software GL, 64 bots: triangles up 28–45 %, frame time no higher. Not measured on a GPU.
`tools/buildings.tscn` renders each type.

## Entry 28 — 2026-12-27: better vehicles

- Tanks: closed track belts with grousers, spoked road wheels, sprockets, idlers, rollers and mudguards;
  tools, tow cable, exhausts, smoke dischargers, fume extractor and muzzle brake.
- Lamps are dark bowls with glass lenses instead of glowing balls; walker "faces" are now vision blocks.
- Saucer domes are ribbed glass; the North's hover craft has ducted multi-blade fans.
- Stars and unit numbers on the Korean hover craft and walkers; shin plates and knee caps on heavy walkers.

Collision and handling are unchanged. `tools/vehicles.tscn` renders them.

## Entry 29 — 2026-12-28: Campaign Act III

- Missions 11–16: The Emerald Revelation, The Prophet and the Sevenfold Guardians, The Arrival of Sir Jacob,
  The Expedition of Master Sean, The Temple of the Seven Arms, The Defense of Mount Kumgang. All game lore.
- New maps: Kumgang (stream, footbridges, waterfalls, temples) and the Temple of the Seven Arms (lotus columns,
  sacred channel, shrine; infantry and heroes).
- Objectives can bring a named ally onto the field (`arrive`) without using the player's hero slot; Min-Hapi's
  manifestation stays temporary.

## Entry 30 — 2026-12-28: Campaign Act IV

- Missions 17–22: The Obsidian Metropolis, The Harbor of the Abyss, The Mantid Laboratory, The Black Cube Chapel,
  The Chamber of Incarnation, The Hollow Mountain. Game story; Nhar'Zetha and the idea of the incarnation
  laboratories come from the books.
- New maps: metropolis, abyss (Incheon), facility (shared by missions 19 and 21), chapel, hollow.
- New scenery: Obsidian spires, violet pylons, growth vessels, consoles, a turning Black Cube.
- The full test run now takes about 25 minutes, mostly playing the campaign through.

## Entry 31 — 2026-12-28: retro first-person, more modes, the conquest run

- Asked for a Doom-like 2D look that plays like Battlefront II (2005); chose retro first-person and a roguelite
  run. All art is original: sprite sheets and weapon views rendered from our own models
  (`tools/bake_sprites.tscn`, then `tools/finish_sprites.py`).
- Sprite soldiers (8 angles; idle, walk, fire, fallen), 240-line palette picture, weapon view, status bar.
  First person by default. Vehicles and scenery stay 3D.
- New modes: Capture the Flag (two flags, one flag), Hero Assault, Hunt. Bots carry flags and go round the wings.
  Computer-only flag matches score in roughly half of 400 s trials; a full match runs 15 minutes.
- Conquest Run: six stages, two choices each, carried reinforcements, upgrades, final citadel.
- Not built: space battles, online or LAN multiplayer.

## Entry 32 — 2026-12-28: a war-poster main menu

- Animated background (red sky, searchlights, seven stars, saucers, tanks, a walker, a marching column,
  banners, embers, bulletin ticker), stencil title (`tools/gen_menu_art.py`), slanted military buttons with
  numbered orders and briefs, drum-strike button sounds, two-column battle setup.
- Vehicle silhouettes are rendered from our own models (`tools/bake_sprites.tscn`). `tools/menu_shots.tscn`
  captures every menu screen. A test checks that each screen fits a 1280x720 display.

## Entry 33 — 2026-12-30: fuller sprite animation

- Soldier sheets: 35 poses in 8 angles (96x112 cells): breathing, aim, two fire frames, reload, flinch, jump,
  crouch, crouch-walk (4), walk (8), run (6), melee swing (3) and a four-frame fall that slides with the blow.
  `Sprites.pose` chooses the row.
- Weapons: four frames each (gun: ready, fire, recover, reload; blade: ready, back, cut, through), with sway,
  breathing, draw, landing dip and spent cases.
- Drawn effect strips for explosions, dust, sparks and muzzle flashes (`tools/gen_fx.py`).
- Vehicle guns recoil and engines puff; Capture the Flag flags wave; supply packs bob. 3D picture now 300 lines.
- `tools/action_shot.tscn` stages a firefight for review. Scenery and buildings remain 3D models.

## Entry 34 — 2026-12-30: stuck firing and missing reloads, deaths, mechanics, AI

- Cause of both weapon faults: a hidden body (the player's, in first person) was not updated, so its firing timer
  never ran out and its reload was never registered. Weapon timing now lives on the weapon. A test plays it.
- Energy weapons and sidearms can be vented (R; automatic on overheating). Guns have three reload frames.
- Four falls (back, forward, crumple, blown away) on a second sheet; cries and body thuds; bodies linger.
- Mechanics: real crouch hitbox, step-ups, jump grace, draw time, spread that grows with fire and movement,
  recoil, head bob, landing dip, wound flash with direction, stamina bar, watching your own fall.
- AI: leads targets, turns instead of snapping, searches last known positions, hears gunfire, warns the squad,
  runs from grenades, jinks when hit, spaces out, takes cover to reload, fetches supplies when hurt.

## Entry 35 — 2026-12-30: action animations, living vehicles, squad tactics

- Third sheet per soldier: throw, ability, roll, idle fidgets, cheer. First person shows the free hand throwing and
  calling powers, and swings the weapon down when sprinting.
- Vehicles pitch, lean and jolt on their springs; smoke and burn when badly hit; wrecks burn and throw the turret.
  Grenades tumble as sprites; a shaft of light marks arrivals.
- AI: aimed grenade lobs that spare friends; flanking pairs; marksmen hold range; suppressive fire; supports mend
  the squad; officers rally in contact; target priority; guards spread round a taken post and watch the approach.

## Entry 36 — 2026-12-30: vehicles as sprites

- Every faction's tank, walker, hover craft, saucer, turret and relay is drawn from 16 angles, low and high, with
  moving tracks, walking legs, spinning discs and fans, and gun recoil (`tools/bake_vehicles.tscn`). Turrets are
  separate sprites. Wrecks are sprites too: burning, cooking off, turrets thrown.
- Crows over open maps, watch fires at command posts, knees giving on landing, feet shuffling on the turn.
- Sheets are loaded during battle setup and held in 16-bit colour (two-faction battle: 884 MB down to 463 MB).
- Scenery and buildings remain 3D.

## Entry 37 — 2026-12-30: scenery as sprites, moving landscape, surface impacts

- Pines, broadleaf trees, shrubs, rocks, fuel drums, crate stacks, trucks and supply packs are sprites rendered
  from the same builders as the 3D map (`tools/bake_scenery.tscn`); colliders are unchanged. Buildings, walls and
  sandbag lines stay 3D.
- Foliage sways, parts round the player and thrashes near blasts, and thins when the viewer is inside it. Grass
  ripples and is trodden aside. Leaves drift, motes rise underground, lamps and crystals pulse.
- Hits differ by surface: troops, metal, wood, stone (with bullet pocks), leaves and water. A shaft of light marks a
  captured post.

## Entry 38 — 2026-12-30: lighting and screen polish

- Shots and blasts light the ground and the sprites; dim maps dim the figures. Bolts wear halos; clouds drift.
- Contact shadows under trees, rocks and props.
- Animated status-bar portrait (glances, winces, hangs), hit and kill marks, low-health pulse, blast flare,
  marksman's scope, turning soldier on the deployment screen, sliding victory and defeat banner.

## Entry 39 — 2026-12-30: fault sweep

Ran battles with drawing on (`tools/soak.tscn`) and screens at other sizes (`tools/size_shot.tscn`). Fixed:
- A negative score locked every class: bots could not respawn (script errors) and the player had no class to pick.
- A comrade shoulder to shoulder with the viewer covered the screen; dust at the feet did the same in a corner.
- Long weapon names overran the status bar. The marksman's scope showed in third person.

## Entry 40 — 2026-12-30: slower war, iron sights, falls, sound

- Default pace slowed (speed 0.62 to 0.5 of arcade; reactions, captures and respawns longer).
- Iron sights: hold aim in first person; tighter shots, slower feet, hidden crosshair; three frames per gun.
- Six falls of seven frames with arm and leg poses and the weapon flung from the hand.
- Renders: 4x anti-aliasing, warm key, cool fill and rim light, wider palette, shaded outline, 400-line picture.
- AI: forward vision only (hearing and being shot still alert), cover-to-cover advance by turns, pinned under
  fire, falls back when nearly dead and alone, poorer aim at running targets.
- About forty new sounds, including synthesised shouts. A two-faction battle now uses 550 MB of video memory.
