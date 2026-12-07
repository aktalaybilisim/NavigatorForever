"""Converts Blizzard-style hand-painted master art into crisp, transparent-background
32-bit uncompressed BGRA TGA textures for Navigator Forever:
  - NavigatorForever/Media/DiscoverySpyglass.tga  (64x64, D - Explorer's Brass Spyglass & Lantern)
  - NavigatorForever/Media/CompassRing.tga   (128x128, #2 - Open Carved-Bronze Runed Ring)
  - NavigatorForever/Media/Arrow.tga         (128x128, #2 - Forged Iron & Antique-Gold Spearhead)
  - NavigatorForever/Media/ArrowGem.tga      (128x128, aligned glowing faceted crystal overlay)

Also builds media/wow_assets_preview.png showing real in-game scale previews on parchment and terrain.

Usage:
    python tools/build_wow_assets.py --pin <path> --ring <path> --arrow <path> [--gem-y 0.44]
"""
import argparse
import collections
import math
import os

from PIL import Image, ImageChops, ImageDraw, ImageEnhance, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT_DIR = os.path.join(ROOT, "NavigatorForever", "Media")
PREVIEW_DIR = os.path.join(ROOT, "media")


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


def flood_remove_white(img, seeds, hard_thresh=232, soft_thresh=198, max_sat=34):
    """Flood-fills near-white background starting from `seeds`, returning crisp RGBA
    with antialiased edges and white-fringe decontamination."""
    rgba = img.convert("RGBA")
    w, h = rgba.size
    px = rgba.load()

    visited = bytearray(w * h)
    bg_mask = bytearray(w * h)
    q = collections.deque()

    def is_bg_pixel(r, g, b):
        mn = min(r, g, b)
        mx = max(r, g, b)
        lum = (r * 299 + g * 587 + b * 114) // 1000
        return lum >= soft_thresh and (mx - mn) <= max_sat

    for sx, sy in seeds:
        if 0 <= sx < w and 0 <= sy < h:
            idx = sy * w + sx
            if not visited[idx]:
                r, g, b, _ = px[sx, sy]
                if is_bg_pixel(r, g, b):
                    visited[idx] = 1
                    q.append((sx, sy))

    while q:
        x, y = q.popleft()
        bg_mask[y * w + x] = 1
        for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
            if 0 <= nx < w and 0 <= ny < h:
                idx = ny * w + nx
                if not visited[idx]:
                    r, g, b, _ = px[nx, ny]
                    if is_bg_pixel(r, g, b):
                        visited[idx] = 1
                        q.append((nx, ny))

    # Build alpha channel and decontaminate edge pixels that border white background
    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    opx = out.load()
    for y in range(h):
        row_off = y * w
        for x in range(w):
            if bg_mask[row_off + x]:
                continue
            r, g, b, _ = px[x, y]
            # Check if adjacent to background for smooth feather + white de-fringe
            touches_bg = False
            for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
                if 0 <= nx < w and 0 <= ny < h and bg_mask[ny * w + nx]:
                    touches_bg = True
                    break
            if touches_bg:
                lum = (r * 299 + g * 587 + b * 114) / 1000.0
                sat = max(r, g, b) - min(r, g, b)
                if lum > 175 and sat < 40:
                    # Partial white-blended anti-alias pixel: map opacity & pull RGB toward dark outline
                    t = max(0.0, min(1.0, (hard_thresh - lum) / max(1.0, hard_thresh - 150.0)))
                    a = int(round(t * 255))
                    # Unpremultiply against white background (255,255,255)
                    if t > 0.08:
                        nr = max(0, min(255, int(round((r - 255 * (1.0 - t)) / t))))
                        ng = max(0, min(255, int(round((g - 255 * (1.0 - t)) / t))))
                        nb = max(0, min(255, int(round((b - 255 * (1.0 - t)) / t))))
                    else:
                        nr, ng, nb, a = 18, 14, 10, 0
                    opx[x, y] = (nr, ng, nb, a)
                else:
                    opx[x, y] = (r, g, b, 255)
            else:
                opx[x, y] = (r, g, b, 255)

    # Slight alpha cleanup: remove tiny 1px white specks & soften 0.5px edge
    r, g, b, a = out.split()
    a = a.filter(ImageFilter.GaussianBlur(0.55))
    return Image.merge("RGBA", (r, g, b, a))


