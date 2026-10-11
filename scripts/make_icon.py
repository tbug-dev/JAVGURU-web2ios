#!/usr/bin/env python3
"""生成 App 图标（需要 Pillow：pip install pillow）。

用法: python scripts/make_icon.py
输出: JavGuru/Assets.xcassets/AppIcon.appiconset/*.png
"""
import json
import os

from PIL import Image, ImageDraw, ImageFilter

SIZE = 1024
HERE = os.path.dirname(os.path.abspath(__file__))
APPICON_DIR = os.path.join(HERE, "..", "JavGuru", "Assets.xcassets", "AppIcon.appiconset")

BG_TOP = (28, 32, 46)
BG_BOTTOM = (8, 9, 14)
ACCENT = (255, 59, 92)


def lerp(a, b, t):
    return tuple(int(round(a[i] + (b[i] - a[i]) * t)) for i in range(3))


def build_master():
    img = Image.new("RGB", (SIZE, SIZE), BG_BOTTOM)
    draw = ImageDraw.Draw(img)
    for y in range(SIZE):
        draw.line([(0, y), (SIZE, y)], fill=lerp(BG_TOP, BG_BOTTOM, y / (SIZE - 1)))

    # 顶部红色光晕
    glow = Image.new("L", (SIZE, SIZE), 0)
    ImageDraw.Draw(glow).ellipse(
        [SIZE * 0.02, -SIZE * 0.38, SIZE * 0.98, SIZE * 0.52], fill=110
    )
    glow = glow.filter(ImageFilter.GaussianBlur(150))
    glow = glow.point(lambda v: int(v * 0.6))
    img = Image.composite(Image.new("RGB", (SIZE, SIZE), ACCENT), img, glow)

    draw = ImageDraw.Draw(img)
    cx = cy = SIZE / 2.0

    # 外圈
    outer = SIZE * 0.315
    draw.ellipse([cx - outer, cy - outer, cx + outer, cy + outer], fill=(255, 255, 255))
    inner = outer * 0.865
    draw.ellipse([cx - inner, cy - inner, cx + inner, cy + inner], fill=(19, 22, 31))

    # 播放三角
    t = inner * 0.62
    draw.polygon(
        [(cx - t * 0.52, cy - t), (cx - t * 0.52, cy + t), (cx + t * 0.88, cy)],
        fill=ACCENT,
    )
    return img


def main():
    master = build_master()
    os.makedirs(APPICON_DIR, exist_ok=True)
    master.save(os.path.join(APPICON_DIR, "icon-1024.png"), "PNG")

    with open(os.path.join(APPICON_DIR, "Contents.json"), "r", encoding="utf-8") as fh:
        contents = json.load(fh)

    for entry in contents.get("images", []):
        filename = entry.get("filename")
        size = entry.get("size", "1024x1024")
        scale = entry.get("scale", "1x")
        if not filename or filename == "icon-1024.png":
            continue
        points = float(size.split("x")[0])
        pixels = int(round(points * float(scale.rstrip("x"))))
        master.resize((pixels, pixels), Image.LANCZOS).save(
            os.path.join(APPICON_DIR, filename), "PNG"
        )
        print("生成 " + filename + " (" + str(pixels) + "px)")

    print("完成，输出目录: " + os.path.normpath(APPICON_DIR))


if __name__ == "__main__":
    main()
