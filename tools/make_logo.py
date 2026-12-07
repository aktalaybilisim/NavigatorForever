"""Navigator Forever logo in the Forever addon family style (PortalForever / TranslateForever / DocksForever):
NAVIGATOR above, glowing blue-gold medallion with a cartographer's compass rose in the center, FOREVER below.

    python tools/make_logo.py

Outputs:
    media/NavigatorForever_logo.png       800x800 full logo
    media/NavigatorForever_logo-400.png   400x400 logo
    NavigatorForever/Media/Logo.tga       128x128 in-game icon (uncompressed 32-bit BGRA TGA)
    media/icon_preview.png          256x256 icon preview
"""
import math
import os

from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MEDIA = os.path.join(ROOT, "media")
S = 4
W = 400 * S
FONTS = os.path.join(os.environ.get("WINDIR", r"C:\Windows"), "Fonts")
CX, CY, R = 200, 206, 104


def P(v):
    return v * S


def font(name, size):
    path = os.path.join(FONTS, name)
    if not os.path.exists(path):
        path = os.path.join(FONTS, "georgiab.ttf")
    return ImageFont.truetype(path, round(P(size)))


def solid(color):
    return Image.new("RGB", (W, W), color)


def vgrad(stops, top, bottom):
    img = Image.new("RGB", (1, W))
    for y in range(W):
        t = 0.0 if y <= top else 1.0 if y >= bottom else (y - top) / (bottom - top)
        for i in range(len(stops) - 1):
            p0, c0 = stops[i]
            p1, c1 = stops[i + 1]
            if p0 <= t <= p1:
                k = (t - p0) / (p1 - p0) if p1 > p0 else 0
                img.putpixel((0, y), tuple(round(a + (b - a) * k) for a, b in zip(c0, c1)))
                break
    return img.resize((W, W), Image.NEAREST)


def radial(center, radius, inner, outer, power=1.0):
    small = 256
    img = Image.new("RGB", (small, small))
    px = img.load()
    cx, cy, rr = center[0] / 400 * small, center[1] / 400 * small, radius / 400 * small
    for y in range(small):
        for x in range(small):
            t = min(1.0, math.hypot(x - cx, y - cy) / rr) ** power
            px[x, y] = tuple(round(a + (b - a) * t) for a, b in zip(inner, outer))
    return img.resize((W, W), Image.BICUBIC)


def circle(r, cx=CX, cy=CY):
    m = Image.new("L", (W, W), 0)
    ImageDraw.Draw(m).ellipse((P(cx - r), P(cy - r), P(cx + r), P(cy + r)), fill=255)
    return m


def ring(r_out, r_in, cx=CX, cy=CY):
    return ImageChops.subtract(circle(r_out, cx, cy), circle(r_in, cx, cy))


def grow(mask, px):
    return (
        mask.filter(ImageFilter.GaussianBlur(P(px) / 2))
        .point(lambda v: 255 if v > 24 else 0)
        .filter(ImageFilter.GaussianBlur(S / 2))
    )


def blur(mask, px):
    return mask.filter(ImageFilter.GaussianBlur(P(px)))


