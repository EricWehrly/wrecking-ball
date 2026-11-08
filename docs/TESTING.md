# Testing

GUT through the toolkit's `etk test`. `source .envrc` first. Logs and JUnit timings land in `logs/test/`.

## Commands

| Command | Runs | Time (this machine, 527 tests) |
|---|---|---|
| `etk test` | fast tier: `tests/unit/` | ~35-40 s |
| `etk test --full` | fast + slow tier (`tests/integration/`) | ~45-50 s |
| `etk test -gselect=<text>` | scripts whose filename contains `<text>`, one process | ~12 s + the script |
| `etk test --test-path res://tests/unit/test_x.gd[,res://...]` | exactly those scripts, one process | ~12 s + the script |
| `etk test --tag <tag>` | scripts with a `# @tags:` header (none carry one yet) | |
| `BOG_TEST_REALTIME=1 etk test --shards 1` | wall-clock physics, one process | ~3 min (`--full`) |

`etk test` is bog's own wrapper, [tools/etk/test.sh](../tools/etk/test.sh), around the toolkit's `test.sh`. Everything the toolkit's takes still works. It adds, unless you pass your own:

- `--shards 3` (`BOG_TEST_SHARDS=<n>`): three Godot processes over disjoint script sets, balanced from the last JUnit timings. The toolkit's runner merges logs and JUnit and retries a failing shard once (a retry that passes prints `FLAKY`; a real failure fails twice, so a failing suite takes about double the time).
- `-- --fixed-fps 60`: frames run back to back, one physics tick each, instead of paced to the wall clock. Opt out with `BOG_TEST_REALTIME=1`.
- `--timeout 600`. The toolkit's own default is 240 s; the pre-fix suite took 245 s, which is exit 124. Pass `--timeout <s>` if you call the toolkit's `test.sh` directly.

## Where the time went (before: 245 s, one process, `--full`)

| Cause | Cost | Fix |
|---|---|---|
| `log_level: 2` in `.gutconfig.json` printed every passing assertion (3,060 of them, ~15-30 ms each through the Windows console) | ~60 s (245 -> 183 s alone) | `log_level: 1`; failures still print in full |
| `await physics_frame` loops paced at 60 Hz wall clock (`levelgen_physics` 64 s, `gravity_invariance` 40 s, `orbit_shot_gravity`, `gun_rig`, `first_fight_scene`) | ~110 s | `--fixed-fps 60` (64 s -> 4 s, 40 s -> 2 s) |
| Fixed Godot start-up per process | ~12 s through the wrapper (4.4 s bare engine) | not reducible from bog; this is why 3 shards beat 4 or 6 |
| Compute-bound sweeps: mesh builds over 5 presets x 5 seeds, determinism checks | ~22 s | moved to the slow tier |

Sharding gains less than the core count suggests: with the tests fast, the per-process start-up dominates. 2 and 3 shards measured the same (~36 s); 1 shard ~42 s; 6 shards no better than 3.

## Tiers and adding a test

- **Fast tier, `tests/unit/`**: the default. A script belongs here if it finishes in a couple of seconds, including its physics ticks.
- **Slow tier, `tests/integration/`**: compute-bound sweeps and long sims, run by `etk test --full` (the toolkit's tier switch, no extra config). Currently `test_levelgen_mesh.gd`, `test_levelgen_spec.gd`, `test_levelgen_physics.gd` (~22 s of work between them). Move a script here when the JUnit report shows it above ~5 s. Run it alone: `etk test --full -gselect=levelgen`.
- Filename `test_*.gd`, `extends GutTest`. Order must not matter: shards partition scripts differently every run.
- Await frames under `--fixed-fps` without worrying about wall time, but do not read `Time.get_ticks_msec()` for game logic in a test.
- Many assertions in a loop on the same value are fine at `log_level: 1`; they still cost a little each. Prefer one assertion over a counted result (`assert_eq(wrong_picks, 0, ...)`) for loops of hundreds.

## Finding the next slow test

`logs/test/<stamp>_test.xml` has `time` per `<testcase>` and per `<testsuite>`. Sort by it; a script that appears twice near the top is a candidate for the slow tier.

Not done: the toolkit cannot exclude a tier from `--full` or select a tier other than via `tests/integration/`; a `--skip-tag slow` there would let a test be tagged instead of moved. The wrapper's ~12 s start-up per process and the retry doubling on a genuinely failing suite are toolkit behaviour.
