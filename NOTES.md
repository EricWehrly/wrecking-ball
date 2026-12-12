# Wrecking Ball — Resume Here

Godot 4.7. Plan: [docs/PLAN.md](docs/PLAN.md). Roadmap: [docs/ROADMAP.md](docs/ROADMAP.md).

## Setup (fresh clone or worktree)

```bash
git submodule update --init
bash lib/edub-toolkit/addons/edub_toolkit/sh/link-addons.sh   # links addons/edub_toolkit and addons/gut
bash addons/edub_toolkit/sh/install-hooks.sh                 # pre-commit runs verify + tests (core.hooksPath, repo-wide: once per clone)
source .envrc                                                 # finds the Godot 4.7 console binary
etk godot --headless --path . --import                        # run until no script-class parse errors
```

If `.envrc` can't find Godot, `export GODOT_CMD=/path/to/Godot_v4.7*_console.exe` first.

## Run / test

- Main scene: `scenes/levels/arena_run.tscn`, the run: empty arrival, mace at the first gateway, one enemy per room ([PLAN.md](docs/PLAN.md#the-run-opens-gently-built-2026-12-08-from-you)). `-- --room=<n>` starts at room n with the mace, `-- --intro-seconds=<s>` shortens the opening tilt (0 skips it).
- Dev sandbox: `scenes/levels/raft_sandbox.tscn`. WASD walks the raft shell (camera-relative, Q/E turn the camera), Space jumps, Shift dodges toward the walk direction, right click parries, Ctrl toggles footwork (roll the ball where WASD points, or walk across it); the mouse moves the raised chain hand; left click spins the ball (direction from how the hand was circling), left click again launches the long sweep, and mouse up/down during the sweep tips it. Pad: left stick walks (analogue curve), right stick places the hand, RT swings, A jumps, B dodges, X parries, left stick click toggles footwork, LB/RB turn the camera.
- Tests and review clips start the sandbox with fighters through `-- --enemies=thug,shieldman,...`. Enemy clip: the review-clip command below with `--enemies=thug,shieldman,netter,brute` added.
- The sandbox is an empty arena with no bout: the water throws you back, enemies who go in just sink. 1 thug, 2 shieldman, 3 spearman + brute, 4 netter + veles + laquearius, 5 thug + shieldman + scissor + basher, each in place of whoever is there; Alt+number for larger ones (1.3x body, reach and ball); 6 clears the water.
- Duels (enemy vs enemy, each on its own raft): `etk godot --path . res://scenes/dev/duel.tscn -- --duel=shieldman,spearman` plays one and prints a `DUEL` summary with a pacing line (`--duel-seed=<n>` changes the brains' dice); add `--write-movie logs/video/duel.avi --fixed-fps 60 --force-windowed` to record (it quits itself). `tests/unit/test_duels.gd` asserts every pairing.
- Review clip: `etk godot --force-windowed --path . --write-movie logs/video/swing_demo.avi --fixed-fps 60 res://scenes/levels/raft_sandbox.tscn -- --swing-demo` (run it headless with `--quit-after 700` first: a script error makes Movie Maker record forever).
- Previews: `scenes/dev/raft_look_preview.tscn` (`RAFT_LOOK_CAPTURE_DIR=<dir>` saves before/whip/after PNGs and quits), `scenes/dev/vfx_preview.tscn` (`VFX_PREVIEW_FOCUS=spray|impact|splash|trail|rattle`), `scenes/dev/colosseum_preview.tscn`.
- `etk test` (fast tier), `etk test --full` (adds the slow tier), `etk test -gselect=<name>`: [docs/TESTING.md](docs/TESTING.md).

## State (2026-11-08)

- Baseline copied from ball-o-guns `285d57e`: GUIDE input, Phantom Camera player rig, UI standard and theme, HUD/pause/settings/debug keys, persistence, ragdoll spike with three MakeHuman characters, enemy/wave basics. Bog-only systems (guns, dimensions, altar, save codec, track generator, rolling ball, hub, build menu) were removed 2026-11-11 and `Bog*` renamed to `Wb*`.
- Built: `RaftFrame`/`RaftWalker` (`scripts/raft/`), `SwingSim`/`WreckingRig`/`SwingDemo` (`scripts/swing/`), `SwingInputScheme` (GUIDE), `RaftLinks`/`RaftStrikes` (links knocked out and sprayed where the ball passes), VFX (`scripts/vfx/`), arena (`scripts/environment/`, `scenes/environment/drowned_colosseum.tscn`), characters (`assets/characters/arena/`, [docs/CHARACTERS.md](docs/CHARACTERS.md)); the player is posed by `TwoBoneIK3D` (`PlayerCharacter`).
- UI text sits on backed panels (the scene-sky contrast check was dropped 2026-11-11).
- Toolkit pinned at `831acbe` (same as bog and roller).

## Characters (MakeHuman)

Verified on this machine 2026-11-08: Blender 5.0.1 (`C:/Program Files/Blender Foundation/Blender 5.0/blender.exe`) with MPFB2 from `lairwright/.blender-ext` and the shared CC0 assets in `Games/assets/makehuman/system` generate a rigged, decimated `.glb` headless in about 30 s:

```bash
G=/c/FilePrograms/Syncthing/Games
BLENDER_USER_EXTENSIONS=$G/lairwright/.blender-ext/extensions BLENDER_USER_CONFIG=$G/lairwright/.blender-ext/config \
MH_SYSTEM_ASSETS=$G/assets/makehuman/system \
"/c/Program Files/Blender Foundation/Blender 5.0/blender.exe" --background --python tools/blender/gen_humans.py -- bruiser
```

Technique: `lib/edub-toolkit/docs/tools/blender/mpfb-human.md`.

---
**Signature**: O2
