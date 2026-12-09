# shellcheck shell=bash
# Source this from ~/.bashrc or ~/.zshrc, after Gazebo's own setup file:
#   source /path/to/gz-harmonic-wsl2-gpu/scripts/gpu-env.sh
# It makes OpenGL programs on WSL2 render on the Windows GPU instead of the CPU.
# Optional: set GZ_WSL_GPU_ADAPTER (e.g. NVIDIA, AMD, Intel) before sourcing to
# pick a GPU on machines with more than one.

if [ -e /dev/dxg ] && [ -e /usr/lib/wsl/lib/libd3d12core.so ]; then
  # Mesa falls back to llvmpipe (software) here unless told to use its D3D12 driver.
  export GALLIUM_DRIVER=d3d12
  [ -n "${GZ_WSL_GPU_ADAPTER:-}" ] && export MESA_D3D12_DEFAULT_ADAPTER_NAME="$GZ_WSL_GPU_ADAPTER"

  # With the D3D12 driver, gz sim segfaults on exit (status 139): Mesa unloads
  # libd3d12core.so while one of that library's threads is still alive. Preloading
  # the library into gz keeps it mapped. ../shim/gz does that; putting it first on
  # PATH means every `gz` call gets it, including ones made by PX4 or ROS.
  if [ -n "${ZSH_VERSION:-}" ]; then
    eval '_gz_wsl_gpu_src=${(%):-%x}'
  else
    _gz_wsl_gpu_src=${BASH_SOURCE[0]}
  fi
  _gz_wsl_gpu_shim=$(cd "$(dirname "$_gz_wsl_gpu_src")/../shim" && pwd)
  case ":$PATH:" in
    "$_gz_wsl_gpu_shim":*) ;;
    *) export PATH="$_gz_wsl_gpu_shim:$PATH" ;;
  esac
  unset _gz_wsl_gpu_src _gz_wsl_gpu_shim
else
  echo "gpu-env.sh: WSL GPU passthrough not found (/dev/dxg or libd3d12core.so missing); leaving software rendering on" >&2
fi
