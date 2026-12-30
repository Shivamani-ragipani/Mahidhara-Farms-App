#!/usr/bin/env python3
"""Builds Android launcher/splash raster layers from assets/branding.

Run from the app folder after tools/generate_brand.py:
    python3 tools/generate_android_res.py

Outputs (all densities):
  mipmap-*/ic_launcher_foreground.png   white M + sky sprout, transparent, adaptive layer
  mipmap-*/ic_launcher_monochrome.png   single-colour adaptive layer
  drawable-*/splash_icon.png            white M + sky sprout on transparent (288dp canvas)
"""
import os
from PIL import Image

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
BRAND = os.path.join(ROOT, "assets", "branding")
RES = os.path.join(ROOT, "android", "app", "src", "main", "res")

DENSITIES = {"mdpi": 1, "hdpi": 1.5, "xhdpi": 2, "xxhdpi": 3, "xxxhdpi": 4}


def glyph(source):
    img = Image.open(source).convert("RGBA")
    bbox = img.getchannel("A").getbbox()
    return img.crop(bbox)


def layer(src, canvas_px, content_fraction, tint=None):
    art = glyph(src)
    target_h = round(canvas_px * content_fraction)
    scale = target_h / art.height
    art = art.resize((max(1, round(art.width * scale)), target_h), Image.LANCZOS)
    if tint is not None:
        tinted = Image.new("RGBA", art.size, tint + (0,))
        tinted.putalpha(art.getchannel("A"))
        art = tinted
    out = Image.new("RGBA", (canvas_px, canvas_px), (0, 0, 0, 0))
    out.alpha_composite(art, ((canvas_px - art.width) // 2, (canvas_px - art.height) // 2))
    return out


def main():
    light = os.path.join(BRAND, "logo_mark_light.png")
    for name, factor in DENSITIES.items():
        # Adaptive icon layer is 108dp. Keep the mark inside the 66dp safe circle.
        fg_px = round(108 * factor)
        folder = os.path.join(RES, f"mipmap-{name}")
        os.makedirs(folder, exist_ok=True)
        layer(light, fg_px, 0.54).save(
            os.path.join(folder, "ic_launcher_foreground.png"), optimize=True)
        layer(light, fg_px, 0.54, tint=(255, 255, 255)).save(
            os.path.join(folder, "ic_launcher_monochrome.png"), optimize=True)

        # Android 12 splash icon canvas is 288dp; the visible circle is 192dp.
        splash_px = round(288 * factor)
        drawable = os.path.join(RES, f"drawable-{name}")
        os.makedirs(drawable, exist_ok=True)
        layer(light, splash_px, 0.5).save(
            os.path.join(drawable, "splash_icon.png"), optimize=True)


if __name__ == "__main__":
    main()
