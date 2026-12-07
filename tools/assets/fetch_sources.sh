#!/usr/bin/env bash
# Fetch the CC0 source packs the kit-bash generators read from (pinned commits). They are NOT committed.
# Usage: tools/assets/fetch_sources.sh [dest]   (default: tools/assets/third_party)
set -euo pipefail
DEST="${1:-$(dirname "$0")/third_party}"
mkdir -p "$DEST"
fetch() {  # repo commit
  if [ ! -d "$DEST/$1" ]; then git clone --quiet https://github.com/KayKit-Game-Assets/$1.git "$DEST/$1"; fi
  git -C "$DEST/$1" -c advice.detachedHead=false checkout --quiet "$2"
}
fetch KayKit-Medieval-Hexagon-Pack-1.0   84fa4e91af6a88989be7c99e0891cede11f2ca38
fetch KayKit-City-Builder-Bits-1.0       63976910ca04d16f0fc531b9c614244be8128713
fetch KayKit-Character-Pack-Adventures-1.0 672074b73ba276876a19e8816ecdc5241817ab47
echo "sources ready in $DEST"
