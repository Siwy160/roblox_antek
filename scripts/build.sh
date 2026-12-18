#!/usr/bin/env bash
# Builds build/game.rbxl from the Rojo project. Writes the git short SHA into Version.luau
# for the build, then puts the original file back byte for byte (also when the build fails),
# so the working tree stays clean whatever the checkout's line endings are.
set -euo pipefail
cd "$(dirname "$0")/.."
VERSION_FILE=src/shared/Version.luau
VERSION="$(git rev-parse --short HEAD 2>/dev/null || echo dev)$(git diff --quiet 2>/dev/null || echo '+')"
BACKUP="$(mktemp)"
cp -p "$VERSION_FILE" "$BACKUP"
trap 'cp -p "$BACKUP" "$VERSION_FILE" && rm -f "$BACKUP"' EXIT
printf 'return "%s"\n' "$VERSION" > "$VERSION_FILE"
mkdir -p build
rojo build -o build/game.rbxl
echo "Built build/game.rbxl (version $VERSION)"
