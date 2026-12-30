#!/usr/bin/env python3
"""Mahidhara Farms v2.0 — brand asset generator (logo, icon, splash, wordmark).

Draws the leaf-M monogram and the horizontal wordmark from bundled fonts.
Run from the app folder:  python3 tools/generate_brand.py
Supersampled 4x for crisp edges; outputs PNGs into assets/branding,
assets/images and the Android resource folders.
"""
import math
import os
from PIL import Image, ImageDraw, ImageFont, ImageFilter

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
BRAND = os.path.join(ROOT, "assets", "branding")
IMAGES = os.path.join(ROOT, "assets", "images")
RES = os.path.join(ROOT, "android", "app", "src", "main", "res")
FONTS = os.path.join(ROOT, "assets", "fonts")

INK = (7, 17, 31, 255)         # #07111F
DEEP = (3, 105, 161, 255)      # #0369A1
BLUE = (7, 89, 133, 255)       # #075985
SKY = (56, 189, 248, 255)      # #38BDF8
SKY_SOFT = (186, 230, 253, 255)
WHITE = (255, 255, 255, 255)
ICE = (240, 249, 255, 255)     # #F0F9FF

DISPLAY_800 = os.path.join(FONTS, "BricolageGrotesque-800.ttf")
DISPLAY_700 = os.path.join(FONTS, "BricolageGrotesque-700.ttf")
UI_600 = os.path.join(FONTS, "Manrope-600.ttf")


def leaf_path(base, tip, width, bend=0.0, steps=40):
    """Closed leaf outline: two quadratic curves from base to tip."""
    bx, by = base
    tx, ty = tip
    mx, my = (bx + tx) / 2, (by + ty) / 2
    dx, dy = tx - bx, ty - by
    length = math.hypot(dx, dy)
    nx, ny = -dy / length, dx / length
    c1 = (mx + nx * (width + bend), my + ny * (width + bend))
    c2 = (mx + nx * (-width + bend), my + ny * (-width + bend))
    pts = []
    for i in range(steps + 1):
        t = i / steps
        x = (1 - t) ** 2 * bx + 2 * (1 - t) * t * c1[0] + t * t * tx
        y = (1 - t) ** 2 * by + 2 * (1 - t) * t * c1[1] + t * t * ty
        pts.append((x, y))
    for i in range(steps + 1):
        t = i / steps
        x = (1 - t) ** 2 * tx + 2 * (1 - t) * t * c2[0] + t * t * bx
        y = (1 - t) ** 2 * ty + 2 * (1 - t) * t * c2[1] + t * t * by
        pts.append((x, y))
    return pts


def draw_leaf(draw, base, tip, width, fill, vein=None, vein_w=None):
    pts = leaf_path(base, tip, width)
    draw.polygon(pts, fill=fill)
    if vein is not None:
        bx, by = base
        tx, ty = tip
        vw = vein_w or max(2, int(width * 0.12))
        # vein from 12% to 82% of the leaf axis
        draw.line([(bx + (tx - bx) * 0.12, by + (ty - by) * 0.12),
                   (bx + (tx - bx) * 0.80, by + (ty - by) * 0.80)], fill=vein, width=vw)


