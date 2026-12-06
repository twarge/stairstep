#!/usr/bin/env bash
# Makes sure the OpenCascade static install each named platform links exists,
# building it from the Vendor/OCCT submodule if it does not.
#
#   scripts/ensure-occt.sh macosx [iphonesimulator iphoneos xrsimulator xros]
#
# The names are Xcode's PLATFORM_NAME values. The Xcode project's OpenCascade
# aggregate target runs this on every build with the platform being built, so
# pressing Build & Run in a fresh clone builds OpenCascade first (once per
# platform, a long build) and every later build returns at once. The Makefile's
# dependency targets call it too.
#
# An install is complete when every library the app links is present and no
# build of it was interrupted: the marker file below is written before a build
# starts and removed only once it has installed, so stopping Xcode part-way
# through means the next build picks up where this one left off.
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
STATIC_DIR="$ROOT_DIR/Vendor/OpenCascadeStatic"
INCOMPLETE_MARKER=".incomplete"

# The archives the Xcode targets link (OCCT_LDFLAGS in the project), in the
# order scripts/build-occt-xcframework.sh lists them.
OCCT_LIBRARIES=(
  TKDESTEP TKDEIGES TKDECascade TKDESTL TKDEPLY TKDEOBJ TKDEGLTF TKRWMesh
  TKXCAF TKDE TKXSBase TKVCAF TKCAF TKLCAF TKCDF TKBO TKBool TKPrim TKV3d
  TKService TKMesh TKShHealing TKHLR TKTopAlgo TKGeomAlgo TKBRep TKGeomBase
  TKG3d TKG2d TKMath TKernel
)

fail() {
  # "error:" lines show up in Xcode's issue navigator.
  printf 'error: %s\n' "$@" >&2
  exit 1
}

