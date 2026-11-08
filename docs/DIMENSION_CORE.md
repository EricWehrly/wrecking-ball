# Dimension Core

Pure logic for the dimension system in [design/Dimension-System.md](design/Dimension-System.md), plus a keyboard debug scene. No file I/O, no wall clock, no declared signals. Status 2026-11-05: logic, tests and debug scene done; nothing is wired into gameplay.

## Layout

| Path | Role |
|---|---|
| [scripts/dimensions/dimension_def.gd](../scripts/dimensions/dimension_def.gd) | `DimensionDef`: id, cost, abilities, mechanics, enemy/terrain set ids (data only), variant link |
| [scripts/dimensions/lock_def.gd](../scripts/dimensions/lock_def.gd) | `LockDef`: kill-N / boss-combination / world-condition / composite, `signature()`, `complexity()`, `is_satisfied()` |
| [scripts/dimensions/dimension_catalog.gd](../scripts/dimensions/dimension_catalog.gd) | `DimensionCatalog`: definitions + `build_default()` placeholder set (8 dimensions, 2 variants, 15 locks) |
| [scripts/dimensions/dimension_state.gd](../scripts/dimensions/dimension_state.gd) | `DimensionState`: stack, active, unlocking, elimination, cycling, variants, lives, tick, serialization |
| [scripts/dimensions/dimension_erosion.gd](../scripts/dimensions/dimension_erosion.gd) | `DimensionErosion`: exposure per dimension, curve, warning/loss detection |
| [scripts/dimensions/dimension_rules.gd](../scripts/dimensions/dimension_rules.gd) | `DimensionRules` (Resource): every tunable number |
| [scripts/dimensions/dimension_progress.gd](../scripts/dimensions/dimension_progress.gd) | `DimensionProgress`: boss kills of the current attempt, world flags |
| `dimension_unlocked.gd`, `dimension_switched.gd`, `dimension_lost.gd`, `erosion_warning.gd`, `dimension_run_ended.gd` | EventBus events |
| [scenes/dev/dimension_debug.tscn](../scenes/dev/dimension_debug.tscn) | Debug scene (keys below) |
| `tests/unit/test_dimension_*.gd` | 49 GUT tests |

## Model decisions

- **Stack.** Index 0 is the base plane (`&"base"`, cost 0, never lost). Unlocking appends and enters the new dimension. "Distance" for erosion is stack-index difference.
- **Locks belong to a root dimension.** Variants share their root's locks and active lock. `LockDef.signature()` is the elimination key: `kill:N`, `combo:a+b` (sorted), `world:x+y` (sorted), `all(sig,sig)` (sorted). It ignores lock id and owning dimension, so "single boss" is `kill:1` for everyone.
- **Unlock flow.** `record_boss_kill` / `set_world_condition` update `DimensionProgress`, then `try_unlock()` picks, among pool locks whose dimension is still locked and whose condition holds, the **highest `complexity()`**, ties by catalog order. Unlocking consumes the lock, removes every other pool lock with the same signature (events carry the eliminated ids), clears the attempt's boss kills (world flags persist), and enters the dimension.
- **Pool vs. active lock.** A dimension's active lock leaves the pool; its other locks stay as cycling candidates. Losing the dimension returns the active lock to the pool. Elimination is permanent.
- **Content tier** of a dimension = complexity of its active lock; `DimensionDef.enemy_sets_for_tier(n)` slices the ordered enemy list. Total complexity is the sum of `complexity_cost` and is independent of lock choice.
- **Lives** = planes above base. `lose_plane()` removes one (policy `MOST_RECENT` or seeded `RANDOM`); the active plane drops to the next lower one if it was lost. Dying with zero planes raises `DimensionRunEnded` and freezes the state.
- **Erosion.** One number per dimension, exposure in distance-seconds. Each tick: above the active plane `+= distance * delta`; at or below it `-= recovery_rate * delta` (floor 0). `erosion = clamp(u * (1 + acceleration * u), 0, 1)` with `u = exposure / erosion_full_seconds`. Because state is cumulative exposure, results do not depend on tick size. Crossing `warning_threshold` raises one `ErosionWarning`; it re-arms once erosion falls `warning_rearm_margin` below the threshold. Erosion 1.0 loses the dimension (reason `EROSION`); it never ends the run.
- **Variants.** `switch_variant(slot, variant)` requires same root, equal `complexity_cost`, and the variant's world-condition lock. The original goes to `sacrificed`; its exposure carries to the variant and the slot keeps its active lock.
- **Serialization.** `to_dict()` / `DimensionState.from_dict(data, catalog, rules)`; plain data, 64-bit rng values as strings, survives a JSON round trip (tested). Unknown ids are dropped, unsupported version returns `null`. The save thread owns the file.
- **Events** are raised after the mutation finishes; `DimensionRunEnded` is a fifth event beyond the four requested, needed so game over is observable.

