"""True 3D Perspective Navigation Arrow Sprite-Sheet Renderer for Navigator Forever.

Uses a vectorized NumPy 3D Signed-Distance-Field (SDF) raymarcher with:
  - Dramatic TomTom-like 3D perspective camera (~32.5 deg elevation, 37 deg FOV)
  - Chunky smoothly beveled 3D extruded geometry + deeply recessed inlaid cores
  - Studio PBR metallic reflections (horizon env-map + warm key/rim/bounce lights)
  - Real 3D self-shadowing & 5-tap SDF ambient occlusion inside recessed channels
  - Supersampled anti-aliasing (2x-3x) + clean soft readability shadow

Outputs two pixel-aligned 512x512 (8x11 = 88 angles, 64x46 px/cell, 4.09 deg/step)
32-bit uncompressed BGRA TGAs per arrow style:
  - Arrow3D_<Name>.tga       (full-color metallic 3D body + soft shadow)
  - Arrow3D_<Name>_Core.tga  (shaded white-silver recessed core for live SetVertexColor)

Usage:
    python tools/make_3d_arrows.py --preview            # Fast 8-style x 5-angle showcase PNG
    python tools/make_3d_arrows.py --build gold3d ...   # Build selected 3D sprite sheets
    python tools/make_3d_arrows.py --build-all          # Build all 8 styles
"""
import argparse
import math
import os
import time

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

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


# --------------------------------------------------------------------------------------
# 2D Signed Distance Field primitives (vectorized NumPy, operating in local XZ plane)
# Arrow tip points along +Z, left/right along X.

def sd_polygon(x, z, verts):
    """Exact 2D signed distance to a simple closed polygon."""
    n = len(verts)
    vx0, vz0 = verts[0]
    d = (x - vx0) ** 2 + (z - vz0) ** 2
    s = np.ones_like(x, dtype=np.float32)
    for i in range(n):
        ax, az = verts[i]
        bx, bz = verts[(i - 1) % n]
        ex, ez = bx - ax, bz - az
        wx, wz = x - ax, z - az
        denom = ex * ex + ez * ez + 1e-12
        h = np.clip((wx * ex + wz * ez) / denom, 0.0, 1.0)
        px, pz = wx - ex * h, wz - ez * h
        d = np.minimum(d, px * px + pz * pz)

        c1 = z >= az
        c2 = z < bz
        c3 = (ex * wz) > (ez * wx)
        flip = (c1 & c2 & c3) | ((~c1) & (~c2) & (~c3))
        s = np.where(flip, -s, s)
    return s * np.sqrt(np.maximum(d, 0.0))


def sd_circle(x, z, cx, cz, r):
    return np.sqrt((x - cx) ** 2 + (z - cz) ** 2) - r


def sd_ring(x, z, cx, cz, r_mid, half_w):
    return np.abs(np.sqrt((x - cx) ** 2 + (z - cz) ** 2) - r_mid) - half_w


def op_extrude_bevel(d2, y, half_h, bevel_r):
    """Exact 3D beveled extrusion of a 2D SDF d2 along Y in [-half_h, +half_h]."""
    d_in = d2 + bevel_r
    y_in = np.abs(y) - (half_h - bevel_r)
    qx = np.maximum(d_in, 0.0)
    qy = np.maximum(y_in, 0.0)
    return np.minimum(np.maximum(d_in, y_in), 0.0) + np.sqrt(qx * qx + qy * qy) - bevel_r


def op_smooth_min(a, b, k):
    h = np.clip(0.5 + 0.5 * (b - a) / k, 0.0, 1.0)
    return b * (1.0 - h) + a * h - k * h * (1.0 - h)


def op_smooth_max(a, b, k):
    return -op_smooth_min(-a, -b, k)


# --------------------------------------------------------------------------------------
# 8 Distinct True-3D Navigation Arrow Styles
# Each returns (d_metal, d_core) in local 3D space (tip points +Z, thickness along Y).

# 1. Royal Gold — Chunky TomTom-inspired beveled gold block arrow + deep sunken enamel channel
GOLD_OUTER = [
    (0.00,  0.96),
    (0.78,  0.04),
    (0.39,  0.04),
    (0.39, -0.84),
    (-0.39, -0.84),
    (-0.39, 0.04),
    (-0.78, 0.04),
]
GOLD_INNER = [
    (0.00,  0.71),
    (0.49,  0.14),
    (0.22,  0.14),
    (0.22, -0.66),
    (-0.22, -0.66),
    (-0.22, 0.14),
    (-0.49, 0.14),
]


def sdf_gold3d(x, y, z):
    d2_out = sd_polygon(x, z, GOLD_OUTER)
    d2_in = sd_polygon(x, z, GOLD_INNER)
    # Chunky TomTom-like 3D solid block (full height ~0.41) with lush rounded gold rim
    body = op_extrude_bevel(d2_out, y, 0.205, 0.068)
    # Deeply recessed channel carved into top face
    pocket = np.maximum(d2_in - 0.012, -(y - 0.075))
    metal = op_smooth_max(body, -pocket, 0.020)
    # Gently arched satin enamel bed recessed visibly below the raised gold rim
    dome = np.clip(-d2_in, 0.0, 0.28) * 0.14
    core = np.maximum(d2_in + 0.004, np.maximum(y - (0.105 + dome), -(y - 0.01)))
    return metal, core


