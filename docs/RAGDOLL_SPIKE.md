# Ragdoll enemies: spike

Status: measured 2026-11-05/06 on one laptop (AMD Ryzen 7 8840U, 8 cores, Godot 4.7.2, Jolt, headless). Seam built and tested. Numbers rank approaches and policies; they are not frame budgets: tick times move by roughly 1.3-2x between runs on this machine, and other sessions were building and testing at the same time.

## Recommendation

**Hand-built `RigidBody3D` limbs with Jolt joints, 11 bones by default (6 for swarms), pooled, under an active-ragdoll budget that freezes or bakes settled dolls.** `scripts/ragdoll/`.

- **Cost is the number of awake limbs, about 8 us each on this machine, whatever the rig.** A doll that is asleep costs almost nothing (2200 sleeping limbs: 0.5 ms), a frozen/baked one nothing. So the question is never "how many dolls" but "how many awake limbs at once".
- **Feasible, for a 4 ms physics share:** about 500 awake limbs = 90 dolls of 6 bones, 45 of 11, 33 of 15. 200 simultaneous awake dolls cost 8 ms (6 bones), 18 ms (11), 24 ms (15): not feasible. 200 dolls *at rest* cost 0.4-0.6 ms at any bone count up to 15.
- **Stream proof:** 30 kills per second for 20 s (600 dolls, 11 bones) cost 10.6 ms p50 / 21.8 ms max unmanaged and 3.1-3.3 ms p50 / 4-5 ms p95 / 6.7 ms max with a cap of 30 active, whatever the freeze mode.
- Pseudo-ragdolls (1 body + swinging limb meshes: 1.7 ms for 200 awake dolls) are the cheap tier for swarms/trash mobs; they are in the same `RagdollRig` (`RagdollSpec.humanoid(1)` / `(3)`).
- `PhysicalBoneSimulator3D` is the same Jolt bodies plus skeleton work; it has no advantage for physics cost and gave worse sleeping in these runs (see caveat). Use it only if driving a skinned mesh turns out to need it; the data spec can build either (`SkeletonRagdoll`).

### Mandatory policies

| Policy | Why (measurement) |
|---|---|
| Sleeping on, **cone-twist/hinge joints** (not pins) | Pin joints or `can_sleep = false`: dolls never sleep, 5.3 / 4.0 ms at rest for 50 dolls (vs 0.2 ms). 6DOF joints: 55-77 limbs stay awake, 8-9 cm joint stretch. |
| **Active cap with oldest-first freeze** (`RagdollBudget`) | Bounds cost at the cap. Unmanaged streams reach 10+ ms. Freeze-on-sleep alone (no cap) still reached 8 ms at 30 kills/s. |
| **Age-based freeze** (4 s) | With ragdoll-vs-ragdoll collision on, piles never sleep: 25 dense dolls of 11 bones cost 3.2 ms *at rest*, 100 cost 10.1 ms. |
| **Ragdoll-vs-ragdoll collision off** by default (layer 8, mask ground+obstacles+ball) | Costs nothing in spread-out settling (3.9 ms off, 4.1 on, 50 dolls) but 1.6 vs 5.1 ms during a ball pass through a 50-doll pile and the piles above. The ball still hits dolls (tested). |
| **Batched gravity** (`RagdollGravity`) when gravity rotates | `GravityBody` per limb: no sleep, 6.4 / 12.8 ms at rest for 50 / 100 dolls at 90 degrees. Batched: 0.4 / 0.9 ms. Area3D override works but costs 2.5-5 ms even asleep and even unrotated. Unrotated world: engine gravity, zero cost. |
| **Spread the shot impulse** over limbs by mass (`hit_share` 0.4) | All of it on the chest: joint stretch 0.34 m (11 bones), 1.1 m (15), 2.3 m (22). 0.4 share: 0.20 / 0.18 / 0.41 m; 0.0: 0.12 / 0.15 / 0.19 m. |
| **Continuous CD** only where floors are thin | 50 dolls shot into a 5 cm floor at 25 m/s: 4 limbs tunnelled without, 0 with (+0.6-1.5 ms settle cost at 50-100 dolls). Damping did not help (2 tunnelled). |
| Pool and re-add | 0.36 vs 0.70 ms per 11-bone doll (20 at once: 7 vs 14 ms of spawn calls, first tick 1.9 vs 2.3 ms). Joint creation is most of the cost either way. |