def monogram(size, ink=INK, letter=WHITE, accent=SKY, circle=True, scale=1.0, transparent=False, vein=None):
    """Leaf-M monogram: a display M with a two-leaf sprout rising from its valley."""
    S = size * 3
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0) if transparent else ink)
    d = ImageDraw.Draw(img)
    c = S / 2
    k = S * scale
    f = ImageFont.truetype(DISPLAY_800, int(k * 0.56))
    box = d.textbbox((0, 0), "M", font=f)
    tw, th = box[2] - box[0], box[3] - box[1]
    tx = c - tw / 2 - box[0]
    ty = (c + k * 0.285) - box[3]
    d.text((tx, ty), "M", font=f, fill=letter)
    vx = c
    vy = ty + box[1] + th * 0.60
    vein_col = vein or ink
    # stem rising from the M valley
    sprout_y = c - k * 0.165
    d.line([(vx, vy + k * 0.02), (vx, sprout_y)], fill=accent, width=int(k * 0.022))
    # two young leaves
    draw_leaf(d, (vx + k * 0.004, sprout_y + k * 0.015), (vx + k * 0.215, c - k * 0.335),
              width=k * 0.052, fill=accent, vein=vein_col, vein_w=int(k * 0.009))
    draw_leaf(d, (vx - k * 0.004, sprout_y + k * 0.020), (vx - k * 0.195, c - k * 0.315),
              width=k * 0.046, fill=accent, vein=vein_col, vein_w=int(k * 0.008))
    if circle and not transparent:
        r = int(S * 0.225)
        mask = Image.new("L", (S, S), 0)
        ImageDraw.Draw(mask).rounded_rectangle([0, 0, S - 1, S - 1], radius=r, fill=255)
        out = Image.new("RGBA", (S, S), (0, 0, 0, 0))
        out.paste(img, (0, 0), mask)
    else:
        out = img
    return out.resize((size, size), Image.LANCZOS)


def round_icon(mark, save, size):
    mark.resize((size, size), Image.LANCZOS).save(save, optimize=True)


def wordmark(dark=True, width=1400, height=360):
    """Horizontal lockup: round leaf-M badge + Mahidhara / FARMS."""
    S = 3
    W, H = width * S, height * S
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    text_col = INK if dark else WHITE
    accent = DEEP if dark else SKY
    sub_col = BLUE if dark else SKY_SOFT
    mark_size = int(H * 0.86)
    # badge: ink disc + translucent inner ring + sprout monogram
    badge = Image.new("RGBA", (mark_size, mark_size), (0, 0, 0, 0))
    bd = ImageDraw.Draw(badge)
    bd.ellipse([0, 0, mark_size - 1, mark_size - 1], fill=INK)
    mark = monogram(int(mark_size * 0.82), letter=WHITE, accent=SKY, circle=False, transparent=True)
    o = (mark_size - mark.width) // 2
    badge.alpha_composite(mark, (o, o))
    img.alpha_composite(badge, (0, int(H * 0.07)))
    x = mark_size + int(H * 0.24)
    avail = W - x - int(H * 0.10)
    fs = int(H * 0.47)
    f = None
    while fs > 20:
        f = ImageFont.truetype(DISPLAY_800, fs)
        b = d.textbbox((0, 0), "Mahidhara", font=f)
        if b[2] - b[0] <= avail:
            break
        fs -= 6
    b = d.textbbox((0, 0), "Mahidhara", font=f)
    ty = int(H * 0.10) - b[1]
    d.text((x - b[0], ty), "Mahidhara", font=f, fill=text_col)
    f2 = ImageFont.truetype(UI_600, int(H * 0.105))
    t2 = "F A R M S"
    b2 = d.textbbox((0, 0), t2, font=f2)
    d.text((x + int(H * 0.012) - b2[0], int(H * 0.655) - b2[1]), t2, font=f2, fill=sub_col)
    d.rounded_rectangle([x + int(H * 0.015), int(H * 0.855), x + int(H * 0.42), int(H * 0.888)],
                        radius=int(H * 0.016), fill=accent)
    return img.resize((width, height), Image.LANCZOS)


