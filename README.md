# gz-harmonic-wsl2-gpu

Get Gazebo Harmonic's `ogre2` render engine working on WSL2, on the Windows GPU,
when your distro has no OGRE-Next package.

Kali and current Debian ship only OGRE 1.x, so a source build of Gazebo Harmonic
ends up without the `ogre2` plugin, and even once it exists it renders on the CPU
and crashes on exit. This repo is the set of fixes that got it working, as
scripts you can run.

## What it fixes

| Symptom | Cause | Fix here |
|---|---|---|
| `gz-rendering` builds without `ogre2` ("OGRE2 not found") | Gazebo's finder only accepts `OGRE-Next.pc` / `libOgreNext*`; a default OGRE-Next build produces `OGRE.pc` / `libOgreMain`, the same names as OGRE 1.x | `build-ogre-next.sh` builds 2.3.3 with `OGRE_USE_NEW_PROJECT_NAME=ON` |
| OGRE-Next fails to compile on new GCC (`STLAllocator`) | newer libstdc++ rejects the `explicit` default constructor | patched by `build-ogre-next.sh` |
| CMake configure hangs for minutes | Windows directories on `PATH` make `find_*` crawl `/mnt/c` | both build scripts drop `/mnt/*` from `PATH` |
| `cmake --install` of gz-rendering: "Permission denied" in `rtshaderlib150` | that directory was symlinked to the system OGRE shader library | `build-gz-rendering.sh` sets the link aside and restores it |
| `GL_RENDERER = llvmpipe` (software rendering) | Mesa does not choose its D3D12 driver by default | `gpu-env.sh` sets `GALLIUM_DRIVER=d3d12` |
| `gz sim` exits with a segfault (status 139) on the GPU | Mesa unloads `libd3d12core.so` while one of its threads is still alive | `gpu-env.sh` preloads that library for `gz` |

## Requirements

- WSL2 with GPU passthrough (`/dev/dxg` and `/usr/lib/wsl/lib/libd3d12core.so` exist)
- A Mesa build that includes the D3D12 driver (`/usr/lib/x86_64-linux-gnu/dri/d3d12_dri.so`)
- A Gazebo Harmonic source workspace built with colcon (`gz-rendering` under `src/`)
- Build dependencies for OGRE-Next. This is the set it was built with:

```bash
sudo apt install build-essential cmake git pkg-config libfreeimage-dev \
  libfreetype-dev libzzip-dev rapidjson-dev libtbb-dev libx11-dev libxt-dev \
  libxaw7-dev libxrandr-dev libgl-dev libglu1-mesa-dev libegl-dev libsdl2-dev \
  zlib1g-dev
```

## Use

```bash
# 1. Build OGRE-Next 2.3.3 into ~/ogre-next-ws/install (about 5 minutes on 16 cores)
./scripts/build-ogre-next.sh

# 2. Rebuild gz-rendering against it (workspace defaults to ~/gz_harmonic_ws)
./scripts/build-gz-rendering.sh

# 3. Turn on GPU rendering: add this to ~/.bashrc or ~/.zshrc, after Gazebo's setup file
source /path/to/gz-harmonic-wsl2-gpu/scripts/gpu-env.sh

# 4. Verify
./scripts/check.sh
```

A passing check looks like this:

```
renderer : D3D12 (NVIDIA GeForce RTX 3080 Ti)
exit code: 0
OK: ogre2 is rendering on the GPU and exits cleanly
```

Then run Gazebo with `gz sim --render-engine ogre2 <world>`.

### Settings

| Variable | Used by | Default |
|---|---|---|
| `OGRE_WS` | `build-ogre-next.sh` | `~/ogre-next-ws` |
| `OGRE_PREFIX` | both build scripts | `$OGRE_WS/install` |
| `JOBS` | `build-ogre-next.sh` | `nproc` |
| `GZ_WS` | `build-gz-rendering.sh` | `~/gz_harmonic_ws` |
| `COLCON` | `build-gz-rendering.sh` | `colcon` on `PATH` |
| `GZ_WSL_GPU_ADAPTER` | `gpu-env.sh` | unset (Mesa picks); e.g. `NVIDIA` |

## Things to know

- **`gpu-env.sh` changes every OpenGL program** started from that shell, not only
  Gazebo. To run one program in software again: `GALLIUM_DRIVER=llvmpipe <program>`.
- **The exit-crash fix is a small `gz` wrapper** (`shim/gz`) that `gpu-env.sh`
  puts first on `PATH`. It preloads `libd3d12core.so` into Gazebo only, and it
  also applies when something else starts `gz` for you (PX4's `make` targets,
  ROS launch files, scripts). Source `gpu-env.sh` after Gazebo's setup file so
  the wrapper stays first on `PATH`.
- **Do not preload `libd3d12core.so` into everything** (a global `LD_PRELOAD`).
  It breaks PX4 SITL: PX4's worker threads fail to start
  (`failed to create thread for wq:... Invalid argument`).
- **PX4 SITL:** PX4 picks the engine from `PX4_GZ_SIM_RENDER_ENGINE`, so run
  `PX4_GZ_SIM_RENDER_ENGINE=ogre2 make px4_sitl gz_x500`.
- **A display must be set** (`DISPLAY`, which WSLg normally provides). With none,
  `ogre2` crashes while starting, before `ogre2.log` is written.
- **Vulkan is off** in the OGRE build; the engine uses OpenGL 3+ through D3D12.
- If `ogre2` does not load, read `~/.gz/rendering/ogre2.log`. If it was never
  built, search for `Looking for OGRE` in
  `<workspace>/log/latest/gz-rendering8/stdout_stderr.log`.

## Tested on

One machine: Kali Rolling 2026.3 on WSL2 (kernel 6.18), GCC 16.2, CMake 4.3,
Mesa 26.1, OGRE-Next 2.3.3, gz-rendering 8.3, gz-sim 8.15, NVIDIA RTX 3080 Ti.

What was verified there, all on the GPU with clean exits:

- the headless server with a camera sensor (`scripts/check.sh`);
- the Gazebo GUI rendering its 3D view with `ogre2`;
- PX4 SITL (`make px4_sitl gz_x500_mono_cam`, PX4 v1.18 development branch):
  takeoff, hover, land and disarm, with the simulated camera publishing.

The GUI and PX4 runs used a virtual X display (Xvfb), not a window on the
Windows desktop through WSLg. Reports from other distros and GPUs are welcome.

## License

MIT for the scripts in this repo. OGRE-Next (MIT) and Gazebo (Apache-2.0) are
downloaded and built from their own repositories and keep their own licenses.