Not worth tuning: damping (0 to 1.0 linear / 5 angular changed settle time and cost by under 10%), freeze mode (static, ghost and bake cost the same on the tick: static bodies are nearly free; choose by gameplay: only KEEP_STATIC lets the ball bump corpses), solver iterations (below).

## Approaches measured

Dolls dropped 0.25-0.9 m onto flat ground on a 1.5 m grid, 1.2 m tall, 5 kg total, collision between dolls off, Jolt defaults (10 velocity / 2 position steps). `settle` is the first 2 s, `rest` the 2 s after everything sleeps (or after 7 s).

Physics tick p50 in ms while settling, median of 3:

| config (bodies per doll) | 1 | 10 | 25 | 50 | 100 | 200 |
|---|---|---|---|---|---|---|
| alive: Node3D capsule (0) | 0.23 | 0.13 | 0.15 | 0.23 | 0.24 | 0.23 |
| alive: idle `AnimatableBody3D` capsule (1) | 0.24 | 0.20 | 0.18 | 0.24 | 0.24 | 0.18 |
| pseudo: 1 body + 5 swinging meshes | 0.29 | 0.23 | 0.43 | 0.56 | 1.09 | 1.67 |
| pseudo: 3 bodies + 4 swinging meshes | 0.62 | 0.94 | 1.40 | 2.22 | 4.03 | 8.21 |
| rigid 6 | 0.78 | 1.03 | 1.53 | 2.45 | 4.55 | 9.85 |
| rigid 11 | 0.80 | 1.28 | 2.31 | 4.19 | 9.16 | 17.87 |
| rigid 15 | 0.80 | 1.53 | 2.86 | 5.39 | 11.74 | 23.72 |
| rigid 22 | 0.92 | 2.25 | 4.32 | 9.59 | 18.91 | 37.26 |
| PhysicalBone 11 | 0.79 | 1.10 | 1.73 | 2.79 | 5.11 | 9.52 |
| PhysicalBone 15 | 0.80 | 1.71 | 3.26 | 6.75 | 14.72 | 29.83 |
| PhysicalBone 22 | 0.88 | 2.47 | 5.03 | 10.38 | 20.94 | 40.67 |

Tick p50 in ms at rest (after sleeping):

| config | 1 | 10 | 25 | 50 | 100 | 200 |
|---|---|---|---|---|---|---|
| pseudo 1 / pseudo 3 | 0.17 / 0.16 | 0.20 / 0.19 | 0.26 / 0.25 | 0.36 / 0.34 | 0.56 / 0.51 | 0.99 / 0.90 |
| rigid 6 | 0.17 | 0.25 | 0.20 | 0.30 | 0.29 | 0.61 |
| rigid 11 | 0.17 | 0.19 | 0.36 | 0.26 | 0.36 | 0.48 |
| rigid 15 | 0.20 | 0.19 | 0.26 | 0.35 | 0.30 | 0.44 |
| rigid 22 (many stay awake) | 0.28 | 0.27 | 0.98 | 0.33 | 1.24 | 1.26 |
| PhysicalBone 11 (many stay awake) | 0.26 | 0.30 | 1.11 | 1.77 | 2.61 | 4.22 |
| PhysicalBone 15 (many stay awake) | 0.19 | 0.46 | 1.39 | 1.82 | 2.60 | 5.45 |

Other columns (full data in `logs/perf/ragdoll_spike_*.json`, not committed):

