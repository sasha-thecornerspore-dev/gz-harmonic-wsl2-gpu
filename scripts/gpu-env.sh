# shellcheck shell=bash
# Source this from ~/.bashrc or ~/.zshrc (after Gazebo's own setup file):
#   source /path/to/gz-harmonic-wsl2-gpu/scripts/gpu-env.sh
# It makes OpenGL programs on WSL2 render on the Windows GPU instead of the CPU.
# Optional: set GZ_WSL_GPU_ADAPTER (e.g. NVIDIA, AMD, Intel) before sourcing to
# pick a GPU on machines with more than one.
# Optional: set GZ_WSL_GPU_PRELOAD_ALL=1 before sourcing to preload the D3D12
# library into every program instead of only the gz shell function. Use this when
# something else starts Gazebo for you (PX4's make targets, ROS launch files,
# scripts), because those never go through the shell function.

if [ -e /dev/dxg ] && [ -e /usr/lib/wsl/lib/libd3d12core.so ]; then
  # Mesa falls back to llvmpipe (software) here unless told to use its D3D12 driver.
  export GALLIUM_DRIVER=d3d12
  [ -n "${GZ_WSL_GPU_ADAPTER:-}" ] && export MESA_D3D12_DEFAULT_ADAPTER_NAME="$GZ_WSL_GPU_ADAPTER"

  # With the D3D12 driver, gz sim segfaults on exit (status 139): Mesa unloads
  # libd3d12core.so while one of that library's threads is still alive. Preloading
  # the library keeps it mapped. Scoped to gz so nothing else gets the preload.
  if [ "${GZ_WSL_GPU_PRELOAD_ALL:-0}" = 1 ]; then
    case ":${LD_PRELOAD:-}:" in
      *:/usr/lib/wsl/lib/libd3d12core.so:*) ;;
      *) export LD_PRELOAD="/usr/lib/wsl/lib/libd3d12core.so${LD_PRELOAD:+:$LD_PRELOAD}" ;;
    esac
  else
    gz() {
      LD_PRELOAD="/usr/lib/wsl/lib/libd3d12core.so${LD_PRELOAD:+:$LD_PRELOAD}" command gz "$@"
    }
  fi
else
  echo "gpu-env.sh: WSL GPU passthrough not found (/dev/dxg or libd3d12core.so missing); leaving software rendering on" >&2
fi
