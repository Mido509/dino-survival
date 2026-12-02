#!/usr/bin/env python3
"""Turns ComfyUI images into game pixel art.

Usage:
  tools/pixelize.py sprite SRC OUT --height 40 [--colors 12] [--bg 235] [--alpha 0.5] [--no-outline] [--light 1.0]
  tools/pixelize.py ground SRC OUT [--size 96] [--crop 512] [--colors 8] [--contrast 0.7] [--sat 0.7] [--light 1.0] [--tint R,G,B,amount]

sprite: white background removed (flood fill from the edges), cropped, area-downscaled,
        k-means palette, isolated pixels removed, 1 px dark outline.
ground: top-left crop, made tileable (blend with a half-offset copy), downscaled,
        contrast/saturation lowered, k-means palette.
Same recipe as tools/comfy_decor.md. Needs Pillow and numpy.
"""
import argparse
import numpy as np
from PIL import Image


def cutout(a, thr):
    h, w = a.shape[:2]
    white = (a[:, :, 0] > thr) & (a[:, :, 1] > thr) & (a[:, :, 2] > thr)
    seen = np.zeros((h, w), bool)
    stack = [(0, x) for x in range(w)] + [(h - 1, x) for x in range(w)] + [(y, 0) for y in range(h)] + [(y, w - 1) for y in range(h)]
    while stack:
        y, x = stack.pop()
        if seen[y, x] or not white[y, x]:
            continue
        seen[y, x] = True
        if x > 0: stack.append((y, x - 1))
        if x < w - 1: stack.append((y, x + 1))
        if y > 0: stack.append((y - 1, x))
        if y < h - 1: stack.append((y + 1, x))
    a[seen, 3] = 0
    return a


def shrink(a, tw, th, alpha_thr=0.5):
    h, w = a.shape[:2]
    out = np.zeros((th, tw, 4), np.float64)
    for y in range(th):
        y0, y1 = y * h // th, max((y + 1) * h // th, y * h // th + 1)
        for x in range(tw):
            x0, x1 = x * w // tw, max((x + 1) * w // tw, x * w // tw + 1)
            blk = a[y0:y1, x0:x1].reshape(-1, 4).astype(np.float64)
            al = blk[:, 3] / 255.0
            s = al.sum()
            if s > 0:
                out[y, x, :3] = (blk[:, :3] * al[:, None]).sum(0) / s
            out[y, x, 3] = 255 if al.mean() > alpha_thr else 0
    return out


def quantize(a, k, iters=12):
    mask = a[:, :, 3] > 0
    px = a[mask][:, :3]
    if len(px) == 0:
        return a
    k = min(k, len(px))
    cen = px[np.linspace(0, len(px) - 1, k).astype(int)].copy()
    for _ in range(iters):
        lab = ((px[:, None, :] - cen[None]) ** 2).sum(2).argmin(1)
        for j in range(k):
            if (lab == j).any():
                cen[j] = px[lab == j].mean(0)
    lab = ((px[:, None, :] - cen[None]) ** 2).sum(2).argmin(1)
    a = a.copy()
    a[mask, :3] = cen[lab]
    return a


def despeckle(a, min_n=2):
    for _ in range(2):
        op = a[:, :, 3] > 0
        n = np.zeros(op.shape, int)
        n[1:] += op[:-1]; n[:-1] += op[1:]; n[:, 1:] += op[:, :-1]; n[:, :-1] += op[:, 1:]
        a[op & (n < min_n), 3] = 0
    return a


def outline(a):
    h, w = a.shape[:2]
    o = np.zeros((h + 2, w + 2, 4))
    o[1:-1, 1:-1] = a
    op = o[:, :, 3] > 0
    near = np.zeros(op.shape, bool)
    near[1:] |= op[:-1]; near[:-1] |= op[1:]; near[:, 1:] |= op[:, :-1]; near[:, :-1] |= op[:, 1:]
    edge = near & ~op
    o[edge] = (24, 20, 16, 255)
    return o


def adjust(a, contrast=1.0, sat=1.0, light=1.0):
    rgb = a[:, :, :3]
    m = rgb.reshape(-1, 3).mean(0)
    rgb = m + (rgb - m) * contrast
    g = rgb.mean(2, keepdims=True)
    rgb = (g + (rgb - g) * sat) * light
    a[:, :, :3] = np.clip(rgb, 0, 255)
    return a


def tileable(a):
    h, w = a.shape[:2]
    shifted = np.roll(np.roll(a, h // 2, 0), w // 2, 1)
    ys = np.minimum(np.arange(h), h - 1 - np.arange(h)) / (h / 2)
    xs = np.minimum(np.arange(w), w - 1 - np.arange(w)) / (w / 2)
    t = np.clip(np.minimum(ys[:, None], xs[None, :]) * 2.2, 0, 1)[:, :, None]
    return a * t + shifted * (1 - t)


def sprite(args):
    a = np.array(Image.open(args.src).convert('RGBA')).astype(np.float64)
    a = cutout(a, args.bg)
    ys, xs = np.where(a[:, :, 3] > 128)
    a = a[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
    th = args.height
    tw = max(1, round(a.shape[1] * th / a.shape[0]))
    s = despeckle(quantize(shrink(a, tw, th, args.alpha), args.colors))
    if args.light != 1.0:
        s = adjust(s, light=args.light)
    if not args.no_outline:
        s = outline(s)
    Image.fromarray(s.astype(np.uint8), 'RGBA').save(args.out)


def ground(args):
    a = np.array(Image.open(args.src).convert('RGBA')).astype(np.float64)[:args.crop, :args.crop]
    a[:, :, :3] = tileable(a[:, :, :3])
    a[:, :, 3] = 255
    s = shrink(a, args.size, args.size)
    s = adjust(s, args.contrast, args.sat, args.light)
    if args.tint:
        r, g, b, amt = [float(v) for v in args.tint.split(',')]
        s[:, :, :3] = s[:, :, :3] * (1 - amt) + np.array([r, g, b]) * amt
    s = quantize(s, args.colors)
    Image.fromarray(s[:, :, :3].astype(np.uint8), 'RGB').save(args.out)


if __name__ == '__main__':
    p = argparse.ArgumentParser()
    p.add_argument('mode', choices=['sprite', 'ground'])
    p.add_argument('src')
    p.add_argument('out')
    p.add_argument('--height', type=int, default=32)
    p.add_argument('--colors', type=int, default=None)
    p.add_argument('--bg', type=int, default=235)
    p.add_argument('--alpha', type=float, default=0.5)
    p.add_argument('--no-outline', action='store_true')
    p.add_argument('--size', type=int, default=96)
    p.add_argument('--crop', type=int, default=512)
    p.add_argument('--contrast', type=float, default=0.7)
    p.add_argument('--sat', type=float, default=0.7)
    p.add_argument('--light', type=float, default=1.0)
    p.add_argument('--tint', default='')
    a = p.parse_args()
    if a.colors is None:
        a.colors = 12 if a.mode == 'sprite' else 8
    sprite(a) if a.mode == 'sprite' else ground(a)