- **Time to sleep** (whole set asleep): rigid 6 / 11 / 15 take 3.0-6.5 s at 1-200 dolls, rising with N; pseudo 2-3 s. Rigid 22 does not finish within 7 s from 25 dolls on (44-66 limbs still awake at 200): 0.04 kg toes and hands against a 1 kg chest. Sleep at 15 bones and below is fine. "Sleepy" thresholds (below) halve it.
- **Joint stretch after settling:** 0.01-0.02 m for all rigid rigs. **Floor:** nothing tunnelled in any settle run; limb origins reach y = 0.00.
- **Counts:** a doll is `bone_count` bodies and `bone_count - 1` joints (11 bones: 11 / 10). Contact counts are not available: the engine monitors (`PHYSICS_3D_COLLISION_PAIRS`, `ACTIVE_OBJECTS`, `ISLAND_COUNT`) read 0 under Jolt in 4.7, so awake-limb counts come from `PhysicsServer3D.body_get_state(SLEEPING)`.
- **Build / activate** (200 dolls at once, ms): rigid 11 builds in 203 and activates in 129; rigid 22 in 389 / 306. Fine behind a pool prewarmed at level load; not fine at runtime.
- **Caveat on PhysicalBone:** its numbers look better at 11 bones during settling but many bodies never fell asleep (176 of 2200 awake at 200 dolls), and 15 bones is dearer than rigid 15. My joint frames for it may not be ideal; the safe reading is "no cheaper than RigidBody limbs".
- **Caveat on pseudo:** the first run had the limb-swing `_process` running for sleeping dolls (5 ms at 200 dolls at rest); the table shows the fixed rig (anchor asleep means no update).

## Interaction cases

**Shot on death** (50 standing dolls, 25 m/s times the doll mass, random direction, ticks p50 / max over 3 s, 11 bones): 4.2 / 7.7 ms, first tick 2.9 ms; 6 bones 2.6 / 4.2; 15 bones 5.9 / 8.9; 22 bones 9.5 / 15.9. Half the limbs of an 11-bone doll are still awake after 3 s. Collision between dolls on or off made no difference here. Speeds peak at 35-49 m/s at full concentration, 27-29 m/s spread; nothing exploded or went NaN. See stretch in the policy table.

**Rolling ball through a 50-doll pile** (ball radius 0.5 / 1.0 / 1.6 m, mass 1 / 5 / 41 kg, driven with W through the middle of a settled pile; dolls 5 kg): the ball is not slowed by any of them and exits at the same speed (8.4 m/s at the pile, 12 after); pile displacement is small because the ball cuts a line. Tick p50 / p95 / max during the pass (ms, same for all three balls to within 15%):

| doll config | p50 | p95 | max | peak awake limbs |
|---|---|---|---|---|
| no dolls (ball alone) | 0.95 | 1.15 | 1.9 | 0 |
| pseudo 3, collide on | 0.65-1.7 | 1.1-2.8 | 1.7-4.0 | 63-78 of 150 |
| rigid 6, collide on | 2.0-2.8 | 3.2-3.7 | 4.3-4.7 | ~210 of 300 |
| rigid 11, collide off | 1.6-1.7 | 2.4-3.0 | 3.6-3.8 | 160-200 of 550 |
| rigid 11, collide on | 5.0-5.1 | 6.2-6.4 | 7.9-8.6 | ~490 of 550 |
| rigid 15, collide on | 6.6-7.5 | 8.5-9.6 | 12.0-12.2 | 600-730 of 750 |

Collision off wakes only the limbs the ball touches. Collision on wakes the whole pile. A heavier ball does not cost more; a lighter doll would need a different test (ball vs doll mass ratio is a design knob; at 1 kg ball and 5 kg dolls the ball always wins).

**Rotated gravity** (world turned 90 degrees about X, and 120 degrees about the diagonal, `Gravity` channel `world` turned with it; 50 / 100 dolls of 11 bones; rest = after settling; "engine" is the negative control and falls forever at 119 m/s):

| mode | rest p50 ms, 50 / 100 dolls (x90) | sleeps | lands on the rotated floor |
|---|---|---|---|
| engine gravity (control) | 5.9 / 6.8 | no | no |
| `GravityBody` per limb (550 / 1100 nodes) | 6.4 / 12.8 | no | yes |
| batched (`RagdollGravity`) | 0.4 / 0.9 | yes, 7 s | yes |
| `Area3D` gravity override | 3.1 / 5.0 | yes, 5 s | yes |