def put(base, mask, fill, opacity=255):
    if opacity < 255:
        mask = mask.point(lambda v: v * opacity // 255)
    base.paste(fill if isinstance(fill, Image.Image) else solid(fill), (0, 0), mask)


def glow(base, mask, color, strength=1.0):
    layer = Image.new("RGB", (W, W), (0, 0, 0))
    layer.paste(solid(color), (0, 0), mask.point(lambda v: min(255, int(v * strength))))
    return ImageChops.screen(base, layer)


def drop_shadow(base, mask, dy=4, size=5, opacity=190):
    sh = ImageChops.offset(blur(mask, size), 0, round(P(dy)))
    put(base, sh, (0, 0, 0), opacity)


# ---------------- Background & Forever medallion ----------------
img = radial((200, 190), 300, (40, 36, 48), (6, 6, 9), power=1.2)
img = glow(img, blur(circle(R + 30), 26), (20, 85, 155), 0.55)

drop_shadow(img, circle(R + 2), dy=6, size=8, opacity=200)
img = glow(img, blur(ring(R + 6, R - 8), 7), (80, 185, 255), 1.0)
put(img, circle(R + 1), (10, 18, 34))
put(img, ring(R + 1, R - 2), vgrad([(0, (255, 238, 176)), (1, (140, 92, 26))], P(CY - R), P(CY + R)))
put(
    img,
    ring(R - 2, R - 15),
    vgrad([(0, (200, 236, 255)), (0.4, (92, 160, 236)), (1, (22, 52, 118))], P(CY - R), P(CY + R)),
)
img = glow(img, blur(ring(R - 4, R - 13), 2), (90, 190, 255), 0.6)

# Degree ticks / golden studs on the outer medallion ring
dots = Image.new("L", (W, W), 0)
dd = ImageDraw.Draw(dots)
for i in range(16):
    a = math.radians(i * 22.5)
    x, y = CX + (R - 8.5) * math.cos(a), CY + (R - 8.5) * math.sin(a)
    big = 3.8 if i % 4 == 0 else 2.2
    dd.polygon(
        [
            (P(x + big * math.cos(a)), P(y + big * math.sin(a))),
            (P(x - big * 0.6 * math.sin(a)), P(y + big * 0.6 * math.cos(a))),
            (P(x - big * math.cos(a)), P(y - big * math.sin(a))),
            (P(x + big * 0.6 * math.sin(a)), P(y - big * 0.6 * math.cos(a))),
        ],
        fill=255,
    )
put(img, grow(dots, 1), (40, 24, 6))
put(img, dots, vgrad([(0, (255, 240, 180)), (1, (196, 140, 50))], P(CY - R), P(CY + R)))
put(img, ring(R - 15, R - 19), vgrad([(0, (255, 236, 170)), (1, (150, 100, 30))], P(CY - R), P(CY + R)))

# Deep parchment-ocean cartography disc inside medallion
put(img, circle(R - 19), radial((CX, CY - 14), R - 12, (46, 118, 178), (10, 26, 56), power=0.95))
img = glow(img, blur(ring(R - 19, R - 27), 3), (110, 200, 255), 0.72)

# Subtle latitude / longitude grid rings inside the disc
grid = Image.new("L", (W, W), 0)
gd = ImageDraw.Draw(grid)
for rr in (34, 62):
    gd.ellipse((P(CX - rr), P(CY - rr), P(CX + rr), P(CY + rr)), outline=255, width=round(P(1.1)))
for deg in range(0, 180, 45):
    a = math.radians(deg)
    gd.line(
        [
            (P(CX - 82 * math.cos(a)), P(CY - 82 * math.sin(a))),
            (P(CX + 82 * math.cos(a)), P(CY + 82 * math.sin(a))),
        ],
        fill=255,
        width=round(P(0.9)),
    )
put(img, ImageChops.multiply(grid, circle(R - 20)), (150, 220, 255), 75)


# ---------------- Compass Rose ----------------
def star_poly(outer_r, inner_r, rot_deg=0, points=4):
    pts = []
    for i in range(points * 2):
        r = outer_r if i % 2 == 0 else inner_r
        a = math.radians(rot_deg - 90 + i * (180.0 / points))
        pts.append((P(CX + r * math.cos(a)), P(CY + r * math.sin(a))))
    return pts


# Secondary diagonal 4-point star (bronze-gold)
diag_mask = Image.new("L", (W, W), 0)
ImageDraw.Draw(diag_mask).polygon(star_poly(64, 15, rot_deg=45), fill=255)
drop_shadow(img, diag_mask, dy=3, size=4, opacity=180)
put(img, grow(diag_mask, 2.2), (38, 22, 6))
put(img, diag_mask, vgrad([(0, (245, 212, 130)), (1, (148, 92, 24))], P(CY - 64), P(CY + 64)))

# Primary cardinal 4-point compass star (bright gold + cyan North glow)
main_mask = Image.new("L", (W, W), 0)
ImageDraw.Draw(main_mask).polygon(star_poly(88, 19, rot_deg=0), fill=255)
img = glow(img, blur(main_mask, 8), (255, 200, 80), 0.75)
drop_shadow(img, main_mask, dy=4, size=5, opacity=210)
put(img, grow(main_mask, 2.8), (34, 18, 4))
put(
    img,
    main_mask,
    vgrad([(0, (255, 250, 210)), (0.45, (255, 216, 108)), (1, (168, 102, 24))], P(CY - 88), P(CY + 88)),
)

# Faceted shaded half on each cardinal needle for crisp 3D bevel
facets = Image.new("L", (W, W), 0)
fd = ImageDraw.Draw(facets)
for deg in (0, 90, 180, 270):
    a = math.radians(deg - 90)
    a2 = math.radians(deg - 45)
    tip = (P(CX + 88 * math.cos(a)), P(CY + 88 * math.sin(a)))
    mid = (P(CX + 19 * math.cos(a2)), P(CY + 19 * math.sin(a2)))
    ctr = (P(CX), P(CY))
    fd.polygon([ctr, tip, mid], fill=255)
put(img, facets, (112, 62, 12), 130)

# Glowing cyan discovery gem at compass center
gem_outer = circle(15)
put(img, grow(gem_outer, 2.0), (36, 20, 6))
put(img, gem_outer, vgrad([(0, (255, 242, 180)), (1, (150, 92, 24))], P(CY - 15), P(CY + 15)))
gem = circle(10.5)
put(img, gem, radial((CX - 2, CY - 3), 12, (235, 255, 255), (26, 148, 226), power=0.85))
img = glow(img, blur(gem, 5), (120, 235, 255), 0.95)

# Small discovery sparkles around the disc
spark = Image.new("L", (W, W), 0)
sd = ImageDraw.Draw(spark)
for (x, y, r) in [(146, 152, 1.8), (258, 160, 1.5), (144, 254, 1.4), (260, 252, 1.7)]:
    sd.ellipse((P(x - r), P(y - r), P(x + r), P(y + r)), fill=255)
img = glow(img, blur(spark, 1.8), (200, 240, 255), 1.5)
img = glow(img, spark, (255, 255, 255), 1.0)

emblem = img.copy()

# ---------------- Titles (NAVIGATOR / FOREVER) ----------------
TITLE_FONT = "FELIXTI.TTF"
WEIGHT = 1.2
SPACING = 3


def title(base, word, baseline, big, small, max_width=372):
    stroke = round(P(WEIGHT))
    while True:
        fb, fs = font(TITLE_FONT, big), font(TITLE_FONT, small)
        width = fb.getlength(word[0]) + fs.getlength(word[1:]) + P(SPACING) * (len(word) - 1) + 2 * stroke
        if width <= P(max_width):
            break
        big, small = big * 0.97, small * 0.97
    m = Image.new("L", (W, W), 0)
    d = ImageDraw.Draw(m)
    x = (W - width) / 2 + stroke
    for i, ch in enumerate(word):
        f = fb if i == 0 else fs
        d.text((x, P(baseline)), ch, font=f, fill=255, anchor="ls", stroke_width=stroke, stroke_fill=255)
        x += f.getlength(ch) + P(SPACING)
    cap_top = P(baseline) + fb.getbbox(word[0], anchor="ls")[1]
    outer = grow(m, 5)
    drop_shadow(base, outer, dy=4, size=4, opacity=230)
    put(base, outer, (26, 14, 4))
    put(base, grow(m, 2.2), vgrad([(0, (255, 226, 140)), (1, (120, 74, 18))], cap_top, P(baseline)))
    fill = vgrad(
        [(0, (255, 252, 226)), (0.42, (250, 214, 110)), (0.55, (214, 156, 52)), (1, (150, 90, 22))],
        cap_top,
        P(baseline),
    )
    put(base, m, fill)
    shine = ImageChops.subtract(m, ImageChops.offset(m, 0, round(P(1.6))))
    put(base, shine, (255, 255, 240), 150)


title(img, "NAVIGATOR", 112, 62, 54)
title(img, "FOREVER", 362, 62, 54)

os.makedirs(MEDIA, exist_ok=True)
img.resize((800, 800), Image.LANCZOS).save(os.path.join(MEDIA, "NavigatorForever_logo.png"), optimize=True)
img.resize((400, 400), Image.LANCZOS).save(os.path.join(MEDIA, "NavigatorForever_logo-400.png"), optimize=True)


def write_tga(path, image):
    rgba = image.convert("RGBA")
    w, h = rgba.size
    header = bytearray(18)
    header[2] = 2
    header[12:14] = w.to_bytes(2, "little")
    header[14:16] = h.to_bytes(2, "little")
    header[16] = 32
    header[17] = 0x28
    r, g, b, a = rgba.split()
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "wb") as f:
        f.write(bytes(header) + Image.merge("RGBA", (b, g, r, a)).tobytes())


