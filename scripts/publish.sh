#!/usr/bin/env bash
# Publishes build/game.rbxl to Roblox through Open Cloud.
# The x-api-key header is added by the environment's network secret for apis.roblox.com.
# If ROBLOX_API_KEY is set, the header is sent from here instead. Never echo the key.
set -euo pipefail
cd "$(dirname "$0")/.."
UNIVERSE_ID="${UNIVERSE_ID:-10789926303}"
PLACE_ID="${PLACE_ID:-97844451154512}"
[ -f build/game.rbxl ] || { echo "build/game.rbxl missing; run scripts/build.sh" >&2; exit 1; }
HEADERS=(-H "Content-Type: application/octet-stream")
if [ -n "${ROBLOX_API_KEY:-}" ]; then HEADERS+=(-H "x-api-key: ${ROBLOX_API_KEY}"); fi
RESP="$(mktemp)"
CODE=$(curl -sS -o "$RESP" -w '%{http_code}' -X POST \
  "https://apis.roblox.com/universes/v1/${UNIVERSE_ID}/places/${PLACE_ID}/versions?versionType=Published" \
  "${HEADERS[@]}" --data-binary @build/game.rbxl)
echo "HTTP $CODE"
cat "$RESP"; echo
rm -f "$RESP"
[ "$CODE" = "200" ]
