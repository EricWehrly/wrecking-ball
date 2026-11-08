# Wrecking Ball — Resume Here

Godot 4.7. Plan: [docs/PLAN.md](docs/PLAN.md). Roadmap: [docs/ROADMAP.md](docs/ROADMAP.md).

## Setup (fresh clone or worktree)

```bash
git submodule update --init
bash lib/edub-toolkit/addons/edub_toolkit/sh/link-addons.sh   # links addons/edub_toolkit and addons/gut
source .envrc                                                 # finds the Godot 4.7 console binary
etk godot --headless --path . --import                        # run until no script-class parse errors
```

If `.envrc` can't find Godot, `export GODOT_CMD=/path/to/Godot_v4.7*_console.exe` first.

## Run / test

- `etk test` (fast tier), `etk test --full` (adds the slow tier), `etk test -gselect=<name>`: [docs/TESTING.md](docs/TESTING.md).

## State (2026-11-08)

- Baseline copied from ball-o-guns `285d57e`: GUIDE input, Phantom Camera player rig, UI standard and theme, HUD/pause/settings/debug keys, persistence, ragdoll spike with three MakeHuman characters, combat and gun code. Bog-only systems (guns, dimensions, altar, track generator) are still present and get trimmed per [docs/PLAN.md](docs/PLAN.md).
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
