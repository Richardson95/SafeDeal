"""Renders SafeDeal's launcher icon from the same geometry as the in-app mark.

The shield path and checkmark below are copied verbatim from the normalised
coordinates in `lib/design_system/sd_logo.dart`. Keeping one source of truth
matters: an app icon that is a near-miss of the in-app logo reads as sloppy in
exactly the place a finance app cannot afford to.

Outputs (1024x1024):
  assets/icon/icon.png             full-bleed navy + white shield  (iOS, legacy)
  assets/icon/icon_foreground.png  white shield, transparent       (Android adaptive)
  assets/icon/icon_monochrome.png  silhouette, transparent         (Android 13 themed)

Run:  python tool/generate_icon.py
"""

from pathlib import Path
from PIL import Image, ImageDraw

# --- Brand ------------------------------------------------------------------
NAVY = (0x0F, 0x3D, 0x91, 255)  # Ramp.navy700 — the one hex duplicated outside Dart.

SIZE = 1024
SS = 4  # Supersample factor. The mask is drawn at 4096px and downscaled with
        # LANCZOS, which is what gives the curves their antialiased edge —
        # Pillow's polygon fill has no antialiasing of its own.

# Fraction of the canvas the shield occupies.
#
# `flutter_launcher_icons` wraps the foreground in `<inset android:inset="16%">`,
# so the drawable is already shrunk to 68% of the 108dp adaptive layer before
# the launcher's mask is applied. This scale is therefore relative to *that*,
# not to the layer.
#
# The shield's farthest point from centre sits at r = 0.542 of its box (the top
# corners, at 0.07/0.93 x 0.17). Android's safe zone is a 66dp circle, radius
# 33dp. So:  0.542 x (108 x 0.68 x s) <= 33  =>  s <= 0.83.
# 0.80 leaves a hair of margin and fills ~82% of the visible mask — the shield
# reads as a shield at 48dp, rather than as a dot.
FOREGROUND_SCALE = 0.80

# iOS applies its own squircle mask to a full-bleed square, so the shield can
# sit larger here without risk of clipping.
FULL_BLEED_SCALE = 0.62


def cubic(p0, p1, p2, p3, steps=240):
    """Sample a cubic bezier. Pillow cannot draw curves, so we flatten them."""
    pts = []
    for i in range(steps + 1):
        t = i / steps
        u = 1 - t
        x = u**3 * p0[0] + 3 * u**2 * t * p1[0] + 3 * u * t**2 * p2[0] + t**3 * p3[0]
        y = u**3 * p0[1] + 3 * u**2 * t * p1[1] + 3 * u * t**2 * p2[1] + t**3 * p3[1]
        pts.append((x, y))
    return pts


def shield_outline():
    """The heraldic shield from `_ShieldPainter.paint`, in unit coordinates."""
    pts = [(0.50, 0.00), (0.93, 0.17), (0.93, 0.49)]
    pts += cubic((0.93, 0.49), (0.93, 0.78), (0.75, 0.94), (0.50, 1.00))
    pts += cubic((0.50, 1.00), (0.25, 0.94), (0.07, 0.78), (0.07, 0.49))
    pts += [(0.07, 0.17)]
    return pts


# Checkmark polyline and stroke width, also from the painter.
CHECK = [(0.30, 0.49), (0.44, 0.63), (0.72, 0.35)]
CHECK_WIDTH = 0.11


def build_shield_alpha(px):
    """An 8-bit alpha mask: shield opaque, checkmark punched out.

    Punching the check through the shield (rather than stroking it in navy)
    means one mask serves all three outputs: over navy it yields a navy check,
    and as a themed icon the system tints only what remains.
    """
    hi = px * SS
    mask = Image.new("L", (hi, hi), 0)
    d = ImageDraw.Draw(mask)

    d.polygon([(x * hi, y * hi) for x, y in shield_outline()], fill=255)

    w = CHECK_WIDTH * hi
    r = w / 2
    scaled = [(x * hi, y * hi) for x, y in CHECK]

    # Round joins and caps: a wide line plus a disc at every vertex. Pillow's
    # `joint="curve"` only rounds interior joints, not the two end caps.
    d.line(scaled, fill=0, width=int(round(w)))
    for cx, cy in scaled:
        d.ellipse((cx - r, cy - r, cx + r, cy + r), fill=0)

    return mask.resize((px, px), Image.LANCZOS)


def centered(alpha, scale):
    """Scale the shield mask and centre it on a transparent SIZE canvas."""
    box = int(SIZE * scale)
    canvas = Image.new("L", (SIZE, SIZE), 0)
    offset = (SIZE - box) // 2
    canvas.paste(alpha.resize((box, box), Image.LANCZOS), (offset, offset))
    return canvas


def white_with_alpha(alpha):
    img = Image.new("RGBA", (SIZE, SIZE), (255, 255, 255, 0))
    img.putalpha(alpha)
    return img


def main():
    out = Path(__file__).resolve().parent.parent / "assets" / "icon"
    out.mkdir(parents=True, exist_ok=True)

    shield = build_shield_alpha(SIZE)

    # 1. Adaptive foreground + themed monochrome: white shield, transparent.
    fg = white_with_alpha(centered(shield, FOREGROUND_SCALE))
    fg.save(out / "icon_foreground.png")
    fg.save(out / "icon_monochrome.png")

    # 2. Full bleed: navy square, white shield, navy check showing through.
    #    Flattened onto an opaque background — iOS rejects icons with an alpha
    #    channel, and this is the file iOS consumes.
    full = Image.new("RGBA", (SIZE, SIZE), NAVY)
    full.paste(
        Image.new("RGBA", (SIZE, SIZE), (255, 255, 255, 255)),
        (0, 0),
        centered(shield, FULL_BLEED_SCALE),
    )
    full.convert("RGB").save(out / "icon.png")

    for f in ("icon.png", "icon_foreground.png", "icon_monochrome.png"):
        p = out / f
        print(f"  {f:24} {p.stat().st_size:>7,} bytes")


if __name__ == "__main__":
    main()
