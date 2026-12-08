#!/usr/bin/env bash
# Rebuild gz-rendering8 in an existing Gazebo Harmonic colcon workspace so it
# picks up the OGRE-Next build and produces the ogre2 engine plugin.
#   GZ_WS        Gazebo Harmonic workspace      (default: ~/gz_harmonic_ws)
#   OGRE_PREFIX  OGRE-Next install prefix       (default: ~/ogre-next-ws/install)
#   COLCON       colcon executable              (default: colcon on PATH)
set -euo pipefail

GZ_WS="${GZ_WS:-$HOME/gz_harmonic_ws}"
OGRE_PREFIX="${OGRE_PREFIX:-$HOME/ogre-next-ws/install}"
COLCON="${COLCON:-colcon}"

[ -e "$OGRE_PREFIX/lib/pkgconfig/OGRE-Next.pc" ] || {
  echo "No OGRE-Next.pc under $OGRE_PREFIX; run build-ogre-next.sh first" >&2; exit 1; }
[ -d "$GZ_WS/src/gz-rendering" ] || {
  echo "No gz-rendering source under $GZ_WS/src" >&2; exit 1; }

PATH="$(printf '%s' "$PATH" | tr ':' '\n' | grep -v '^/mnt/' | paste -sd:)"
export PATH
export PKG_CONFIG_PATH="$OGRE_PREFIX/lib/pkgconfig${PKG_CONFIG_PATH:+:$PKG_CONFIG_PATH}"

cd "$GZ_WS"
# shellcheck disable=SC1091
[ -f install/setup.bash ] && { set +u; . install/setup.bash; set -u; }

# If someone symlinked the ogre 1.x shader library into the install tree (a common
# fix for shader/version mismatches), "cmake --install" writes through the link
# and fails with "Permission denied". Set the link aside and put it back after.
LINK="install/share/gz/gz-rendering8/ogre/media/rtshaderlib150"
restore_link() {
  if [ -L "$LINK.keep" ]; then
    [ -d "$LINK" ] && [ ! -L "$LINK" ] && rm -rf "$LINK"
    mv "$LINK.keep" "$LINK"
  fi
}
if [ -L "$LINK" ]; then mv "$LINK" "$LINK.keep"; trap restore_link EXIT; fi

"$COLCON" build --merge-install --packages-select gz-rendering8 --cmake-clean-cache \
  --cmake-args "-DCMAKE_PREFIX_PATH=$OGRE_PREFIX;/usr/local;$GZ_WS/install" -DBUILD_TESTING=OFF

[ -e install/lib/libgz-rendering8-ogre2.so ] || {
  echo "FAILED: ogre2 plugin was not built. Look for 'Looking for OGRE' in log/latest/gz-rendering8/stdout_stderr.log" >&2
  exit 1; }
echo "ogre2 plugin installed: $GZ_WS/install/lib/libgz-rendering8-ogre2.so"
