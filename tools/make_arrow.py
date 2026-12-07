"""Generates high-resolution 3D-beveled navigation arrow and compass ring textures for Navigator Forever's
Explorer HUD (NavigatorForever/Media/Arrow.tga and NavigatorForever/Media/CompassRing.tga).

Drawn at 4x supersampling (512x512) and downsampled to crisp 128x128 uncompressed 32-bit BGRA TGA
so SetRotation() stays razor-sharp at any angle and SetVertexColor() smoothly tints the metallic arrow
from emerald green (on heading) through gold to crimson (behind player).

    python tools/make_arrow.py
"""
import math
import os

from PIL import Image, ImageChops, ImageDraw, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT_DIR = os.path.join(ROOT, "NavigatorForever", "Media")
PREVIEW_DIR = os.path.join(ROOT, "media")
S = 4
W = 128 * S
CX, CY = W / 2.0, W / 2.0


def P(v):
    return v * S


def write_tga(path, image):
    """32-bit uncompressed top-left origin (0x28) BGRA TGA."""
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


def vgrad_rgba(stops, y_top, y_bot):
    strip = Image.new("RGBA", (1, W))
    for y in range(W):
        t = 0.0 if y <= y_top else 1.0 if y >= y_bot else (y - y_top) / (y_bot - y_top)
        for i in range(len(stops) - 1):
            p0, c0 = stops[i]
            p1, c1 = stops[i + 1]
            if p0 <= t <= p1:
                k = (t - p0) / (p1 - p0) if p1 > p0 else 0.0
                strip.putpixel((0, y), tuple(round(a + (b - a) * k) for a, b in zip(c0, c1)))
                break
    return strip.resize((W, W), Image.NEAREST)


