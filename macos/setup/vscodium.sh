#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"

APP="$HOME/Applications/VSCodium.app"
SOURCE_DIR="$ROOT/shared/vscodium"
CONFIG_DIR="$HOME/Library/Application Support/VSCodium/User"
FILES=(settings.json keybindings.json)

[[ "$(uname -s)" == "Darwin" ]] || {
  echo "macOS required" >&2
  exit 1
}

[[ "$(id -u)" -ne 0 ]] || {
  echo "Do not run as root" >&2
  exit 1
}

[[ -d "$APP" ]] || {
  echo "VSCodium is not installed: $APP" >&2
  exit 1
}

mkdir -p "$CONFIG_DIR"

for file in "${FILES[@]}"; do
  source="$SOURCE_DIR/$file"
  target="$CONFIG_DIR/$file"

  [[ -f "$source" ]] || {
    echo "Missing config: $source" >&2
    exit 1
  }

  if [[ -L "$target" ]] &&
    [[ "$(readlink "$target")" == "$source" ]]; then
    echo "VSCodium $file already linked."

  elif [[ -e "$target" || -L "$target" ]]; then
    echo "Existing file found: $target" >&2
    echo "Review it before replacing." >&2
    exit 1

  else
    ln -s "$source" "$target"
    echo "Linked VSCodium $file."
  fi
done

echo "VSCodium setup completed."
