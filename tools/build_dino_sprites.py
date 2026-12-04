#!/usr/bin/env python3
"""Final dino sprites from the raw Retro Diffusion outputs (rdwork/dinos/<id>.png).
Close to real scale: about 11 px per metre of body length (the player is ~1.8 m for 14-16 px),
with a minimum so small animals stay visible. Colour-vote downscale and a 1 px dark outline."""
import json, sys, os
import numpy as np
from PIL import Image
from scipy.ndimage import label
from collections import Counter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RAW = sys.argv[1] if len(sys.argv) > 1 else "/home/claude/rdwork/dinos"
PX_PER_M = 11.0
MIN = {"tiny": 9, "air": 14, "water": 14, "ocean": 14, "land": 14}

atlas = json.load(open(os.path.join(ROOT, "data/atlas/trias.json")))["species"]


def mode_down(a, tw, th):
    H, W = a.shape[:2]
    out = np.zeros((th, tw, 4), np.uint8)
    for y in range(th):
        for x in range(tw):
            y0, y1 = int(y * H / th), max(int((y + 1) * H / th), int(y * H / th) + 1)
            x0, x1 = int(x * W / tw), max(int((x + 1) * W / tw), int(x * W / tw) + 1)
            blk = a[y0:y1, x0:x1].reshape(-1, 4)
            op = blk[blk[:, 3] > 127]
            if len(op) * 2 < len(blk):
                continue
            c = Counter(map(tuple, op[:, :3])).most_common(1)[0][0]
            out[y, x] = (*c, 255)
    return out


sizes = {}
for s in atlas:
    a = np.array(Image.open(os.path.join(RAW, s["id"] + ".png")).convert("RGBA"))
    a[a[..., 3] < 128, 3] = 0
    # thin vertical lines left by the reference frames: pixels with no opaque horizontal neighbour
    for _ in range(3):
        op = a[..., 3] > 0
        left = np.pad(op, ((0, 0), (1, 0)))[:, :-1]
        right = np.pad(op, ((0, 0), (0, 1)))[:, 1:]
        lone = op & ~left & ~right
        a[lone, 3] = 0
        l2 = np.pad(op, ((0, 0), (2, 0)))[:, :-2]
        r2 = np.pad(op, ((0, 0), (0, 2)))[:, 2:]
        pair = op & ((left & ~l2 & ~right) | (right & ~r2 & ~left))
        a[pair, 3] = 0
    lab, n = label(a[..., 3] > 0)
    if n > 1:
        cnt = np.bincount(lab.ravel()); cnt[0] = 0; big = cnt.argmax()
        a[~np.isin(lab, [i for i in range(1, n + 1) if cnt[i] >= cnt[big] * 0.15]), 3] = 0
    ys, xs = np.where(a[..., 3] > 0)
    a = a[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
    kind = s.get("kind", "land")
    tw = int(round(max(MIN.get(kind, 14), s["m"] * PX_PER_M)))
    tw = min(tw, a.shape[1])   # never upscale
    th = max(5, round(a.shape[0] * tw / a.shape[1]))
    o = mode_down(a, tw, th)
    alpha = o[..., 3] > 0
    pad = np.pad(alpha, 1)
    edge = (~alpha) & (pad[:-2, 1:-1] | pad[2:, 1:-1] | pad[1:-1, :-2] | pad[1:-1, 2:])
    o[edge] = (28, 22, 18, 200)
    Image.fromarray(o).save(os.path.join(ROOT, "assets/dinos/%s.png" % s["id"]))
    sizes[s["id"]] = (int(o.shape[1]), int(o.shape[0]))
json.dump(sizes, open("/tmp/sizes.json", "w"))
print(sizes)