(Unrotated, all four are identical at rest except the area: 2.5 / 4.7 ms.) `GravityBody` is correct but its shared mode keeps limbs awake: its rest rule needs speed < 0.03 m/s on every body for 30 ticks, and jittering limbs sit just above it. The batched applier tests the whole doll every 6 ticks, so a doll is still when its fastest limb is.

**Budgeted stream** (11 bones, 20 s, median ms over the last 10 s; "bake"/"ghost"/"static" are the freeze mode; freeze after 0.3 s asleep or 4 s old; at most 150 frozen):

| policy | 10 kills/s p50 / p95 / max | 30 kills/s p50 / p95 / max | peak limbs of active dolls at 30/s |
|---|---|---|---|
| unmanaged, no pool | 3.7 / 6.4 / 10.0 | 10.9 / 15.8 / 21.6 | 6435 |
| unmanaged, pool | 3.2 / 5.1 / 7.8 | 10.6 / 15.6 / 21.8 | 6435 |
| freeze on sleep/age only, bake | 3.0 / 4.9 / 9.2 | 8.0 / 11.4 / 14.9 | 1177 |
| cap 30, freeze bake | 2.6 / 4.5 / 6.8 | 3.3 / 4.7 / 6.7 | 330 |
| cap 30, freeze ghost | 2.9 / 4.8 / 7.6 | 3.1 / 4.0 / 5.9 | 330 |
| cap 30, freeze static | 2.6 / 4.2 / 6.4 | 3.1 / 4.1 / 6.4 | 330 |
| cap 30, release oldest | 2.5 / 3.8 / 6.2 | 2.8 / 3.5 / 5.1 | 330 |
| cap 15, freeze bake | 1.6 / 3.4 / 5.0 | 2.3 / 3.0 / 4.5 | 165 |

Worst spawn call 1.8-3.9 ms (a kill that evicts and re-adds a rig). Freezing 100 settled dolls takes 12-31 ms in one go (bake the dearest), so the budget freezes one rig at a time as they settle, not all at the end.

**Jolt settings** (project settings, so they need `project.godot` or `override.cfg`; tested by `override.cfg` only, 100 dolls of 11 bones, and a 50-doll shot):

| setting | settle p50 | time to sleep | settle joint stretch | shot stretch / limbs awake at 3 s |
|---|---|---|---|---|
| defaults (10 velocity / 2 position steps) | 8.4 | 4.5 s | 0.016 | 0.53 / 297 |
| 4 / 1 | 8.3 | 6.0 s | 0.036 | 0.69 / 407 |
| 20 / 4 | 7.9 | 6.0 s | 0.007 | 0.27 / 220 |
| sleep velocity 0.15, time 0.2 s | 5.4 | 3.0 s | 0.016 | 0.53 / **0** |

(The shot column is the concentrated-impulse case.) Iteration counts change joint quality more than cost: 20 / 4 halves the stretch and cost nothing measurable while settling (the shot tick p50 was 4.7 vs 3.9 ms), 4 / 1 doubled the stretch and sleeps later. The sleep thresholds are the lever worth taking: dolls settle in 3 s instead of 4.5 and nothing is left awake after a shot. They are global for every body, including the ball: `sleep_velocity_threshold` 0.15 would let a slow ball fall asleep, so this is a call for the user, not applied. The cheaper in-scope substitute is the age freeze.

## Behavior findings

