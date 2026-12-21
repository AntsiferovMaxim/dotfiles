#!/usr/bin/env bash
# Android toolchain for native Kotlin / Jetpack Compose, command line only
# (no Android Studio): JDK, Android SDK, NDK + CMake for native (C/C++)
# code, emulator and one virtual device.
#
# Idempotent: re-run to add what is missing. Versions are the variables
# below; Gradle (AGP) downloads other platform / build-tools / NDK / CMake
# versions a project pins (ndkVersion, externalNativeBuild.cmake.version) on
# its own, once the licenses are accepted.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"

JAVA_VERSION="${JAVA_VERSION:-temurin-21}"
ANDROID_HOME="${ANDROID_HOME:-$HOME/Library/Android/sdk}"
ANDROID_API="${ANDROID_API:-37.0}"
BUILD_TOOLS="${BUILD_TOOLS:-37.0.0}"
NDK_VERSION="${NDK_VERSION:-30.0.16248370}"
CMAKE_VERSION="${CMAKE_VERSION:-4.4.5}"
AVD_DEVICE="${AVD_DEVICE:-pixel_9}"
AVD_NAME="${AVD_NAME:-pixel_9_api_${ANDROID_API%%.*}}"

BREW=/opt/homebrew/bin/brew
BOOTSTRAP_SDKMANAGER=/opt/homebrew/share/android-commandlinetools/cmdline-tools/latest/bin/sdkmanager
SYSTEM_IMAGE="system-images;android-$ANDROID_API;google_apis;arm64-v8a"

[[ "$(uname -s)" == "Darwin" ]] || {
  echo "macOS required" >&2
  exit 1
}

[[ "$(id -u)" -ne 0 ]] || {
  echo "Do not run as root" >&2
  exit 1
}

[[ "$(uname -m)" == arm64 ]] || {
  echo "Apple Silicon expected (arm64 system image)" >&2
  exit 1
}

for tool in "$BREW" mise; do
  command -v "$tool" > /dev/null 2>&1 || {
    echo "Missing dependency: $tool (run setup/homebrew.sh and setup/packages.sh)" >&2
    exit 1
  }
done

echo "=== Android toolchain ==="

# --- JDK -------------------------------------------------------------------
# Through mise, in the home directory: no admin rights, and projects can pin
# another version in their own mise.toml.
mise use --global --quiet "java@$JAVA_VERSION"
JAVA_HOME="$(mise where "java@$JAVA_VERSION")"
export JAVA_HOME
export PATH="$JAVA_HOME/bin:$PATH"
echo "JDK: $("$JAVA_HOME/bin/java" -version 2>&1 | head -n 1)"

# --- SDK -------------------------------------------------------------------
"$BREW" bundle install --quiet --file="$ROOT/macos/Brewfile.android"

mkdir -p "$ANDROID_HOME"
export ANDROID_HOME

# After the first run the SDK has its own, self-updating cmdline-tools;
# Homebrew's copy only bootstraps it.
SDKMANAGER="$ANDROID_HOME/cmdline-tools/latest/bin/sdkmanager"
[[ -x "$SDKMANAGER" ]] || SDKMANAGER="$BOOTSTRAP_SDKMANAGER"

# Licenses are yours to read and accept; never accepted silently.
if [[ -t 0 ]]; then
  "$SDKMANAGER" --sdk_root="$ANDROID_HOME" --licenses
elif [[ ! -f "$ANDROID_HOME/licenses/android-sdk-license" ]]; then
  echo "Android SDK licenses not accepted yet; run this script in a terminal" >&2
  exit 1
fi

"$SDKMANAGER" --sdk_root="$ANDROID_HOME" --install \
  "cmdline-tools;latest" \
  "platform-tools" \
  "emulator" \
  "platforms;android-$ANDROID_API" \
  "build-tools;$BUILD_TOOLS" \
  "ndk;$NDK_VERSION" \
  "cmake;$CMAKE_VERSION" \
  "$SYSTEM_IMAGE"

# --- Emulator --------------------------------------------------------------
AVDMANAGER="$ANDROID_HOME/cmdline-tools/latest/bin/avdmanager"

if grep -qx "$AVD_NAME" <<< "$("$AVDMANAGER" list avd -c 2> /dev/null)"; then
  echo "AVD $AVD_NAME already exists."
else
  # "no": skip the custom hardware profile prompt.
  echo no | "$AVDMANAGER" --silent create avd \
    --name "$AVD_NAME" --package "$SYSTEM_IMAGE" --device "$AVD_DEVICE"
  echo "Created AVD $AVD_NAME."
fi

echo
"$ANDROID_HOME/platform-tools/adb" version | head -n 1
"$ANDROID_HOME/emulator/emulator" -version 2> /dev/null | head -n 1
echo "NDK $(sed -n 's/^Pkg.Revision *= *//p' "$ANDROID_HOME/ndk/$NDK_VERSION/source.properties")"
"$ANDROID_HOME/cmake/$CMAKE_VERSION/bin/cmake" --version | head -n 1
echo
echo "Android setup completed. Open a new shell (ANDROID_HOME and PATH come"
echo "from zprofile), then:"
echo "  emulator -avd $AVD_NAME     # start the virtual device"
echo "  ./gradlew installDebug      # in a project: build and install"