if [[ $# -eq 0 ]]; then
  fail "usage: scripts/ensure-occt.sh <platform>..., where <platform> is macosx, iphonesimulator, iphoneos, xrsimulator or xros"
fi

install_has_libraries() {
  local install_dir="$1"
  [[ -d "$install_dir/include/opencascade" ]] || return 1
  for library in "${OCCT_LIBRARIES[@]}"; do
    [[ -f "$install_dir/lib/lib${library}.a" ]] || return 1
  done
}

install_is_complete() {
  [[ ! -e "$1/$INCOMPLETE_MARKER" ]] && install_has_libraries "$1"
}

# Fresh clones often skip submodules. A shallow fetch of the pinned commit is
# all the build needs, and is far smaller than OCCT's full history.
ensure_submodule() {
  local path="$1"
  local probe="$2"
  [[ -e "$ROOT_DIR/$path/$probe" ]] && return 0
  if ! git -C "$ROOT_DIR" rev-parse --git-dir >/dev/null 2>&1; then
    fail "$path is empty and this is not a git checkout, so the submodule cannot be fetched. Clone the repository with git instead of downloading an archive."
  fi
  echo "Fetching the $path submodule"
  git -C "$ROOT_DIR" submodule update --init --recursive --depth 1 "$path" \
    || fail "Could not fetch the $path submodule. Run: git submodule update --init --recursive $path"
}

# Xcode runs build phases with its own PATH (no Homebrew) and exports hundreds
# of build settings - SDKROOT, deployment targets, ARCHS - that CMake would
# pick up and use to build the wrong platform. The OCCT builds get a clean
# environment instead, keeping only DEVELOPER_DIR so they use the same Xcode.
# The caller's PATH goes last, so a CMake installed somewhere unusual is still
# found without Xcode's own tool directories shadowing the system ones.
BUILD_PATH="/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin${PATH:+:$PATH}"
clean_env=(
  env -i
  HOME="$HOME"
  USER="${USER:-$(id -un)}"
  LOGNAME="${LOGNAME:-${USER:-$(id -un)}}"
  PATH="$BUILD_PATH"
  TMPDIR="${TMPDIR:-/private/tmp}"
  LANG="${LANG:-en_US.UTF-8}"
)
[[ -n "${DEVELOPER_DIR:-}" ]] && clean_env+=(DEVELOPER_DIR="$DEVELOPER_DIR")
[[ -n "${JOBS:-}" ]] && clean_env+=(JOBS="$JOBS")

check_build_tools() {
  local missing=()
  for tool in cmake ninja; do
    PATH="$BUILD_PATH" command -v "$tool" >/dev/null 2>&1 || missing+=("$tool")
  done
  if [[ ${#missing[@]} -gt 0 ]]; then
    local names="${missing[*]}"
    fail "Building OpenCascade needs ${names// / and }, which Homebrew installs: brew install ${missing[*]}"
  fi
}

# Builds one install with its script. The build tree lives in this checkout
# (build/ is git-ignored) so worktrees never share one, and it is deleted once
# the install is done: it runs to gigabytes and is not needed again.
build_install() {
  local label="$1"
  local description="$2"
  local install_dir="$STATIC_DIR/$label"
  local build_dir="$ROOT_DIR/build/occt/$label"
  shift 2

  echo "note: Building OpenCascade for $description from Vendor/OCCT. This happens once and takes a while; later builds skip it."
  ensure_submodule Vendor/OCCT CMakeLists.txt
  check_build_tools

  mkdir -p "$install_dir"
  touch "$install_dir/$INCOMPLETE_MARKER"

  # The visionOS script appends "<label>-<version>" to OCCT_BUILD_DIR; the
  # macOS and iOS scripts use it as the build tree itself.
  local build_dir_setting="$build_dir"
  [[ "$label" == xros-* ]] && build_dir_setting="$ROOT_DIR/build/occt"

  # Xcode lists every "file:line: warning:" a build phase prints as an issue of
  # this project; OCCT's own deprecation warnings (hundreds on iOS) are not
  # ours to fix, so they are relabelled. Errors pass through untouched.
  "${clean_env[@]}" OCCT_BUILD_DIR="$build_dir_setting" "$@" 2>&1 \
    | sed -l -E 's/: (warning|note): /: [OpenCascade \1] /' \
    || fail "The OpenCascade build for $description failed; see the build log above. Building again resumes it."

  install_has_libraries "$install_dir" \
    || fail "The OpenCascade build for $description finished but $install_dir is missing libraries."
  rm -f "$install_dir/$INCOMPLETE_MARKER"

  rm -rf "$build_dir"
  [[ "$label" == xros-* ]] && rm -rf "$ROOT_DIR/build/occt/$label-"*
  rmdir "$ROOT_DIR/build/occt" "$ROOT_DIR/build" 2>/dev/null || true
  echo "Installed OpenCascade for $description to $install_dir"
}

# The app bundles RapidJSON's licence text on every platform, so its submodule
# is needed even when the OpenCascade installs already exist.
ensure_submodule Vendor/RapidJSON license.txt

for platform in "$@"; do
  case "$platform" in
    macosx)
      label=macos-arm64 description=macOS
      command=("$ROOT_DIR/scripts/build-occt.sh")
      ;;
    iphonesimulator)
      label=ios-simulator-arm64 description="the iOS Simulator"
      command=(OCCT_IOS_PLATFORM=simulator "$ROOT_DIR/scripts/build-occt-ios.sh")
      ;;
    iphoneos)
      label=ios-arm64 description=iOS
      command=(OCCT_IOS_PLATFORM=device "$ROOT_DIR/scripts/build-occt-ios.sh")
      ;;
    xrsimulator)
      label=xros-simulator-arm64 description="the visionOS Simulator"
      command=(OCCT_VISIONOS_PLATFORM=simulator "$ROOT_DIR/scripts/build-occt-visionos.sh")
      ;;
    xros)
      label=xros-arm64 description=visionOS
      command=(OCCT_VISIONOS_PLATFORM=device "$ROOT_DIR/scripts/build-occt-visionos.sh")
      ;;
    *)
      fail "Unknown platform '$platform'. Use macosx, iphonesimulator, iphoneos, xrsimulator or xros."
      ;;
  esac

  if install_is_complete "$STATIC_DIR/$label"; then
    continue
  fi
  build_install "$label" "$description" "${command[@]}"
done
