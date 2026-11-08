# CLAUDE.md — wrecking-ball (wb)

Godot 4.7. Chain-link raft brawler: the player stands on a floating ball of chain links and swings a wrecking ball on a chain at enemies, room after room, for a high score. Start with [NOTES.md](NOTES.md), then [docs/ROADMAP.md](docs/ROADMAP.md). Pitch and plan: [docs/PLAN.md](docs/PLAN.md).

Started 2026-11-08 as a **copy of ball-o-guns at `285d57e`** (itself a copy of roller-ball at `6200fde`; history not carried); it diverges freely.

Shared tooling lives in the `lib/edub-toolkit` submodule. Run tests, builds and landings through its `etk` wrappers and read their standard logs (`logs/…`); see the toolkit's `CLAUDE.md` and `docs/tools/`. Don't improvise redirects or pipes around them. Test tiers and `etk test` defaults: [docs/TESTING.md](docs/TESTING.md).

## Conventions

- **Greybox first.** Audio and visual ideas go to [docs/AV_LATER.md](docs/AV_LATER.md).
- **No engine gravity on the raft.** "Up" for anything on or near the raft is the radial direction from the raft centre; height is distance from that centre. Player, enemies and the wrecking ball are kinematic; see [docs/PLAN.md](docs/PLAN.md#movement-model).
- **Phantom Camera and GUIDE are the camera and input solutions** (vendored in `addons/`). If one does not fit, record the finding in [.github/lessons-learned.md](.github/lessons-learned.md) and raise it; don't work around it silently.
- **ONE real `Camera3D`**, on the player rig with a `PhantomCameraHost`; every other shot is a `PhantomCamera3D` on that host.
- **Never declare a `signal` in our code; raise a toolkit `EventBus` event.** Engine signals are fine. Subscribe methods, not lambdas, to static emitters.
- **UI never calls domain classes;** it raises an event of intent.
- **Never reference `res://lib/...`;** use the `addons/` symlinks (`res://addons/edub_toolkit/...`).
- **Persisted player state** (high score, settings) goes through the toolkit's persistence/settings (`SettingDef`), not a new `user://` writer.
- Toolkit stays game-agnostic. Commit inside the submodule first, then bump the pointer. A breaking shared-lib change gets a `docs/migration.md` entry there.
- **UI follows [docs/UI_STANDARD.md](docs/UI_STANDARD.md):** derive from the base scenes in `scenes/ui/`, read everything from the generated theme, no per-node font/colour/size overrides.
- **Dev keys** live in one registry, `scripts/debug/debug_keys.gd`; `test_debug_keys.gd` rejects collisions.
- Lessons go to [.github/lessons-learned.md](.github/lessons-learned.md).
- Typed GDScript; named functions over lambdas for handlers; comments only for non-obvious why.
