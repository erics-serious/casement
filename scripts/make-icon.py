"""Draws Resources/AppIcon.png (1024x1024), the source of the app icon.

Run with:  uv run --with pillow scripts/make-icon.py
"""
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

SIZE = 1024
SCALE = 4  # draw large, then downsample for smooth edges
S = SIZE * SCALE


def lerp(a, b, t):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(3))


def main() -> None:
    # Background: rounded square with a vertical gradient (macOS icon grid: 824px body).
    body = 824 * SCALE
    margin = (S - body) // 2
    radius = 185 * SCALE

    gradient = Image.new("RGB", (S, S))
    top, bottom = (64, 156, 255), (28, 72, 196)
    draw = ImageDraw.Draw(gradient)
    for y in range(S):
        draw.line([(0, y), (S, y)], fill=lerp(top, bottom, y / S))

    mask = Image.new("L", (S, S), 0)
    ImageDraw.Draw(mask).rounded_rectangle(
        [margin, margin, margin + body, margin + body], radius=radius, fill=255
    )

    icon = Image.new("RGBA", (S, S), (0, 0, 0, 0))

    # Soft drop shadow under the body.
    shadow = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    ImageDraw.Draw(shadow).rounded_rectangle(
        [margin, margin + 14 * SCALE, margin + body, margin + body + 14 * SCALE],
        radius=radius,
        fill=(0, 0, 0, 90),
    )
    shadow = shadow.filter(ImageFilter.GaussianBlur(18 * SCALE))
    icon.alpha_composite(shadow)
    icon.paste(gradient, (0, 0), mask)

    # Foreground: a screen split into one half and two quarters.
    d = ImageDraw.Draw(icon)
    pad = 150 * SCALE
    gap = 26 * SCALE
    r = 38 * SCALE
    x0, y0 = margin + pad, margin + pad
    x1, y1 = margin + body - pad, margin + body - pad
    mid_x = (x0 + x1) // 2
    mid_y = (y0 + y1) // 2

    white = (255, 255, 255, 255)
    soft = (255, 255, 255, 150)
    d.rounded_rectangle([x0, y0, mid_x - gap // 2, y1], radius=r, fill=white)
    d.rounded_rectangle([mid_x + gap // 2, y0, x1, mid_y - gap // 2], radius=r, fill=soft)
    d.rounded_rectangle([mid_x + gap // 2, mid_y + gap // 2, x1, y1], radius=r, fill=soft)

    out = Path(__file__).resolve().parent.parent / "Resources" / "AppIcon.png"
    icon.resize((SIZE, SIZE), Image.LANCZOS).save(out)
    print(f"Wrote {out}")


if __name__ == "__main__":
    main()
