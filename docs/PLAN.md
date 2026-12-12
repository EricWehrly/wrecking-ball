# Plan: Wrecking Ball

Status: **2026-11-11: round 2 planned ([below](#round-2-2026-11-11)). It needs your sign-off on the [order](#round-2-order), the [raft look](#raft-look-a-ball-of-wound-chain) and the [protagonist](#protagonist).** Round 1 (2026-11-08) built the raft sandbox, the swing and first-pass visuals.

## Pitch (from you, 2026-11-08)

- The player stands on a floating **raft ball made of many chain links**, and swings a large **wrecking ball on a chain**.
- The ball goes wherever the mouse sends it, in any direction. When it hits or passes through the raft's links, **links spray off** and the raft **loses mass on the side it was struck from**.
- **Enemies** come at the player and attack. They die, or get knocked far enough off the raft.
- The raft moves forward through **rooms gated by curtains**. Some rooms have **floaters** beside the raft that the ball and chain can drag in. One is a **bag** of: business cards (money), letters of encouragement (partial heal), second chances (1-up), raft-mass refills.
- MVP+1: buy weapon upgrades. Maybe health resets each room. Goal: get as far as you can (high score).
- **No standard physics or gravity.** On the raft, "Y" is distance from the raft's centre. Kinematic animation for the player and the wrecking ball.
- **Look:** a drowned Roman colosseum. Everyone is dressed for heat, but combat-practical.

## Movement model

- `RaftFrame` (one per raft): centre and radius. For any point it gives `up` (unit vector from the centre) and `height` (distance from the centre minus the radius). Everything on or near the raft uses it; there is no engine gravity in play.
- **Walkers** (player, enemies) are kinematic: a surface direction plus a height. `WASD` moves along the tangent plane at the feet, camera-relative; the body's basis is re-orthonormalised to the local `up` every tick. A hop is a radial velocity pulled back toward `height = 0` by a radial "settle" acceleration of our own, not engine gravity.
- **Wrecking ball** is kinematic too: position-based dynamics (position, velocity, a chain-length constraint to the hand, damping, a weak radial settle toward the raft). No `RigidBody3D`. The chain is a position-based rope for looks.
- **Knocked off** means a walker's height passes an escape height, or it leaves the raft's reach; it then becomes a ragdoll or a floater drifting away. Bog's ragdoll seam (`scripts/ragdoll/`, [RAGDOLL_SPIKE.md](RAGDOLL_SPIKE.md)) handles the doll, with its batched-gravity path pointed at the raft centre.
- **Procedural animation**, not authored clips: arm IK (Godot 4.7 `TwoBoneIK3D`) puts the chain hand where the input says, leg IK plants feet on the curved shell with a step trigger, `LookAtModifier3D` for the head. The MakeHuman `game_engine` rig (53 bones) already has the chains these need.

## Input (mouse + keyboard, from you)

- The **hand** holding the chain is raised. Mouse motion moves it like the mouse moves on the desk: mouse X/Y map to the tangent plane's right/forward at the player, measured at the point on the raft surface straight below the hand. The cursor is captured.
- **Flail** (default): the ball trails the hand on its chain and goes wherever the mouse drags it.
- **Left-click** starts a **spin**: the ball orbits the hand in the tangent plane. Moving the mouse moves the spin's centre (the hand), so the spin can be carried around behind the head.
- **Left-click while spinning** sends the ball **forward**: the launch waits for the point in the orbit where the ball's velocity faces forward, then the chain pays out to its long reach (11 m) while the ball keeps its speed, sweeping a big arc (right, front, left for the default counter-clockwise spin). It then reels back to flail length. A straight release caught by a taut chain stops dead at full length, so the sweep is kinematic ([lessons](../.github/lessons-learned.md#wrecking-ball-2026-11-08)).
- `WASD` walks. Camera: bog's gravity-frame-aware Phantom orbit shot, up = the player's radial up; it follows on its own since the mouse belongs to the hand.
- Target to prove (and recorded for review): **spin up, carry the spin behind the head, launch a big long-reach swing.**
- My earlier take, for comparison: [INPUT_TAKE_CLAUDE.md](INPUT_TAKE_CLAUDE.md). Gamepad comes after mouse + keyboard feels right.

## Reuse map (from the bog copy)

| Keep / adapt | Drop (bog-only) |
|---|---|
| GUIDE input contexts, rebinding store, device tracking (`scripts/input/`, rename `Bog*`) | Guns (`scripts/guns/`, `assets/guns/`, gun shaders, gun spike) |
| Phantom player camera rig and `OrbitShotDriver` (gravity frames) | Dimensions, erosion, locks (`scripts/dimensions/`) |
| UI standard, theme generator, HUD, pause, settings, debug keys, dev readout | Altar and gun build preferences (`scripts/altar/`) |
| Persistence and settings (high score, options) | Track generator (`scripts/levelgen/`) |
| Ragdoll seam and the three MakeHuman characters; `tools/blender/gen_humans.py` | Rolling `Ball` and its gel visual (raft and wrecking ball are new) |
| `combat/` health, enemy defs, wave spawner (replaced 2026-11-11 by `scripts/enemies/`) | Bog design vault (`docs/design/`) and bog-only docs |

Done 2026-11-11: the right column is removed and `Bog*` renamed to `Wb*`. Health lives on `Enemy`; the old bog characters stay because the ragdoll spike loads them.

## Characters (MakeHuman)

The pipeline works on this machine ([NOTES.md](../NOTES.md#characters-makehuman)). The CC0 system pack has only modern clothes (casual/sport/work suits, shoes) and no Roman or arena gear. Options, cheapest first:

1. Greybox now: the CC0 sport suits and bare arms/legs, recoloured toward linen and leather; read as "dressed for heat".
2. Gear as simple Blender primitives skinned to the rig (straps, a manica on the chain arm, greaves, a subligaculum wrap, sandals), generated in `gen_humans.py`.
3. Community MakeHuman clothes (tunic, sandals, armour) if their licences suit; needs a licence check per asset.

## Round 2 (2026-11-11)

### Design rules (from you)

- **Every enemy has its own spherical raft.** Chains for now; later typically cheaper stuff (see [enemy rafts](#enemy-rafts)).
- **No health: it's sumo.** Nobody has a health bar (you, 2026-11-11). The point is to get them off their hill and keep yours the biggest. A hit is a shove: how hard you're hit sets how far you're pushed back, and a big enough hit staggers you (`RaftWalker.push`, `stagger()`).
- **Touching the water loses the bout** (you, 2026-11-11), for you and for enemies alike. That's the sumo loss.
- **Win or lose, you go through the gates into the next room.** The game adapts: lose and the next room goes a little easier, win and it goes a little harder. The dials are enemy count, variety, intelligence/competence, and coordination/tactics.
- **The hero wears heels that lock into the chain links when she lands.** Landing plants her: momentum stops dead, so she can change direction. Blows unlock her feet, so a hit still shoves her normally. Built: `RaftWalker.locks_heels`, `heels_locked()`.
- **Your raft can lose you.** You fall off before it reaches zero mass: below a minimum size there isn't enough shell to stand on.
- **Touching an enemy's raft while they are alive** is something to avoid. The cost is undecided: fewer points, disqualification, or only losing the chance at a "flourish" win.
- **Leaping onto an enemy and hitting them before touching their raft** is celebrated (a flourish), and often suicidal.
- **Any weapon that hits a raft damages it in proportion to the force,** the player's included.
- **Room flow:** once every enemy in the room is beaten, the curtain opens and the player's raft rides a track into the next room. The player moves freely on it during the ride. The audience cheers.
- **A smaller raft** (mass lost) means a lower max speed, less mass to bump enemies off balance with, and less room to manoeuvre.

### Jumping

- A jump keeps your momentum: the take-off velocity is your walking velocity along the surface plus a radial kick. The sphere curves away beneath you, so a running jump separates you from it; that is how you change your angle to the ball.
- In the air you are always pulled back toward a raft centre ("work your way back toward the center"). With several rafts, the pull comes from the raft whose attraction is strongest (mass over distance squared), so a big enough leap carries you over to an enemy's raft. That's how flourishes and boarding happen.
- Air control: the left stick (or WASD) steers with reduced authority.
- Landing in the water: a `WaterTouched` event (once per dunk), which loses the bout, and a bounce back up toward the raft you left (until the bout-loss flow replaces it).
- Built 2026-11-11: `RaftWalker.jump()`, `push()`, `stagger()`; the `RaftLanded` event (`boarded` when you land on a different raft); `RaftFrame.attraction()` and `strongest_at()`. Tests in `tests/unit/test_raft_jump.gd`.

### Gamepad

- **Left stick:** analogue speed, fine-tunable on land and in air. The radial deadzone stays; speed follows a response curve (exponent about 1.6 to 2, tunable) so small deflections give a slow, precise walk. Air steering uses the same curve at lower acceleration.
- **Right stick:** the chain hand, as an absolute offset inside arm reach (deflection = hand position), so circling the stick spins the ball by hand.
- `RT` = the swing button (spin, launch), `A` = jump, `LB`/`RB` turn the camera (the right stick is the hand's now). On keyboard and mouse, jump is `Space`.
- Built 2026-11-11 (`MOVE_RESPONSE_EXPONENT` = 1.8). During a launch the right stick's y tips the sweep instead of moving the hand.
- Tests drive it through the existing GUIDE test driver (`tests/unit/input_driver.gd`).

### Swing changes (your answers 3 and 4)

- **Spin direction** comes from how the hand is moving when the spin starts (clockwise or counter-clockwise from above). A still hand keeps counter-clockwise.
- **Sweep tilt:** after a launch, mouse motion (right stick on a pad) tips the sweep's plane about the launch axis, so a sweep can dip down the raft's curve onto an enemy, or rise over one.
- **Raft damage** becomes force-based for every weapon: link loss scales with impulse (speed times mass), not just "the ball touched it".

### Raft look: a ball of wound chain

The round-1 raft (random rings on a sphere) reads as confetti and has no structure for damage to show. Proposal:

- **A ball of wound chain.** Real chain *strands* wound around the centre like a ball of twine, in layers. Each strand is a proper chain: alternating links turned 90 degrees, with heavy stud-link anchor chain in the core and lighter chain outside. Strands follow slowly drifting great circles, so the surface reads as crossing bands of chain.
- **Damage unwinds it.** A hit snaps the strand under it. The loose end peels off the surface and whips about (a kinematic rope), then its links fall away into the water (the existing spray). The outer layer comes off first, so the ball visibly steps down in size while its surface stays dense. The struck side goes first.
- **Detail:** one properly modelled link mesh (stadium shape, plus a stud variant) with a rust and wet normal/roughness texture; inner layers darker and older; weed and barnacles at the waterline; a few shackles, hooks and tags; a loose end or two always trailing in the water.
- **Budget:** about 3k to 5k visible links, one MultiMesh per layer, each strand a contiguous instance range so unwinding is cheap.
- Rejected: a sculpted chain-mail shell with a normal map and a few real links on top (cheaper, but breakage can't look good); bundled cables (doesn't read as chain).

### Enemy rafts

The same wound-strand builder takes other materials: rope and hawser, reed or wicker bundles. A second "lashed objects" builder does barrels, amphorae in netting, cork and driftwood, and inflated hides. They're cheaper, lighter, and break differently (rope frays, wicker splinters, barrels pop loose).

### Enemies

| Archetype | Model now | Weapon | Behaviour |
|---|---|---|---|
| Sword and shield | new (shieldman) | gladius and scutum | Blocks frontal ball hits; the ball must come round the shield or over it. |
| Polearm / 2-handed spear | new (spearman) | long spear | Reach; pokes from range, can damage your raft from theirs. |
| Hand axes | thug | two hand axes | Fast and aggressive, leaps raft to raft; most likely to board you. |
| Netter (your idea, 2026-11-11) | netter | weighted net and trident | Casts a net that tangles the chain (the ball drags, the spin stalls) or you (slowed); the trident finishes. |
| Brute (2026-11-11) | brute | big two-handed axe | Slow, huge wind-ups; a hit takes a big bite out of a raft. Heavy enough to rock your raft when he lands. |

Each one: their own raft, a state machine (hold raft, close distance, leap, melee, recover), and knock-off (no health: sumo). Weapons are generated props on a `BoneAttachment3D` at the hand; arms are posed by IK to the weapon's grip, as the player's are.

#### Enemies: first pass (2026-11-11)

- **`RaftEnemy` is a `RaftWalker`** with a brain, so enemies jump, get pushed, stagger and fall in the water by the same rules as the hero. The data for each archetype is an `EnemyArchetype` resource: mass, speed, reach, wind-up, recovery, shove, leap range and appetite, shield arc, and raft size and density.
- **Brain:** HOLD → ADVANCE (to the point on their raft nearest you, or straight at you on yours) → WIND-UP → STRIKE (a shove, plus a `WeaponHitRaft` event when the blow lands on a raft, for force-based raft damage) → RECOVER. LEAP when your raft is within their leap range and they're the boarding kind. OUT when they touch the water.
- **The ball hits fighters:** `BallHits` tests the wrecking ball against each fighter's body capsule; the shove is the ball's velocity times ball mass over fighter mass. Shields turn frontal hits into small shoves.
- **Bouts:** a `Bout` node ends the bout: won when every enemy is out, lost when you touch the water. The room flow (gates, adaptive next room) comes in item 5; the sandbox just restarts.
- **Flourishes** are an event only for now (your ball hit an enemy while you were airborne after leaving your raft and before touching theirs). Scoring comes later. (Fouls for boarding were dropped 2026-11-13, see Round 5.)
- **Netter:** the net is a thrown sphere; a hit tangles you (slower walk, the spin spools down) for a couple of seconds.
- **Stand-ins until the new models land:** the shieldman uses the thug model and the spearman the netter model. The props start as Godot primitives (gladius, scutum, spear, hand axes, great axe, net and trident), and attacks are tweened prop swings with a body lunge. Blender props, the two new MakeHuman models and IK grips come next.
- The bog-era `Enemy`, `EnemyDef` and wave spawner (health-based) are removed.

### Protagonist

From you: the vibe of a famous red-haired heroine you named (lithe, fierce, with a huge mane of flowing red hair), but a different weapon and more practical armour. She will be **our own character**: a new face, build and outfit, no borrowed costume details. Her one signature is the hair.

- **Body:** female, athletic, about 1.75 m, built for swinging a heavy weight (strong shoulders and core), from MakeHuman.
- **Armour:** practical arena kit for heat: a bronze manica and a padded wrap on the chain arm, a leather cuirass over a short linen chiton, a belt with a chain-hook, and greaves. Nothing loose except the hair.
- **Footwear:** laced heeled boots whose heels are hooked spurs that catch in the chain links (the heel lock above). The landing animation should show the heel driving into a link.
- **Hair:** a very long, high, thick red ponytail (to about the knees), bound in a few places with bronze rings, with loose strands at the face.
  - **Mesh:** clumps of tapered ribbon cards built in Blender with the toolkit's `prim_ribbon` and `prim_tube` (`lib/edub-toolkit/docs/tools/blender/mpfb-characters.md`), skinned to a chain of about 10 to 14 extra bones off `head`.
  - See [Hair: best-looking pass](#hair-best-looking-pass-proposed-2026-11-11-needs-your-sign-off) for motion, mesh, textures, shader and lighting.

### Hair: best-looking pass (proposed 2026-11-11, needs your sign-off)

**What surfer actually has** (researched from `EricWehrly/surfer`, all branches):
- Its hair went from a flat ribbon ponytail (`a52cb254`) to 28 + 42 procedural tubes (`ca54e588`).
- It then called that look "worth replacing" and a stopgap, and wrote `docs/features/hair-research.md` (`edf7bfbc`).
- That doc decided "a TressFX spike first, spring bones as the fallback". Its Findings section is empty, and no spike was ever pushed.
- Its current motion is a shader-time sine sway, and its shading is unshaded rainbow.
- **There's no SpringBoneSimulator3D attempt anywhere in surfer's pushed history.** If you remember one looking bad, it was in an unpushed session. Nothing in surfer can be reused for hair motion, so this plan treats hair as unfinished, as you asked.

**Plan:**
- **Motion: our own chain solver**, not spring bones and not TressFX.
  - A Verlet/PBD chain of 12-16 particles from the ponytail root. Gravity is the vector toward the current raft's centre.
  - It integrates in world space, so spins, jumps, the heel-lock stop and the launch whip it with real inertia.
  - Length constraints, bend stiffness (stiffer at each bronze ring), and capsules on head, neck, back and hips for collision.
  - It writes a bone chain the hair mesh is skinned to. Cost: about a day, under 0.05 ms per frame.
  - Optional half-day A/B against SpringBoneSimulator3D with its gravity reset per frame, since its rejection isn't on record.
  - TressFX (strand-level) is the bigger bet: 1-2 ms GPU, one author, unsorted alpha and no deep shadows. Not now.
- **Mesh:** an opaque tapered core (nothing shows through), plus 40-80 layered hair cards generated in Blender from guide curves. Add 6-10 flyaway cards at the face and at each ring. Cost: 2-3 days for the generator.
- **Textures:** one packed strand atlas, baked in Blender. Strand direction comes from the card UV. Cost: about a day.
  - R = alpha.
  - G = root-to-tip gradient: dark red root to bright tips, baked root occlusion, highlight shift.
  - B = per-strand random ID: hue, brightness and shift jitter.
  - A = depth: highlight offset.
- **Shader:** about a day.
  - Two-lobe Kajiya-Kay: a white primary highlight and a red-tinted secondary.
  - Alpha scissor with alpha-to-coverage, so no sorting; it needs MSAA 2x/4x, with alpha hash as the fallback.
  - An opaque depth prepass.
  - Red-tinted backlight for light passing through the hair.
- **Lighting:** red hair sells on rim and back light. Either a camera-relative back light behind the hero, or a view-dependent rim term in the shader (free). Cards cast scissored shadows; the core gives contact shadow on the neck and back.
- **Total:** about 5-6 days. Order: chain solver on the round-1 ribbon stand-in first (motion is the payoff), then cards and atlas, then shader and light.

### Characters: why they look plastic

Round 1 asked for flat colours and no textures (my brief). Every surface is one uniform colour on a smooth, decimated mesh, with no skin subsurface scattering and no surface detail. The gear is the body's own faces pushed outward, so clothes have no folds, seams or thickness. Fix:

- MakeHuman's CC0 textured skins (`assets/makehuman/system/skins`).
- A Godot skin material with subsurface scattering.
- Procedural detail maps on the gear (leather grain, linen weave, hammered bronze).
- Baked ambient occlusion.
- Real thickness and a few creases on the cloth pieces.

### Tutorial (proposed 2026-11-11, needs your sign-off)

**Runs on startup** (the main scene for now) and **ends in the first proper arena**. The attack steps are real fights, so you can sign off on them by playing them.

**On-screen prompts, surfer's way.** Surfer has no linear tutorial, but it has the parts:
- **Toolkit (already in our pinned `831acbe`, no bump):** the prompt step engine, `ControlPromptHud` / `ControlPromptDevice` / `ControlPromptCurriculum` / `ControlPromptStage`.
- **Copy from surfer:**
  - `KeycapCaption`: drawn keys and pad buttons through GUIDE's `GUIDEInputFormatter`, with the plain glyph until the icon is ready.
  - Its key renderer tweak.
  - The control-prompts builder, adapted to our schemes. It needs new cases surfer lacks: WASD as one 2D value, the mouse button, the right trigger, and both sticks as 2D axes.
- **Pad art:** GUIDE's bundled CC0 set (Xelu): Xbox, PlayStation, Nintendo, Steam Deck. GUIDE picks the family from the pad's name. Surfer's text glyphs are Xbox-only; ours follow the pad.
- **Keyboard/pad switching** is live through our existing `ActiveInputDevice`, a port of surfer's. Prompts swap the moment you touch the other device.
- **"Did they do it":**
  - Raw-device checks for the press steps, as surfer does. GUIDE merges devices, so a key would otherwise tick the pad step.
  - Gameplay events for the doing steps: spin started, launched, landed, heels locked, enemy out.

**Steps:**
1. **Walk** (WASD / left stick). On a pad it also shows the light-touch creep.
2. **Turn the camera** (Q/E / LB-RB).
3. **Move the hand** (mouse / right stick); the ball flails after it.
4. **Spin** (left click / RT), then **spin the other way** (circle the hand the other way first).
5. **Launch** (press again while spinning), then **tip the sweep** (mouse up/down during it).
6. **Jump, land, plant** (Space / A): the heels lock and you stop dead. Then **change direction** off the plant.
7. **First fight:** a lone thug on his own raft. Knock him in the water. He leaps at you, so this also teaches the shove.
8. **Shield:** a shieldman; you must go round or over his shield.
9. **Water loses:** a prompt before step 7, and a free retry if you fall in during the tutorial.
10. **Graduation:** the gates open and your raft rides into the first proper arena (a 2-3 enemy bout).

**Mechanics:**
- **Skip:** hold the menu key. A hints setting (Off / Once / Always) goes through the toolkit's `SettingDef`, and progress is saved through the toolkit persistence, as surfer does.
- **Layout:** right-centre, with a typed-in caption, on a backed panel (the UI rule).
- **Dependency:** step 10 needs the gate and track ride from Rounds (item 5). The tutorial builds the minimal ride; item 5 grows it.

### Round 2 order

1. ✅ **Remove unused bog code**, rename `Bog*` to `Wb*`.
2. **Movement:** jump with multi-raft pull, air control, water damage, gamepad (analogue fine control on land and in air, right-stick hand), spin direction from the hand, sweep tilt.
3. ✅ **Raft look rework** + shrink consequences + force-based raft damage (2026-11-11: `RaftLinks` wound strands, `LooseChain`, `RaftTooSmall`; `scenes/dev/raft_look_preview.tscn`, shots in `logs/raft_look/`).
4. 🔄 **Enemies:** first pass built (five archetypes on their own rafts, ball hits, shields, nets, bouts, foul and flourish events). Next: the two new models and Blender props (the side session), scoring for fouls and flourishes, cheaper raft materials.
4a. **Tutorial** (needs your sign-off, [above](#tutorial-proposed-2026-11-11-needs-your-sign-off)).
5. **Rooms:** bout won or lost, curtain, track to the next room, cheering crowd, and the adaptive difficulty director (count, variety, competence, tactics).
6. **Character look pass:** the protagonist with the [hair pass](#hair-best-looking-pass-proposed-2026-11-11-needs-your-sign-off) (needs your sign-off), and de-plasticking the cast.

Items 3 and 6, and the weapon props for 4, don't touch each other's files and can run in parallel sessions.

## Round 3 (2026-11-12)

### Built from your clip notes

- Rafts float 51% under, drift with drag, roll as they drift (carrying their riders round), and bump each other. A bump shoves everyone standing on both rafts.
- Enemies fight from their own rafts. Each steers its raft to a gap that suits it: the brute rams, the thug presses in, the spearman keeps reach, the netter stands off.
- The spiked wrecking ball pushes whatever it touches, at any speed, and shoves enemy rafts away. A blow that lands on a raft shoves the raft.

### The run opens gently (built 2026-12-08, from you)

Starting the game used to drop the hero among three armed enemies. Now the main scene is `scenes/levels/arena_run.tscn` (`ArenaRun`, a `RaftSandbox` subclass; the sandbox itself is unchanged for dev and tests), directed by `RoomDirector` over `RoomSequence`:

1. **Arrival (room 0): the hero, her ball, the water.** Nothing else is on screen or on the water: no mace, no wound figure. The camera starts looking down at the water and tilts up over about seven seconds to bring the colosseum into view while its walls build in a frame at a time behind it (`DrownedColosseum.build_staged`). WASD rolls the ball from the start (footwork mode on). Then the curtains draw back.
2. **Through the gateway she takes up her mace.** Crossing the curtains turns the ball and chain on (`WreckingRig.set_equipped`, `MaceEquipped`). Placeholder: later it should be thrown to her (open, talk it through).
3. **One enemy, then a closed gate.** Rooms 1 to 4: thug, shieldman, spearman, netter, one at a time, gate shut until they are out. Then two pairs, then the old trio, then generated rooms (every other one introduces a kind not yet met, alone; the rest mix what she has met, a few more each time, spiked balls from step 6). Each room brings a short hint.
4. **Falling in is a free retry** of the same room. Wounds are healed and she is put back at the start each room; her ball keeps its damage for now.
5. **The arena has walls now:** `ArenaBounds` holds every raft inside the ellipse, makes the gate's facade solid and lets the open curtains through into the passage. Riding 10 m down the passage fades to black and the next room fades in (the same arena; a real track ride comes with Rounds).

Dev: `-- --room=<n>` starts at room n with the mace; `-- --intro-seconds=<s>` sets the opening tilt (0 skips it).

Not built: the control-prompt steps of the proposed tutorial above (those would replace the plain hint text), the adaptive difficulty director, and the two exit gates.

### Two exit gates (from you; to plan once rooms exist)

At the end of a room, two curtains:
- **Gate 1, carry on:** you keep your raft and wounds as they are. Your would-be stats are written on the curtain (raft size and mass, wounds).
- **Gate 2, start fresh:** your wounds are healed and your raft is set to a stated size and mass, also written on the curtain.

### Wounds, not health (from you; proposed, needs your sign-off)

Hits are meant to be brutal; the game is about not getting hit.

**Undervault check:** undervault's latest (`origin/main` `e6213ea`, the `[wounds]` work in `docs/features/wounds.md`) has free-form wounds of continuous severity on mech parts. Its zones read off them (foot/shin/knee, barrel/feeder/grip). Stagger is one meter for the whole mech, and wounds heal only on repair. It has **no light/medium/heavy tiers, no torso zone and no parry**, and none of it is in the toolkit. If the tiered version was decided on the other machine and not pushed, it isn't on GitHub.

We borrow its ideas (zones as lenses, effects that ease in, nothing that switches a weapon off outright), not its code (durability, repair, mech parts). It goes into the toolkit only once a second game uses the generic zone core.

- **Zones:** head, torso, chain arm, off arm, left leg, right leg. The hit point on the body capsule (height and side) picks the zone.
- **Tiers from the blow's force:**
  - **Light:** the smallest slow you can notice (about 5% for 3 s) plus a flinch.
  - **Medium:** a real slow (about 20%), mostly wearing off over about 8 s, with a little left.
  - **Heavy:** "really a problem": about 45%, and much of it stays.
  - What stays is the "health" that Gate 2 resets.
- **Effects:** every hit staggers a little.
  - **Torso:** you're slower overall and recover from stagger more slowly.
  - **Leg/foot:** walking is slower, you balance worse on that side (pushes move you further and stagger you longer), and the heel lock holds less.
  - **Chain arm:** the hand moves more slowly and with less reach, the spin spools up more slowly, and the launch aim wanders.
  - **Off arm:** weaker parries.
  - **Head:** a long flinch.
- **Same rules for enemies.** Wounding a low-level enemy's legs or arm is how technique makes them weak.
- **Crippled to the point of not attacking:** out of scope for now, as you said.

### Defence first: whirl, dodge, parry (proposed, needs your sign-off)

- **The overhead whirl is a shield.** While the ball spins above you at more than about 60% rate, an enemy strike whose weapon crosses the orbit is knocked aside: no hit, and the attacker is staggered. Moving the hand moves the shield. It costs you: you can't launch from a parry, and a shield (shieldman) or a net stalls the spin.
- **Dodge:** a quick, low, directional hop off the shell, built on the jump. It's fast along the surface and barely leaves the shell, and the heels lock on landing, so a dodge ends planted and ready to turn. No invulnerability: it works by being out of reach when the blow lands. Proposed keys: `Shift` + direction / `B` (brake moves off `Shift`; brake isn't used yet).
- **Parry:** a timed press (right mouse / `X`) catches the strike on the taut chain between your hands. In the last ~0.2 s of an enemy's wind-up it deflects the blow and staggers the attacker hard (an opening). Early or late, you take the hit. An off-arm wound shrinks the window.
- **Enemy defence:** each archetype gets a `defence_skill` (0 to 1): the chance to dodge or block your ball when it's coming. Low for the basic fighters, so technique beats them. The shieldman's shield is his defence.
- **Build order:** whirl shield → dodge → parry → enemy defence → wounds (zones, tiers, effects) → tutorial steps for each.
- ✅ Built 2026-11-12, all but the tutorial steps:
  - `Wounds`, `HeroGuard`, `RaftWalker.take_hit` and `dodge`, and the enemy `defence_skill`.
  - Tests in `tests/unit/test_defence_and_wounds.gd`.
  - Not yet visible on screen: wounds and deflections raise events (`WoundTaken`, `StrikeDeflected`), but there's no HUD or effect for them.

## Round 4: footwork rolls the ball (approved 2026-11-12)

From you: characters "jog in place" to rotate the ball. They also move around its surface, and everyone in the arena has some aptitude for rolling the ball without being rolled by it. Too-close audience members can be dragged into the arena (net, lasso) and show their comic ineptitude, which also shows side by side how well the AI handles the ball.

### Footwork instead of an invisible paddle

Today a raft drifts because its rider "paddles" it (an invisible push), and the roll is just a visual that follows the drift. Proposal: the ball's spin becomes real state, and **feet are the only engine**.

- **Spin:** each raft has an angular velocity. A rider's feet push the surface under them, which spins the ball.
- **Water:** a spinning ball churns the water and creeps the way its top is moving (a coupling of about 0.3, with drag), so spin becomes drift. Bumps and blows still shove rafts directly.
- **Rider:** each tick the surface under a rider carries them with the spin. What their feet do decides what happens:
  - feet matching the surface: they stay put while the ball turns ("jogging in place");
  - feet faster: they walk over the surface;
  - feet slower or still: the ball rolls them.

### Aptitude

Every character gets a rolling aptitude from 0 to 1, made of two parts:
- **Balance:** how much of the surface's motion under them their feet cancel without being told to. A pro stands still on a ball spinning beneath them; a novice is carried round and overcorrects.
- **Drive:** how much spin they can put into the ball per second.

| Who | Aptitude | Notes |
|---|---|---|
| Hero | 0.9 | |
| Thug | 0.85 | Quick feet |
| Shieldman | 0.7 | |
| Netter | 0.75 | |
| Spearman | 0.6 | |
| Brute | 0.4 | Heavy: hard to roll him, and he rolls badly |
| Spectator | 0.1 to 0.3 | |

Low aptitude shows as flailing: arm pinwheels (IK targets thrown wide), stumbles, falls. A fall is a forced slide toward the low side.

### Decided: a toggle between rolling the ball and walking across it (from you)

- Two footwork modes, toggled with **left stick click** on a pad and **Ctrl** on keyboard (Shift is dodge):
  - **Rolling the ball ("ball jog walk"):** the stick says where you want the ball to go, and your character jogs the right way on the spot (option B below).
  - **Walking across the ball:** the stick walks you over the surface, as before.
- Balance works in both modes; a low-balance character is rolled either way.
- AI fighters jog to steer their raft while holding their spot, and walk when they need to move to it.

### Neutral crates (from you)

- Floating crates, flat on top, that anyone can stand on and cross legally: landing on one is never a foul.
- They drift and bump like rafts but don't roll, and walking off an edge drops you.
- Stepping stones between rafts, for the hero and later for the AI.

### Intended, pinned for later (from you)

- **Fighters must keep contact with their own raft.** What breaks contact and what it costs isn't decided, and nothing enforces it yet.

### Background: which way does the stick roll the ball?

Real log-rolling runs backwards from what you'd expect. On top of the ball, running toward the enemy pushes the top of the ball away from them, so the ball travels *away*. To roll toward someone, you run away from them on the spot.

- **A. Physical:** the stick is where your feet run. Run away to roll in. It's honest and skill-based, and it's funny when a spectator gets it wrong.
- **B. Intended:** the stick is where you want the ball to go, and the character runs the right way on the spot automatically. When you're not on top, the stick still walks you across the surface.
- **Recommendation:** B for the player, with the footwork shown in the animation; AI fighters use the same. Spectators get A with low balance, which is where the comedy comes from.

### Built 2026-11-12/13

- Footwork, aptitude, the toggle (Ctrl / left stick click) and crates are in (`808dfd1`).
- **Crates are bridges:** 4 m long, laid across a gap.
- **Sizes (from you, revised 2026-11-13; raised 2026-11-14, see Fight pacing):** a raft's radius is 0.85 of its rider's reach (`EnemyArchetype.RAFT_RADIUS_OF_REACH`). The hero's reach counts as spin radius plus arm, 2.85 m, so her raft's radius is 2.42 m.
- **Reach bands (from you):**
  - SHORT 1.5-1.9 m: hand axes 1.7.
  - MEDIUM 2.1-2.7 m: sword 2.2, trident 2.4, great axe 2.6.
  - LONG 3.0 m and up: spear 3.3. Only the ball and chain and a thrown net go further.
- **Accuracy:** each fighter has a chance to whiff a strike that's in reach.
- **Open balance question:** a sword can't get at a spear who stays on top of his raft. Hacking barely dents a big wound-chain raft (2 cm in 30 s), so a spear who keeps missing still can't be put away. `test_a_sword_beats_a_spear_that_keeps_missing` is pending on that.
- **Sink:** you asked to wait on two-thirds submerged; it stays at 51%.
- **Hacking:** an enemy that can't reach its opponent but can reach his raft hacks the raft (`RaftFrame.take_blow`). Each blow chips it smaller (down to a minimum), hooks it in toward the attacker (a thrust shoves it away instead), and shakes everyone on it. A braced rider (standing still, not jogging) feels a quarter of the shake.
- **Aimed swings** (`EnemyPoses`): overhead, side and thrust, aimed at the actual target (a raft below, a head above) and varied per weapon.
- **Found with the small rafts:**
  - Nowhere on your raft is out of reach; a shieldman reaches you on top.
  - Two spearmen settle closer than they'd like (about 0.8 m, against the 1.3 m they want).
  - The spear's thrusts keep a faster shieldman off.
  - Fights end in seconds.
- **Not yet:** the hero's own wrecking-ball hits on rafts don't chip them on main. The raft-look branch's force-based damage does, once merged.

### Abductions (later; after footwork)

- A net or lasso that ends near the stands can snag a spectator and drag them in on a spare raft, or onto the nearest raft.
- They have low aptitude, no weapon, and panic: they try to stay on top and mostly can't.
- Whether they count for anything (points, a distraction enemies may swing at) is open.
- Needs: the crowd model to give up a body, a lasso (a hero tool? the netter's net?), and a flail animation.

### A footwork gym (dev scene + tests)

The same disturbances, side by side: identical rafts, one character on each (hero AI, each enemy type, a spectator), all hit by the same ball strike, raft shove and spin at once. It records like the duel.

Tests:
- A pro holds position on a ball spun at 1 rad/s; a spectator is carried off the top.
- Jogging in place spins the ball and moves the raft the expected way and speed.
- Drive scales the spin.
- The duel tests still hold, with footwork replacing the paddle: closers close, keepers keep distance, and nobody goes in the water unprovoked.

### Order

1. Spin state, water coupling and riders carried by spin.
2. Footwork and aptitude.
3. The brain steers by footwork (`paddle()` goes).
4. The gym and its tests.
5. Flail animation.
6. Abductions.

Steps 1-4 replace how rafts move, so every movement test is rerun against them.

## Round 5: fighting the fighter or his ball (from you, 2026-11-13)

Combat becomes two fights at once: the enemy, and the ball he stands on.

### First: the sword gets inside the spear's guard (building now)

The sword's edge against the spear is closing inside its guard: going round left or right and getting in close, where a spear is clumsy.
- **The spear is weak inside its guard:** a thrust at someone closer than about a third of its reach lands with a fraction of the force. A spear crowded on his own ball backs off to get his range back.
- **Closers flank and board:** a closer that's out-reached waits for the spear's recovery, or for him to look away, then leaps onto the spear's ball beside him, to his left or right rather than straight down the thrust line.
- **Defender's home advantage (AI):** when his ball is boarded, a fighter is sharper for a few seconds: faster wind-ups, sure strikes, quicker to turn.
- **Tests:** a sword beats a spear that keeps missing (pending until now); a sword boards a spear and lands blows inside his guard; the spear backs off when crowded on his own ball.

### The "can't leave your own ball" rule is dropped

Landing on someone's ball is no longer a foul (`RaftFoul` goes). In its place:
1. **Something to protect on your ball (opt-in):** a flag (CTF), a cosmetic, or something you must clear to unlock. It's a difficulty modifier you choose.
2. **Home advantage:** a fighter controls his own ball better than invaders do, and is sharpest in the moments around a boarding.
   - **The hero:** when her ball is boarded, the world slows for a moment while she keeps full speed. Built 2026-11-13 (`BoardedSlowMotion`): the world drops to 35% for 0.8 s, eases back over 0.5 s (real time), at most once every 4 s; her walking, hand and swing run at full speed.
   - **AI fighters:** a short boost (above).

### Balls as weapons

- **Armed balls:** sections of a ball can be spikes, pikes or blades. Rolled round, they spin through where the rider isn't standing.
  - They're good against leaping invaders and against fighters in reach.
  - Above all they're for hitting other balls.
  - **Built 2026-11-13 (`ArmedSection`):** one patch of nine iron spikes that turns with the ball.
    - Moving spikes (faster than 1.2 m/s against the target) chip, shake and shove a ball they ram, and wound any fighter they sweep into, the ball's own rider included; still spikes are safe to stand on.
    - Enemies get armed balls when the difficulty says so (`EnemyRafts.spawn_ring(..., armed)`; the sandbox has `--armed-balls` until the director exists). The hero's ball is plain.
    - An armed enemy within 2 m of its opponent's ball turns its spikes round to face it, rams, then falls back to its usual footwork while they recover.
- **Tethers:** chain one ball to another and drag it, steer it, or pull it into your spikes. Our balls already carry loose chain ends.
- **Several climbers on one ball:** every rider's footwork moves it (they add up or fight each other).
- **On or off the ball (the Ctrl / left stick click toggle):** each character chooses to be rolling the ball or walking across it. While walking across it ("off"), others take control of it more easily and you're easier to stagger.

### World traps (revised 2026-11-13: keep the camera low and tight)

You want the view low and tight, without much else going on in frame. So traps stay few and quiet:
- **Spikes on some of the walls:** obvious, static, and only a danger if a fight drifts into them.
- **Dormant until touched:** traps that sit still and readable until something sets them off (a ball bumping a trigger, a fighter stepping on a plate). Nothing swings on its own in the background.
- Swinging logs and big axe blades are parked unless one can be made dormant-until-triggered and readable in a tight shot.

### Built 2026-11-13 (from you)

- **Home advantage is +25%** (`RaftWalker.HOME_ADVANTAGE`): footwork on your own ball, and a boarded defender's wind-up and accuracy.
- **Jogging (rolling your ball) has a price:**
  - Only a jab or a quick sweep, no big swings.
  - A lighter blow.
  - Being unbraced, a hit you land pushes back on you: about 20% of the blow, against 5% braced. The hero's wrecking ball recoils on her the same way.
- **Landings sink a ball and buoyancy springs it back:**
  - A heavier lander sinks it further.
  - It never sinks more than a fifth of its radius.
  - Everyone else on the ball is jolted, and a heavier rider rides it out better.

### Waves and the wave machine (built 2026-11-13)

- **Built:**
  - `WaterWaves`: the swell plus wave fronts.
  - Rafts float on the waves, slide down their slopes, are carried along by fronts, and their riders are jolted by a fast rise.
  - The water line follows the waves, and trailing chains float on them.
  - The water shader displaces a finely subdivided arena plane with the same function.
  - `WaveMachine`: a sluice in the outer wall that is dormant until triggered (dev key 9, or `-- --wave-at=<s>`), then drops its gate and sends a front.
  - Tests in `tests/unit/test_waves.gd`.
- **Not yet confirmed by eye:** in review clips the front is hard to pick out against the swell from the follow camera. It needs a look (and maybe stronger crest foam or a bigger front).
- **Found alongside:** once you're knocked into the water, the follow camera flips upside down.

#### Original proposal

- **Waves:** one wave model, used by both the water's look and the rafts.
  - Each raft floats on the wave height under it (on top of its bob), and the wave's slope pushes it along.
  - The water shader draws the same waves, so what you see is what moves you.
- **The wave machine (a trap):** a sluice in the outer wall that, when set off, sends one big wave front across the arena.
  - Rafts in its path are lifted and shoved; riders on them are jolted like a landing, unless braced.
  - It's dormant until triggered (a lever, a ball bumping the wall, a timer in later rooms), and visible as a gate in the wall, which fits the low, quiet camera.
- **Order:** the wave model and floating on it first (with tests: a raft rides a passing wave up and down and drifts with it), then the shader, then the machine.

### Several climbers on one ball: what exactly (built 2026-11-13)

1. **Every rider's footwork counts.** Each grounded rider who is rolling the ball pushes its spin toward where they want it to go, as hard as their drive allows. Two riders rolling opposite ways fight, and the stronger drive wins.
2. **The owner counts more.** The ball's owner drives it at +25% (home advantage), so on your own ball you win an even tug-of-war.
3. **Weight tips the ball.** A rider standing out on the shoulder (past 40% of the radius from the top) makes the ball roll toward his side, more for heavier riders and lighter balls. On his own ball a rider counter-steps and tips it only a quarter as much, so it's a boarder near your edge who drags your ball over unless you work against it.
4. **On or off (the Ctrl / left stick click toggle):**
   - **"On" (rolling the ball):** you add to the spin and your footing is steadier. The jogging steadiness is already built.
   - **"Off" (walking across it):** you add nothing to the spin. On a ball someone else is also on, the roll carries you twice as far and blows shove you 30% harder.
5. **The AI already rolls its own ball under a boarder** (built 2026-11-13). With several climbers that becomes a real tug-of-war.

**Tests:**
- Two riders rolling opposite ways cancel out, and the owner wins a stalemate.
- A heavy rider on the shoulder tips the ball toward him.
- A rider who is "off" gets carried further and staggers more than one who is "on".

### Order after the sword work (approved 2026-11-13)

1. Several climbers per ball, and the on/off-ball control rules.
2. Armed balls (spike sections).
3. The hero's slow-motion on being boarded.
4. Protect-something objectives.
5. Tethers.
6. World traps: swinging logs first.

## Fight pacing (2026-11-14, branch `claude/fight-pacing-9acfb8`, needs your look)

From you: "the balls have gotten a bit small and things are a bit more chaotic than intended. I'd like to see a fight with a bit more circling, 'squaring up', and looking for / creating openings."

What read as chaotic in the clips (`logs/video/before_*.mp4`): the thug boarded the hero inside 3 s and she was in the water by 7 s; fighters jogged their balls nonstop; most of the "strikes" were hacks on the other ball (57 of ~89 in the duel set), so balls shook constantly; closers slammed balls together at full speed.

Built:
- **Bigger balls:** radius 0.85 of reach (was two thirds). Reach-equal was tried: a 3.3 m spear ball can't be cleared even by 15 clean blows from a boarder, and short weapons can't reach across at all, so every closer has to board.
- **`EnemyTactics`** (`scripts/enemies/enemy_tactics.gd`), per archetype `patience`, `feint_chance`, `reset_seconds`, `circling`:
  - **Ring and circling:** at its ring distance (a slack band round `engage_gap`) it alternates short circling pulses (rolling its ball sideways round the other's) with planted pauses. Closing in or backing off spirals rather than going straight, and eases off near the ring so balls meet without a slam.
  - **Openings:** recovering, a slower wind-up it can beat, off balance, driven down his ball, looking away, rolling his ball, or (the hero) her ball out on a sweep. It strikes into an opening at once; without one it waits out its patience, then feints or presses.
  - **Reset:** after an exchange it wants more gap for `reset_seconds` and won't board or press without an opening.
  - **Hacking** the other ball is only a way to make an opening: patience out, never as a reply.
  - **Boarding** needs an opening and no reset.
  - Personality: thug eager (0.6 s patience, feints often), shieldman middling, spearman patient (2.2 s), brute slow to circle and long to reset, no feints.
- **Enemies dig in after a blow** (slide friction 11, was 9): a clean hit staggers rather than dumps.
- **Boarding leaps aim against the real flight** (`RaftWalker.leap_onto` corrects its guess by simulating it): on bigger balls the old flat-pull guess sailed clean over the far side.
- A boarded spear steps back out of his guard while rolling his ball; a fighter in reach on the same ball holds and faces instead of walking into its man.

Measured (`tests/unit/test_duel_pacing.gd`, 6 pairings x 2 seeds, 20 s each):

| | before | after | asserted |
|---|---|---|---|
| raft travel spent circling | 0% | 54% | > 40% |
| seconds per strike | 2.20 | 2.98 | > 2.5 |
| strikes at the man into an opening | 66% | 95% | > 85% |
| rider-shoving bumps / min | 2.6 | 1.1 | < 2.0 |
| raft shakes / min | 27.3 | 13.6 | < 18 |
| mean bout (s, capped at 20) | 11.6 | 12.3 | > 12.0 |

Not solved: bouts are only a little longer. The thug still loses every pairing in 5-8 s, mostly by boarding a bigger ball and being beaten there by home advantage, or launched by a great-axe blow; that's reach and archetype balance, not pacing. `test_duels.gd`'s "two closers fight close" now compares against the two spears' gap (closers under 60% of it) instead of an absolute 0.5 m, since the ring and the bigger balls widen every gap.

## Main scene and sandbox (from you 2026-11-14; plan proposed, needs your sign-off)

From you: a main scene that does the tutorial and leads you through fights to introduce them, and a sandbox that's an empty arena you spawn into, with unlimited movement and no conditions. Choices are made in the scene, not through launch parameters.

**Sandbox: done** (`5241f9b`). Empty at start, no bout or restart, the water throws you back. 1-5 spawn a set in place of whoever is there, Alt+number larger ones, 6 clears the water. It stays the project's main scene until the new one exists.

**Main scene (`scenes/main.tscn`, becomes the project's main scene):** one continuous run on the hero's ball, a list of stages played in order. No scene reloads: a stage that's failed resets in place.

1. **Tutorial steps** (the 2026-11-11 proposal above, with what's been built since): walk, turn the camera, move the hand, spin and spin back, launch and tip the sweep, jump and plant, **footwork** (Ctrl: roll the ball), **dodge** (Shift), **parry** (right click). Each step is a prompt (keycap captions from surfer, the toolkit's prompt engine) and a "did they do it" event.
2. **Introductory fights**, each opened by one line saying what's new about this enemy, won by putting them all in the water. Falling in replays that fight. Proposed ladder:
   1. Thug (he boards: the shove, and the water).
   2. Shieldman (go round or over the shield).
   3. Spearman (outreached: close in or board him).
   4. Netter (range and the net).
   5. Brute (slow, huge blows: dodge and parry).
   6. Thug + shieldman (two at once).
   7. Graduation bout: three of them; winning returns you to a menu (sandbox / play again) until rooms and the gate ride exist.
3. **Getting between the two:** Pause menu gains "Sandbox" and "Main" buttons (UI raises a scene-change event; nothing in the UI calls a scene).
4. **Skip:** each tutorial step can be skipped by holding the pause key; a "Hints" setting (`SettingDef`) and saved progress come with the prompts, as proposed.

**Order of work (suggested):**
- **A. Fight ladder first** (main scene shell, stage list, the fights, retry, the intro lines on a backed panel, pause-menu switching). Playable within a session and uses only what's built.
- **B. Tutorial prompts** (copy surfer's `KeycapCaption` and prompt builder, the step checks). Larger: needs new prompt cases (WASD as one value, mouse buttons, both sticks).

Not in this: rooms, gates and the raft ride between arenas, score.

## Organisation

### Phase 1: "The swing feels good"

- **M1.0 Foundation.** ✅ Repo, copy, private remote. 🔄 This plan. 🔮 Trim bog-only systems, rename `Bog*`.
- **M1.1 Raft and walking.** `RaftFrame`, greybox raft of link cells on a sphere, kinematic player walker, camera with radial up.
- **M1.2 Ball and chain.** Hand from mouse, flail/spin/launch, chain rope visual, video capture of the target move. Strikes on raft cells: spray and mass loss by side.
- **M1.3 Enemies.** MakeHuman walker enemies that path to the player and melee; health; ball damage from contact speed; knockback; kill or knock-off into ragdoll.
- **M1.4 Rooms.** Curtain-gated rooms, raft travel between them, room-clear rule, health rule.
- **M1.5 Loot and score.** Floaters hooked by the ball, the bag and its four items, money, lives, mass refill, score and persisted high score, game over.

### Phase 2: "One more run"

Shop and weapon upgrades, more enemy types, procedural animation polish, arena look (drowned colosseum), audio ([AV_LATER.md](AV_LATER.md)).

## Open questions

Answered 2026-11-11: water loses the bout; win or lose you go on, and the next room adapts (harder after a win, easier after a loss); no health (sumo: hits push and stagger), UI text on backed panels (the scene-sky contrast check is dropped; `test_ui_text_in_panels` keeps every label on a panel), raft at zero mass (you fall off first), raft travel (a track after a cleared room), raft mass (shrink: speed, bump mass, room), raft damage (any weapon, by force), sweep plane (mouse after release tilts it), spin direction (from the hand's motion), archetypes (sword and shield, spear, hand axes, plus a netter and an axe brute), protagonist look (hair motion: surfer's approach, not spring bones).

1. **Enemy-raft contact cost:** fewer points, disqualification, or only no flourish? (Suggestion: no flourish plus a point penalty; disqualification seems harsh for an accidental bump.)
2. **Walking under the raft** (left open, 2026-11-11): the radial frame holds you to the shell anywhere, so nothing stops you walking down the side below the waterline and round the bottom. Keep that (a risky underwater route), or cap the walkable area at the waterline?
3. **What second chances (1-ups) and letters of encouragement do now,** with no health and the water ending the bout? Suggestion: a second chance saves you from one dunk (thrown back onto your raft instead of losing the bout); a letter of encouragement steadies you (less stagger for a while).

---
**Signature**: P1 O2
