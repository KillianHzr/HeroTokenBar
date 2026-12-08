#!/bin/bash
# Makes every picture of the README again, in assets/readme. Needs Python with Pillow, and img2webp (brew install webp).
#   art/readme/make.sh [folder]   where the pictures of the game are kept meanwhile
set -euo pipefail
cd "$(dirname "$0")/../.."

REEL="${1:-$(mktemp -d)}"
export PYTHONDONTWRITEBYTECODE=1
swift build -c release
GAME=".build/release/HeroTokenBar"
"$GAME" --shots "$REEL/shots" 5 en
"$GAME" --specimens "$REEL/specimens" en
"$GAME" --reel "$REEL/home" home 250
"$GAME" --reel "$REEL/battle" battle 21
"$GAME" --reel "$REEL/citadel" citadel
"$GAME" --reel "$REEL/summon-velvet" summon velvet prismatic
"$GAME" --reel "$REEL/summon-aurelienne" summon aurelienne
"$GAME" --reel "$REEL/summon-nyxathra" summon nyxathra
python3 art/readme/banner.py
python3 art/readme/crowd.py
python3 art/readme/bits.py
python3 art/readme/game.py "$REEL"
