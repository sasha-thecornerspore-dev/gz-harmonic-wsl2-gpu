#!/usr/bin/env bash
# Build OGRE-Next 2.3.3 from source in the layout Gazebo Harmonic's ogre2 plugin expects.
#   OGRE_WS      workspace directory            (default: ~/ogre-next-ws)
#   OGRE_PREFIX  install prefix                 (default: $OGRE_WS/install)
#   JOBS         parallel build jobs            (default: nproc)
set -euo pipefail

WS="${OGRE_WS:-$HOME/ogre-next-ws}"
PREFIX="${OGRE_PREFIX:-$WS/install}"
JOBS="${JOBS:-$(nproc)}"
TAG=v2.3.3

mkdir -p "$WS"
if [ ! -e "$WS/src/CMakeLists.txt" ]; then
  git clone --depth 1 --branch "$TAG" https://github.com/OGRECave/ogre-next.git "$WS/src"
fi

# On WSL, Windows directories on PATH make CMake's find_* calls crawl /mnt/c and
# configure can hang for minutes. Drop them for this build only.
PATH="$(printf '%s' "$PATH" | tr ':' '\n' | grep -v '^/mnt/' | paste -sd:)"
export PATH

# Newer libstdc++ (seen with GCC 16) rejects the explicit default constructor on
# Ogre::STLAllocator. Dropping "explicit" is harmless on older compilers.
sed -i 's/inline explicit STLAllocator()/inline STLAllocator()/' \
  "$WS/src/OgreMain/include/OgreMemorySTLAllocator.h"

# OGRE_USE_NEW_PROJECT_NAME is the important flag: it produces OGRE-Next.pc and
# libOgreNext*.so, the only names gz-cmake's FindGzOGRE2 accepts for 2.3, and it
# keeps this build from colliding with a system OGRE 1.x (OGRE.pc, libOgreMain).
cmake -S "$WS/src" -B "$WS/build" \
  -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_INSTALL_PREFIX="$PREFIX" \
  -DOGRE_USE_NEW_PROJECT_NAME=ON \
  -DOGRE_BUILD_RENDERSYSTEM_GL3PLUS=ON \
  -DOGRE_BUILD_RENDERSYSTEM_VULKAN=OFF \
  -DOGRE_BUILD_RENDERSYSTEM_GLES2=OFF \
  -DOGRE_BUILD_COMPONENT_SCENE_FORMAT=ON \
  -DOGRE_BUILD_COMPONENT_PLANAR_REFLECTIONS=ON \
  -DOGRE_BUILD_SAMPLES2=OFF \
  -DOGRE_BUILD_TESTS=OFF \
  -DOGRE_BUILD_LIBS_AS_FRAMEWORKS=OFF \
  -DOGRE_CONFIG_THREAD_PROVIDER=0
cmake --build "$WS/build" -j"$JOBS"
cmake --install "$WS/build" > "$WS/install.log"

for f in lib/libOgreNextMain.so lib/pkgconfig/OGRE-Next.pc lib/OGRE-Next/RenderSystem_GL3Plus.so; do
  [ -e "$PREFIX/$f" ] || { echo "FAILED: $PREFIX/$f is missing" >&2; exit 1; }
done
echo "OGRE-Next $TAG installed in $PREFIX"