def main():
    os.makedirs(BRAND, exist_ok=True)
    os.makedirs(os.path.join(BRAND, "original"), exist_ok=True)
    os.makedirs(IMAGES, exist_ok=True)

    # ---- in-app mark + wordmarks ----
    mark = monogram(1024, letter=INK, accent=DEEP, vein=ICE, circle=False, transparent=True)
    mark.save(os.path.join(BRAND, "logo_mark.png"), optimize=True)
    monogram(1024, ink=INK, letter=WHITE, accent=SKY, circle=True).save(
        os.path.join(BRAND, "app_icon.png"), optimize=True)

    light_mark = monogram(1024, letter=WHITE, accent=SKY, vein=INK, circle=False, transparent=True)
    light_mark.save(os.path.join(BRAND, "logo_mark_light.png"), optimize=True)

    # monochrome (single-colour white, for themed icons / dark surfaces)
    mono = monogram(512, letter=WHITE, accent=WHITE, vein=INK, circle=False, transparent=True)
    mono.save(os.path.join(BRAND, "logo_mono.png"), optimize=True)

    wm_dark = wordmark(dark=True)
    wm_light = wordmark(dark=False)
    wm_dark.save(os.path.join(BRAND, "logo_wordmark.png"), optimize=True)
    wm_light.save(os.path.join(BRAND, "logo_wordmark_light.png"), optimize=True)
    wm_dark.save(os.path.join(IMAGES, "logo_wordmark.png"), optimize=True)
    wm_light.save(os.path.join(IMAGES, "logo_wordmark_light.png"), optimize=True)
    mark.save(os.path.join(IMAGES, "logo_mark.png"), optimize=True)
    light_mark.save(os.path.join(IMAGES, "logo_mark_light.png"), optimize=True)

    # ---- splash mark: white M + sky sprout on transparent, generous padding ----
    splash = Image.new("RGBA", (1024, 1024), (0, 0, 0, 0))
    inner = monogram(720, letter=WHITE, accent=SKY, vein=INK, circle=False, transparent=True)
    splash.alpha_composite(inner, (152, 152))
    splash.save(os.path.join(BRAND, "splash_mark.png"), optimize=True)

    # ---- legacy launcher icons (mdpi..xxxhdpi, 48dp base) ----
    icon = monogram(1024, ink=INK, letter=WHITE, accent=SKY, circle=True)
    densities = {"mdpi": 48, "hdpi": 72, "xhdpi": 96, "xxhdpi": 144, "xxxhdpi": 192}
    for name, px in densities.items():
        folder = os.path.join(RES, f"mipmap-{name}")
        os.makedirs(folder, exist_ok=True)
        round_icon(icon, os.path.join(folder, "ic_launcher.png"), px)
        # round icon variant
        circle_icon = Image.new("RGBA", (1024, 1024), (0, 0, 0, 0))
        mask = Image.new("L", (1024, 1024), 0)
        ImageDraw.Draw(mask).ellipse([0, 0, 1023, 1023], fill=255)
        circle_icon.paste(icon, (0, 0), mask)
        circle_icon.resize((px, px), Image.LANCZOS).save(
            os.path.join(folder, "ic_launcher_round.png"), optimize=True)

    # ---- adaptive icon foreground (108dp canvas, 66dp safe circle) ----
    for name, px in {"mdpi": 108, "hdpi": 162, "xhdpi": 216, "xxhdpi": 324, "xxxhdpi": 432}.items():
        folder = os.path.join(RES, f"mipmap-{name}")
        fg = Image.new("RGBA", (px, px), (0, 0, 0, 0))
        inner = monogram(int(px * 0.60), letter=WHITE, accent=SKY, vein=INK, circle=False, transparent=True)
        off = (px - inner.width) // 2
        fg.alpha_composite(inner, (off, off))
        fg.save(os.path.join(folder, "ic_launcher_foreground.png"), optimize=True)

    # ---- native splash icons ----
    for name, px in {"mdpi": 160, "hdpi": 240, "xhdpi": 320, "xxhdpi": 480, "xxxhdpi": 640}.items():
        folder = os.path.join(RES, f"drawable-{name}")
        os.makedirs(folder, exist_ok=True)
        s = Image.new("RGBA", (px, px), (0, 0, 0, 0))
        inner = monogram(int(px * 0.80), letter=WHITE, accent=SKY, vein=INK, circle=False, transparent=True)
        o = (px - inner.width) // 2
        s.alpha_composite(inner, (o, o))
        s.save(os.path.join(folder, "splash_icon.png"), optimize=True)

    print("brand assets written")


if __name__ == "__main__":
    main()
