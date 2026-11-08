# First fight (Milestone 1.3, greybox)

Status 2026-11-05. Try it: open `scenes/dev/first_fight.tscn` and play. Tests: `tests/unit/test_combat_*.gd`. Tick-cost ladder: `tests/perf/perf_combat_tick.gd`.

## What exists

| Piece | Where |
|---|---|
| One controller per ball: beat clock, one targeting pass per tick, shot assignment, damage, incoming hits | [combat_controller.gd](../scripts/combat/combat_controller.gd) |
| Beat clock (whole/half/quarter/eighth of a configurable beat, no audio) | [beat_clock.gd](../scripts/combat/beat_clock.gd) |
| Gun numbers as a `GunSpec` subclass (damage, range, cadence, shot kind, cone, bond strength) | [combat_gun_spec.gd](../scripts/combat/combat_gun_spec.gd) |
| Target ranking weights as data | [targeting_profile.gd](../scripts/combat/targeting_profile.gd) |
| Projectiles as data rows (no nodes, no bodies) | [projectile_field.gd](../scripts/combat/projectile_field.gd) |
| Bond hit points per gun | [bond_field.gd](../scripts/combat/bond_field.gd) |
| Chaser and shooter (`EnemyDef` resource + `Enemy` node with a hit sphere, no body) | [enemy_def.gd](../scripts/combat/enemy_def.gd), [enemy.gd](../scripts/combat/enemy.gd) |
| Waves with an alive cap, escalation after the last authored wave | [wave_spawner.gd](../scripts/combat/wave_spawner.gd) |
| Drop rule (data) and the node that turns a kill into a free gun | [drop_rule.gd](../scripts/combat/drop_rule.gd), [gun_dropper.gd](../scripts/combat/gun_dropper.gd) |
| Per-gun presentation (muzzle flash, tracer/spark hooks, sound hooks) and the shared line batch | [gun_presentation.gd](../scripts/combat/gun_presentation.gd), [shot_fx.gd](../scripts/combat/shot_fx.gd) |
| Burst add/remove of guns | [gun_loadout.gd](../scripts/combat/gun_loadout.gd) |
| All shipped numbers | [resources/combat/](../resources/combat/) |

Nothing in `scripts/guns/` changed. `CombatGunSpec` extends `GunSpec`, so the rig, pickup and drift code treat combat guns as ordinary guns.

## Dev scene

`scenes/dev/first_fight.tscn`: 80 m walled arena, the real ball (`scenes/combat/combat_ball.tscn` = gun ball + `CombatController`), the Phantom/GUIDE `PlayerCameraRig` (reused as is, `set_target(ball)`), the pause menu, three authored waves, and HUD text for guns, bond total, wave, beat, shots/s, rays/tick.

Keys (raw keys, like the other dev scenes): `+`/`-` add/remove 10 guns; `1 2 3 4` set the count to 10/50/100/200; `[` `]` slower/faster beat; `H` restore all bonds; `K` kill all enemies; `F` hold fire. Starts with 12 guns. Drops are guns lying on the ground: roll over them (the existing magnet pulls them in).

## Decisions

