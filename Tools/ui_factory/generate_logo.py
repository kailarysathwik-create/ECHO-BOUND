"""Deterministic ECHOBOUND logo generator (clean geometric type + Echo vortex rings)."""

from __future__ import annotations

import math
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

OUT_PATH = Path(r"S:\ECHO BOUND\EchoBoundGame\assets\ui\echobound_logo.png")
FONT_PATH = Path(r"S:\ECHO BOUND\EchoBoundGame\assets\fonts\Chillax-Bold.otf")


def _draw_arc_ring(
    draw: ImageDraw.ImageDraw,
    cx: float,
    cy: float,
    rx: float,
    ry: float,
    angle_deg: float,
    start_deg: float,
    end_deg: float,
    width: int,
    color: tuple[int, int, int, int],
) -> None:
    rad_rot = math.radians(angle_deg)
    cos_r, sin_r = math.cos(rad_rot), math.sin(rad_rot)
    pts: list[tuple[float, float]] = []
    steps = 80
    for idx in range(steps + 1):
        t = math.radians(start_deg + (end_deg - start_deg) * (idx / steps))
        lx, ly = rx * math.cos(t), ry * math.sin(t)
        pts.append((cx + lx * cos_r - ly * sin_r, cy + lx * sin_r + ly * cos_r))
    draw.line(pts, fill=color, width=width, joint="curve")


def generate_logo() -> None:
    """Render supersampled ECHOBOUND stylized transparent logo PNG."""
    OUT_PATH.parent.mkdir(parents=True, exist_ok=True)
    w, h = 2160, 640
    canvas = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    glow = Image.new("RGBA", (w, h), (0, 0, 0, 0))

    font = ImageFont.truetype(str(FONT_PATH), 215)
    try:
        font.set_variation_by_axes([700, 118])
    except Exception:
        pass

    letters = ["E", "C", "H", "O", "B", "O", "U", "N", "D"]
    advances = [174, 180, 188, 202, 180, 198, 184, 188, 176]

    text_layer = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    td = ImageDraw.Draw(text_layer)

    cur_x = 225
    base_y = 215
    raw_ox = 0.0
    for idx, ch in enumerate(letters):
        if idx == 3:
            raw_ox = cur_x + 96.0
        td.text(
            (cur_x, base_y),
            ch,
            font=font,
            fill=(248, 251, 255, 255),
            stroke_width=3,
            stroke_fill=(248, 251, 255, 255),
        )
        cur_x += advances[idx]

    shear = 0.24
    shift_x = -82.0
    sheared = text_layer.transform(
        (w, h),
        Image.Transform.AFFINE,
        (1.0, shear, -shift_x, 0.0, 1.0, 0.0),
        resample=Image.Resampling.BICUBIC,
    )

    # Compute exact sheared center of the first O (bbox y ~ base_y + 92)
    o_cy = base_y + 96.0
    o_cx = raw_ox - shear * o_cy + shift_x

    gd = ImageDraw.Draw(glow)
    rings = [
        (o_cx, o_cy, 154, 154, 24, -40, 295, 24, (228, 62, 238, 210)),
        (o_cx + 6, o_cy - 4, 132, 132, -26, 120, 445, 20, (44, 224, 255, 225)),
        (o_cx - 4, o_cy + 4, 174, 174, 18, 205, 360, 12, (255, 115, 230, 165)),
    ]
    for ring in rings:
        _draw_arc_ring(gd, *ring)

    glow_blur = glow.filter(ImageFilter.GaussianBlur(22))
    crisp = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    cd = ImageDraw.Draw(crisp)
    _draw_arc_ring(cd, o_cx, o_cy, 154, 154, 24, -30, 285, 11, (242, 102, 255, 240))
    _draw_arc_ring(cd, o_cx + 6, o_cy - 4, 132, 132, -26, 135, 430, 10, (92, 240, 255, 245))
    _draw_arc_ring(cd, o_cx - 2, o_cy + 2, 170, 170, 18, 215, 345, 5, (255, 255, 255, 220))

    canvas = Image.alpha_composite(canvas, glow_blur)
    canvas = Image.alpha_composite(canvas, crisp)
    canvas = Image.alpha_composite(canvas, sheared)

    cd2 = ImageDraw.Draw(canvas)
    for sx, sy, sr in [(o_cx + 128, o_cy - 102, 6), (o_cx - 118, o_cy + 108, 5)]:
        cd2.ellipse((sx - sr, sy - sr, sx + sr, sy + sr), fill=(220, 250, 255, 245))

    final_img = canvas.resize((760, 226), resample=Image.Resampling.LANCZOS)
    final_img.save(OUT_PATH, "PNG")
    print(f"LOGO_GENERATED={OUT_PATH}")


if __name__ == "__main__":
    generate_logo()