half = R + 16
box = tuple(round(P(v)) for v in (CX - half, CY - half - 4, CX + half, CY + half - 4))
icon = emblem.crop(box).resize((128, 128), Image.LANCZOS)
write_tga(os.path.join(ROOT, "NavigatorForever", "Media", "Logo.tga"), icon)
icon.resize((256, 256), Image.NEAREST).save(os.path.join(MEDIA, "icon_preview.png"))

# Transparent-background circular Discovery Pin TGA (64x64) cut cleanly from the exact supersampled logo medallion
pin_half = R + 12
pin_box = tuple(round(P(v)) for v in (CX - pin_half, CY - pin_half, CX + pin_half, CY + pin_half))

# Smooth antialiased circular mask right at the outer golden rim of the medallion
rim_mask = circle(R + 1.5).filter(ImageFilter.GaussianBlur(0.8))
med_rgba = emblem.convert("RGBA")
med_rgba.putalpha(rim_mask)
med_crop = med_rgba.crop(pin_box)

# Subtle dark drop shadow + delicate cyan aura behind the circular rim for crisp contrast over any WoW terrain
pin_w, pin_h = med_crop.size
sh_src = circle(R + 2.2).crop(pin_box)
sh_blur = sh_src.filter(ImageFilter.GaussianBlur(P(3.8))).point(lambda v: int(v * 0.82))
sh_blur = ImageChops.offset(sh_blur, 0, round(P(2.2)))
sh_layer = Image.new("RGBA", (pin_w, pin_h), (0, 0, 0, 0))
sh_layer.paste((6, 10, 18, 255), (0, 0), sh_blur)