- **Layers.** Dolls are on layer 8 (`RagdollConfig.RAGDOLL_LAYER`, value 128) with mask ground+obstacles (+ ragdolls if enabled). Layer 7 (64) belongs to the gun hit bodies. Jolt collides two bodies when *either* mask includes the other's layer, so the ball (layer 1, mask 1) pushes dolls with no change to `ball.tscn` (unit-tested).
- **Stability.** No explosions, NaNs or floor tunnelling on a 1 m floor in any run. Thin (5 cm) floors tunnel without continuous CD. Joint stretch grows with rig size under a concentrated impulse (mass ratio: a chest of 1.5 kg against 0.04 kg toes); the mass floor `RagdollSpec.MIN_BODY_MASS` = 0.04 kg and the spread impulse contain it. Hinge limits (elbow 0-140, knee -140-0 degrees) are untuned.
- **Settling is slow, not heavy.** Standing dolls topple for 1-2 s and Jolt sleeps an island only after 0.5 s below threshold; 4-6 s to sleep is normal and the age freeze (4 s) covers the tail.
- **Frozen representation.** `KEEP_STATIC`/`GHOST` leave bodies in the physics world as static ones (free on the tick, still 11 nodes of physics state each); `BAKE` removes bodies and joints and leaves the meshes (cheapest for memory, the right default). Rendering cost of the leftover meshes is not measured.

## Not measured

- Rendering: skinned meshes, draw calls (each limb is a `MeshInstance3D`; 150 baked dolls of 11 limbs is 1650 meshes: a `MultiMeshInstance3D` bake is the next step), shadows.
- Animation blending from a living animated pose into the ragdoll (the doll spawns in its standing rest pose; matching the animated pose at death is `enemy.gd` integration).
- Contact counts (monitors unavailable), multi-threading scaling (Jolt used 16 threads here; fewer cores will cost more), GPU/frame-time interaction.
- Real enemy motion: dolls spawn standing and still; dead enemies that were running carry velocity.
- Tuned joint limits and masses; ragdoll-vs-ragdoll collision with tuned masses (only on/off).

## Enemy integration (not done; `enemy.gd` is out of scope)

1. A scene-level owner (the combat scene) creates one `RagdollPool` and `RagdollBudget` from a `RagdollSpec` and a `RagdollBudgetConfig` resource; prewarm the pool at level start (`pool.prewarm(n)`, 0.7 ms per doll). `budget.clear()` on wave end.
2. Subscribe a small spawner to `EnemyDied` on EventBus. `EnemyDied` has `position` only: it needs the killing shot's direction/strength (add `impulse` or `direction` to the event, filled by `CombatController` where it resolves damage), and the enemy's facing.
3. `Enemy.take_damage` keeps emitting `EnemyDied` and `queue_free()`; the alive mesh stays the capsule (or a skinned mesh), the ragdoll appears at `position` on the ground (`Transform3D(basis_facing, position - up * hit_radius)`).
4. `EnemyDef` gains `ragdoll_spec` (bone count, height from `hit_radius`, mass) or a reference to a shared spec.
5. If gravity rotates per dimension: set `RagdollConfig.gravity_mode = BATCHED`; `RagdollGravity` follows the `world` channel (the ball uses `player`).
6. Add the project layer name `ragdoll` for physics layer 8 (`project.godot`, owned elsewhere).
7. Counts that decide the budget: `max_active` about 40 for 11 bones (3.1 ms in the 30 kills/s stream), 70-90 for 6 bones; the tunable lives in `RagdollBudgetConfig`.
8. The skinned-mesh step: map the 53-bone `game_engine` skeleton to the physics bones (Part 2 of this spike).

## Generated humans (Part 2)

Three MakeHuman characters on the UE4-named `game_engine` rig (53 bones), generated by [tools/blender/gen_humans.py](../tools/blender/gen_humans.py) with MPFB2 2.0.18 and the CC0 system assets, one `.glb` each in `assets/characters/` (committed, with `humans_report.json` and `skeleton_game_engine.json`, the bone list with rest positions). Triangle counts are collapse-decimated to a budget, skinning survives it.

| character | height | build | clothes | triangles | size |
|---|---|---|---|---|---|
| `bruiser` | 1.30 m | male, heavy, muscular | `male_casualsuit03`, `shoes03` | 3960 | 181 KB |
| `scrapper` | 1.05 m | female, short, light | `female_sportsuit01`, `shoes05` | 3958 | 175 KB |
| `lanky` | 1.45 m | male, tall, thin | `male_worksuit01`, `shoes01` | 3960 | 179 KB |

