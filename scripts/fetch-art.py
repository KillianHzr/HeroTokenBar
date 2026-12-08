#!/usr/bin/env python3
"""Fills Sources/HeroTokenBar/Resources/Art from art/tiles.json.

The game only knows its own names ("monster/wolf", "item/sword2"). This file says where each picture comes from, so the
art can be replaced by editing art/tiles.json, or by dropping other PNGs under the same names.

    scripts/fetch-art.py                 download what is missing
    scripts/fetch-art.py --all           download everything again
    scripts/fetch-art.py --from DIR      copy from a local checkout of the release folder instead
"""
import argparse
import json
import shutil
import sys
import time
import urllib.parse
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "Sources/HeroTokenBar/Resources/Art"


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--all", action="store_true")
    parser.add_argument("--from", dest="local", type=Path)
    args = parser.parse_args()
    manifest = json.loads((ROOT / "art/tiles.json").read_text())
    wanted = manifest["tiles"]
    fetched: dict[str, bytes] = {}
    done = 0
    for key, path in wanted.items():
        target = OUT / f"{key}.png"
        if target.exists() and not args.all and not args.local:
            continue
        target.parent.mkdir(parents=True, exist_ok=True)
        if path.startswith("own/"):
            # Drawn for the game.
            shutil.copyfile(ROOT / "art" / f"{path}.png", target)
        elif args.local:
            shutil.copyfile(args.local / f"{path}.png", target)
        else:
            if path not in fetched:
                url = manifest["source"] + urllib.parse.quote(f"{path}.png")
                with urllib.request.urlopen(url, timeout=20) as answer:
                    fetched[path] = answer.read()
                time.sleep(0.02)
            target.write_bytes(fetched[path])
        done += 1
    # A picture the manifest no longer names is an orphan.
    names = {f"{key}.png" for key in wanted}
    for old in OUT.rglob("*.png"):
        if str(old.relative_to(OUT)) not in names:
            old.unlink()
    shutil.copyfile(ROOT / "art/tiles.json", OUT.parent / "tiles.json")
    print(f"{done} pictures written, {len(wanted)} in all")
    return 0


if __name__ == "__main__":
    sys.exit(main())