# 2. Forged Spear — Warcraft burnished bronze-gold winged spearhead + bold faceted crystal spine
SPEAR_OUTER = [
    (0.00,  1.04),
    (0.80, -0.32),
    (0.35, -0.16),
    (0.25, -0.78),
    (0.00, -0.56),
    (-0.25, -0.78),
    (-0.35, -0.16),
    (-0.80, -0.32),
]
SPEAR_GEM = [
    (0.00,  0.76),
    (0.34, -0.02),
    (0.00, -0.44),
    (-0.34, -0.02),
]


def sdf_spear3d(x, y, z):
    d2_out = sd_polygon(x, z, SPEAR_OUTER)
    d2_gem = sd_polygon(x, z, SPEAR_GEM)
    spine_h = 0.20 - np.clip(np.abs(x) * 0.065, 0.0, 0.055)
    body = op_extrude_bevel(d2_out, y, spine_h, 0.055)
    socket = np.maximum(d2_gem - 0.018, -(y - 0.075))
    metal = op_smooth_max(body, -socket, 0.016)
    # Crisp 4-facet beveled crystal ridge inside the central spearhead socket
    ridge = np.maximum(0.0, 0.24 - np.abs(x) * 0.62 - np.abs(z - 0.12) * 0.30)
    core = np.maximum(d2_gem + 0.005, np.maximum(y - (0.10 + ridge * 0.72), -(y - 0.02)))
    return metal, core


# 3. Twin Chevron — Chunky 3D dual-layer swept V-chevron with wide glowing energy channels
CHEV_MAIN_OUT = [
    (0.00,  0.96),
    (0.86, -0.16),
    (0.54, -0.42),
    (0.00,  0.22),
    (-0.54, -0.42),
    (-0.86, -0.16),
]
CHEV_MAIN_IN = [
    (0.00,  0.75),
    (0.65, -0.12),
    (0.49, -0.25),
    (0.00,  0.40),
    (-0.49, -0.25),
    (-0.65, -0.12),
]
CHEV_TAIL_OUT = [
    (0.00, -0.02),
    (0.56, -0.66),
    (0.32, -0.86),
    (0.00, -0.44),
    (-0.32, -0.86),
    (-0.56, -0.66),
]
CHEV_TAIL_IN = [
    (0.00, -0.17),
    (0.41, -0.62),
    (0.28, -0.73),
    (0.00, -0.32),
    (-0.28, -0.73),
    (-0.41, -0.62),
]


def sdf_chevron3d(x, y, z):
    d2_out = np.minimum(sd_polygon(x, z, CHEV_MAIN_OUT), sd_polygon(x, z, CHEV_TAIL_OUT))
    d2_in = np.minimum(sd_polygon(x, z, CHEV_MAIN_IN), sd_polygon(x, z, CHEV_TAIL_IN))
    body = op_extrude_bevel(d2_out, y, 0.195, 0.052)
    pocket = np.maximum(d2_in - 0.010, -(y - 0.075))
    metal = op_smooth_max(body, -pocket, 0.016)
    dome = np.clip(-d2_in, 0.0, 0.18) * 0.24
    core = np.maximum(d2_in + 0.003, np.maximum(y - (0.115 + dome), -(y - 0.02)))
    return metal, core


# 4. Arcane Crystal — Sharp multi-faceted 3D elven crystal dart cradled in a chunky golden arc
CRYS_DART = [
    (0.00,  1.02),
    (0.48,  0.08),
    (0.00, -0.72),
    (-0.48, 0.08),
]
CRYS_COLLAR_R = [
    (0.44,  0.14),
    (0.80, -0.24),
    (0.64, -0.58),
    (0.28, -0.48),
    (0.46, -0.22),
]
CRYS_COLLAR_L = [(-px, pz) for (px, pz) in reversed(CRYS_COLLAR_R)]


def sdf_crystal3d(x, y, z):
    d2_c = sd_polygon(x, z, CRYS_DART)
    # Sharp planar diamond-obelisk facets: left/right front facets & left/right rear facets
    ax = np.abs(x)
    front_plane = 0.29 - ax * 0.44 - np.maximum(z - 0.06, 0.0) * 0.24
    rear_plane = 0.29 - ax * 0.44 - np.maximum(0.06 - z, 0.0) * 0.30
    facet_y = np.minimum(front_plane, rear_plane)
    # Flat-topped faceted gem cut + sharp angled side facets
    core = np.maximum(d2_c, np.maximum(y - facet_y, -y - (facet_y * 0.72)))
    core = core - 0.008

    d_fins = np.minimum(sd_polygon(x, z, CRYS_COLLAR_R), sd_polygon(x, z, CRYS_COLLAR_L))
    fins = op_extrude_bevel(d_fins, y, 0.165, 0.048)
    d_arc = np.maximum(sd_ring(x, z, 0.0, -0.26, 0.64, 0.085), z + 0.16)
    arc = op_extrude_bevel(d_arc, y + 0.02, 0.145, 0.042)
    metal = op_smooth_min(fins, arc, 0.045)
    return metal, core


