#!/usr/bin/env bash
# Dumps parts and renders houseA1 (normal + interior); checks the PNGs.
set -euo pipefail
cd "$(dirname "$0")/../.."
lune run tools/dump-parts -- --kit
node tools/preview/shoot.js /tmp/parts.json houseA1 /tmp/preview-houseA1.png
node tools/preview/shoot.js /tmp/parts.json houseA1 /tmp/preview-houseA1-interior.png --interior
python3 -I - <<'P'
from PIL import Image
for f in ("/tmp/preview-houseA1.png", "/tmp/preview-houseA1-interior.png"):
    im = Image.open(f).convert("RGB")
    assert im.size == (1280, 800), (f, im.size)
    n = len(im.getcolors(1280 * 800))
    assert n > 50, (f, n)
    print("ok", f, n)
P
