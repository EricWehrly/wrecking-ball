# Plan: Wrecking Ball

Status: **2026-11-08: M1.1 and most of M1.2 built (raft sandbox, swing, first-pass visuals); awaiting your answers to [open questions](#open-questions).**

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
| `combat/` health, enemy defs, wave spawner (rework for walkers) | Bog design vault (`docs/design/`) and bog-only docs |

Trimming happens in its own commit after the swing greybox, so the baseline tests keep telling us what broke.

## Characters (MakeHuman)

The pipeline works on this machine ([NOTES.md](../NOTES.md#characters-makehuman)). The CC0 system pack has only modern clothes (casual/sport/work suits, shoes) and no Roman or arena gear. Options, cheapest first:

1. Greybox now: the CC0 sport suits and bare arms/legs, recoloured toward linen and leather; read as "dressed for heat".
2. Gear as simple Blender primitives skinned to the rig (straps, a manica on the chain arm, greaves, a subligaculum wrap, sandals), generated in `gen_humans.py`.
3. Community MakeHuman clothes (tunic, sandals, armour) if their licences suit; needs a licence check per asset.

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

1. **Raft travel:** how does the raft move between rooms? (a) drifts on its own once a room is clear, (b) walking rolls it like a circus ball, (c) hook scenery with the ball and reel the raft over.
2. **Raft mass:** what does losing mass do? Shrinks the radius, leaves holes you can fall into, slows the raft, or ends the run at zero?
3. **Raft damage on purpose:** is hitting your own raft only a penalty, or a tool (shed mass, move faster)?
4. **Walking under the raft:** can the player walk all the way around the sphere (camera flips with them), or is play limited to the upper half?
5. **Health per room:** reset to full each room, or carry over (and letters of encouragement matter more)?
6. **Characters:** first pass is option 2 (gear built in Blender, skinned to the rig): player, thug, netter, brute ([CHARACTERS.md](CHARACTERS.md)). Right archetypes and look?
7. **Sweep plane:** the spin and the long sweep stay in the hand's tangent plane. On a 6 m raft that plane clears the shell at 11 m, so the long sweep hits things beyond the raft (floaters, enemies coming in), not enemies standing on the far side of the shell. Should the sweep dip to hug the raft's curve?
8. **UI on a bright sky:** bog's UI standard assumes a dark sky (`test_ui_theme_contrast` fails on the midday arena). Backed panels for all HUD text, or a different theme?
9. **Spin direction:** always counter-clockwise from above (launch sweeps right to left), or from how the mouse is moving when the spin starts?

---
**Signature**: P1 O2
