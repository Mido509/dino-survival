#!/usr/bin/env python3
"""Draws the pixel-art pieces of the interface theme (#209) into assets/ui/.

Each piece is a small 9-slice image: the outline, the bevel and the corners stay sharp, the
middle stretches. scripts/ui/ui_theme.gd turns them into the game's Theme.
Usage: python3 tools/build_ui_theme.py [output folder, default assets/ui]
"""
import os
import sys
from PIL import Image

OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(__file__), "..", "assets", "ui")

# Trias palette: dark wood and bronze, amber accent (the titles' colour).
INK = (22, 15, 10, 255)
BG = (38, 29, 21, 250)
BG_DEEP = (26, 19, 13, 245)
BRONZE = (176, 138, 82, 255)
BRONZE_DARK = (98, 72, 42, 255)
BRONZE_LIGHT = (222, 186, 120, 255)
AMBER = (255, 210, 100, 255)
BTN = (64, 48, 34, 255)
BTN_HI = (92, 70, 48, 255)
BTN_HOVER = (84, 64, 44, 255)
BTN_HOVER_HI = (120, 92, 60, 255)
BTN_PRESS = (40, 30, 21, 255)
GREY = (70, 66, 60, 200)
GREY_HI = (90, 86, 80, 200)
CLEAR = (0, 0, 0, 0)


def img(w, h, fill=CLEAR):
    return Image.new("RGBA", (w, h), fill)


def rect(im, x0, y0, x1, y1, c):
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            im.putpixel((x, y), c)


def frame(im, inset, c):
    w, h = im.size
    for x in range(inset, w - inset):
        im.putpixel((x, inset), c)
        im.putpixel((x, h - 1 - inset), c)
    for y in range(inset, h - inset):
        im.putpixel((inset, y), c)
        im.putpixel((w - 1 - inset, y), c)


def cut_corners(im, n=1):
    w, h = im.size
    for (x, y) in [(0, 0), (w - 1, 0), (0, h - 1), (w - 1, h - 1)]:
        im.putpixel((x, y), CLEAR)
    if n > 1:
        for (x, y) in [(1, 0), (0, 1), (w - 2, 0), (w - 1, 1), (0, h - 2), (1, h - 1), (w - 1, h - 2), (w - 2, h - 1)]:
            im.putpixel((x, y), CLEAR)


def panel():
    """Window: ink outline, bronze frame with light top-left and dark bottom-right, dark wood inside."""
    im = img(16, 16, BG)
    frame(im, 0, INK)
    frame(im, 1, BRONZE)
    for x in range(2, 14):
        im.putpixel((x, 1), BRONZE_LIGHT)
        im.putpixel((x, 14), BRONZE_DARK)
    for y in range(2, 14):
        im.putpixel((1, y), BRONZE_LIGHT)
        im.putpixel((14, y), BRONZE_DARK)
    frame(im, 2, INK)
    # bronze rivets in the corners
    for (x, y) in [(1, 1), (14, 1), (1, 14), (14, 14)]:
        im.putpixel((x, y), AMBER)
    cut_corners(im)
    return im


def small_panel():
    """Tooltip, hotbar slot: ink outline and one bronze line."""
    im = img(8, 8, BG_DEEP)
    frame(im, 0, INK)
    frame(im, 1, BRONZE_DARK)
    cut_corners(im)
    return im


def button(fill, hi, border, shade=None, pressed=False):
    im = img(10, 10, fill)
    frame(im, 0, INK)
    if pressed:
        rect(im, 1, 1, 8, 1, INK)   # sunk: shadow on top
    else:
        rect(im, 1, 1, 8, 1, hi)   # raised: light on top, shade at the bottom
        rect(im, 1, 8, 8, 8, shade or BTN_PRESS)
    frame(im, 0, border) if border != INK else None
    cut_corners(im)
    return im


def focus():
    """Keyboard / gamepad focus: amber ring, transparent inside."""
    im = img(10, 10)
    frame(im, 0, AMBER)
    cut_corners(im)
    return im


def field():
    """Text field and slider track: sunk dark box."""
    im = img(8, 8, BG_DEEP)
    frame(im, 0, INK)
    rect(im, 1, 1, 6, 1, (14, 10, 7, 255))
    rect(im, 1, 6, 6, 6, BRONZE_DARK)
    cut_corners(im)
    return im


def check(on):
    im = img(9, 9, CLEAR)
    rect(im, 0, 0, 8, 8, INK)
    rect(im, 1, 1, 7, 7, BG_DEEP)
    rect(im, 1, 7, 7, 7, BRONZE_DARK)
    if on:
        for (x, y) in [(2, 4), (3, 5), (4, 6), (5, 5), (5, 4), (6, 3), (6, 2), (3, 4), (4, 5)]:
            im.putpixel((x, y), AMBER)
    return im


def grabber(c, hi):
    im = img(6, 10, CLEAR)
    rect(im, 0, 0, 5, 9, INK)
    rect(im, 1, 1, 4, 8, c)
    rect(im, 1, 1, 4, 1, hi)
    im.putpixel((0, 0), CLEAR)
    im.putpixel((5, 0), CLEAR)
    im.putpixel((0, 9), CLEAR)
    im.putpixel((5, 9), CLEAR)
    return im


def scroll_grabber(c):
    im = img(4, 6, c)
    frame(im, 0, INK)
    return im


def main():
    os.makedirs(OUT, exist_ok=True)
    pieces = {
        "panel.png": panel(),
        "panel_small.png": small_panel(),
        "button.png": button(BTN, BTN_HI, INK),
        "button_hover.png": button(BTN_HOVER, BTN_HOVER_HI, BRONZE),
        "button_pressed.png": button(BTN_PRESS, BTN_PRESS, BRONZE, pressed=True),
        "button_disabled.png": button(GREY, GREY_HI, INK, shade=GREY),
        "focus.png": focus(),
        "field.png": field(),
        "check_off.png": check(False),
        "check_on.png": check(True),
        "grabber.png": grabber(BRONZE, BRONZE_LIGHT),
        "grabber_hover.png": grabber(AMBER, (255, 236, 170, 255)),
        "scroll_grabber.png": scroll_grabber(BRONZE_DARK),
        "scroll_grabber_hover.png": scroll_grabber(BRONZE),
    }
    for name, im in pieces.items():
        im.save(os.path.join(OUT, name))
    print("%d images in %s" % (len(pieces), OUT))


if __name__ == "__main__":
    main()
