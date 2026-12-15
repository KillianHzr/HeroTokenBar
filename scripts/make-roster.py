#!/usr/bin/env python3
"""Writes Sources/HeroRules/Data/roster.json: who every hero of the game is, from the art pack's inventory.

    scripts/make-roster.py

Reads art/pack-inventory.json (every unit of the pack with its card), art/roster-names.json (names and titles in English and
French) and art/units.json (the units left out). The skills and stats are made by the game itself (`Kit`, `BaseStats`), from
what this file says: faction, affinity, rarity, role. The same input always gives the same file.
"""
import hashlib
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "Sources/HeroRules/Data/roster.json"

FACTIONS = {"Lyonar": "sunguard", "Songhai": "mistblades", "Vetruvian": "dunes", "Abyssian": "abyss", "Magmar": "primal", "Vanar": "frostborn", "Boss": "outer"}
PREFIXES = {"f1": "sunguard", "f2": "mistblades", "f3": "dunes", "f4": "abyss", "f5": "primal", "f6": "frostborn", "boss": "outer", "critter": "pack"}
TRIBES = {"Mech": "clockwork", "Structure": "clockwork", "Golem": "stone", "Arcanyst": "conclave", "Battle Pet": "pack"}
# Tide, ember, grove, void: the same as `Faction.leanings`.
LEANINGS = {
    "sunguard": [0.2, 0.5, 0.2, 0.1], "mistblades": [0.3, 0.2, 0.4, 0.1], "dunes": [0.2, 0.5, 0.2, 0.1], "abyss": [0.2, 0.2, 0.2, 0.4],
    "primal": [0.15, 0.3, 0.5, 0.05], "frostborn": [0.6, 0.1, 0.25, 0.05], "clockwork": [0.45, 0.3, 0.15, 0.1], "stone": [0.2, 0.2, 0.5, 0.1],
    "conclave": [0.45, 0.2, 0.2, 0.15], "pack": [0.25, 0.25, 0.4, 0.1], "free": [0.33, 0.33, 0.24, 0.1], "wanderers": [0.3, 0.3, 0.3, 0.1],
    "outer": [0.2, 0.2, 0.2, 0.4],
}
AFFINITIES = ["tide", "ember", "grove", "void"]
KEYWORDS = [
    ("clockwork", ("mech", "robot", "machine", "gear", "clock", "automaton", "construct", "cannon", "engine", "bot", "turret", "tinker", "artifact")),
    ("stone", ("golem", "stone", "rock", "crystal", "earth", "boulder", "granite", "statue", "mountain", "obelisk")),
    ("conclave", ("spell", "arcan", "mana", "magic", "rune", "mage", "wizard", "sorcer", "scholar", "sage", "mystic", "oracle", "seer")),
    ("pack", ("beast", "wolf", "bird", "cat", "drake", "dragon", "hound", "bear", "lion", "owl", "serpent", "spider", "rat", "toad", "frog", "ox", "boar", "hawk", "raven", "pup", "fox", "pet", "critter")),
]
RARITIES = {"Token": "common", "Basic": "common", "Common": "uncommon", "Rare": "rare", "Epic": "epic", "Legendary": "legendary", "Mythron": "mythic"}


def draw(unit: str, purpose: str) -> float:
    """0 to 1, the same for the same unit and purpose."""
    return int(hashlib.sha256(f"{purpose}:{unit}".encode()).hexdigest()[:12], 16) / float(16 ** 12)


def faction(u: dict) -> str:
    if u["faction"] in FACTIONS:
        return FACTIONS[u["faction"]]
    if u.get("race") in TRIBES:
        return TRIBES[u["race"]]
    prefix = u["unit"].split("_")[0]
    if u["faction"] in (None, "Tutorial") and prefix in PREFIXES:
        return PREFIXES[prefix]
    # The neutral ones without a tribe go where their name and their card say they belong.
    words = f"{u.get('name') or ''} {u.get('description') or ''} {u['unit']}".lower()
    for faction_id, keys in KEYWORDS:
        if any(key in words for key in keys):
            return faction_id
    return "free" if u.get("card_set") == "Core Set" else "wanderers"


def rarity(u: dict) -> str:
    if u["faction"] == "Boss":
        return "mythic"
    if u.get("card_type") == "General":
        return "legendary" if u.get("is_skin") else "mythic"
    return RARITIES.get(u.get("rarity") or "", "rare")


def role(u: dict) -> str:
    text = (u.get("description") or "").lower()
    attack, health = u.get("attack") or 2, u.get("health") or 2
    if "provoke" in text:
        return "defense"
    if any(word in text for word in ("restore", "heal")):
        return "health"
    if any(word in text for word in ("+1/+1", "give ", "gains +", "draw", "adjacent friendly", "your general gains", "friendly minions")):
        return "support"
    if attack > health:
        return "attack"
    if health >= attack * 2:
        return "health" if draw(u["unit"], "role") < 0.5 else "defense"
    return "attack" if draw(u["unit"], "role") < 0.55 else "support"


def affinity(unit: str, faction_id: str) -> str:
    roll, total = draw(unit, "affinity"), 0.0
    for name, weight in zip(AFFINITIES, LEANINGS[faction_id]):
        total += weight
        if roll < total:
            return name
    return AFFINITIES[-1]


def main() -> int:
    inventory = json.loads((ROOT / "art/pack-inventory.json").read_text())
    excluded = set(json.loads((ROOT / "art/units.json").read_text()).get("excluded", []))
    names_file = ROOT / "art/roster-names.json"
    names = json.loads(names_file.read_text()) if names_file.exists() else {}
    roster = []
    for u in inventory:
        if u["unit"] in excluded or not u.get("has_idle"):
            continue
        f = faction(u)
        n = names.get(u["unit"], {})
        fallback = u.get("name") or u["unit"].split("_", 1)[-1].replace("_", " ").title()
        roster.append({
            "id": u["unit"],
            "name": {"en": n.get("name_en", fallback), "fr": n.get("name_fr", fallback)},
            "title": {"en": n.get("title_en", ""), "fr": n.get("title_fr", "")},
            "faction": f,
            "affinity": affinity(u["unit"], f),
            "rarity": rarity(u),
            "role": role(u),
            "tribe": u.get("race"),
            "cardAttack": u.get("attack") or 0,
            "cardHealth": u.get("health") or 0,
            "isBoss": u["faction"] == "Boss",
            "isGiven": u["faction"] == "Boss",
            "size": [u.get("frame_width") or 100, u.get("frame_height") or 100],
        })
    roster.sort(key=lambda h: h["id"])
    OUT.parent.mkdir(parents=True, exist_ok=True)
    OUT.write_text(json.dumps(roster, ensure_ascii=False, separators=(",", ":")))
    counts: dict[str, int] = {}
    for h in roster:
        for key in (h["rarity"], h["faction"], h["affinity"], h["role"]):
            counts[key] = counts.get(key, 0) + 1
    print(len(roster), "heroes", json.dumps(counts))
    return 0


if __name__ == "__main__":
    sys.exit(main())