Flat colours, no textures, no face rig or shape keys. Known roughness: the decimated clothes let skin show through in patches (leggings, sleeves) and the A-pose arms hang at about 45 degrees; both are cosmetic and a higher clothes budget or a small inflate fixes them. Preview: `blender.sh render_humans_preview.py` (author-only render in `logs/blender/`).

**Ran with native Blender 5.0.1, not docker.** Docker Desktop's engine was not running on this machine when Part 2 started (it had been earlier), so the toolkit's documented native fallback was used with the same env (`BLENDER_USER_EXTENSIONS`, `BLENDER_USER_CONFIG`, `MH_SYSTEM_ASSETS` pointing at the shared assets under `Games/assets/makehuman`). `docker-compose.yml` follows surfer's service and the toolkit contract but was not run here. Command:

```bash
BLENDER_USER_EXTENSIONS=$PWD/.blender-ext/extensions BLENDER_USER_CONFIG=$PWD/.blender-ext/config MH_SYSTEM_ASSETS=<games>/assets/makehuman/system blender --background --python tools/blender/gen_humans.py
```

**Skeleton to physics mapping** (data: [resources/ragdoll/game_engine_to_humanoid_11.tres](../resources/ragdoll/game_engine_to_humanoid_11.tres), class `RagdollSkeletonMap`). 20 of the 53 bones are driven; the rest (`Root`, fingers, toes) keep their local rest pose and follow their parent:

| physics bone (11-bone rig) | drives skeleton bones |
|---|---|
| `pelvis` | `pelvis`, `spine_01` |
| `chest` | `spine_02`, `spine_03`, `clavicle_l/r` |
| `head` | `neck_01`, `head` |
| `upperarm_l/r` | `upperarm_l/r` |
| `forearm_l/r` | `lowerarm_l/r`, `hand_l/r` (fingers follow the hand) |
| `thigh_l/r` | `thigh_l/r` |
| `shin_l/r` | `calf_l/r`, `foot_l/r` (`ball_l/r` follows the foot) |

`RagdollSkinDriver` binds a `Skeleton3D` to a `RagdollRig`: at bind time each driven bone stores its rest offset from its body (character turned to face -Z, scaled to the doll height), each frame it sets the bone's global pose from the interpolated body transform. Cost is 20 `set_bone_global_pose` calls per doll per frame, not measured. In the dev scene press **H** to drop a human (cycling the three) driven by an 11-bone ragdoll with a random shot; the unit test checks the head bone stays attached to the head limb. The ragdoll bodies are the spec's capsules and boxes, not fitted to each character's proportions, so limbs and skin do not coincide exactly; fitting a spec per character from `skeleton_game_engine.json` is the next step.

## Reproduce

```bash
etk test --timeout 3000 --test-path res://tests/perf/perf_ragdoll_spike.gd -gconfig= -- --fixed-fps 60
```

Settings (environment): `RAGDOLL_SPIKE_SETS` (approach, collide, dense, pseudo, policy, shot, shotshare, ball, gravity, spawn, stream), `RAGDOLL_SPIKE_RUNS` (default 3, per-field median), `RAGDOLL_SPIKE_COUNTS`, `RAGDOLL_SPIKE_ONLY`, `RAGDOLL_SPIKE_TAG`. Rows go to `logs/perf/ragdoll_spike_<tag>.json`. Method as in [GUN_SPIKE.md](GUN_SPIKE.md): wall time between consecutive `physics_frame` signals under `--fixed-fps 60`, stability probed between timed chunks and excluded from the timing. Jolt settings were varied with a temporary `override.cfg`. Dev scene: `scenes/ragdoll/ragdoll_spike.tscn` (1/2/3 spawn 10/50/100 alive, K kill all, N kill nearest, C clear, P collision, B bones, G gravity mode, F freeze mode, M max active, T tilt arena and gravity 25 degrees, H drop a generated human driven by a ragdoll).

---
**Signature**: P1 O2 L1
