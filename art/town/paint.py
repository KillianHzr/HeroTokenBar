"""Light into color, the way the game's places are painted: python3 -I paint.py in.npz out.png sky.jpg [SITE] [WIDTH]

Drawn larger than it will be, then brought down to WIDTH (880): every edge stays sharp. layers.py uses the same hand.
"""
import sys
if __name__ == '__main__' and len(sys.argv) > 4: sys.path.insert(0, sys.argv[4])
import numpy as np
from PIL import Image
from scipy import ndimage as nd

def hexa(c): return np.array([int(c[i:i + 2], 16) for i in (1, 3, 5)]) / 255

RAMPS = {  # from what the light barely reaches to the lamp itself
    'cold': [(0, '#07071f'), (.14, '#12113f'), (.32, '#26226f'), (.52, '#3d3ba6'), (.74, '#5c7ad8'), (1, '#b7e6ff')],
    'base': [(0, '#000000'), (.12, '#2a0f63'), (.3, '#6a249f'), (.5, '#c43db0'), (.7, '#ff7c6c'), (.87, '#ffc94a'), (1, '#fff4b8')],
    'summon': [(0, '#000000'), (.14, '#34117a'), (.33, '#8f2898'), (.54, '#ee4d62'), (.74, '#ff9a30'), (.9, '#ffdb55'), (1, '#fffbe2')],
    'library': [(0, '#000000'), (.14, '#0d2060'), (.34, '#184aae'), (.58, '#1c9ed6'), (.8, '#5ce8de'), (1, '#effff4')],
    'maps': [(0, '#000000'), (.14, '#1a1a70'), (.34, '#3c3cbe'), (.58, '#6a88f2'), (.8, '#b4d6ff'), (1, '#ffffff')],
    'chapel': [(0, '#000000'), (.14, '#380e6c'), (.34, '#8f1c90'), (.58, '#ea4188'), (.8, '#ff929c'), (1, '#fff0dc')],
    'reliquary': [(0, '#000000'), (.14, '#220e70'), (.34, '#5420c6'), (.58, '#9446fa'), (.8, '#d296ff'), (1, '#fff2ff')],
    'forge': [(0, '#000000'), (.14, '#340b50'), (.34, '#8e1842'), (.56, '#ea3f1b'), (.78, '#ff9424'), (1, '#fff0a0')],
    'infirmary': [(0, '#000000'), (.14, '#08285c'), (.34, '#0b7082'), (.58, '#27c690'), (.8, '#98f4ae'), (1, '#f7ffe2')],
    'vault': [(0, '#000000'), (.14, '#341466'), (.34, '#883462'), (.56, '#e68428'), (.78, '#ffcb4e'), (1, '#fff8cc')],
}
def ramp(name, t):
    stops = RAMPS[name]; xs = [s[0] for s in stops]; cs = np.array([hexa(s[1]) for s in stops])
    return np.stack([np.interp(t, xs, cs[:, k]) for k in range(3)], -1)
def screen(a, b): return 1 - (1 - np.clip(a, 0, 1)) * (1 - np.clip(b, 0, 1))
def vivid(c): return np.clip(c + (c - c.mean(-1, keepdims=True)) * .1, 0, 1)
def blur(a, s): return nd.gaussian_filter(a, (s, s, 0) if a.ndim == 3 else s)

STRENGTH = {'base': 1.2, 'summon': .55, 'library': 1.1, 'maps': .95, 'chapel': 1.1, 'reliquary': 1.0, 'forge': 1.1, 'infirmary': 1.1, 'vault': 1.0}

def steps(t, n=7, hard=.5):
    """Fields of one tone, with a short way from one to the next."""
    q = t * n; f = np.floor(q); x = np.clip((q - f - .5) / (1 - hard) + .5, 0, 1)
    return np.clip((f + x * x * (3 - 2 * x)) / n, 0, 1)

def settle(d, light, depth, glow, alpha):
    """Takes the grain out of every light at once. The stones are set aside meanwhile, and a light never crosses an edge."""
    H, W = depth.shape
    stone = np.clip(d['Diffuse_Color'].mean(-1), .03, None).astype(np.float32); names = list(light); solid = (glow < .05) & (alpha > .5)
    fields = np.stack([np.where(solid, light[k] / stone, 0) for k in names]).astype(np.float32)
    n, z = d['Normal'].astype(np.float32), depth.astype(np.float32); kernel = np.array([1, 4, 6, 4, 1], np.float32) / 16
    for level in range(5):
        hop = 2 ** level; out, weight = np.zeros_like(fields), np.zeros((H, W), np.float32)
        for i in range(-2, 3):
            for j in range(-2, 3):
                shift = (i * hop, j * hop); roll = lambda a: np.roll(a, shift, (0, 1))
                w = kernel[i + 2] * kernel[j + 2] * np.clip((n * roll(n)).sum(-1), 0, 1) ** 24 * np.exp(-np.abs(z - roll(z)) / (.10 * hop + .05)) * roll(solid)
                out += w * np.roll(fields, shift, (1, 2)); weight += w
        fields = np.where(weight > 1e-4, out / np.maximum(weight, 1e-4), fields)
    return {k: np.where(solid, fields[i] * stone, light[k]) for i, k in enumerate(names)}