# 5. Dark Forge / Obsidian — Heavy dark wrought-iron block arrow with blazing high-contrast core
OBS_OUTER = [
    (0.00,  0.98),
    (0.82, -0.02),
    (0.44, -0.02),
    (0.44, -0.82),
    (0.00, -0.62),
    (-0.44, -0.82),
    (-0.44, -0.02),
    (-0.82, -0.02),
]
OBS_INNER = [
    (0.00,  0.72),
    (0.52,  0.10),
    (0.25,  0.10),
    (0.25, -0.58),
    (0.00, -0.44),
    (-0.25, -0.58),
    (-0.25, 0.10),
    (-0.52, 0.10),
]


def sdf_obsidian3d(x, y, z):
    d2_out = sd_polygon(x, z, OBS_OUTER)
    d2_in = sd_polygon(x, z, OBS_INNER)
    body = op_extrude_bevel(d2_out, y, 0.215, 0.064)
    pocket = np.maximum(d2_in - 0.014, -(y - 0.075))
    metal = op_smooth_max(body, -pocket, 0.020)
    # Beveled furnace-crystal core bar
    dome = np.clip(-d2_in, 0.0, 0.26) * 0.28
    core = np.maximum(d2_in + 0.004, np.maximum(y - (0.115 + dome), -(y - 0.02)))
    return metal, core


# 6. Camelot Crest — Ornate Royal Paladin broadhead dart with gothic wings & flared pommel
CREST_OUTER = [
    (0.00,  1.02),
    (0.33,  0.48),
    (0.84, -0.14),
    (0.58, -0.28),
    (0.30, -0.10),
    (0.36, -0.78),
    (0.00, -0.92),
    (-0.36, -0.78),
    (-0.30, -0.10),
    (-0.58, -0.28),
    (-0.84, -0.14),
    (-0.33,  0.48),
]
CREST_INNER = [
    (0.00,  0.76),
    (0.23,  0.34),
    (0.50, -0.06),
    (0.19,  0.04),
    (0.19, -0.62),
    (0.00, -0.74),
    (-0.19, -0.62),
    (-0.19, 0.04),
    (-0.50, -0.06),
    (-0.23, 0.34),
]


def sdf_crest3d(x, y, z):
    d2_out = sd_polygon(x, z, CREST_OUTER)
    d2_in = sd_polygon(x, z, CREST_INNER)
    body = op_extrude_bevel(d2_out, y, 0.20, 0.058)
    pocket = np.maximum(d2_in - 0.012, -(y - 0.075))
    metal = op_smooth_max(body, -pocket, 0.018)
    dome = np.clip(-d2_in, 0.0, 0.24) * 0.25
    core = np.maximum(d2_in + 0.004, np.maximum(y - (0.11 + dome), -(y - 0.02)))
    return metal, core


# 7. Frost Rune — Silver-mithril beveled Northrend runic arrowhead with stepped side notches
FROST_OUTER = [
    (0.00,  1.02),
    (0.42,  0.36),
    (0.76,  0.14),
    (0.52, -0.14),
    (0.66, -0.44),
    (0.28, -0.34),
    (0.22, -0.84),
    (0.00, -0.68),
    (-0.22, -0.84),
    (-0.28, -0.34),
    (-0.66, -0.44),
    (-0.52, -0.14),
    (-0.76,  0.14),
    (-0.42,  0.36),
]
FROST_INNER = [
    (0.00,  0.76),
    (0.36,  0.12),
    (0.20,  0.04),
    (0.16, -0.58),
    (0.00, -0.46),
    (-0.16, -0.58),
    (-0.20, 0.04),
    (-0.36, 0.12),
]


def sdf_frost3d(x, y, z):
    d2_out = sd_polygon(x, z, FROST_OUTER)
    d2_in = sd_polygon(x, z, FROST_INNER)
    body = op_extrude_bevel(d2_out, y, 0.195, 0.052)
    pocket = np.maximum(d2_in - 0.012, -(y - 0.075))
    metal = op_smooth_max(body, -pocket, 0.016)
    ridge = np.clip(-d2_in, 0.0, 0.25) * 0.34
    core = np.maximum(d2_in + 0.004, np.maximum(y - (0.11 + ridge), -(y - 0.02)))
    return metal, core


# 8. Dragon Fang / Drake — Curved horned bronze-gold crescent wings flanking a glowing dart core
DRAKE_OUTER = [
    (0.00,  1.00),
    (0.38,  0.38),
    (0.84,  0.02),
    (0.78, -0.46),
    (0.50, -0.78),
    (0.44, -0.44),
    (0.28, -0.18),
    (0.00, -0.44),
    (-0.28, -0.18),
    (-0.44, -0.44),
    (-0.50, -0.78),
    (-0.78, -0.46),
    (-0.84,  0.02),
    (-0.38,  0.38),
]
DRAKE_INNER = [
    (0.00,  0.76),
    (0.32,  0.16),
    (0.56, -0.12),
    (0.46, -0.34),
    (0.20, -0.02),
    (0.00, -0.22),
    (-0.20, -0.02),
    (-0.46, -0.34),
    (-0.56, -0.12),
    (-0.32,  0.16),
]


