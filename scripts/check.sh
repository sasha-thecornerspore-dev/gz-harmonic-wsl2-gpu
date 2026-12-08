#!/usr/bin/env bash
# Smoke test: run a camera world headless on the ogre2 engine and report which
# renderer OpenGL ended up on and whether Gazebo exited cleanly.
# Run it from a shell where Gazebo's setup file has been sourced.
set -uo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck disable=SC1091
. "$HERE/gpu-env.sh"
command -v gz >/dev/null || { echo "gz not found; source your Gazebo workspace setup file first" >&2; exit 1; }

LOG="$HOME/.gz/rendering/ogre2.log"
rm -f "$LOG"
# "timeout" runs a new process, which would bypass the gz shell function from
# gpu-env.sh, so export the function and call it through bash.
export -f gz 2>/dev/null
# shellcheck disable=SC2016
WORLD="$HERE/../worlds/camera_check.sdf" timeout 120 bash -c \
  'gz sim -s -r --iterations 300 --render-engine-server ogre2 "$WORLD"' >/dev/null 2>&1
status=$?

renderer="$(grep -m1 'GL_RENDERER' "$LOG" 2>/dev/null | sed 's/.*GL_RENDERER = //')"
echo "renderer : ${renderer:-<ogre2 never started; no $LOG>}"
echo "exit code: $status"
case "$renderer" in
  "")          echo "FAIL: the ogre2 engine did not load"; exit 1 ;;
  *llvmpipe*)  echo "FAIL: software rendering (llvmpipe), GPU not in use"; exit 1 ;;
esac
[ "$status" -eq 0 ] || { echo "FAIL: rendered on the GPU but gz exited with $status"; exit 1; }
echo "OK: ogre2 is rendering on the GPU and exits cleanly"
