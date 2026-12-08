"""Crops a simulator picture to a part of the screen and saves it small (tools\\sim.ps1 -Shot).

  sim_crop.py <src.png> <dst> <x0> <y0> <x1> <y1> <quality>
x0..y1 are parts of the screen (0..1, from the top left); all 0 0 1 1 keeps the whole picture.
The format follows the extension of <dst>: .png, .webp or .jpg (quality for the last two).
Prints "<width>x<height> <KB> KB".
"""
import os
import sys

from PIL import Image


def main():
    src, dst = sys.argv[1], sys.argv[2]
    x0, y0, x1, y1 = (float(v) for v in sys.argv[3:7])
    quality = int(sys.argv[7])
    img = Image.open(src)
    w, h = img.size
    box = (max(0, int(x0 * w)), max(0, int(y0 * h)), min(w, int(round(x1 * w))), min(h, int(round(y1 * h))))
    if box != (0, 0, w, h):
        img = img.crop(box)
    ext = os.path.splitext(dst)[1].lower()
    if ext == ".webp":
        img.save(dst, "WEBP", quality=quality, method=6)
    elif ext in (".jpg", ".jpeg"):
        img.convert("RGB").save(dst, "JPEG", quality=quality, optimize=True)
    else:
        img.save(dst, "PNG", optimize=True)
    print(f"{img.size[0]}x{img.size[1]} {os.path.getsize(dst) // 1024} KB")


if __name__ == "__main__":
    main()