def add_drop_shadow(rgba, radius=3.0, alpha=165, offset=(0, 1)):
    """Adds a clean dark shadow behind transparent RGBA sprite so it reads over any WoW terrain."""
    w, h = rgba.size
    a = rgba.split()[3]
    sh_a = a.filter(ImageFilter.GaussianBlur(radius)).point(lambda v: int(v * (alpha / 255.0)))
    sh_a = ImageChops.offset(sh_a, offset[0], offset[1])
    shadow = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    shadow.paste((10, 8, 6, 255), (0, 0), sh_a)
    return Image.alpha_composite(shadow, rgba)


def build_discovery_pin(pin_path):
    """Extracts circular D-medallion from pure white background with zero white fringe + 64x64 TGA."""
    src = Image.open(pin_path).convert("RGBA")
    w, h = src.size
    seeds = []
    for x in range(0, w, 4):
        seeds.append((x, 0))
        seeds.append((x, h - 1))
    for y in range(0, h, 4):
        seeds.append((0, y))
        seeds.append((w - 1, y))

    cut = flood_remove_white(src, seeds)
    bbox = cut.split()[3].point(lambda v: 255 if v > 20 else 0).getbbox()
    if bbox:
        cut = cut.crop(bbox)

    # Slight contrast + sharpness boost so compact 15x15px map pins stay ultra-readable
    scaled = cut.resize((232, 232), Image.LANCZOS)
    scaled = ImageEnhance.Contrast(scaled).enhance(1.08)
    scaled = ImageEnhance.Sharpness(scaled).enhance(1.15)

    work = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
    work.alpha_composite(scaled, (12, 12))
    work = add_drop_shadow(work, radius=5.0, alpha=210, offset=(0, 2))

    out = work.resize((64, 64), Image.LANCZOS)
    write_tga(os.path.join(OUT_DIR, "DiscoverySpyglass.tga"), out)
    return out


