#!/bin/bash
# bog's `etk test`: the toolkit's test.sh with the defaults that keep the suite fast.
# See docs/TESTING.md. Every toolkit option still works and wins over these defaults.
#
#   shards      BOG_TEST_SHARDS (default 3) parallel Godot processes; --shards N / ETK_TEST_SHARDS=N override
#   fixed fps   `-- --fixed-fps 60`: physics frames run back to back instead of paced at 60 Hz wall
#               clock. Tests that await physics frames dominated the suite (levelgen_physics 64 s -> 4 s).
#               BOG_TEST_REALTIME=1 turns it off for a test that really needs wall time.
#   timeout     600 s unless --timeout / a leading integer says otherwise

set -euo pipefail

ETK_TEST_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../lib/edub-toolkit/addons/edub_toolkit/sh" && pwd)"

wants_fixed_fps="true"
has_timeout="false"
has_shards="false"
has_raw_separator="false"
leading_timeout=()

if [ "${1:-}" != "" ] && [[ "$1" =~ ^[0-9]+$ ]]; then
    leading_timeout=(--timeout "$1")
    has_timeout="true"
    shift
fi

for arg in "$@"; do
    case "$arg" in
        --fixed-fps|--isolated|--isolated=*) wants_fixed_fps="false" ;;
        --timeout|--timeout=*) has_timeout="true" ;;
        --shards|--shards=*) has_shards="true" ;;
        --) has_raw_separator="true" ;;
        --help|-h) wants_fixed_fps="false" ;;
    esac
done

if [ "${BOG_TEST_REALTIME:-0}" = "1" ]; then
    wants_fixed_fps="false"
fi

defaults_before=()
defaults_after=()

if [ "$has_timeout" = "false" ]; then
    defaults_before+=(--timeout 600)
fi

if [ "$has_shards" = "false" ] && [ -z "${ETK_TEST_SHARDS:-}" ]; then
    defaults_before+=(--shards "${BOG_TEST_SHARDS:-3}")
fi

if [ "$wants_fixed_fps" = "true" ]; then
    if [ "$has_raw_separator" = "false" ]; then
        defaults_after+=(--)
    fi
    defaults_after+=(--fixed-fps 60)
fi

exec bash "$ETK_TEST_DIR/test.sh" ${leading_timeout[@]+"${leading_timeout[@]}"} ${defaults_before[@]+"${defaults_before[@]}"} "$@" ${defaults_after[@]+"${defaults_after[@]}"}
