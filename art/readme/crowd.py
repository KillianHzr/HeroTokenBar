"""The crowds: every hero coming out of the dark, the twelve mythic ones, the thirteen regions with their bosses, and the chase that
runs between the chapters. `crowd.py [roster|mythics|regions|chase]`, or `crowd.py <one of them> <folder> <beat>...` for a look."""
import sys

from PIL import Image, ImageDraw

from kit import *

WIDTH = 1660


# ------------------------------------------------------------------ everyone

def standing(name):
    """The middle of someone's body and where their head is, from the canvas's middle and the ground."""
    box = unit(name)[0]["stand"][0].getbbox()
    size = unit(name)[0]["stand"][0].size
    return (box[0] + box[2]) / 2 - size[0] / 2


# The film starts with everyone lit: that is what stays when nothing may move.
ROSTER, LIT = LOOP, 40


def roster(beat):
    """Seventy-two shapes; a light goes over them and gives them their colors, then takes them back."""
    beat = (beat + LIT) % ROSTER
    columns, cell, row, top = 12, 134, 148, 26
    height = top + row * 6 + 34
    canvas = Image.new("RGBA", (WIDTH, height), CAVE + (255,))
    people = sorted(cast(), key=lambda h: list(RANK).index(h["rank"]))
    for i, rank in enumerate(["rare", "rare", "epic", "epic", "legendary", "mythic"]):
        light(canvas, (WIDTH / 2, top + row * i + row * 0.75), 760, tuple(c // 4 for c in RANK[rank]), 0.35)
    left = (WIDTH - columns * cell) / 2 + cell / 2
    span = ROSTER
    for i, hero in enumerate(people):
        column, line = i % columns, i // columns
        foot = (left + column * cell, top + row * (line + 1) - 8)
        # The wave comes from the top left, and leaves the same way.
        delay = (column + line * 1.6) * 1.3
        lit = ease((beat - 2 - delay) / 7) * (1 - ease((beat - 56 - delay * 0.9) / 6))
        name = "hero/" + hero["id"]
        if 0 < lit < 1:
            light(canvas, (foot[0], foot[1] - 50), 84, RANK[hero["rank"]], round(0.8 * math.sin(lit * math.pi), 1))
        dark = round(1 - lit, 1)
        put(canvas, name, "stand", beat, (foot[0] - standing(name) * 2, foot[1]), 2, shadow=0.5, tint=(30, 34, 52), strength=dark)
    return rounded(canvas, 28), span


# ------------------------------------------------------------------ the twelve

def mythics(beat):
    columns, gap = 6, 14
    wide, tall = (WIDTH - gap * (columns - 1)) // columns, 392
    canvas = Image.new("RGBA", (WIDTH, tall * 2 + gap))
    for i, hero in enumerate(h for h in cast() if h["rank"] == "mythic"):
        x, y = i % columns * (wide + gap), i // columns * (tall + gap)
        canvas.alpha_composite(card(hero, i, beat, wide, tall), (x, y))
    return canvas, LOOP


def card(hero, i, beat, wide, tall):
    name, pink = "hero/" + hero["id"], RANK["mythic"]
    canvas = place("origin/" + hero["origin"], wide, tall, (0.5, 0.6)).copy()
    fade(canvas, (0, 0, wide, tall), CAVE, 0.12, 0.3)
    fade(canvas, (0, tall - 190, wide, tall), CAVE, 0.0, 1.0)
    light(canvas, (wide / 2, 180), 190, pink, 0.45)
    # They strike one after the other.
    attack, start = count(name, "attack"), (i * 5 % 12) * LOOP // 12
    age = (beat - start) % LOOP
    pose, index = ("attack", age) if age < attack else ("stand", beat)
    put(canvas, name, pose, index, (wide / 2 - standing(name) * 3, 272), 3)
    for k in range(6):
        star(canvas, (wide / 2 + (k - 2.5) * 21, 300), 9, pink)
    write(canvas, hero["name"], (wide / 2, 308), "title", 36, BONE, anchor="middle", shadow=0.8)
    size = 23
    while width(hero["title"], "medium", size) > wide - 20:
        size -= 1
    write(canvas, hero["title"], (wide / 2, 352 + (23 - size) / 2), "medium", size, ASH, anchor="middle", shadow=0.8)
    return rounded(canvas, 22)


# ------------------------------------------------------------------ the road

# Nearly all of them stand in fourteen pictures: one loop, and a light film.
REGION_LOOP = 14
REGIONS = [("cellars", "landlord"), ("warrens", "motherMoss"), ("mines", "captainAuger"), ("drowned", "ysalineTideQueen"), ("catacombs", "archivistMorvane"), ("silk", "eclipseMoth"), ("forge", "lastPhoenix"),
           ("frozen", "hrimgarSlow"), ("vaults", "engineNine"), ("court", "queenMasks"), ("hoard", "aurumvexCounted"), ("infernal", "gatekeeper"), ("abyss", "tangle")]
FOCUS = {"cellars": 0.6, "warrens": 0.72, "mines": 0.2, "drowned": 0.75, "catacombs": 0.68, "silk": 0.64, "forge": 0.68, "frozen": 0.68, "vaults": 0.5, "court": 0.42, "hoard": 0.44, "infernal": 0.45, "abyss": 0.9}


def names():
    source = open(os.path.join(ROOT, "Sources/HeroTokenBar/Game/Content/Biome.swift")).read()
    places = re.findall(r'static let (\w+)Data = Data\(\s*name: Phrase\("([^"]+)"', source)
    return dict(places), dict(re.findall(r'boss\("(\w+)", "([^"]+)"', source))


def regions(beat):
    """Two rows of slanted windows, a boss in each."""
    tall, lean, gap, places = 330, 62, 10, names()
    canvas = Image.new("RGBA", (WIDTH, tall * 2 + gap))
    number = 0
    for row, line in enumerate((REGIONS[:7], REGIONS[7:])):
        step = (WIDTH + lean) / len(line)
        for i, (region, boss) in enumerate(line):
            number += 1
            x0 = i * step - lean
            canvas.alpha_composite(*window(number, region, boss, beat, x0, step, tall, lean, gap, i == 0, i == len(line) - 1, places, row * (tall + gap)))
    return rounded(canvas, 28), REGION_LOOP


@functools.lru_cache(None)
def pane(region, number, title, wide, tall, shape):
    """What does not move in a window, and its cut."""
    canvas = place("place/" + region, 1000, tall + 120, (0.5, 0.5))
    x = round((canvas.width - wide) * FOCUS[region])
    canvas = canvas.crop((x, 60, x + wide, 60 + tall)).copy()
    fade(canvas, (0, 0, wide, tall), CAVE, 0.1, 0.25)
    fade(canvas, (0, tall - 170, wide, tall), CAVE, 0.0, 0.95)
    fade(canvas, (0, 0, wide, 90), CAVE, 0.6, 0.0)
    cut = Image.new("L", (wide * 3, tall * 3))
    ImageDraw.Draw(cut).polygon([(x * 3, y * 3) for x, y in shape], fill=255)
    return canvas, cut.resize((wide, tall), Image.LANCZOS)


def window(number, region, boss, beat, x0, step, tall, lean, gap, first, last, places, y):
    left, right = max(0, math.floor(x0)), min(WIDTH, math.ceil(x0 + step + lean))
    wide = right - left
    a, b = x0 - left + gap / 2, x0 - left + step - gap / 2
    shape = ((a + lean if not first else -5, 0), (b + lean if not last else wide + 5, 0), (b if not last else wide + 5, tall), (a if not first else -5, tall))
    still, cut = pane(region, number, places[0][region], wide, tall, shape)
    canvas, name = still.copy(), "monster/" + boss
    # The middle of the window at its foot, then halfway up.
    foot, middle = (max(a, 0) + min(b, wide)) / 2 + lean * 0.12, (max(a, 0) + min(b, wide)) / 2 + lean * 0.3
    box = unit(name)[0]["stand"][0].getbbox()
    scale = 3 if (box[2] - box[0]) * 3 < step - 40 and (box[3] - box[1]) * 3 < tall - 110 else 2
    light(canvas, (middle, tall - 130), 130, LANTERN, 0.25)
    put(canvas, name, "stand", beat * count(name, "stand") // REGION_LOOP, (middle + standing(name) * scale, tall - 72), scale, flip=True, shadow=0.5)
    write(canvas, str(number), (middle + lean * 0.42, 8), "bold", 46, LANTERN, anchor="middle", shadow=0.8)
    title, size = places[0][region], 30
    title = re.sub("^The ", "", title)
    while width(title, "title", size) > min(b, wide) - max(a, 0) - 24:
        size -= 1
    write(canvas, title, (foot, tall - 56), "title", size, BONE, anchor="middle", shadow=0.9)
    canvas.putalpha(ImageChops.multiply(canvas.getchannel("A"), cut))
    return canvas, (left, y)


# ------------------------------------------------------------------ the chase

# The strip is the same runners twice: half the pictures bring it back where it was.
CHASE, STRIDE = 60, 14
RUNNERS = ["hero/solenne", "hero/pell", "hero/pip", None, "monster/cheeseRat", "monster/landlord", "monster/goodBoy", None]


def chase(beat):
    """Heroes after monsters, or the other way round: the strip starts again where it ends."""
    span, height = CHASE * STRIDE, 170
    canvas = Image.new("RGBA", (span * 2, height))
    runners = RUNNERS
    for i, name in enumerate(runners):
        if not name:
            continue
        x = (i + 0.5) * span / len(runners) + beat * STRIDE
        steps = count(name, "run")
        for turn in (span, 0, -span):
            # As many whole runs as the strip lasts, whatever the length of theirs.
            put(canvas, name, "run", round(beat * steps * round(CHASE / steps) / CHASE) + i, (x + turn, height - 14), 2, shadow=0.28)
    return canvas, CHASE


if __name__ == "__main__":
    made = {"roster": roster, "mythics": mythics, "regions": regions, "chase": chase}
    wanted = sys.argv[1:2] or list(made)
    for name in wanted:
        if len(sys.argv) > 2:
            for beat in map(int, sys.argv[3:]):
                made[name](beat)[0].save(f"{sys.argv[2]}/{name}{beat:03d}.png")
        else:
            film(name, (made[name](beat)[0] for beat in range(made[name](0)[1])), quality={"roster": 44, "mythics": 42, "regions": 78}.get(name, 80), lossless=name == "chase")
