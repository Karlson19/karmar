"""Generates the KARMAR launcher icon.

The mark: a warm amber sun glowing behind a curtain of soft vertical slats that
part in the centre to let the daylight through — the same idea as the app's
"light curtain" hero, on the deep-dusk background. Run:

    python assets/icon/generate_icon.py

Outputs (consumed by flutter_launcher_icons):
    assets/icon/icon.png            1024x1024 full-bleed (legacy + iOS)
    assets/icon/icon_foreground.png 1024x1024 transparent, safe-zone padded
"""

from PIL import Image, ImageDraw, ImageFilter

S = 1024

# Daylight palette (Section 6).
DUSK = (27, 34, 48)
DUSK_TOP = (35, 43, 59)
SUN = (242, 166, 90)
WARM = (255, 225, 176)
LINEN = (246, 241, 231)
LINEN_SHADE = (214, 205, 188)


def lerp(a, b, t):
    return tuple(round(a[i] + (b[i] - a[i]) * t) for i in range(3))


def vertical_gradient(size, top, bottom):
    img = Image.new("RGB", (size, size))
    px = img.load()
    for y in range(size):
        row = lerp(top, bottom, y / (size - 1))
        for x in range(size):
            px[x, y] = row
    return img


def daylight_band(size, cx, top, bottom, w, radius):
    """The bright, opaque strip of daylight showing through the parted curtains:
    warm at the top, deepening to amber at the bottom."""
    layer = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    px = layer.load()
    x0, x1 = int(cx - w / 2), int(cx + w / 2)
    for y in range(int(top), int(bottom)):
        t = (y - top) / (bottom - top)
        col = lerp(WARM, SUN, t) + (255,)
        for x in range(x0, x1):
            px[x, y] = col
    # round the ends by masking with a rounded rectangle
    mask = Image.new("L", (size, size), 0)
    safe_r = min(radius, (x1 - x0) / 2 - 1)
    ImageDraw.Draw(mask).rounded_rectangle(
        [x0, int(top), x1, int(bottom)], radius=safe_r, fill=255)
    layer.putalpha(mask)
    return layer


def soft_halo(size, cx, cy, radius, color, strength=140):
    """A tight warm halo so the daylight bleeds gently onto the dusk."""
    layer = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    steps = 40
    for i in range(steps, 0, -1):
        t = i / steps
        r = radius * t
        alpha = int(strength * (1 - t) ** 2.0)
        d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=color + (alpha,))
    return layer.filter(ImageFilter.GaussianBlur(size * 0.015))


def rounded_slat(draw, x, w, top, bottom, color, seam):
    r = w * 0.32
    draw.rounded_rectangle([x, top, x + w, bottom], radius=r, fill=color)
    # subtle vertical seam highlight/shadow so it reads as fabric
    draw.line([x + w * 0.5, top + r, x + w * 0.5, bottom - r],
              fill=seam, width=max(1, int(w * 0.03)))


def build(foreground_only):
    if foreground_only:
        img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
        # Near full-bleed: flutter_launcher_icons adds its own 16% inset, which
        # places the art in the adaptive safe zone. Extra padding here would make
        # it render too small.
        margin = S * 0.05
    else:
        img = vertical_gradient(S, DUSK_TOP, DUSK).convert("RGBA")
        margin = S * 0.14

    inner = S - 2 * margin
    cx = S / 2

    top = margin
    bottom = margin + inner
    gap = inner * 0.20              # parted opening in the middle
    n_side = 3                     # slats per side

    # --- Daylight showing through the parted centre ---
    band_w = gap * 1.15
    img.alpha_composite(
        soft_halo(S, cx, margin + inner * 0.5, gap * 1.6, WARM))
    img.alpha_composite(
        daylight_band(S, cx, top, bottom, band_w, band_w * 0.5))
    d = ImageDraw.Draw(img)

    # --- Curtain slats: two groups flanking the central gap ---
    slat_w = inner * 0.11
    slat_gap = inner * 0.035
    seam = LINEN_SHADE + (150,)

    # right group, growing outward from the gap
    x = cx + gap / 2
    for _ in range(n_side):
        shade = lerp(LINEN, LINEN_SHADE, 0.0)
        rounded_slat(d, x, slat_w, top, bottom, shade + (255,), seam)
        x += slat_w + slat_gap

    # left group, mirrored
    x = cx - gap / 2 - slat_w
    for _ in range(n_side):
        rounded_slat(d, x, slat_w, top, bottom, LINEN + (255,), seam)
        x -= slat_w + slat_gap

    return img


def main():
    build(False).save("assets/icon/icon.png")
    build(True).save("assets/icon/icon_foreground.png")
    print("wrote assets/icon/icon.png and assets/icon/icon_foreground.png")


if __name__ == "__main__":
    main()