def make_arrow():
    """Sleek 3D faceted chevron/spearhead arrow pointing UP (North) with zero wasted margin.
    Stays inside an r=56px inscribed circle (of 64px half-size) so 45-deg rotations never clip.
    White/silver shaded base with crisp dark outline so WoW SetVertexColor tints cleanly.
    """
    canvas = Image.new("RGBA", (W, W), (0, 0, 0, 0))

    # Arrow geometry in 128-px space (visually centered at 64, 64 so 360-deg rotation pivots cleanly)
    tip = (64.0, 17.0)
    r_wing = (103.0, 101.0)
    r_inner = (75.0, 88.0)
    notch = (64.0, 80.0)
    l_inner = (53.0, 88.0)
    l_wing = (25.0, 101.0)
    center_mid = (64.0, 68.0)

    def pts(list_xy):
        return [(P(x), P(y)) for x, y in list_xy]

    full_poly = pts([tip, r_wing, r_inner, notch, l_inner, l_wing])
    left_face = pts([tip, center_mid, notch, l_inner, l_wing])
    right_face = pts([tip, r_wing, r_inner, notch, center_mid])
    core_poly = pts([(64.0, 29.0), (88.0, 87.0), (64.0, 73.0), (40.0, 87.0)])

    # Mask of arrow body
    body_mask = Image.new("L", (W, W), 0)
    ImageDraw.Draw(body_mask).polygon(full_poly, fill=255)

    # Outer dark outline + soft drop shadow for readability against bright snow/desert/sky
    outer_shadow = body_mask.filter(ImageFilter.GaussianBlur(P(4.5)))
    sh_layer = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    sh_layer.paste((0, 0, 0, 210), (0, 0), outer_shadow)
    canvas = Image.alpha_composite(canvas, sh_layer)

    outline_mask = (
        body_mask.filter(ImageFilter.GaussianBlur(P(2.4)))
        .point(lambda v: 255 if v > 32 else 0)
        .filter(ImageFilter.GaussianBlur(S * 0.45))
    )
    outline_layer = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    outline_layer.paste((18, 14, 10, 255), (0, 0), outline_mask)
    canvas = Image.alpha_composite(canvas, outline_layer)

    # Left facet (bright silver-white, catches light -> bright when vertex-tinted)
    left_mask = Image.new("L", (W, W), 0)
    ImageDraw.Draw(left_mask).polygon(left_face, fill=255)
    left_grad = vgrad_rgba(
        [(0.0, (255, 255, 255, 255)), (0.55, (238, 240, 244, 255)), (1.0, (186, 192, 200, 255))],
        P(17),
        P(101),
    )
    left_layer = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    left_layer.paste(left_grad, (0, 0), left_mask)
    canvas = Image.alpha_composite(canvas, left_layer)

    # Right facet (slightly shaded silver-grey -> gives instant 3D metallic ridge)
    right_mask = Image.new("L", (W, W), 0)
    ImageDraw.Draw(right_mask).polygon(right_face, fill=255)
    right_grad = vgrad_rgba(
        [(0.0, (232, 236, 242, 255)), (0.5, (176, 182, 190, 255)), (1.0, (124, 130, 138, 255))],
        P(17),
        P(101),
    )
    right_layer = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    right_layer.paste(right_grad, (0, 0), right_mask)
    canvas = Image.alpha_composite(canvas, right_layer)

    # Crisp inner beveled core highlight + center ridge shine
    core_mask = Image.new("L", (W, W), 0)
    ImageDraw.Draw(core_mask).polygon(core_poly, fill=255)
    core_inner = ImageChops.subtract(core_mask, ImageChops.offset(core_mask, round(P(1.4)), round(P(1.8))))
    hi_layer = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    hi_layer.paste((255, 255, 255, 190), (0, 0), ImageChops.multiply(core_inner, body_mask))
    canvas = Image.alpha_composite(canvas, hi_layer)

    # Sharp bright specular edge along the central vertical spine
    spine = Image.new("L", (W, W), 0)
    ImageDraw.Draw(spine).line([pts([tip])[0], pts([notch])[0]], fill=255, width=round(P(1.6)))
    spine_layer = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    spine_layer.paste((255, 255, 255, 200), (0, 0), ImageChops.multiply(spine, body_mask))
    canvas = Image.alpha_composite(canvas, spine_layer)

    # Crisp inner edge line around the whole arrow
    edge_mask = ImageChops.subtract(
        body_mask,
        body_mask.filter(ImageFilter.MinFilter(size=5)),
    )
    edge_layer = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    edge_layer.paste((255, 255, 255, 130), (0, 0), edge_mask)
    canvas = Image.alpha_composite(canvas, edge_layer)

    out = canvas.resize((128, 128), Image.LANCZOS)
    write_tga(os.path.join(OUT_DIR, "Arrow.tga"), out)
    return out