## Open questions for the user

1. **Does the base plane count as a life?** Implemented: no. Dying on base alone ends the run.
2. **Which plane is lost on death?** Both policies exist (`DimensionRules.loss_policy`, default most recent). Pick one or make it a difficulty setting.
3. **What does "reset to the 0th dimension" mean?** Implemented as switching to base (stack kept, erosion starts climbing). Alternatives: a hard run reset, or a cost-free "panic" that also pauses erosion.
4. **Boss kills per attempt.** Kills reset on every unlock, so "kill 3 bosses" means 3 since the last unlock. Should unrelated kills carry over?
5. **Cycling.** Implemented as free, without elimination, old lock returns to the pool. Design says only "cycling changes what a dimension introduces". Should cycling require meeting the new lock's condition (`cycle_requires_condition`), cost something, or eliminate by signature?
6. **Lock exhaustion.** Elimination can strip a dimension of every lock (`unreachable_dimensions()` reports them). Is that intended attrition, or must the catalog guarantee a survivor per dimension?
7. **Several locks satisfied at once.** Highest complexity wins. Alternative: player chooses, or the boss combination decides.
8. **Sacrificed originals are gone for good**, even if the variant is later lost. Should a lost variant restore the root to the lock pool?
9. **Challenging locks.** Modelled as ordinary composite locks (e.g. kill 1 + `under_time_limit`). The survivability gap itself is outside this layer.
10. **Erosion tuning.** Defaults (120 distance-seconds, acceleration 0.5, recovery 2/s, warning at 60%) are guesses. Does erosion run in all contexts (menus, altar)?
11. **Rubber-banding / death bombs** are not modelled.

## Placeholders to replace

Ability assignments other than dash for America (slam on Demon, jump on Wizard), boss ids on locks, mechanic and enemy-set ids, and `complexity_cost` values are invented for greybox. The design catalog does not assign them.

## Debug scene

Open `scenes/dev/dimension_debug.tscn` and run it (F6).

| Keys | Action |
|---|---|
| `1` / `3` | previous / next unlocked dimension |
| `0` | reset to base |
| `B` `Q` `W` `E` `R` `T` | kill a generic boss / super_cop / blue_devil / pirate_skeleton / dystopian_hunter / baron_samedi |
| `Z` `X` `C` `V` `A` `S` `D` | toggle world flags torch_lit / spooky_moon / lake_frozen / power_restored / under_time_limit / dam_broken / garden_tended |
| `L` | cycle the active dimension's lock |
| `Y` | switch the active dimension to a variant (needs its flag: `X` for America, `S` for Demon) |
| `K` | die (lose a plane) |
| `[` `]` `\` | fast-forward 1 / 10 / 60 s |
| `Tab` | realtime speed 0 / 1 / 10 / 60 |
| `N` | new run |

Suggested walkthrough: `Q` (America unlocks; the other `kill:1` locks vanish from the LOCKED list), `W` `W` (Demon via kill:2), `0` then `\` (erosion bars climb, AT RISK, then dimensions drop), `X` then `Y` (variant), `L` (lock cycle changes tier).

## Lessons

- Keep erosion as cumulative exposure rather than a per-tick rate: tick-size independence made the tests exact and removes any frame-rate coupling.
- GUT `assert_eq` against typed arrays needs matching element types; compare `size()` or cast both sides.
- Baseline note: `tests/unit/test_climb_angle.gd` references `ProfileRamp` / `ClimbBoostPickup`, which were left in roller-ball, so `etk test --full` logs parse errors for that script (the other 119 tests, including these 49, pass).

---
**Signature**: O2 L1