def sdf_drake3d(x, y, z):
    d2_out = sd_polygon(x, z, DRAKE_OUTER)
    d2_in = sd_polygon(x, z, DRAKE_INNER)
    body = op_extrude_bevel(d2_out, y, 0.20, 0.056)
    pocket = np.maximum(d2_in - 0.012, -(y - 0.075))
    metal = op_smooth_max(body, -pocket, 0.018)
    dome = np.clip(-d2_in, 0.0, 0.22) * 0.28
    core = np.maximum(d2_in + 0.004, np.maximum(y - (0.11 + dome), -(y - 0.02)))
    return metal, core


STYLES = {
    "gold3d": {
        "sdf": sdf_gold3d,
        "base": np.array([0.99, 0.79, 0.22], dtype=np.float32),
        "side": np.array([0.56, 0.40, 0.08], dtype=np.float32),
        "spec": np.array([1.00, 0.97, 0.74], dtype=np.float32),
        "spec_pow": 32.0,
        "spec_str": 1.05,
        "env_str": 0.54,
        "env_tint": np.array([1.00, 0.94, 0.78], dtype=np.float32),
        "core_emit": 0.30,
        "tr": "Altın 3D",
        "en": "Royal Gold",
        "file": "Arrow3D_Gold",
    },
    "spear3d": {
        "sdf": sdf_spear3d,
        "base": np.array([0.86, 0.65, 0.30], dtype=np.float32),
        "side": np.array([0.42, 0.28, 0.11], dtype=np.float32),
        "spec": np.array([1.00, 0.94, 0.76], dtype=np.float32),
        "spec_pow": 40.0,
        "spec_str": 1.12,
        "env_str": 0.58,
        "env_tint": np.array([1.00, 0.92, 0.76], dtype=np.float32),
        "core_emit": 0.38,
        "tr": "Mızrak 3D",
        "en": "Forged Spear",
        "file": "Arrow3D_Spear",
    },
    "chevron3d": {
        "sdf": sdf_chevron3d,
        "base": np.array([0.94, 0.73, 0.26], dtype=np.float32),
        "side": np.array([0.48, 0.33, 0.09], dtype=np.float32),
        "spec": np.array([1.00, 0.96, 0.78], dtype=np.float32),
        "spec_pow": 36.0,
        "spec_str": 1.08,
        "env_str": 0.54,
        "env_tint": np.array([1.00, 0.93, 0.78], dtype=np.float32),
        "core_emit": 0.36,
        "tr": "Kanat 3D",
        "en": "Twin Chevron",
        "file": "Arrow3D_Chevron",
    },
    "crystal3d": {
        "sdf": sdf_crystal3d,
        "base": np.array([0.99, 0.81, 0.30], dtype=np.float32),
        "side": np.array([0.54, 0.38, 0.10], dtype=np.float32),
        "spec": np.array([1.00, 0.97, 0.80], dtype=np.float32),
        "spec_pow": 46.0,
        "spec_str": 1.12,
        "env_str": 0.58,
        "env_tint": np.array([1.00, 0.95, 0.82], dtype=np.float32),
        "core_emit": 0.32,
        "tr": "Kristal 3D",
        "en": "Arcane Crystal",
        "file": "Arrow3D_Crystal",
    },
    "obsidian3d": {
        "sdf": sdf_obsidian3d,
        "base": np.array([0.32, 0.35, 0.42], dtype=np.float32),
        "side": np.array([0.14, 0.16, 0.21], dtype=np.float32),
        "spec": np.array([0.98, 0.92, 0.78], dtype=np.float32),
        "spec_pow": 28.0,
        "spec_str": 1.25,
        "env_str": 0.62,
        "env_tint": np.array([0.84, 0.90, 1.00], dtype=np.float32),
        "core_emit": 0.44,
        "tr": "Obsidyen 3D",
        "en": "Dark Forge",
        "file": "Arrow3D_Obsidian",
    },
    "crest3d": {
        "sdf": sdf_crest3d,
        "base": np.array([0.97, 0.76, 0.26], dtype=np.float32),
        "side": np.array([0.50, 0.34, 0.09], dtype=np.float32),
        "spec": np.array([1.00, 0.96, 0.78], dtype=np.float32),
        "spec_pow": 38.0,
        "spec_str": 1.08,
        "env_str": 0.56,
        "env_tint": np.array([1.00, 0.94, 0.78], dtype=np.float32),
        "core_emit": 0.34,
        "tr": "Sancak 3D",
        "en": "Camelot Crest",
        "file": "Arrow3D_Crest",
    },
    "frost3d": {
        "sdf": sdf_frost3d,
        "base": np.array([0.78, 0.86, 0.95], dtype=np.float32),     # forged mithril / frost silver
        "side": np.array([0.32, 0.42, 0.56], dtype=np.float32),
        "spec": np.array([0.96, 0.99, 1.00], dtype=np.float32),
        "spec_pow": 44.0,
        "spec_str": 1.22,
        "env_str": 0.65,
        "env_tint": np.array([0.82, 0.93, 1.00], dtype=np.float32),
        "core_emit": 0.38,
        "tr": "Buzul 3D",
        "en": "Frost Rune",
        "file": "Arrow3D_Frost",
    },
    "drake3d": {
        "sdf": sdf_drake3d,
        "base": np.array([0.84, 0.54, 0.24], dtype=np.float32),     # deep forged copper-bronze
        "side": np.array([0.42, 0.22, 0.08], dtype=np.float32),
        "spec": np.array([1.00, 0.88, 0.66], dtype=np.float32),
        "spec_pow": 36.0,
        "spec_str": 1.15,
        "env_str": 0.56,
        "env_tint": np.array([1.00, 0.88, 0.72], dtype=np.float32),
        "core_emit": 0.38,
        "tr": "Ejder 3D",
        "en": "Dragon Fang",
        "file": "Arrow3D_Drake",
    },
}
STYLE_ORDER = ["gold3d", "spear3d", "chevron3d", "crystal3d", "obsidian3d", "crest3d", "frost3d", "drake3d"]


