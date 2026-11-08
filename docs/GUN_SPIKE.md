# Guns on a sphere: spike (Milestone 1.2)

Status: measured 2026-11-05 on one laptop; seam built and tested. The numbers below are for ranking approaches, not for budgets: tick times move by roughly 2x between runs on this machine (see [Noise](#noise)).

## Question

[Technical-Design](design/Technical-Design.md) expects 50-100 guns on the ball typically and 200+ at most. Guns change the ball's contact shape, so count-only frame times are not enough. For N = 0, 25, 50, 100, 200, 400 guns, in four ways of putting the guns on the ball: what does a physics tick cost, and does the ball still roll, climb and behave under rotated gravity?

## Approaches

All four are modes of `GunRig` ([scripts/guns/gun_rig.gd](../scripts/guns/gun_rig.gd)). At equal N they get the same radius and total mass from `GunLoad`, so differences come from the approach alone. Guns are `0.2 x 0.1 x 0.2` m boxes of 0.1 kg, spread evenly (farthest-point order over a 400-point Fibonacci lattice); the ball core is the existing `Ball` (radius 0.5, 1 kg) on Jolt.

| Mode | What a gun is in the physics world | Rolling shape |
|---|---|---|
| `COLLISION_CHILD` (a) | A `CollisionShape3D` child of the ball's `RigidBody3D`; the ball carries all the mass | Sphere of the shell radius R plus N boxes sticking out 0.1 m |
| `JOINTED_BODY` (b) | A `RigidBody3D` per gun, pinned to the ball by a fully locked `Generic6DOFJoint3D`; guns feel the ball's gravity, ball keeps only its core mass | As (a), but the boxes are separate bodies |
| `KINEMATIC_BODY` (b, cheap) | An `AnimatableBody3D` per gun moved to follow the ball each tick; on its own layer, collides with the world only, never with the ball | Sphere of radius R + 0.05 (covers the gun layer) |
| `VISUAL_ONLY` (c) | Nothing; the mesh is a child of the ball | Sphere of radius R + 0.05 |

R is `GunLoad`'s shell radius: guns may cover half the shell area (`SHELL_PACKING`), so R = max(0.5, sqrt(N x 0.04 / 0.5 / 4 pi)). That is 0.5 m up to about 40 guns, 0.8 m at 100, 1.6 m at 400 (rounded up to 0.05 m steps).

## Method

Harness: [tests/perf/gun_spike_harness.gd](../tests/perf/gun_spike_harness.gd), driver [tests/perf/perf_gun_spike.gd](../tests/perf/perf_gun_spike.gd) (named `perf_` so the regular suite never collects it). Headless, Jolt, 60 Hz, `-- --fixed-fps 60`:

```bash
etk test --timeout 3000 --test-path res://tests/perf/perf_gun_spike.gd -gconfig= -- --fixed-fps 60
```

- **Tick time.** The wall time between two consecutive `physics_frame` signals while the ball is driven forward on flat ground (60 warm-up ticks, 240 measured, median of 3 runs by p95). It is the whole frame, so it includes about 0.2 ms of engine and test overhead that the N=0 row shows. Godot's `TIME_PHYSICS_PROCESS` monitor was tried first and rejected: it refreshes about once a second ([lessons](../.github/lessons-learned.md)).
- **Rolling.** Same run: distance covered in the 4 s measured, sideways drift, standard deviation of the ball's centre height (how much it hops), and the fraction of ticks `Ball.is_grounded` held.
- **Climb.** A wedge ramp whose height is 6 outer radii (3 m at N=0), start 5 m + 3 radii back, driving 6 s. "Climbs" means the centre ended up above the top of the ramp plus 0.7 radii. The existing climb limit is 45 degrees: 40 must climb, 50 must not (`test_climb_angle` / `test_gravity_invariance` cannot run in bog, see [lessons](../.github/lessons-learned.md), so this harness has its own wedge).
- **Rotated gravity.** Three world orientations (identity, 90 degrees about X, 120 degrees about the (1,1,1) diagonal) with the ball's `GravityFrame` rotated with it, as in `test_gravity_invariance`: rest height, whether it falls asleep in 2 s, creep while resting, and forward distance in 1.5 s compared with the unrotated case.
- **Attach cost.** Wall time to build N guns at once, and to attach one more gun to an existing arrangement (`GunRig` moves every gun when the radius changes; radius grows in 0.05 m steps so most attaches do not).

## Findings

Numbers are from the final run; the complete tables (every metric, every N) are at the end. "Baseline" is the unarmed ball: 0.21 ms p50 per tick, 0.27 ms p95.

### Cost

| Tick p50 (p95), ms | N=100 | N=200 | N=400 |
|---|---|---|---|
| `VISUAL_ONLY` | 0.22 (0.28) | 0.28 (0.39) | 0.40 (0.55) |
| `COLLISION_CHILD` | 0.28 (0.38) | 0.36 (0.57) | 0.59 (0.89) |
| `KINEMATIC_BODY` | 0.41 (0.66) | 0.81 (1.18) | 1.51 (2.15) |
| `JOINTED_BODY` | 0.51 (0.70) | 1.05 (1.67) | 2.32 (3.28) |

- **Count is not the problem.** Every mode at 400 guns is under 4.5 ms at worst (p95 3.3 ms, max 4.5 ms for the most expensive); one tick at 60 Hz is 16.7 ms. 200+ guns is affordable in all four modes: the worst tick at 400 is about a quarter of the budget.
- Extra shapes on one body (`COLLISION_CHILD`) are the cheapest way to have per-gun collision: about 0.9 us per gun. Separate bodies cost about 3 us per gun (kinematic followers, which include a per-tick GDScript sync of N transforms) to 5 us (joints).
- `VISUAL_ONLY` is almost free: +0.19 ms at 400.
- **Rendering is not measured.** The runs are headless. 400 `MeshInstance3D`s are 400 draw calls today; a `MultiMeshInstance3D` per gun type is the usual fix when it matters.
- **Attach hitch.** Moving every gun when the radius changes was the first design: attaching the 400th gun cost 149 ms with `COLLISION_CHILD`, 118 ms with joints (first run, naive rebuild-all). The radius now grows in 0.05 m steps, so an attach is 0.3-0.9 ms unless it crosses a step; a step crossing repeats the "build N at once" cost (4.6 ms at 100, 12.7 ms at 200, 58 ms at 400 for `COLLISION_CHILD`, 37-58 across runs; 40 ms for joints; 9-12 ms for the two sphere modes). At 400 guns the radius crosses a step about every 25th pickup, so that is a hitch of several frames if nothing spreads it out.

### Behavior

- **`VISUAL_ONLY` and `KINEMATIC_BODY` roll exactly like the unarmed ball**, only bigger: the same 45.1 m in 4 s at every N (drive force scales with mass, so size does not slow it), zero hop, grounded on 100% of ticks, asleep at rest in all 3 gravity orientations, no creep, rotated-gravity spread 0.0, climbs 40 degrees and not 50 at every N. (They are the same sphere; the kinematic hit bodies only add cost, once they are kept from colliding with the ball. A first run without that exception showed the gun bodies shoving the ball: see lessons.)
- **`COLLISION_CHILD` rolls, but not like the ball.** Distance in 4 s falls to 73-90% of baseline (33-41 m vs 45), worst at N=50. The ball hops on the gun corners: height std dev 4-9 cm, and `is_grounded` holds on only 51-83% of ticks. That flicker matters: it fires `BallLanded` and `BallGroundedChanged` events on every hop, cuts drive through `air_control` while "airborne", and arms the active-bounce logic. It rests on the gun tips (rest height R + 0.1, not R). At N>=100 it never falls asleep (0 of 3 orientations; 2 of 3 at N=50) and creeps 7-18 cm in 2 s. Climbing is intact (40 passes, 50 blocked, peak heights within 15% of baseline) and rotated gravity changes forward distance by at most 9.4%, so the climb rules and gravity frame do work with shape-bearing bodies. Bumpiness fades as guns get small against the ball (std dev 9 cm at N=25 to 4.7 cm at N=400), but it never goes away.
- **`JOINTED_BODY` does not work as built.** 25 guns already reach only 39% of the distance (17.7 m) and fail the 40 degree ramp; from 100 guns the ball leaves the floor (rest height 13 m and 10 m, negative distance, grounded 0%). It never sleeps and creeps up to 14 m. Gun bodies of 0.1 kg pinned to a 1 kg core with the default Jolt solver is a bad mass ratio, and I did not tune it (heavier core, more solver iterations, softer joints). Even if tuned it is the most expensive mode and the worst sort of constraint load, so it was not chased.
- **Rotated gravity** is not a differentiator for the two good modes (spread 0.000 for the sphere modes, at most 0.094 for `COLLISION_CHILD`). The toolkit's gravity applier, rest rule and `Ball` ground ray all work with the seam; the ground ray length follows the outer radius (tested).

### Noise

Whole-matrix repeats on this laptop (Ryzen 7 8840U, headless): tick p50 at N=400 across three runs was 0.51 / 0.56 / 0.59 ms (`COLLISION_CHILD`), 1.90 / 2.99 / 2.32 ms (`JOINTED_BODY`), 0.31 / 0.35 / 0.40 ms (`VISUAL_ONLY`); baseline 0.21 / 0.19 / 0.21. Treat ratios within about 30% as the same. An earlier attempt with Godot's `TIME_PHYSICS_PROCESS` monitor showed 2-10x swings because that monitor refreshes about once a second. Roller-ball's `PerfRecorder` reads the monitor the same way, so its p95 and max columns are probably staircases too (not checked there).

## Recommendation

**Roll on one sphere that covers the gun layer; keep gun collision off the rolling body.** That is `VISUAL_ONLY` and the default `GunRig.mode`.

1. **Rolling:** one `SphereShape3D` of radius R + half the gun height, sized by `GunLoad` (this is `VISUAL_ONLY`). It keeps every number the existing ball has: grounding, sleep, climb limit, gravity frames. Cost at 400 guns is +0.2 ms.
2. **Gun hits (enemy fire, bond damage):** not needed for movement, so decide at Milestone 1.3. First choice is no physics at all: map the impact point to the nearest sockets (`GunRig` already has the lattice) and weaken those bonds. If individual gun colliders turn out to be necessary, `KINEMATIC_BODY` gives them for +1.1 ms at 400 (they follow the ball on their own layer and never touch the ground), with `COLLISION_CHILD`-style shapes ruled out by the hop and sleep results.
3. **Do not use joints** for this.
4. **Use `COLLISION_CHILD` only if the user wants a bumpy ball.** It is the cheapest per-gun collision and climbs correctly, but it costs 10-27% of speed, makes grounded state flicker and keeps the ball awake at 100+ guns. If kept, those would need ground-state smoothing and a rest rule that tolerates rocking, which is more than a seam.

**What N is feasible.** Physics cost allows 400 in every mode that works; the target of 50-100 typical and 200+ max is comfortable. The limits that remain are rendering (untested here; use a MultiMesh), the 400-socket lattice (`GunRig.SOCKET_CAPACITY`; raise it for more), and the attach hitch (spread the relayout over a few ticks, or step the radius coarser).

**If 200+ turns out to be too costly later**, cut in this order: (1) draw guns with a MultiMesh instead of 400 nodes, (2) update kinematic hit bodies only for guns facing the nearest enemy or at half rate, (3) drop per-gun hit bodies for socket lookup, (4) share one hit volume per cluster of guns.

### Caveats

- One machine, one engine (Jolt 4.7.2), headless. Absolute milliseconds will differ on other hardware; the ordering did not change across runs.
- Greybox guns: one box shape each (0.2 x 0.1 x 0.2 m, 0.1 kg). Real guns with several shapes would multiply `COLLISION_CHILD` and the body counts by the shapes per gun.
- Guns were spread evenly. Gameplay attaches in a connected cluster (the bond rule), so a real ball will be lopsided; centre-of-mass offset and its effect on rolling are not measured. `VISUAL_ONLY` also uses the inertia of a solid sphere with the full mass, not a shell with guns on it.
- Nothing hits the guns yet, so what "a gun is hit" costs is open.
- The ramp is a wedge 6 outer radii high; the existing `ProfileRamp` tests cannot run in bog, so the climb result is comparative (N=0 matches the expected 40 pass / 50 blocked), not a replacement for them.
- The `JOINTED_BODY` result is an untuned first attempt.

## The seam (what was built)

All in [scripts/guns/](../scripts/guns/), scenes in [scenes/guns/](../scenes/guns/), exercised in [scenes/dev/gun_spike.tscn](../scenes/dev/gun_spike.tscn) (keys: 1-4 mode, G drop a gun, F add 25, I interior gun, X knock one off, C clear).

- `Gun`: state (`FREE`, `PULLED`, `HOLDING`, `ATTACHED`), drift after being knocked off, placement (`SURFACE`, `INTERIOR`).
- `GunRig` (child of the ball): bonding points, the magnetic pull, the hold, `attach_now`, `detach`, `attach_interior`, `fill_evenly`, `set_mode`. It applies `GunLoad` to the ball: core `SphereShape3D` radius (it replaces the shared sub-resource), mesh scale, `mass`, ground ray length.
- `GunLoad`: pure size and density arithmetic. Surface guns need shell area (so radius grows with the square root of their count), interior guns need volume; the ball is as big as the larger demand. At 200 guns: surface-only R = 1.13 m, interior-only R = 0.76 m and about 3x the density (5x at 400). `drive_scale` (density relative to the unarmed ball, clamped to 0.5-2) is computed but **not applied**: the ball's drive is `acceleration x mass`, so density currently changes impact, not speed. Applying it needs a hook in `Ball`, which this spike left alone.
- `GunSocketLattice`: 400 Fibonacci points, neighbours, and a farthest-point fill order.
- Events on `EventBus`: `GunAttached`, `GunDetached`, `GunLoadChanged`. No `signal` is declared.
- **Attach rule:** a gun is pulled toward the nearest free socket whose bonds are at least 2 and attaches after holding those bonds for 0.5 s; losing them resets the hold and releases the gun. A bond is the core (always one) plus each occupied neighbouring socket; an empty ball bonds its first gun to the core alone so the first gun can attach. This reads the design ("connect to 2+") as "the ball and one neighbouring gun". Not enforced: detaching a gun can leave neighbours with fewer than 2 bonds.
- Tests: [test_gun_load.gd](../tests/unit/test_gun_load.gd), [test_gun_rig.gd](../tests/unit/test_gun_rig.gd) (attach, detach, hold timing, events, bond rule, mode shapes, mass and radius, interior vs surface).

## Judgment calls for the user

1. **Bumpy or smooth ball.** The recommendation chooses smooth. If the spiky, hopping feel of `COLLISION_CHILD` is part of the fantasy, say so; it changes what has to be built.
2. **The attach rule's reading of "2+ connections"** (core plus one neighbour, first gun free).
3. **Density's effect on speed** (`drive_scale`): what density should buy (acceleration, top speed, impact), then wire it.
4. **Visible size jumps.** The collision radius and mesh step by 5 cm; at 400 guns that is a pop every ~25 pickups. Smooth the visual, or keep it?
5. **How gun hits work** (socket lookup vs real colliders), at Milestone 1.3.

## Full tables

Final run (run C). The raw rows are in [gun_spike_data.json](gun_spike_data.json). N=0 is a single plain ball (identical in all modes), so it is repeated across columns.

Machine: AMD Ryzen 7 8840U w/ Radeon 780M Graphics, , Godot 4.7.2-stable (official), Jolt Physics

**Physics tick p50 (ms), driving**

| N | COLLISION_CHILD | JOINTED_BODY | KINEMATIC_BODY | VISUAL_ONLY |
|---|---|---|---|---|
| 0 | 0.21 | 0.21 | 0.21 | 0.21 |
| 25 | 0.22 | 0.34 | 0.31 | 0.21 |
| 50 | 0.23 | 0.38 | 0.33 | 0.22 |
| 100 | 0.28 | 0.51 | 0.41 | 0.22 |
| 200 | 0.36 | 1.05 | 0.81 | 0.28 |
| 400 | 0.59 | 2.32 | 1.51 | 0.40 |

**Physics tick p95 (ms), driving**

| N | COLLISION_CHILD | JOINTED_BODY | KINEMATIC_BODY | VISUAL_ONLY |
|---|---|---|---|---|
| 0 | 0.27 | 0.27 | 0.27 | 0.27 |
| 25 | 0.29 | 0.43 | 0.42 | 0.26 |
| 50 | 0.31 | 0.52 | 0.44 | 0.26 |
| 100 | 0.38 | 0.70 | 0.66 | 0.28 |
| 200 | 0.57 | 1.67 | 1.18 | 0.39 |
| 400 | 0.89 | 3.28 | 2.15 | 0.55 |

**Physics tick max (ms), driving**

| N | COLLISION_CHILD | JOINTED_BODY | KINEMATIC_BODY | VISUAL_ONLY |
|---|---|---|---|---|
| 0 | 0.35 | 0.35 | 0.35 | 0.35 |
| 25 | 0.46 | 0.62 | 0.50 | 0.35 |
| 50 | 0.34 | 0.67 | 0.87 | 0.33 |
| 100 | 0.52 | 0.86 | 1.11 | 0.51 |
| 200 | 0.80 | 2.37 | 1.69 | 0.55 |
| 400 | 1.18 | 4.49 | 2.68 | 0.76 |

**Distance driven in 4 s (m)**

| N | COLLISION_CHILD | JOINTED_BODY | KINEMATIC_BODY | VISUAL_ONLY |
|---|---|---|---|---|
| 0 | 45.1 | 45.1 | 45.1 | 45.1 |
| 25 | 36.5 | 17.7 | 45.1 | 45.1 |
| 50 | 33.1 | 13.1 | 45.1 | 45.1 |
| 100 | 35.4 | -4.1 | 45.1 | 45.1 |
| 200 | 39.5 | 0.6 | 45.1 | 45.1 |
| 400 | 40.7 | -4.0 | 45.1 | 45.1 |

**Height wobble while rolling, std dev of centre height (m)**

| N | COLLISION_CHILD | JOINTED_BODY | KINEMATIC_BODY | VISUAL_ONLY |
|---|---|---|---|---|
| 0 | 0.0000 | 0.0000 | 0.0000 | 0.0000 |
| 25 | 0.0912 | 0.0122 | 0.0000 | 0.0000 |
| 50 | 0.0836 | 0.0098 | 0.0000 | 0.0000 |
| 100 | 0.0653 | 1.4258 | 0.0000 | 0.0000 |
| 200 | 0.0416 | 0.8310 | 0.0000 | 0.0000 |
| 400 | 0.0466 | 2.6402 | 0.0000 | 0.0000 |

**Sideways drift in 4 s (m)**

| N | COLLISION_CHILD | JOINTED_BODY | KINEMATIC_BODY | VISUAL_ONLY |
|---|---|---|---|---|
| 0 | 0.00 | 0.00 | 0.00 | 0.00 |
| 25 | 2.05 | 1.50 | 0.00 | 0.00 |
| 50 | 1.84 | 2.99 | 0.00 | 0.00 |
| 100 | 1.57 | 8.42 | 0.00 | 0.00 |
| 200 | 0.69 | 1.51 | 0.00 | 0.00 |
| 400 | 0.11 | 3.22 | 0.00 | 0.00 |

**Fraction of ticks grounded**

| N | COLLISION_CHILD | JOINTED_BODY | KINEMATIC_BODY | VISUAL_ONLY |
|---|---|---|---|---|
| 0 | 1.00 | 1.00 | 1.00 | 1.00 |
| 25 | 0.66 | 1.00 | 1.00 | 1.00 |
| 50 | 0.51 | 1.00 | 1.00 | 1.00 |
| 100 | 0.57 | 0.00 | 1.00 | 1.00 |
| 200 | 0.77 | 0.01 | 1.00 | 1.00 |
| 400 | 0.83 | 0.23 | 1.00 | 1.00 |

**Climbs the 40 degree ramp**

| N | COLLISION_CHILD | JOINTED_BODY | KINEMATIC_BODY | VISUAL_ONLY |
|---|---|---|---|---|
| 0 | true | true | true | true |
| 25 | true | false | true | true |
| 50 | true | false | true | true |
| 100 | true | true | true | true |
| 200 | true | true | true | true |
| 400 | true | true | true | true |

**Climbs the 50 degree ramp (should not)**

| N | COLLISION_CHILD | JOINTED_BODY | KINEMATIC_BODY | VISUAL_ONLY |
|---|---|---|---|---|
| 0 | false | false | false | false |
| 25 | false | false | false | false |
| 50 | false | false | false | false |
| 100 | false | true | false | false |
| 200 | false | true | false | false |
| 400 | false | true | false | false |

**Peak height over ramp height, 40 degrees**

| N | COLLISION_CHILD | JOINTED_BODY | KINEMATIC_BODY | VISUAL_ONLY |
|---|---|---|---|---|
| 0 | 1.20 | 1.20 | 1.20 | 1.20 |
| 25 | 1.06 | 0.17 | 1.21 | 1.21 |
| 50 | 1.07 | 0.10 | 1.19 | 1.19 |
| 100 | 1.05 | 2.52 | 1.16 | 1.16 |
| 200 | 1.03 | 1.34 | 1.14 | 1.14 |
| 400 | 1.02 | 1.25 | 1.11 | 1.11 |

**Peak height over ramp height, 50 degrees**

| N | COLLISION_CHILD | JOINTED_BODY | KINEMATIC_BODY | VISUAL_ONLY |
|---|---|---|---|---|
| 0 | 0.51 | 0.51 | 0.51 | 0.51 |
| 25 | 0.17 | 0.14 | 0.45 | 0.45 |
| 50 | 0.23 | 0.09 | 0.41 | 0.41 |
| 100 | 0.29 | 2.52 | 0.31 | 0.31 |
| 200 | 0.16 | 1.42 | 0.24 | 0.24 |
| 400 | 0.18 | 1.25 | 0.19 | 0.19 |

**Rest height of the ball centre (m)**

| N | COLLISION_CHILD | JOINTED_BODY | KINEMATIC_BODY | VISUAL_ONLY |
|---|---|---|---|---|
| 0 | 0.500 | 0.500 | 0.500 | 0.500 |
| 25 | 0.600 | 0.556 | 0.550 | 0.550 |
| 50 | 0.700 | 0.664 | 0.650 | 0.650 |
| 100 | 0.900 | 13.333 | 0.850 | 0.850 |
| 200 | 1.252 | 10.455 | 1.200 | 1.200 |
| 400 | 1.705 | 3.129 | 1.650 | 1.650 |

**Rest height spread across rotated gravity (m)**

| N | COLLISION_CHILD | JOINTED_BODY | KINEMATIC_BODY | VISUAL_ONLY |
|---|---|---|---|---|
| 0 | 0.0000 | 0.0000 | 0.0000 | 0.0000 |
| 25 | 0.0000 | 0.0061 | 0.0000 | 0.0000 |
| 50 | 0.0000 | 0.0001 | 0.0000 | 0.0000 |
| 100 | 0.0000 | 5.8649 | 0.0000 | 0.0000 |
| 200 | 0.0006 | 0.1848 | 0.0000 | 0.0000 |
| 400 | 0.0033 | 0.1432 | 0.0000 | 0.0000 |

**Largest creep while resting (m in 2 s)**

| N | COLLISION_CHILD | JOINTED_BODY | KINEMATIC_BODY | VISUAL_ONLY |
|---|---|---|---|---|
| 0 | 0.000 | 0.000 | 0.000 | 0.000 |
| 25 | 0.044 | 0.228 | 0.000 | 0.000 |
| 50 | 0.050 | 0.873 | 0.000 | 0.000 |
| 100 | 0.066 | 6.145 | 0.000 | 0.000 |
| 200 | 0.107 | 3.328 | 0.000 | 0.000 |
| 400 | 0.179 | 14.311 | 0.000 | 0.000 |

**Fell asleep at rest (of 3 orientations)**

| N | COLLISION_CHILD | JOINTED_BODY | KINEMATIC_BODY | VISUAL_ONLY |
|---|---|---|---|---|
| 0 | 3 | 3 | 3 | 3 |
| 25 | 3 | 0 | 3 | 3 |
| 50 | 2 | 0 | 3 | 3 |
| 100 | 0 | 0 | 3 | 3 |
| 200 | 0 | 0 | 3 | 3 |
| 400 | 0 | 0 | 3 | 3 |

**Forward-distance spread across rotated gravity (fraction)**

| N | COLLISION_CHILD | JOINTED_BODY | KINEMATIC_BODY | VISUAL_ONLY |
|---|---|---|---|---|
| 0 | 0.000 | 0.000 | 0.000 | 0.000 |
| 25 | 0.046 | 0.053 | 0.000 | 0.000 |
| 50 | 0.094 | 0.001 | 0.000 | 0.000 |
| 100 | 0.050 | 1.920 | 0.000 | 0.000 |
| 200 | 0.032 | 0.166 | 0.000 | 0.000 |
| 400 | 0.024 | 0.490 | 0.000 | 0.000 |

**Build N guns at once (ms)**

| N | COLLISION_CHILD | JOINTED_BODY | KINEMATIC_BODY | VISUAL_ONLY |
|---|---|---|---|---|
| 0 | 0.0 | 0.0 | 0.0 | 0.0 |
| 25 | 0.8 | 2.1 | 0.8 | 0.5 |
| 50 | 2.1 | 4.1 | 1.9 | 1.2 |
| 100 | 4.6 | 8.3 | 2.7 | 2.3 |
| 200 | 12.7 | 19.5 | 7.2 | 3.9 |
| 400 | 58.1 | 39.7 | 12.0 | 8.6 |

**Attach the Nth gun (ms)**

| N | COLLISION_CHILD | JOINTED_BODY | KINEMATIC_BODY | VISUAL_ONLY |
|---|---|---|---|---|
| 0 | 0.6 | 0.6 | 0.6 | 0.6 |
| 25 | 0.5 | 0.6 | 0.6 | 0.6 |
| 50 | 0.5 | 0.5 | 0.5 | 0.4 |
| 100 | 0.7 | 0.6 | 0.7 | 0.4 |
| 200 | 0.7 | 0.6 | 0.4 | 0.7 |
| 400 | 0.9 | 0.6 | 0.4 | 0.3 |

---
**Signature**: P1 O2 L1
