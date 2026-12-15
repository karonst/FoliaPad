#!/usr/bin/env python3
"""Generate the FoliaPad 1024x1024 app icon (opaque RGB, no alpha channel)."""
from PIL import Image, ImageDraw, ImageFilter
import math
import os

SIZE = 1024
OUT = os.path.join(os.path.dirname(__file__), "..", "FoliaPad",
                   "Assets.xcassets", "AppIcon.appiconset", "AppIcon-1024.png")


def lerp(a, b, t):
    return tuple(int(round(a[i] + (b[i] - a[i]) * t)) for i in range(3))


def build():
    # Diagonal gradient: deep indigo -> violet -> warm coral.
    stops = [
        (0.00, (16, 12, 38)),
        (0.45, (58, 26, 105)),
        (0.78, (150, 54, 128)),
        (1.00, (255, 104, 92)),
    ]
    img = Image.new("RGB", (SIZE, SIZE))
    px = img.load()
    for y in range(SIZE):
        for x in range(SIZE):
            t = (x * 0.45 + y * 0.55) / SIZE
            t = max(0.0, min(1.0, t))
            for i in range(len(stops) - 1):
                t0, c0 = stops[i]
                t1, c1 = stops[i + 1]
                if t <= t1 or i == len(stops) - 2:
                    local = 0.0 if t1 == t0 else (t - t0) / (t1 - t0)
                    local = max(0.0, min(1.0, local))
                    px[x, y] = lerp(c0, c1, local)
                    break

    # Soft glow behind the "lyrics".
    glow = Image.new("RGB", (SIZE, SIZE), (0, 0, 0))
    gd = ImageDraw.Draw(glow)
    gd.ellipse((190, 250, 834, 894), fill=(255, 120, 110))
    glow = glow.filter(ImageFilter.GaussianBlur(170))

    # Blend glow additively (approx) using screen blend.
    base = img.convert("RGB")
    glow_img = glow.point(lambda v: int(v * 0.38))
    px_b = base.load()
    px_g = glow_img.load()
    for y in range(SIZE):
        for x in range(SIZE):
            r = 255 - (255 - px_b[x, y][0]) * (255 - px_g[x, y][0]) // 255
            g = 255 - (255 - px_b[x, y][1]) * (255 - px_g[x, y][1]) // 255
            b = 255 - (255 - px_b[x, y][2]) * (255 - px_g[x, y][2]) // 255
            px_b[x, y] = (r, g, b)

    # Lyric "bars": four rounded lines, the second one highlighted in white,
    # others semi-transparent white.
    overlay = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    d = ImageDraw.Draw(overlay)
    bars = [
        (250, 350, 660, 400, 90),
        (250, 452, 774, 502, 255),
        (250, 554, 590, 604, 150),
        (250, 656, 520, 706, 90),
    ]
    for x0, y0, x1, y1, alpha in bars:
        d.rounded_rectangle((x0, y0, x1, y1), radius=(y1 - y0) // 2,
                            fill=(255, 255, 255, alpha))
    # Small coral "play" marker at the right of the highlighted line.
    d.ellipse((806, 446, 862, 502), fill=(255, 196, 120, 255))
    img = Image.alpha_composite(img.convert("RGBA"), overlay).convert("RGB")

    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    img.save(OUT, "PNG", optimize=True)
    print("wrote", os.path.abspath(OUT), img.size, img.mode)


if __name__ == "__main__":
    build()