# --------------------------------------------------------------------------------------
# Vectorized 3D Raymarcher

def _norm3(v):
    return v / (np.linalg.norm(v, axis=-1, keepdims=True) + 1e-9)


# Studio lights in world space (camera looks toward +Z from +Y/-Z)
L_KEY = _norm3(np.array([-0.40, 0.86, -0.50], dtype=np.float32))
L_RIM = _norm3(np.array([0.60, 0.50, 0.62], dtype=np.float32))
L_FILL = _norm3(np.array([0.52, 0.28, -0.76], dtype=np.float32))


def sample_env(refl, tint):
    """Procedural metallic studio reflection with glossy horizon sheen."""
    ry = refl[..., 1]
    sky = np.clip(ry * 0.85 + 0.22, 0.0, 1.0)[..., None]
    horizon_band = np.exp(-((ry - 0.10) ** 2) / 0.032)[..., None]
    zenith = np.array([1.05, 1.00, 0.92], dtype=np.float32) * tint
    horizon = np.array([0.38, 0.28, 0.16], dtype=np.float32) * tint
    ground = np.array([0.26, 0.20, 0.13], dtype=np.float32) * tint
    col = np.where(ry[..., None] >= 0.0, horizon * (1.0 - sky) + zenith * sky, ground)
    col = col + horizon_band * (np.array([0.52, 0.44, 0.28], dtype=np.float32) * tint)
    return np.clip(col, 0.0, 1.5)