1. **Guns are presentation only.** A gun has no body, shape, query, or per-frame code. `GunPresentation` is a child added lazily on a gun's first shot: it toggles a muzzle-flash mesh for 70 ms and hands the tracer/spark to one shared `ShotFx` (a single `ImmediateMesh` line batch, one draw call). `_play_shot_sound`/`_play_hit_sound` are empty hooks. Test: [test_combat_controller.gd](../tests/unit/test_combat_controller.gd), `test_a_fired_gun_plays_a_flash_and_has_no_collision_of_its_own`.
2. **One targeting pass per tick, then assignment.** Per tick: read the enemy group once, rank enemies by `TargetingProfile` (nearness, threat, facing the ball's travel direction), keep `max_targets` (4), one line-of-sight ray per kept target (from the ball centre, world mask only), then for each target walk the lattice sockets in its cone and assign shots to guns whose cadence is due, whose own cone and range admit the target, and which have not fired this tick. A target stops taking shots once assigned damage covers its health (surplus guns go to the next target).
3. **Damage is the controller's.** Hitscan damage is summed per target and applied in one `take_damage`. A projectile is a row in `ProjectileField` aimed at the target's predicted position (lead by `velocity x flight time`); on landing it hits only if the target is still inside its hit sphere plus `player_shot_tolerance`. Enemy shots use the same field with gravity (an arc) and strike the ball if they land within its outer radius plus `enemy_shot_tolerance`.
4. **Cadence.** `beat_seconds` is one whole note; the clock ticks on eighths. Cadence period in ticks: whole 8, half 4, quarter 2, eighth 1; tick numbers start at 1, so a quarter gun fires on 2, 4, 6, 8. Every gun of one cadence fires on the same tick (the grouping in Weapons-System.md); there is no per-gun phase.
5. **Bond weakening.** Enemy attacks raise `BallStruck(ball, from_position, damage)` (melee) or `EnemyProjectileFired` (shooter; the landing raises `BallStruck`). The controller converts the direction to the ball's local frame, finds the `impact_gun_count` (3) best-aligned occupied sockets (cone `impact_cone_degrees`, else the nearest occupied socket anywhere), splits the damage by alignment^8, and scales each share by `reference_bonds / bonds_at(socket)` clamped to 0.5..4, so a gun with few bonds weakens faster (Core-Mechanics.md). `GunRig.bonds_at` is the existing neighbour count; the hit points live in `BondField`, so `GunRig` did not change.
6. **Break-away.** At zero the controller calls `rig.detach(gun)` then `gun.release(outward x breakaway_speed, breakaway_cooldown)`: a thrown-off free gun that is a pickup again after 4 s (the rig's own detach uses 1 s, too short to matter). A re-attached gun gets a full bond. Core-Mechanics.md says broken guns are lost forever; this follows the task and can be made permanent by freeing the gun instead.
7. **Drops** use the existing path: `GunDropper` creates a free `Gun` at the death point and tosses it toward the ball; `GunRig._find_new_pulls` does the rest (tested end to end with real physics frames).
8. **`GunLoadout`** adds guns into the first free sockets of the even fill order. `GunRig.fill_evenly` assumes the occupied sockets are exactly the first N of that order; after a break-away it would place a gun on an occupied socket. Not fixed in the rig (out of scope), worth a follow-up.

## Cost

`perf_combat_tick.gd`, CPU time of one `advance` of one beat tick, 12 enemies, mixed pistol/rifle/cannon, headless, no rendering, median of 160 ticks (2026-11-05, this machine, one run):

| guns | tick (us) | volley tick (us) | shots that tick | rays |
|---|---|---|---|---|
| 0 | 1 | 1 | 0 | 0 |
| 10 | 366 | 382 | 2 | 4 |
| 50 | 472 | 479 | 21 | 4 |
| 100 | 601 | 624 | 40 | 4 |
| 200 | 775 | 888 | 81 | 4 |
| 400 | 1661 | 2148 | 164 | 4 |

The rays per tick are `max_targets` at any gun count (tested at 5, 100, 300 guns). Time still grows with guns, from two sources: the shots actually fired (each plays a flash and adds a tracer), and the socket walk. The walk is an index band of the Fibonacci lattice, which is only narrow near the poles; a cone at the equator spans about half the lattice, so the walk is bounded by the lattice size (400) times `max_targets`, not by the gun count. At the default beat a tick happens every 0.25 s, so 0.9 ms (200 guns) is roughly 0.2% of the time budget at 60 Hz. If this ever matters: bucket sockets by azimuth as well, or keep a compact list of occupied sockets.

## Balance knobs (where to tune)

- Gun numbers: [resources/combat/gun_*.tres](../resources/combat/): damage, `max_range`, `cadence`, `shot_kind`, `projectile_speed`, `cone_degrees` (60/45/50 now: the cone decides how many guns of a ball cover one target), `bond_strength`.
- Tempo: `beat_seconds` on `CombatController` (2.0; `[` `]` in the dev scene). This scales every gun's fire rate together.
- Targeting: [targeting_default.tres](../resources/combat/targeting_default.tres) weights and `max_targets` (also the ray bound).
- Incoming hits: `CombatController` exports (`impact_gun_count`, `impact_cone_degrees`, `reference_bonds`, looseness clamps, `breakaway_speed`, `breakaway_cooldown`, shot tolerances).
- Enemies: `enemy_*.tres` (health, speed, `attack_damage`, interval, shooter `preferred_range` and `projectile_speed`).
- Waves: `wave_*.tres`; `WaveSpawner` exports `max_alive` (24), spawn ring, `escalation_per_repeat` (0.25).
- Drops: `drop_*.tres` (chance, weights, toss speed); `GunDropper.max_uncollected` (40).

All numbers are first guesses. The pistol/rifle/cannon DPS, chaser damage, and bond strength were chosen only to make a 12-gun ball win wave 1 and a 50-gun ball feel strong.

## Open questions

- What happens when the last gun breaks away: the ball is only a core; no game-over or run-end event exists yet.
- Bonds never regenerate (`H` restores them in dev). Regeneration, and whether only drops can replace guns, is a design call.
- Overkill is avoided per tick but not across ticks (a projectile in flight does not reserve damage), so a slow shell can be wasted on a target a hitscan gun kills first.
- Cadence is global: all same-cadence guns fire on one tick. Staggering by socket or phase would smooth the visual and audio load but loses the grouped feel.
- Facing weight uses the ball's travel direction; camera facing might be better.
- Enemies have no collision with each other or the ball (analytic hit spheres only); they stack. Terrain and gravity frames are not used: the arena is flat world-Y.
- The ball takes no damage from the arena itself or from collisions with enemies.
- Break-away guns as permanent loss versus pickups (decision 6).
- `ShotFx` caps tracers at 160 and sparks at 80 per frame batch; at 200+ guns on a volley tick it drops the extra, by design.

## Not measured

Rendering cost (guns are still separate meshes with a lazily added flash mesh each; 200+ flash meshes plus the shared line batch are untested on a real GPU), frame time with the full scene rather than the controller alone, and, above all, how any of it feels: fire rate, enemy speed, how fast bonds fall, whether the cone-based aiming reads as "guns pointing at things". One screenshot of the dev scene was checked for sanity (tracer, flash, HUD present); nothing else was looked at by a person.

---
**Signature**: O2 L1