def paint(src, sky_file):
    """The picture before its lamps spill (flat), and what each group of lights adds around it: on the walls, and as a halo."""
    d = np.load(src); d = {k: d[k] for k in d.files}
    H, W = d['Depth'].shape; S = W / 880
    alpha = np.clip(d['Combined'][..., 3], 0, 1); depth = np.where(alpha > .5, d['Depth'], 95); near, far = 50, 92
    glow = np.clip(d['Emission'].mean(-1), 0, 20); lamps = np.clip(glow / .6, 0, 1)
    light = settle(d, {k[9:]: d[k].mean(-1) for k in d if k.startswith('Combined_')}, depth, glow, alpha)
    k = np.clip((depth - near) / (far - near), 0, 1); veil = (.42 * k ** 1.6 * (1 - .75 * lamps))[..., None]
    moon = color = ramp('cold', steps(1 - np.exp(-light.pop('moon') * 2.2)))
    total, walls, mines = np.zeros((H, W)), {}, {}
    for name, l in light.items():
        t = 1 - np.exp(-l * STRENGTH[name] * .8); total += t * (1 - lamps)
        walls[name] = ramp(name, steps(t * .9)) * (1 - lamps[..., None]); color = screen(color, walls[name])
        mine = mines[name] = lamps * (l > .8)
        if mine.max() > 0:  # a lamp has its color too: pale in its heart, deeper toward its edge
            heart = np.clip((nd.gaussian_filter(mine, 4 * S) - .3) / .6, 0, 1)
            body = ramp(name, np.clip(.68 + .26 * heart + .05 * np.clip(glow / 12, 0, 1), 0, 1))
            if name == 'summon' and (glow > 12).any():
                hot = mine * (glow > 12); rows = np.arange(H)[:, None]; low = np.where(hot > .5, rows, 0).max()
                f = np.clip(nd.gaussian_filter(hot, 10 * S) * 1.25 - .3 * np.clip((low - rows) / (150 * S), 0, 1), 0, 1)
                body = np.where(hot[..., None] > .5, ramp('summon', .56 + .44 * np.round(f * 6) / 6), body)
            color = color * (1 - mine[..., None]) + body * mine[..., None]
    # drawn edges: a fine pale line where the stone turns and the light reaches, a dark one where one thing passes before another
    n = d['Normal']; e = np.zeros((H, W))
    for ax in (0, 1):
        for c in range(3): e = np.maximum(e, np.abs(nd.sobel(n[..., c], ax)) / 4)
    e = np.clip(e * 1.6 - .3, 0, 1) * (1 - lamps); lit = np.clip(total * 1.1 + .2, 0, 1)
    color = screen(color, (e * lit * .5)[..., None] * (.6 * color / (color.max(-1, keepdims=True) + .04) + .4))
    g = np.hypot(nd.sobel(depth, 0), nd.sobel(depth, 1)); cut = np.clip(g / 7 - .3, 0, 1) * (1 - lamps)
    color *= (1 - .5 * cut * (1 - .6 * lit))[..., None]
    # air: the further, the more it takes the color of the sky behind
    yy = np.linspace(0, 1, H)[:, None] * np.ones((1, W)); haze = hexa('#3f2a96') * (1 - yy[..., None]) + hexa('#8a3fb4') * yy[..., None]
    color = color * (1 - veil) + haze * veil
    # the sky is the game's own
    sky = Image.open(sky_file).convert('RGB'); w, h = sky.size
    sky = sky.crop((int(w * .55), 0, int(w * .99), int(h * .34))); s = max(W / sky.width, H * .5 / sky.height)
    sky = np.asarray(sky.resize((round(sky.width * s), round(sky.height * s)), Image.LANCZOS)) / 255
    back = np.zeros((H, W, 3)); hh = min(H, sky.shape[0]); back[:hh] = sky[:hh, :W]; back[hh:] = sky[hh - 1:hh, :W]
    back = screen(back, (np.exp(-((yy - .3) / .13) ** 2) * .5)[..., None] * hexa('#e2559a'))
    flat = color * alpha[..., None] + back * (1 - alpha[..., None])
    # the lamps spill, without softening what they shine on
    halos = {}
    for name, mine in mines.items():
        shine = (np.clip(glow / 6, 0, 1) * mine)[..., None] * flat; halo = np.zeros_like(flat)
        if mine.max() > 0:
            for s, p in ((7, .22), (26, .3), (80, .42)): halo = screen(halo, blur(shine, s * S) * p)
        halos[name] = halo
    return {'flat': flat, 'walls': {k: v * (1 - veil) * alpha[..., None] for k, v in walls.items()}, 'halos': halos, 'moon': moon, 'depth': depth, 'index': np.round(d['Object_Index']).astype(int) * (alpha > .5)}

def brought_down(a, width):
    H, W = a.shape[:2]; size = (width, round(H * width / W))
    if a.ndim == 2: return np.asarray(Image.fromarray(a.astype(np.float32)).resize(size, Image.LANCZOS))
    return np.stack([np.asarray(Image.fromarray(a[..., c].astype(np.float32)).resize(size, Image.LANCZOS)) for c in range(a.shape[-1])], -1)

if __name__ == '__main__':
    src, out, sky_file = sys.argv[1:4]
    p = paint(src, sky_file); color = p['flat']
    for halo in p['halos'].values(): color = screen(color, halo)
    Image.fromarray((np.clip(brought_down(vivid(color), int(sys.argv[5]) if len(sys.argv) > 5 else 880), 0, 1) * 255).round().astype('uint8')).save(out)
