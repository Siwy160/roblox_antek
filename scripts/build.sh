#!/usr/bin/env bash
# Builds build/game.rbxl from the Rojo project. Writes the git short SHA into Version.luau.
set -euo pipefail
cd "$(dirname "$0")/.."
VERSION="$(git rev-parse --short HEAD 2>/dev/null || echo dev)$(git diff --quiet 2>/dev/null || echo '+')"
printf 'return "%s"\n' "$VERSION" > src/shared/Version.luau
mkdir -p build
rojo build -o build/game.rbxl
printf 'return "dev"\n' > src/shared/Version.luau
echo "Built build/game.rbxl (version $VERSION)"
