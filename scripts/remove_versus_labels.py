#!/usr/bin/env python3
"""
Remove coordinate labels (e.g. "398, 90") from a versus button PNG so it can
be used in-game. Blacks out the bottom portion of each of the 6 rows where
the numbers are drawn. Output: assets/preload/images/mainmenu/versus.png
"""
from PIL import Image
import sys
import os

BLACKOUT_HEIGHT = 50  # pixels from bottom of each row to cover the coordinate text

def main():
    if len(sys.argv) < 2:
        src = os.path.join(os.path.dirname(__file__), "..", "assets", "preload", "images", "mainmenu", "versus_raw.png")
        print("Usage: python remove_versus_labels.py <input.png> [output.png]")
        print("Trying default input:", os.path.abspath(src))
        if not os.path.isfile(src):
            print("Place your ChatGPT-generated image as versus_raw.png in assets/preload/images/mainmenu/")
            sys.exit(1)
        inp = src
    else:
        inp = sys.argv[1]

    out = sys.argv[2] if len(sys.argv) > 2 else os.path.join(
        os.path.dirname(__file__), "..", "assets", "preload", "images", "mainmenu", "versus.png"
    )

    img = Image.open(inp).convert("RGBA")
    w, h = img.size
    pix = img.load()

    # 6 equal rows (top to bottom: selected 1,2,3 then idle 1,2,3) — 塗黑座標數字區
    row_height = h / 6
    for i in range(6):
        y_start = int(i * row_height)
        y_end = int((i + 1) * row_height)
        strip_start = max(y_start, y_end - BLACKOUT_HEIGHT)
        for y in range(strip_start, y_end):
            if y < h:
                for x in range(w):
                    pix[x, y] = (0, 0, 0, 255)

    # 去背：純黑或接近黑的像素改為透明
    for y in range(h):
        for x in range(w):
            r, g, b, a = pix[x, y]
            if r <= 15 and g <= 15 and b <= 15:
                pix[x, y] = (0, 0, 0, 0)

    img.save(out)
    print("Saved:", os.path.abspath(out))
    print("Size:", w, "x", h)

if __name__ == "__main__":
    main()