def render_frame(style_key, rel_angle, cell_w, cell_h, ss=2):
    """Renders one true-3D perspective angle (`rel_angle`: 0=ahead/+Z, +pi/2=left/-X, pi=behind/-Z).
    Returns (metal_img, core_img) RGBA PIL images of size (cell_w, cell_h).
    """
    st = STYLES[style_key]
    sdf_fn = st["sdf"]

    w = cell_w * ss
    h = cell_h * ss

    # Dramatic TomTom-style 3D perspective camera: 32.5 deg pitch, 37 deg FOV
    elev = math.radians(32.5)
    cam_dist = 3.48
    cam_pos = np.array([0.0, cam_dist * math.sin(elev), -cam_dist * math.cos(elev)], dtype=np.float32)
    look_at = np.array([0.0, -0.02, 0.0], dtype=np.float32)

    fwd = _norm3(look_at - cam_pos)
    right = _norm3(np.cross(np.array([0.0, 1.0, 0.0], dtype=np.float32), fwd))
    up = np.cross(fwd, right)

    aspect = w / float(h)
    tan_half_fov = math.tan(math.radians(37.0) * 0.5)
    u = ((np.arange(w, dtype=np.float32) + 0.5) / w * 2.0 - 1.0) * aspect * tan_half_fov
    v = (1.0 - (np.arange(h, dtype=np.float32) + 0.5) / h * 2.0) * tan_half_fov
    uu, vv = np.meshgrid(u, v)

    rd = _norm3(
        fwd[None, None, :]
        + uu[..., None] * right[None, None, :]
        + vv[..., None] * up[None, None, :]
    )

    cr = np.float32(math.cos(rel_angle))
    sr = np.float32(math.sin(rel_angle))

    def scene_world(p):
        wx, wy, wz = p[..., 0], p[..., 1], p[..., 2]
        lx = wx * cr + wz * sr
        lz = -wx * sr + wz * cr
        return sdf_fn(lx, wy, lz)

    ro = np.broadcast_to(cam_pos, rd.shape).copy()
    oc_dot_rd = np.sum(ro * rd, axis=-1)
    oc_dot_oc = np.sum(ro * ro, axis=-1)
    rad = np.float32(1.30)
    disc = oc_dot_rd * oc_dot_rd - (oc_dot_oc - rad * rad)
    active_mask = disc > 0.0

    metal_rgba = np.zeros((h, w, 4), dtype=np.float32)
    core_rgba = np.zeros((h, w, 4), dtype=np.float32)

    if not np.any(active_mask):
        empty = Image.new("RGBA", (cell_w, cell_h), (0, 0, 0, 0))
        return empty, empty.copy()

    rd_a = rd[active_mask]
    ro_a = ro[active_mask]
    sqrt_disc = np.sqrt(np.maximum(disc[active_mask], 0.0))
    t_near = np.maximum(-oc_dot_rd[active_mask] - sqrt_disc, 0.1)
    t_far = -oc_dot_rd[active_mask] + sqrt_disc

    t = t_near.copy()
    hit = np.zeros(t.shape, dtype=bool)
    alive = np.ones(t.shape, dtype=bool)

    for _ in range(46):
        if not np.any(alive):
            break
        idx = np.where(alive)[0]
        p = ro_a[idx] + rd_a[idx] * t[idx, None]
        dm, dc = scene_world(p)
        d = np.minimum(dm, dc)
        h_now = d < 0.0016
        hit[idx[h_now]] = True
        alive[idx[h_now]] = False
        step_idx = idx[~h_now]
        t[step_idx] += d[~h_now] * 0.90
        out = t[step_idx] > t_far[step_idx]
        alive[step_idx[out]] = False

    if np.any(hit):
        hp = ro_a[hit] + rd_a[hit] * t[hit, None]
        hv = -rd_a[hit]

        dm0, dc0 = scene_world(hp)
        is_core = dc0 < dm0

        eps = np.float32(0.0026)
        e1 = np.array([eps, -eps, -eps], dtype=np.float32)
        e2 = np.array([-eps, -eps, eps], dtype=np.float32)
        e3 = np.array([-eps, eps, -eps], dtype=np.float32)
        e4 = np.array([eps, eps, eps], dtype=np.float32)

        def d_min(q):
            a, b = scene_world(q)
            return np.minimum(a, b)

        n = (
            e1 * d_min(hp + e1)[:, None]
            + e2 * d_min(hp + e2)[:, None]
            + e3 * d_min(hp + e3)[:, None]
            + e4 * d_min(hp + e4)[:, None]
        )
        n = _norm3(n)

        # 5-tap 3D SDF Ambient Occlusion
        ao = np.ones(hp.shape[0], dtype=np.float32)
        ao_w = np.float32(0.60)
        for step in (0.025, 0.06, 0.11, 0.18, 0.28):
            ds = d_min(hp + n * step)
            ao -= ao_w * np.maximum(step - ds, 0.0) / step
            ao_w *= 0.62
        ao = np.clip(ao, 0.20, 1.0)

        # Soft 3D self-shadow toward Key Light
        sh = np.ones(hp.shape[0], dtype=np.float32)
        st_t = np.full(hp.shape[0], 0.022, dtype=np.float32)
        for _ in range(14):
            ds = d_min(hp + L_KEY[None, :] * st_t[:, None])
            sh = np.minimum(sh, np.clip(7.0 * ds / st_t, 0.16, 1.0))
            st_t += np.clip(ds, 0.018, 0.14)

        ndotl_key = np.maximum(np.sum(n * L_KEY[None, :], axis=-1), 0.0)
        ndotl_rim = np.maximum(np.sum(n * L_RIM[None, :], axis=-1), 0.0)
        ndotl_fill = np.maximum(np.sum(n * L_FILL[None, :], axis=-1), 0.0)

        h_key = _norm3(L_KEY[None, :] + hv)
        h_rim = _norm3(L_RIM[None, :] + hv)
        spec_key = np.power(np.maximum(np.sum(n * h_key, axis=-1), 0.0), st["spec_pow"])
        spec_rim = np.power(np.maximum(np.sum(n * h_rim, axis=-1), 0.0), 16.0)

        refl = 2.0 * np.sum(n * hv, axis=-1, keepdims=True) * n - hv
        env = sample_env(refl, st["env_tint"])
        fresnel = np.power(1.0 - np.clip(np.sum(n * hv, axis=-1), 0.0, 1.0), 2.8)

        # Vertical wall gradient + subtle upper bevel glow
        topness = np.clip(n[:, 1] * 0.88 + 0.22, 0.0, 1.0)[:, None]
        wall_grad = np.clip((hp[:, 1] + 0.21) / 0.42, 0.0, 1.0)[:, None]
        # Subtle warm glint across the vertical thickness
        wall_band = np.exp(-((wall_grad - 0.62) ** 2) / 0.08) * 0.24
        albedo_m = (
            st["side"][None, :] * (0.62 + 0.48 * wall_grad + wall_band) * (1.0 - topness)
            + st["base"][None, :] * topness
        )

        lit_m = (
            albedo_m * (0.28 * ao[:, None] + 0.78 * ndotl_key[:, None] * sh[:, None] + 0.28 * ndotl_fill[:, None] * ao[:, None])
            + albedo_m * env * st["env_str"] * (0.55 + 0.45 * fresnel[:, None]) * ao[:, None]
            + st["spec"][None, :] * (spec_key[:, None] * st["spec_str"] * sh[:, None] + spec_rim[:, None] * 0.48)
        )
        lit_m = np.clip(lit_m / (0.84 + 0.26 * lit_m), 0.0, 1.0)

        # Rich 3D shaded white-silver core (dynamic SetVertexColor in WoW):
        # Smooth depth gradient + deep AO pocket edge + glossy specular highlight!
        depth_grad = np.clip(0.84 + 0.22 * (-hp[:, 2]), 0.65, 1.05)
        core_val = (
            st["core_emit"] * depth_grad
            + (0.62 * ndotl_key * (0.38 + 0.62 * sh) + 0.20 * ndotl_fill) * (0.36 + 0.64 * ao)
            + 0.14 * fresnel
            + 0.46 * spec_key * sh
            + 0.20 * spec_rim
        )
        core_val = np.clip(core_val, 0.22, 1.0)
        lit_c = np.stack([core_val, core_val, core_val], axis=-1)

        hit_ys, hit_xs = np.where(active_mask)
        hy = hit_ys[hit]
        hx = hit_xs[hit]

        m_sel = ~is_core
        c_sel = is_core

        if np.any(m_sel):
            metal_rgba[hy[m_sel], hx[m_sel], :3] = lit_m[m_sel]
            metal_rgba[hy[m_sel], hx[m_sel], 3] = 1.0
        if np.any(c_sel):
            core_rgba[hy[c_sel], hx[c_sel], :3] = lit_c[c_sel]
            core_rgba[hy[c_sel], hx[c_sel], 3] = 1.0

    def to_pil_down(arr):
        if ss > 1:
            f = arr.copy()
            f[..., :3] *= f[..., 3:4]
            f = f.reshape(cell_h, ss, cell_w, ss, 4).mean(axis=(1, 3))
            a = f[..., 3:4]
            rgb = np.where(a > 1e-4, f[..., :3] / np.maximum(a, 1e-4), 0.0)
            out = np.concatenate([np.clip(rgb, 0.0, 1.0), np.clip(a, 0.0, 1.0)], axis=-1)
            return Image.fromarray(np.clip(out * 255.0 + 0.5, 0, 255).astype(np.uint8), "RGBA")
        return Image.fromarray(np.clip(arr * 255.0 + 0.5, 0, 255).astype(np.uint8), "RGBA")

    metal_im = to_pil_down(metal_rgba)
    core_im = to_pil_down(core_rgba)

    comb_a = Image.fromarray(
        np.clip((metal_rgba[..., 3] + core_rgba[..., 3]) * 255.0, 0, 255).astype(np.uint8), "L"
    )
    if ss > 1:
        comb_a = comb_a.resize((cell_w, cell_h), Image.LANCZOS)
    sh_a = comb_a.filter(ImageFilter.GaussianBlur(1.8))
    sh_layer = Image.new("RGBA", (cell_w, cell_h), (0, 0, 0, 0))
    sh_layer.paste((6, 4, 3, 255), (0, 2), sh_a.point(lambda v: int(v * 0.64)))
    # Keep a guaranteed 1px transparent gutter around each sprite cell so bilinear filtering never bleeds
    sh_px = sh_layer.load()
    for gx in range(cell_w):
        sh_px[gx, 0] = (0, 0, 0, 0)
        sh_px[gx, cell_h - 1] = (0, 0, 0, 0)
    for gy in range(cell_h):
        sh_px[0, gy] = (0, 0, 0, 0)
        sh_px[cell_w - 1, gy] = (0, 0, 0, 0)

    cb_col = tuple(int(c * 95) for c in st["side"]) + (255,)
    core_back = Image.new("RGBA", (cell_w, cell_h), (0, 0, 0, 0))
    core_back.paste(cb_col, (0, 0), core_im.split()[3])
    metal_final = Image.alpha_composite(sh_layer, core_back)
    metal_final = Image.alpha_composite(metal_final, metal_im)
    return metal_final, core_im