def build_compass_ring(ring_path):
    """Extracts open carved-bronze compass ring with transparent exterior AND transparent center."""
    src = Image.open(ring_path).convert("RGBA")
    w, h = src.size
    seeds = []
    # Outer border seeds
    for x in range(0, w, 4):
        seeds.append((x, 0))
        seeds.append((x, h - 1))
    for y in range(0, h, 4):
        seeds.append((0, y))
        seeds.append((w - 1, y))
    # Center interior seeds (open transparent center of ring #2!)
    for dx in (-20, 0, 20):
        for dy in (-20, 0, 20):
            seeds.append((w // 2 + dx, h // 2 + dy))

    cut = flood_remove_white(src, seeds)
    bbox = cut.split()[3].point(lambda v: 255 if v > 20 else 0).getbbox()
    if bbox:
        cut = cut.crop(bbox)

    # Fit cleanly inside 512x512 with 24px breathing margin, then shadow + Lanczos to 128x128
    cw, ch = cut.size
    target = 468
    scale = min(target / float(cw), target / float(ch))
    nw, nh = int(round(cw * scale)), int(round(ch * scale))
    resized = cut.resize((nw, nh), Image.LANCZOS)
    resized = ImageEnhance.Contrast(resized).enhance(1.08)

    canvas = Image.new("RGBA", (512, 512), (0, 0, 0, 0))
    canvas.alpha_composite(resized, ((512 - nw) // 2, (512 - nh) // 2))
    canvas = add_drop_shadow(canvas, radius=7.0, alpha=185, offset=(0, 3))

    out = canvas.resize((128, 128), Image.LANCZOS)
    write_tga(os.path.join(OUT_DIR, "CompassRing.tga"), out)
    return out


def build_arrow_and_gem(arrow_path, gem_y_ratio=None, gem_size_ratio=0.14):
    """Extracts forged-iron & gold spearhead arrow (pointing North) + aligned glowing crystal overlay."""
    src = Image.open(arrow_path).convert("RGBA")
    w, h = src.size
    seeds = []
    for x in range(0, w, 4):
        seeds.append((x, 0))
        seeds.append((x, h - 1))
    for y in range(0, h, 4):
        seeds.append((0, y))
        seeds.append((w - 1, y))

    cut = flood_remove_white(src, seeds)
    bbox = cut.split()[3].point(lambda v: 255 if v > 20 else 0).getbbox()
    if bbox:
        cut = cut.crop(bbox)

    cw, ch = cut.size
    # Inscribed inside r=222px (of 256px half-size) so 360-deg rotation NEVER clips corners
    max_span = 420.0
    scale = min(max_span / float(cw), max_span / float(ch))
    nw, nh = int(round(cw * scale)), int(round(ch * scale))
    resized = cut.resize((nw, nh), Image.LANCZOS)
    resized = ImageEnhance.Contrast(resized).enhance(1.08)
    resized = ImageEnhance.Sharpness(resized).enhance(1.12)

    canvas = Image.new("RGBA", (512, 512), (0, 0, 0, 0))
    ox = (512 - nw) // 2
    oy = (512 - nh) // 2
    canvas.alpha_composite(resized, (ox, oy))

    # Locate the bright neutral crystal socket along the center vertical axis (x ~ 256)
    if gem_y_ratio is None:
        best_y = int(round(oy + nh * 0.44))
        best_score = -1.0
        px = canvas.load()
        y_start = int(round(oy + nh * 0.28))
        y_end = int(round(oy + nh * 0.62))
        for y in range(y_start, y_end):
            # Average brightness & low saturation in a small 14x14 window centered at x=256
            total = 0.0
            cnt = 0
            for yy in range(y - 6, y + 7, 2):
                for xx in range(250, 263, 2):
                    r, g, b, a = px[xx, yy]
                    if a > 200:
                        lum = (r + g + b) / 3.0
                        sat = max(r, g, b) - min(r, g, b)
                        total += lum - sat * 0.8
                        cnt += 1
            score = (total / cnt) if cnt > 0 else 0.0
            if score > best_score:
                best_score = score
                best_y = y
        gem_cy = best_y
    else:
        gem_cy = int(round(oy + nh * gem_y_ratio))

    canvas = add_drop_shadow(canvas, radius=6.5, alpha=190, offset=(0, 3))
    out_arrow = canvas.resize((128, 128), Image.LANCZOS)
    write_tga(os.path.join(OUT_DIR, "Arrow.tga"), out_arrow)

    # Build aligned white/silver luminous hexagonal crystal + soft arcane glow (ArrowGem.tga)
    gem = Image.new("RGBA", (512, 512), (0, 0, 0, 0))
    gw = int(round(nh * 0.044))
    gh = int(round(nh * 0.068))
    gh_mid = int(round(gh * 0.56))
    gx, gy = 256, gem_cy

    # Soft arcane glow radiating gently around the crystal socket
    aura = Image.new("L", (512, 512), 0)
    ImageDraw.Draw(aura).ellipse((gx - gw * 2.6, gy - gh * 2.0, gx + gw * 2.6, gy + gh * 2.0), fill=255)
    aura = aura.filter(ImageFilter.GaussianBlur(22))
    aura_l = Image.new("RGBA", (512, 512), (0, 0, 0, 0))
    aura_l.paste((255, 255, 255, 135), (0, 0), aura)
    gem = Image.alpha_composite(gem, aura_l)

    # Elongated hexagonal crystal matching the gold bezel on Arrow.tga
    hex_pts = [
        (gx, gy - gh),
        (gx + gw, gy - gh_mid),
        (gx + gw, gy + gh_mid),
        (gx, gy + gh),
        (gx - gw, gy + gh_mid),
        (gx - gw, gy - gh_mid),
    ]
    hm = Image.new("L", (512, 512), 0)
    ImageDraw.Draw(hm).polygon(hex_pts, fill=255)
    hl = Image.new("RGBA", (512, 512), (0, 0, 0, 0))
    hl.paste((245, 248, 255, 235), (0, 0), hm)
    gem = Image.alpha_composite(gem, hl)

    # Upper-left bright crystal facet highlight
    hi_pts = [
        (gx, gy - gh),
        (gx, gy),
        (gx - gw, gy + gh_mid * 0.4),
        (gx - gw, gy - gh_mid),
    ]
    him = Image.new("L", (512, 512), 0)
    ImageDraw.Draw(him).polygon(hi_pts, fill=255)
    hil = Image.new("RGBA", (512, 512), (0, 0, 0, 0))
    hil.paste((255, 255, 255, 175), (0, 0), ImageChops.multiply(him, hm))
    gem = Image.alpha_composite(gem, hil)

    # Lower-right subtle deeper jewel facet for 3D gem depth
    lo_pts = [
        (gx + gw, gy - gh_mid * 0.2),
        (gx + gw, gy + gh_mid),
        (gx, gy + gh),
        (gx, gy),
    ]
    lom = Image.new("L", (512, 512), 0)
    ImageDraw.Draw(lom).polygon(lo_pts, fill=255)
    lol = Image.new("RGBA", (512, 512), (0, 0, 0, 0))
    lol.paste((155, 165, 180, 120), (0, 0), ImageChops.multiply(lom, hm))
    gem = Image.alpha_composite(gem, lol)

    out_gem = gem.resize((128, 128), Image.LANCZOS)
    write_tga(os.path.join(OUT_DIR, "ArrowGem.tga"), out_gem)
    print(f"Gem centered at y={gem_cy}/512 ({(gem_cy - oy) / float(nh):.2f} of arrow height)")
    return out_arrow, out_gem


def tint_image(img, rgb):
    r, g, b, a = img.split()
    return Image.merge(
        "RGBA",
        (
            r.point(lambda v: int(v * rgb[0] / 255)),
            g.point(lambda v: int(v * rgb[1] / 255)),
            b.point(lambda v: int(v * rgb[2] / 255)),
            a,
        ),
    )


def build_preview(pin, ring, arrow, gem):
    os.makedirs(PREVIEW_DIR, exist_ok=True)
    sheet = Image.new("RGBA", (640, 320), (30, 26, 22, 255))
    draw = ImageDraw.Draw(sheet)

    # Top-left: parchment strip with D pin at 64, 24, 18, 15, 14px
    draw.rectangle((14, 14, 305, 134), fill=(176, 142, 92, 255), outline=(92, 68, 38, 255), width=2)
    draw.rectangle((320, 14, 626, 134), fill=(42, 52, 38, 255), outline=(92, 68, 38, 255), width=2)
    x = 28
    for sz in (64, 24, 18, 15, 14):
        s = pin.resize((sz, sz), Image.LANCZOS)
        sheet.alpha_composite(s, (x, 74 - sz // 2))
        sheet.alpha_composite(s, (x + 306, 74 - sz // 2))
        x += sz + 18

    # Bottom: 4 Compass HUD states (Emerald ahead, Amber turn, Ruby behind, Corpse crimson)
    states = [
        (0, (48, 238, 122), (242, 255, 245)),
        (-45, (255, 192, 52), (255, 248, 232)),
        (165, (242, 62, 68), (255, 236, 236)),
        (25, (255, 58, 72), (255, 210, 200)),
    ]
    for idx, (deg, gem_rgb, arrow_rgb) in enumerate(states):
        bx = 24 + idx * 154
        by = 156
        bg_col = (145, 128, 102, 255) if idx % 2 == 0 else (34, 40, 52, 255)
        draw.rectangle((bx, by, bx + 138, by + 144), fill=bg_col, outline=(105, 80, 48, 255), width=2)
        comp_ring = ring.resize((88, 88), Image.LANCZOS)
        comp_arrow = tint_image(arrow, arrow_rgb).rotate(deg, resample=Image.BICUBIC).resize((82, 82), Image.LANCZOS)
        comp_gem = tint_image(gem, gem_rgb).rotate(deg, resample=Image.BICUBIC).resize((82, 82), Image.LANCZOS)
        sheet.alpha_composite(comp_ring, (bx + 25, by + 26))
        sheet.alpha_composite(comp_arrow, (bx + 28, by + 29))
        sheet.alpha_composite(comp_gem, (bx + 28, by + 29))

    out_path = os.path.join(PREVIEW_DIR, "wow_assets_preview.png")
    sheet.save(out_path)
    print(f"Wrote {out_path}")


def build_info_bar(bar_path):
    """Extracts hand-painted 3-sliceable antique-bronze InfoBar plaque into 512x64 BGRA TGA."""
    src = Image.open(bar_path).convert("RGBA")
    w, h = src.size
    seeds = []
    for x in range(0, w, 4):
        seeds.append((x, 0))
        seeds.append((x, h - 1))
    for y in range(0, h, 4):
        seeds.append((0, y))
        seeds.append((w - 1, y))

    cut = flood_remove_white(src, seeds)
    bbox = cut.split()[3].point(lambda v: 255 if v > 20 else 0).getbbox()
    if bbox:
        cut = cut.crop(bbox)

    # Fit cleanly into 512x64 (4px vertical shadow margin, 4px horizontal margin)
    resized = cut.resize((504, 56), Image.LANCZOS)
    resized = ImageEnhance.Contrast(resized).enhance(1.06)
    resized = ImageEnhance.Sharpness(resized).enhance(1.10)

    canvas = Image.new("RGBA", (512, 64), (0, 0, 0, 0))
    canvas.alpha_composite(resized, (4, 4))
    canvas = add_drop_shadow(canvas, radius=2.5, alpha=190, offset=(0, 1))
    write_tga(os.path.join(OUT_DIR, "InfoBar.tga"), canvas)

    # Render 3-slice stretch test preview at 220px, 340px, and 440px over parchment map color
    os.makedirs(PREVIEW_DIR, exist_ok=True)
    prev = Image.new("RGBA", (500, 145), (168, 134, 86, 255))
    cap_u = 0.21
    cap_px_src = int(round(512 * cap_u))
    left_src = canvas.crop((0, 0, cap_px_src, 64))
    mid_src = canvas.crop((cap_px_src, 0, 512 - cap_px_src, 64))
    right_src = canvas.crop((512 - cap_px_src, 0, 512, 64))

    y = 14
    for target_w in (240, 350, 460):
        th = 30
        cap_w = 38
        mid_w = max(4, target_w - cap_w * 2)
        prev.alpha_composite(left_src.resize((cap_w, th), Image.LANCZOS), (20, y))
        prev.alpha_composite(mid_src.resize((mid_w, th), Image.LANCZOS), (20 + cap_w, y))
        prev.alpha_composite(right_src.resize((cap_w, th), Image.LANCZOS), (20 + cap_w + mid_w, y))
        y += 42
    prev_path = os.path.join(PREVIEW_DIR, "infobar_preview.png")
    prev.save(prev_path)
    print(f"Wrote {prev_path}")
    return canvas


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--pin")
    ap.add_argument("--ring")
    ap.add_argument("--arrow")
    ap.add_argument("--infobar")
    ap.add_argument("--gem-y", type=float, default=None)
    args = ap.parse_args()

    if args.infobar:
        build_info_bar(args.infobar)
    if args.pin and args.ring and args.arrow:
        pin = build_discovery_pin(args.pin)
        ring = build_compass_ring(args.ring)
        arrow, gem = build_arrow_and_gem(args.arrow, gem_y_ratio=args.gem_y)
        build_preview(pin, ring, arrow, gem)
    print("ALL TGA ASSETS BUILT SUCCESSFULLY")


if __name__ == "__main__":
    main()