def make_compass_ring():
    """Subtle dark-bronze Camelot compass halo behind the rotating arrow."""
    canvas = Image.new("RGBA", (W, W), (0, 0, 0, 0))

    # Soft dark translucent circular backing disc (keeps arrow super readable over any terrain)
    disc_r = 56
    disc = Image.new("L", (W, W), 0)
    ImageDraw.Draw(disc).ellipse((P(64 - disc_r), P(64 - disc_r), P(64 + disc_r), P(64 + disc_r)), fill=255)
    soft_disc = disc.filter(ImageFilter.GaussianBlur(P(3.0)))
    bg_layer = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    bg_layer.paste((14, 10, 7, 168), (0, 0), soft_disc)
    canvas = Image.alpha_composite(canvas, bg_layer)

    # Sleek bronze-gold ring
    r_out, r_in = 56.5, 51.5
    m_out = Image.new("L", (W, W), 0)
    m_in = Image.new("L", (W, W), 0)
    ImageDraw.Draw(m_out).ellipse((P(64 - r_out), P(64 - r_out), P(64 + r_out), P(64 + r_out)), fill=255)
    ImageDraw.Draw(m_in).ellipse((P(64 - r_in), P(64 - r_in), P(64 + r_in), P(64 + r_in)), fill=255)
    ring_mask = ImageChops.subtract(m_out, m_in)

    # Dark outer rim for the bronze ring
    ring_outline = (
        ring_mask.filter(ImageFilter.GaussianBlur(P(1.5)))
        .point(lambda v: 255 if v > 36 else 0)
    )
    ro_layer = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    ro_layer.paste((18, 12, 6, 225), (0, 0), ring_outline)
    canvas = Image.alpha_composite(canvas, ro_layer)

    bronze_grad = vgrad_rgba(
        [(0.0, (238, 200, 128, 245)), (0.5, (166, 122, 66, 240)), (1.0, (104, 72, 34, 245))],
        P(64 - r_out),
        P(64 + r_out),
    )
    ring_layer = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    ring_layer.paste(bronze_grad, (0, 0), ring_mask)
    canvas = Image.alpha_composite(canvas, ring_layer)

    # 8 tiny golden compass tick diamonds around the ring
    ticks = Image.new("L", (W, W), 0)
    td = ImageDraw.Draw(ticks)
    for i in range(8):
        a = math.radians(i * 45)
        r_mid = 54.0
        tx = 64.0 + r_mid * math.cos(a)
        ty = 64.0 + r_mid * math.sin(a)
        sz = 3.8 if i % 2 == 0 else 2.3
        td.polygon(
            [
                (P(tx + sz * math.cos(a)), P(ty + sz * math.sin(a))),
                (P(tx - sz * 0.55 * math.sin(a)), P(ty + sz * 0.55 * math.cos(a))),
                (P(tx - sz * math.cos(a)), P(ty - sz * math.sin(a))),
                (P(tx + sz * 0.55 * math.sin(a)), P(ty - sz * 0.55 * math.cos(a))),
            ],
            fill=255,
        )
    tick_layer = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    tick_layer.paste((255, 232, 165, 255), (0, 0), ticks)
    canvas = Image.alpha_composite(canvas, tick_layer)

    out = canvas.resize((128, 128), Image.LANCZOS)
    write_tga(os.path.join(OUT_DIR, "CompassRing.tga"), out)
    return out


