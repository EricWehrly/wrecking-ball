#!/bin/bash
# Seeds game.json from project.godot, then validates it and media/ with the toolkit. Publishing is `git push`.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")"
exec bash lib/edub-toolkit/tools/publish/godot/publish.sh . "$@"
