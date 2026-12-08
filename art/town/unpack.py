"""EXR passes to one .npz: blender -b --factory-startup -P unpack.py -- in.exr out.npz"""
import sys
import numpy as np
import OpenImageIO as oiio
src, out = sys.argv[sys.argv.index('--') + 1:][:2]
keep, k = {}, 0
while True:
    i = oiio.ImageInput.open(src)
    if not i.seek_subimage(k, 0): break
    s = i.spec(); px = i.read_image(k, 0, 0, s.nchannels, 'float'); i.close()
    for c, n in enumerate(s.channelnames): keep[n.replace('ViewLayer.', '')] = px[:, :, c].astype(np.float32)
    k += 1
names = {}
for n, v in keep.items():
    base, ch = n.rsplit('.', 1); names.setdefault(base, {})[ch] = v
np.savez_compressed(out, **{b.replace(' ', '_'): np.stack([c[x] for x in sorted(c, key=lambda q: 'RGBAXYZVW'.find(q[0]))], -1) if len(c) > 1 else next(iter(c.values())) for b, c in names.items()})
print('PASSES', sorted(names))