def make_discovery_pin():
    """Crisp 64x64 4-point cartographer's compass star with dark obsidian rim (white base for clean SetVertexColor tinting)."""
    pw = 256  # 4x supersampling for 64x64
    pc = pw / 2.0
    canvas = Image.new("RGBA", (pw, pw), (0, 0, 0, 0))

    def star(outer_r, inner_r, rot_deg=0):
        pts = []
        for i in range(8):
            r = outer_r if i % 2 == 0 else inner_r
            a = math.radians(rot_deg - 90 + i * 45)
            pts.append((pc + r * math.cos(a), pc + r * math.sin(a)))
        return pts

    # Dark circular backing medallion so pin pops against snow, desert, forest and Questie icons
    disc = Image.new("L", (pw, pw), 0)
    ImageDraw.Draw(disc).ellipse((pc - 108, pc - 108, pc + 108, pc + 108), fill=255)
    soft = disc.filter(ImageFilter.GaussianBlur(8))
    sh = Image.new("RGBA", (pw, pw), (0, 0, 0, 0))
    sh.paste((6, 10, 14, 215), (0, 0), soft)
    canvas = Image.alpha_composite(canvas, sh)

    # Outer bright white ring (tints to cyan or gold via SetVertexColor)
    r_out = Image.new("L", (pw, pw), 0)
    r_in = Image.new("L", (pw, pw), 0)
    ImageDraw.Draw(r_out).ellipse((pc - 102, pc - 102, pc + 102, pc + 102), fill=255)
    ImageDraw.Draw(r_in).ellipse((pc - 86, pc - 86, pc + 86, pc + 86), fill=255)
    ring_m = ImageChops.subtract(r_out, r_in)
    ring_l = Image.new("RGBA", (pw, pw), (0, 0, 0, 0))
    ring_l.paste((235, 248, 255, 240), (0, 0), ring_m)
    canvas = Image.alpha_composite(canvas, ring_l)

    # Secondary diagonal mini-star
    sm = Image.new("L", (pw, pw), 0)
    ImageDraw.Draw(sm).polygon(star(52, 16, rot_deg=45), fill=255)
    sl = Image.new("RGBA", (pw, pw), (0, 0, 0, 0))
    sl.paste((195, 210, 220, 235), (0, 0), sm)
    canvas = Image.alpha_composite(canvas, sl)

    # Primary crisp 4-point compass star
    pm = Image.new("L", (pw, pw), 0)
    ImageDraw.Draw(pm).polygon(star(82, 22, rot_deg=0), fill=255)
    po = pm.filter(ImageFilter.GaussianBlur(4)).point(lambda v: 255 if v > 36 else 0)
    pol = Image.new("RGBA", (pw, pw), (0, 0, 0, 0))
    pol.paste((12, 18, 24, 245), (0, 0), po)
    canvas = Image.alpha_composite(canvas, pol)

    pl = Image.new("RGBA", (pw, pw), (0, 0, 0, 0))
    pl.paste((255, 255, 255, 255), (0, 0), pm)
    canvas = Image.alpha_composite(canvas, pl)

    # Center jewel dot
    dot = Image.new("L", (pw, pw), 0)
    ImageDraw.Draw(dot).ellipse((pc - 14, pc - 14, pc + 14, pc + 14), fill=255)
    dl = Image.new("RGBA", (pw, pw), (0, 0, 0, 0))
    dl.paste((255, 255, 255, 255), (0, 0), dot)
    canvas = Image.alpha_composite(canvas, dl)

    out = canvas.resize((64, 64), Image.LANCZOS)
    write_tga(os.path.join(OUT_DIR, "DiscoveryStar.tga"), out)
    return out


def main():
    arrow = make_arrow()
    ring = make_compass_ring()
    dpin = make_discovery_pin()

    # Build a 3-state preview sheet (green ahead, gold turn, red behind) + discovery pins on dark backdrop
    os.makedirs(PREVIEW_DIR, exist_ok=True)
    sheet = Image.new("RGBA", (420, 230), (24, 22, 20, 255))
    samples = [
        (0, (56, 245, 108)),     # Straight ahead -> Emerald
        (-48, (255, 210, 58)),   # Turn right -> Gold
        (165, (248, 68, 56)),    # Behind -> Crimson
    ]
    for idx, (deg, tint) in enumerate(samples):
        x0 = 15 + idx * 135
        y0 = 12
        sheet.alpha_composite(ring, (x0, y0))
        r, g, b, a = arrow.split()
        tinted = Image.merge(
            "RGBA",
            (
                r.point(lambda v: v * tint[0] // 255),
                g.point(lambda v: v * tint[1] // 255),
                b.point(lambda v: v * tint[2] // 255),
                a,
            ),
        )
        rotated = tinted.rotate(deg, resample=Image.BICUBIC, expand=False)
        arrow_scaled = rotated.resize((96, 96), Image.LANCZOS)
        sheet.alpha_composite(arrow_scaled, (x0 + 16, y0 + 16))
    # Preview cyan unexplored pin & bright gold active target pin
    for idx, tint in enumerate([(56, 232, 255), (255, 228, 107)]):
        r, g, b, a = dpin.split()
        tp = Image.merge("RGBA", (r.point(lambda v: v * tint[0] // 255), g.point(lambda v: v * tint[1] // 255), b.point(lambda v: v * tint[2] // 255), a))
        sheet.alpha_composite(tp, (130 + idx * 96, 154))
    sheet.save(os.path.join(PREVIEW_DIR, "arrow_preview.png"))
    print("ok: generated Arrow.tga, CompassRing.tga, DiscoveryStar.tga and media/arrow_preview.png")


if __name__ == "__main__":
    main()