aura_blur = sh_src.filter(ImageFilter.GaussianBlur(P(4.8))).point(lambda v: int(v * 0.36))
aura_layer = Image.new("RGBA", (pin_w, pin_h), (0, 0, 0, 0))
aura_layer.paste((70, 185, 255, 255), (0, 0), aura_blur)

pin_hi = Image.alpha_composite(Image.alpha_composite(aura_layer, sh_layer), med_crop)
pin_64 = pin_hi.resize((64, 64), Image.LANCZOS)
write_tga(os.path.join(ROOT, "NavigatorForever", "Media", "DiscoveryPin.tga"), pin_64)

# Save visual verification preview (zoomed + real 20px/15px map scales over parchment & dark backgrounds)
prev = Image.new("RGBA", (320, 144), (24, 20, 16, 255))
pd = ImageDraw.Draw(prev)
pd.rectangle((0, 0, 160, 144), fill=(208, 182, 134, 255))  # WoW parchment sample
pd.rectangle((160, 0, 320, 144), fill=(24, 30, 38, 255))   # Dark map / UI sample
prev.alpha_composite(pin_hi.resize((96, 96), Image.LANCZOS), (12, 24))
prev.alpha_composite(pin_64.resize((20, 20), Image.LANCZOS), (124, 42))
prev.alpha_composite(pin_64.resize((15, 15), Image.LANCZOS), (126, 78))
prev.alpha_composite(pin_hi.resize((96, 96), Image.LANCZOS), (172, 24))
prev.alpha_composite(pin_64.resize((20, 20), Image.LANCZOS), (284, 42))
prev.alpha_composite(pin_64.resize((15, 15), Image.LANCZOS), (286, 78))
prev.convert("RGB").save(os.path.join(MEDIA, "discovery_pin_preview.png"), optimize=True)
print("ok: generated NavigatorForever logo, Media/Logo.tga, and Media/DiscoveryPin.tga")
