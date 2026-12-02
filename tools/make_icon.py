"""Draws the game's icon (assets/icon.png, 512 px) and boot splash
(assets/splash.png): a stadium bowl from above with a striped pitch, a crowd
and floodlight pylons. Run: python3 tools/make_icon.py"""
from PIL import Image, ImageDraw, ImageFilter
import math, random

def icon(size=512):
    s = size * 4
    im = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    pad = s * 0.04
    # rounded tile in deep navy
    d.rounded_rectangle([pad, pad, s - pad, s - pad], radius=s * 0.2, fill=(18, 28, 44, 255))
    cx, cy = s / 2, s / 2
    # the bowl: concentric ovals of stands, light to dark outward
    for k, col in enumerate([(54, 70, 92), (196, 40, 52), (230, 64, 72), (240, 240, 236)]):
        rx = s * (0.40 - k * 0.055)
        ry = s * (0.33 - k * 0.05)
        d.ellipse([cx - rx, cy - ry, cx + rx, cy + ry], fill=col + (255,))
    # crowd speckle on the red tiers
    rnd = random.Random(3)
    for i in range(1400):
        a = rnd.random() * math.tau
        r = 0.6 + rnd.random() * 0.36
        x = cx + math.cos(a) * s * 0.345 * r
        y = cy + math.sin(a) * s * 0.285 * r
        c = rnd.choice([(250, 250, 250), (150, 20, 30), (255, 200, 60), (30, 30, 40)])
        d.ellipse([x - 6, y - 6, x + 6, y + 6], fill=c + (255,))
    # the pitch
    pw, ph = s * 0.34, s * 0.22
    for i in range(8):
        col = (64, 150, 64) if i % 2 == 0 else (52, 132, 54)
        x0 = cx - pw / 2 + i * pw / 8
        d.rectangle([x0, cy - ph / 2, x0 + pw / 8, cy + ph / 2], fill=col + (255,))
    lw = max(4, int(s * 0.006))
    d.rectangle([cx - pw / 2, cy - ph / 2, cx + pw / 2, cy + ph / 2], outline=(245, 245, 240, 255), width=lw)
    d.line([cx, cy - ph / 2, cx, cy + ph / 2], fill=(245, 245, 240, 255), width=lw)
    r = ph * 0.2
    d.ellipse([cx - r, cy - r, cx + r, cy + r], outline=(245, 245, 240, 255), width=lw)
    # four floodlight pylons with glowing heads
    glow = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    gd = ImageDraw.Draw(glow)
    for sx in (-1, 1):
        for sy in (-1, 1):
            x = cx + sx * s * 0.36
            y = cy + sy * s * 0.31
            gd.ellipse([x - s * 0.06, y - s * 0.06, x + s * 0.06, y + s * 0.06], fill=(255, 240, 190, 150))
            d.rectangle([x - s * 0.028, y - s * 0.022, x + s * 0.028, y + s * 0.022], fill=(255, 250, 225, 255))
    glow = glow.filter(ImageFilter.GaussianBlur(s * 0.025))
    im = Image.alpha_composite(im, glow)
    return im.resize((size, size), Image.LANCZOS)

ic = icon(512)
ic.save("assets/icon.png")
ic.resize((256, 256), Image.LANCZOS).save("assets/icon_256.png")
ic.save("assets/icon.ico", sizes=[(16, 16), (32, 32), (48, 48), (64, 64), (128, 128), (256, 256)])
# boot splash: the icon on the game's dark blue with the name
sp = Image.new("RGBA", (1280, 720), (14, 22, 36, 255))
sp.alpha_composite(ic.resize((300, 300), Image.LANCZOS), (490, 150))
d = ImageDraw.Draw(sp)
try:
    from PIL import ImageFont
    f = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", 56)
except Exception:
    f = None
d.text((640, 520), "STADIUM BUILDER", fill=(240, 240, 236, 255), anchor="mm", font=f)
sp.save("assets/splash.png")
print("ok")
