#!/bin/bash
# Validates game.json and media/ with the toolkit's engine-agnostic publish step. Publishing is `git push`.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")"
exec bash lib/edub-toolkit/tools/publish/generic/publish.sh . "$@"