def composite_tinted(metal_im, core_im, rgb):
    """Simulates WoW rendering `metal_im` underneath `core_im:SetVertexColor(r,g,b)`."""
    r, g, b, a = core_im.split()
    tinted = Image.merge(
        "RGBA",
        (
            r.point(lambda v: int(v * rgb[0])),
            g.point(lambda v: int(v * rgb[1])),
            b.point(lambda v: int(v * rgb[2])),
            a,
        ),
    )
    return Image.alpha_composite(metal_im, tinted)


def heading_color(rel):
    a = abs(rel)
    if a <= 0.30:
        return (0.20, 0.94, 0.44)
    if a <= 1.40:
        t = (a - 0.30) / 1.10
        return (0.20 + 0.80 * t, 0.94 - 0.14 * t, 0.44 - 0.26 * t)
    if a <= 2.30:
        t = (a - 1.40) / 0.90
        return (1.00 - 0.02 * t, 0.80 - 0.54 * t, 0.18 + 0.02 * t)
    return (0.96, 0.24, 0.20)


def build_showcase():
    """Renders all 8 true-3D styles at 5 signature angles on Durotar/Tanaris-style dark & warm rows."""
    t0 = time.time()
    cell_w, cell_h = 96, 70
    angles = [
        (0.0,               "0° İleri"),
        (-math.pi * 0.25,   "45° Sağ"),
        (-math.pi * 0.50,   "90° Yan"),
        (math.pi * 0.75,    "135° Geri-Sol"),
        (math.pi,           "180° Geri"),
    ]
    pad_x = 14
    label_w = 142
    header_h = 36
    row_h = cell_h + 16
    total_w = label_w + len(angles) * (cell_w + pad_x) + 18
    total_h = header_h + len(STYLE_ORDER) * row_h + 18

    sheet = Image.new("RGBA", (total_w, total_h), (38, 28, 22, 255))
    draw = ImageDraw.Draw(sheet)
    for y in range(total_h):
        k = y / float(max(1, total_h - 1))
        draw.line([(0, y), (total_w, y)], fill=(int(40 + 18 * k), int(29 + 11 * k), int(23 + 7 * k), 255))

    try:
        font_hdr = ImageFont.truetype(r"C:\Windows\Fonts\segoeuib.ttf", 14)
        font_lbl = ImageFont.truetype(r"C:\Windows\Fonts\segoeuib.ttf", 13)
        font_sub = ImageFont.truetype(r"C:\Windows\Fonts\segoeui.ttf", 11)
    except Exception:
        font_hdr = font_lbl = font_sub = ImageFont.load_default()

    for ci, (_, title) in enumerate(angles):
        cx = label_w + ci * (cell_w + pad_x) + cell_w // 2
        draw.text((cx, 18), title, fill=(242, 214, 138, 255), font=font_hdr, anchor="mm")

    for ri, sk in enumerate(STYLE_ORDER):
        st = STYLES[sk]
        y0 = header_h + ri * row_h
        if ri % 2 == 1:
            draw.rectangle([8, y0, total_w - 8, y0 + row_h - 4], fill=(66, 49, 36, 155))
        draw.text((16, y0 + row_h // 2 - 9), f"{ri + 1}. {st['tr']}", fill=(255, 222, 118, 255), font=font_lbl)
        draw.text((16, y0 + row_h // 2 + 8), st["en"], fill=(202, 190, 174, 255), font=font_sub)

        for ci, (ang, _) in enumerate(angles):
            metal, core = render_frame(sk, ang, cell_w, cell_h, ss=2)
            comp = composite_tinted(metal, core, heading_color(ang))
            x0 = label_w + ci * (cell_w + pad_x)
            sheet.alpha_composite(comp, (x0, y0 + 5))

    out_path = os.path.join(PREVIEW_DIR, "arrows_3d_showcase.png")
    os.makedirs(PREVIEW_DIR, exist_ok=True)
    sheet.save(out_path)
    print(f"ok: saved {out_path} ({total_w}x{total_h}) in {time.time() - t0:.1f}s")


def build_atlas(style_key, cols=8, rows=11, cell_w=64, cell_h=46, tex_w=512, tex_h=512, ss=3):
    """Builds pixel-aligned 512x512 (8x11 = 88 angles, 64x46 px/cell, 4.09 deg/step) TGA pair."""
    t0 = time.time()
    n_frames = cols * rows
    body_atlas = Image.new("RGBA", (tex_w, tex_h), (0, 0, 0, 0))
    core_atlas = Image.new("RGBA", (tex_w, tex_h), (0, 0, 0, 0))

    for idx in range(n_frames):
        rel = (idx / float(n_frames)) * (2.0 * math.pi)
        metal, core = render_frame(style_key, rel, cell_w, cell_h, ss=ss)
        cx = (idx % cols) * cell_w
        cy = (idx // cols) * cell_h
        body_atlas.paste(metal, (cx, cy))
        core_atlas.paste(core, (cx, cy))

    base = STYLES[style_key]["file"]
    write_tga(os.path.join(OUT_DIR, f"{base}.tga"), body_atlas)
    write_tga(os.path.join(OUT_DIR, f"{base}_Core.tga"), core_atlas)
    print(f"ok: {base}.tga + {base}_Core.tga ({n_frames} frames @ {cell_w}x{cell_h} in {tex_w}x{tex_h}) in {time.time() - t0:.1f}s")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--preview", action="store_true", help="Render 8-style x 5-angle showcase PNG")
    ap.add_argument("--build", nargs="+", choices=STYLE_ORDER, help="Build selected 3D arrow atlas(es)")
    ap.add_argument("--build-all", action="store_true", help="Build all 8 3D arrow atlases")
    args = ap.parse_args()

    if args.preview or (not args.build and not args.build_all):
        build_showcase()
    if args.build_all:
        for sk in STYLE_ORDER:
            build_atlas(sk)
    elif args.build:
        for sk in args.build:
            build_atlas(sk)


if __name__ == "__main__":
    main()
