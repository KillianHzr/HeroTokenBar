"""The citadel in pieces, for the app: python3 -I layers.py NPZ_FOLDER OUT_FOLDER sky.jpg [SITE]

base.jpg is the citadel with nothing built. Each building, at each of its ages (0: a ruin, then three), is a body to draw over it
(its own pixels and its shadow) and a glow to add (its light on everything else). town.json says where they go.
"""
import json
import os
import sys
if len(sys.argv) > 4: sys.path.insert(0, sys.argv[4])
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
from PIL import Image
from scipy import ndimage as nd
from paint import brought_down, paint, screen, vivid

folder, out, sky = sys.argv[1:4]
BUILDINGS = ['summon', 'library', 'maps', 'chapel', 'reliquary', 'forge', 'infirmary', 'vault']
NAMES = {'summon': 'tavern', 'maps': 'watchtower'}  # as the game calls them
WIDTH = 880
SETS = {'A': ['library', 'maps', 'forge', 'infirmary', 'vault'], 'B': ['summon', 'chapel', 'reliquary']}  # nobody hides anybody in a set
os.makedirs(out, exist_ok=True)
def eight(a): return (np.clip(a, 0, 1) * 255).round().astype('uint8')
def box(mask, margin=2):
    ys, xs = np.where(mask); return max(0, xs.min() - margin), max(0, ys.min() - margin), min(mask.shape[1], xs.max() + 1 + margin), min(mask.shape[0], ys.max() + 1 + margin)

base = paint(f'{folder}/base.npz', sky); color = base['flat']
for halo in base['halos'].values(): color = screen(color, halo)
Image.fromarray(eight(brought_down(vivid(color), WIDTH))).save(f'{out}/base.jpg', quality=93, subsampling=0)
bare = base['moon'].mean(-1); places = {}
for file, names, age in [('ruins', BUILDINGS, 0)] + [(f'{s}{t}', SETS[s], t) for t in (1, 2, 3) for s in 'AB']:
    p = paint(f'{folder}/{file}.npz', sky); H, W = bare.shape; S = W / WIDTH
    masks = {n: p['index'] == 1 + BUILDINGS.index(n) for n in names}
    near = np.argmin(np.stack([nd.distance_transform_edt(~m) for m in masks.values()]), 0)
    same = np.abs(p['depth'] - base['depth']) < .06
    for i, name in enumerate(names):
        mask = masks[name].astype(float); far = nd.distance_transform_edt(~masks[name])
        # its shadow: where the moon reaches less than when nothing stood there
        dark = np.where(same & (near == i) & (mask == 0), 1 - (p['moon'].mean(-1) + .02) / (bare + .02), 0)
        dark = np.clip(nd.gaussian_filter(np.clip(dark - .06, 0, 1), 1.2 * S), 0, .8) * np.clip(1 - far / (110 * S), 0, 1) * (mask == 0)
        cover = mask + dark; body = vivid(p['flat']) * mask[..., None]
        a = np.clip(brought_down(cover, WIDTH), 0, 1); c = brought_down(body, WIDTH); c = np.clip(np.where(a[..., None] > .004, c / np.maximum(a, .004)[..., None], 0), 0, 1)
        x0, y0, x1, y1 = box(a > .02); label = NAMES.get(name, name)
        Image.fromarray(np.dstack([eight(c), eight(a)])[y0:y1, x0:x1]).save(f'{out}/{label}{age}.png', optimize=True)
        shape = brought_down(mask, WIDTH) > .5; place = {'body': [int(v) for v in (x0, y0, x1 - x0, y1 - y0)], 'shape': [int(v) for v in (lambda b: (b[0], b[1], b[2] - b[0], b[3] - b[1]))(box(shape, 0))]}
        light = brought_down(vivid(screen(p['walls'][name] * (1 - mask[..., None]), p['halos'][name])), WIDTH)
        if light.max() > .03:
            x0, y0, x1, y1 = box(light.max(-1) > .012)
            Image.fromarray(eight(light)[y0:y1, x0:x1]).save(f'{out}/{label}{age}-glow.jpg', quality=88); place['glow'] = [int(v) for v in (x0, y0, x1 - x0, y1 - y0)]
        places.setdefault(label, []).append(place)
        print(label, age, place, flush=True)
json.dump({'size': [WIDTH, round(bare.shape[0] * WIDTH / bare.shape[1])], 'buildings': places}, open(f'{out}/town.json', 'w'), indent=1)
