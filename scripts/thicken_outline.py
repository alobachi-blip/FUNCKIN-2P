#!/usr/bin/env python3
"""
加粗 PNG 中的黑色描邊，讓黑底線更明顯。
將接近黑色的像素向外擴張 1～2 像素。
"""
from PIL import Image
import sys
import os

BLACK_THRESHOLD = 80
DILATE_ITERATIONS = 2

def main():
    path = sys.argv[1] if len(sys.argv) > 1 else os.path.join(
        os.path.dirname(__file__), "..", "assets", "preload", "images", "mainmenu", "versus.png"
    )
    out = sys.argv[2] if len(sys.argv) > 2 else path

    img = Image.open(path).convert("RGBA")
    w, h = img.size
    data = img.load()

    def is_black(p):
        r, g, b, a = p
        return a > 0 and r <= BLACK_THRESHOLD and g <= BLACK_THRESHOLD and b <= BLACK_THRESHOLD

    for _ in range(DILATE_ITERATIONS):
        to_black = []
        for y in range(h):
            for x in range(w):
                if is_black(data[x, y]):
                    continue
                r, g, b, a = data[x, y]
                if a == 0:
                    continue
                for dx in (-1, 0, 1):
                    for dy in (-1, 0, 1):
                        if dx == 0 and dy == 0:
                            continue
                        nx, ny = x + dx, y + dy
                        if 0 <= nx < w and 0 <= ny < h and is_black(data[nx, ny]):
                            to_black.append((x, y))
                            break
                    else:
                        continue
                    break
        for (x, y) in to_black:
            data[x, y] = (0, 0, 0, 255)

    img.save(out)
    print("Saved:", os.path.abspath(out))

if __name__ == "__main__":
    main()
