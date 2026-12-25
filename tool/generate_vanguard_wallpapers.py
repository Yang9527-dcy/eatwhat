"""Original avant-garde wallpaper collection for 日尝 · Daily Taste.

Six art-directed pairs (day + night), drawn from scratch with NumPy, Pillow
and a tiny analytic ray-marcher for the liquid-chrome sculpture:

  editorial  字场  — a monumental cropped serif glyph on gallery paper
  chrome     液铬  — a tilted liquid-metal torus in a coloured studio
  construct  朱盘  — hard-edge colour fields: paper, cobalt, vermilion
  acid       酸环  — an acid-green optical ring record
  drape      棋盘  — a distorted checker fabric in perspective waves
  monolith   玄石  — a raw architectural slab with a copper / ember fissure

Nothing is downloaded or traced from existing artwork. Run with Python 3.10+,
NumPy and Pillow; fonts are the project's own OFL Manrope / Noto Serif SC.
"""

from __future__ import annotations

import math
import sys
from pathlib import Path
from typing import Sequence

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "assets" / "wallpapers"
PREVIEWS = ROOT / "artifacts" / "wallpaper_previews"
FONTS = ROOT / "assets" / "fonts"
W, H = 1080, 2400
YY, XX = np.mgrid[0:H, 0:W].astype(np.float32)
U = XX / (W - 1)
V = YY / (H - 1)


def rgb(value: str) -> np.ndarray:
    value = value.lstrip("#")
    return np.array([int(value[i : i + 2], 16) for i in (0, 2, 4)], dtype=np.float32) / 255.0


def sstep(a: float, b: float, x: np.ndarray | float) -> np.ndarray:
    t = np.clip((x - a) / (b - a), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def mix(a: np.ndarray, b: np.ndarray, t: np.ndarray | float) -> np.ndarray:
    if np.ndim(t) == 2:
        t = t[..., None]
    return a * (1.0 - t) + b * t


def canvas(stops: Sequence[tuple[float, str]]) -> np.ndarray:
    rows = np.zeros((H, 3), dtype=np.float32)
    for i in range(len(stops) - 1):
        t0, c0 = stops[i]
        t1, c1 = stops[i + 1]
        sel = (V[:, 0] >= t0) & (V[:, 0] <= t1)
        u = ((V[sel, 0] - t0) / (t1 - t0))[:, None]
        rows[sel] = rgb(c0) * (1.0 - u) + rgb(c1) * u
    return np.repeat(rows[:, None, :], W, axis=1).astype(np.float32)


def glow(arr: np.ndarray, cx: float, cy: float, radius: float, color: str, strength: float, additive: bool = False) -> None:
    g = np.exp(-(((XX - cx * W) ** 2 + (YY - cy * H) ** 2) / (2.0 * radius * radius))).astype(np.float32)
    c = rgb(color)
    if additive:
        arr += c * (g * strength)[..., None]
    else:
        arr *= 1.0 - g[..., None] * strength
        arr += c * g[..., None] * strength


def composite(arr: np.ndarray, layer: Image.Image) -> None:
    rgba = np.asarray(layer.convert("RGBA"), dtype=np.float32) / 255.0
    a = rgba[..., 3:4]
    arr[:] = arr * (1.0 - a) + rgba[..., :3] * a


def text_layer(text: str, font_path: Path, size: int, xy: tuple[int, int], fill: tuple[int, int, int, int], weight: str | None = None) -> Image.Image:
    layer = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    font = ImageFont.truetype(str(font_path), size)
    if weight is not None:
        font.set_variation_by_name(weight)
    ImageDraw.Draw(layer).text(xy, text, font=font, fill=fill)
    return layer


def finish(arr: np.ndarray, name: str, grain: float = 0.006, vignette: float = 0.0) -> None:
    arr = np.clip(arr, 0.0, 1.0)
    if vignette > 0:
        nx = (XX - W * 0.5) / (W * 0.64)
        ny = (YY - H * 0.48) / (H * 0.70)
        v = np.clip((nx * nx + ny * ny - 0.50) * vignette, 0.0, 1.0)
        arr *= 1.0 - v[..., None]
    rng = np.random.default_rng(20261225)
    noise = rng.normal(0.0, grain, (H, W, 1)).astype(np.float32)
    arr = np.clip(arr + noise * (0.55 + 0.45 * arr.mean(axis=2, keepdims=True)), 0.0, 1.0)
    out = Image.fromarray(np.uint8(arr * 255.0 + 0.5), "RGB")
    out.save(OUT / name, "WEBP", quality=94, method=6)
    PREVIEWS.mkdir(parents=True, exist_ok=True)
    out.resize((540, 1200), Image.Resampling.LANCZOS).save(PREVIEWS / name.replace(".webp", "_preview.jpg"), "JPEG", quality=93)


# ───────────────────────────── 01 · 字场 EDITORIAL ─────────────────────────────

def editorial_day() -> None:
    arr = canvas([(0.0, "#F7F3EB"), (0.42, "#F1EBDD"), (1.0, "#E7DDCC")])
    glow(arr, 0.22, 0.15, 560, "#FFFDF6", 0.46)
    glow(arr, 0.86, 0.86, 480, "#D9C6AE", 0.18)
    glyph = text_layer("食", FONTS / "NotoSerifSC-VF.ttf", 1560, (-178, 700), (21, 19, 18, 255), "Black")
    composite(arr, glyph)
    # One vermilion sun-dot: the only saturated mark on the page.
    layer = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    d.ellipse((783, 363, 827, 407), fill=(228, 71, 41, 255))
    composite(arr, layer)
    finish(arr, "editorial_day.webp", grain=0.006)


def editorial_night() -> None:
    arr = canvas([(0.0, "#131214"), (0.46, "#0E0E11"), (1.0, "#090A0D")])
    glow(arr, 0.78, 0.18, 470, "#3A3140", 0.30)
    glow(arr, 0.25, 0.64, 430, "#172431", 0.30)
    glyph = text_layer("食", FONTS / "NotoSerifSC-VF.ttf", 1560, (-178, 700), (239, 231, 216, 248), "Black")
    composite(arr, glyph)
    layer = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    d.ellipse((783, 363, 827, 407), fill=(255, 103, 68, 255))
    composite(arr, layer)
    finish(arr, "editorial_night.webp", grain=0.007, vignette=0.11)


# ───────────────────────────── 02 · 朱盘 CONSTRUCT ─────────────────────────────

def construct_pair(night: bool) -> np.ndarray:
    if night:
        arr = canvas([(0.0, "#0E1016"), (0.55, "#121218"), (1.0, "#090B10")])
    else:
        arr = canvas([(0.0, "#F3EEE4"), (0.55, "#EEE5D5"), (1.0, "#E4D8C5")])
    # Right-hand colour field with a ruled, print-like edge.
    edge = 0.742
    band = sstep(edge - 0.0008, edge + 0.0008, U)
    band_color = np.array((0.0, 0.0, 0.0), dtype=np.float32)
    if night:
        # Cobalt night field, slightly lit from above.
        t = np.clip((V - 0.0) / 1.0, 0, 1)
        band_color = mix(rgb("#102FBD")[None, None, :].repeat(H, 0), rgb("#08155C")[None, None, :].repeat(H, 0), t)
        band_color = rgb("#102FBD") * (1.0 - t[..., None]) + rgb("#081550") * t[..., None]
    else:
        t = np.clip(V, 0, 1)
        band_color = rgb("#2048DB") * (1.0 - t[..., None] * 0.18)
    arr = mix(arr, band_color, band)
    # Vermilion / cadmium disc straddles the colour boundary.
    cx, cy, radius = 0.735 * W, 0.522 * H, 0.348 * W
    d = np.sqrt((XX - cx) ** 2 + (YY - cy) ** 2)
    cov = np.clip(radius - d + 0.5, 0.0, 1.0)
    if night:
        col = rgb("#FF5B32")[None, None, :].copy()
    else:
        col = rgb("#EC4B2B")[None, None, :].copy()
    arr = arr * (1.0 - cov[..., None]) + col * cov[..., None]
    # A fine dark register line at the footer; reads as print furniture.
    line_cov = sstep(0.5, 0.0, np.abs(XX - 116.0)) * 0.7
    line_color = rgb("#EC5B39") if night else rgb("#17171A")
    arr = arr * (1.0 - line_cov[..., None]) + line_color * line_cov[..., None]
    return arr


def construct_day() -> None:
    finish(construct_pair(False), "construct_day.webp", grain=0.006)


def construct_night() -> None:
    finish(construct_pair(True), "construct_night.webp", grain=0.007, vignette=0.10)


# ───────────────────────────── 03 · 酸环 ACID ─────────────────────────────

def acid_day() -> None:
    arr = canvas([(0.0, "#E9FB63"), (0.44, "#DDF548"), (1.0, "#C5EB37")])
    glow(arr, 0.18, 0.14, 520, "#F6FF9C", 0.28)
    cx, cy, radius = 0.665 * W, 0.545 * H, 0.405 * W
    dx, dy = XX - cx, YY - cy
    d = np.sqrt(dx * dx + dy * dy)
    cov = np.clip(radius - d + 0.5, 0.0, 1.0)
    disc = rgb("#0C0F0A")[None, None, :].copy()
    arr = arr * (1.0 - cov[..., None]) + disc * cov[..., None]
    # Optical record: bright acid rings narrowing toward the rim.
    pitch = 23.5
    phase = d / pitch
    frac = phase - np.floor(phase)
    ring = sstep(0.50, 0.57, frac) * (1.0 - sstep(0.86, 0.93, frac))
    inside = np.clip(radius - 4.0 - d, 0.0, 1.0)
    ring_col = rgb("#DAFA4D")
    # Subtle warm-to-cool travel across the grooves.
    tint = np.clip((dx + radius) / (2 * radius), 0.0, 1.0)
    ring_col = rgb("#E7FF68")[None, None, :] * (1 - tint[..., None]) + rgb("#B7F02F")[None, None, :] * tint[..., None]
    alpha = (ring * inside * 0.94)[..., None]
    arr = arr * (1 - alpha) + ring_col * alpha
    finish(arr, "acid_day.webp", grain=0.0045)


def acid_night() -> None:
    arr = canvas([(0.0, "#080B08"), (0.50, "#0B100B"), (1.0, "#070907")])
    cx, cy, radius = 0.665 * W, 0.545 * H, 0.405 * W
    dx, dy = XX - cx, YY - cy
    d = np.sqrt(dx * dx + dy * dy)
    # Soft chartreuse bloom behind the black medallion.
    halo = np.exp(-(((d - radius * 0.96) / (radius * 0.18)) ** 2)).astype(np.float32)
    arr += rgb("#B9F02E") * (halo * 0.14)[..., None]
    cov = np.clip(radius - d + 0.5, 0.0, 1.0)
    arr = arr * (1 - cov[..., None]) + rgb("#0D130C") * cov[..., None]
    pitch = 23.5
    frac = d / pitch - np.floor(d / pitch)
    ring = sstep(0.50, 0.57, frac) * (1.0 - sstep(0.86, 0.93, frac))
    inside = np.clip(radius - 4.0 - d, 0.0, 1.0)
    alpha = (ring * inside)[..., None]
    tint = np.clip((dx + radius) / (2 * radius), 0.0, 1.0)
    neon = rgb("#DCFF58")[None, None, :] * (1 - tint[..., None] * 0.46) + rgb("#A3FF4A")[None, None, :] * tint[..., None] * 0.46
    arr = arr * (1 - alpha) + neon * alpha
    finish(arr, "acid_night.webp", grain=0.006, vignette=0.16)


# ───────────────────────────── 04 · 玄石 MONOLITH ─────────────────────────────

def monolith_pair(night: bool) -> np.ndarray:
    if night:
        arr = canvas([(0.0, "#0B0E14"), (0.48, "#10141D"), (1.0, "#07090D")])
        glow(arr, 0.14, 0.25, 480, "#233D63", 0.35)
    else:
        arr = canvas([(0.0, "#E2DBD0"), (0.42, "#D4CBBE"), (1.0, "#BFB5A8")])
        glow(arr, 0.12, 0.16, 540, "#FBF6EB", 0.42)
    # Cast shadow, long and soft toward the left.
    shadow = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    ds = ImageDraw.Draw(shadow)
    if night:
        ds.polygon([(575, 220), (878, 220), (878, 2090), (318, 2260), (195, 1930)], fill=(0, 0, 0, 165))
    else:
        ds.polygon([(575, 220), (878, 220), (878, 2090), (333, 2280), (150, 1900)], fill=(42, 37, 34, 92))
    shadow = shadow.filter(ImageFilter.GaussianBlur(60 if night else 54))
    composite(arr, shadow)
    x0, x1, top, bottom = 585.0, 873.0, 196.0, 2245.0
    xcov = np.clip(XX - x0 + 0.5, 0.0, 1.0) * np.clip(x1 - XX + 0.5, 0.0, 1.0)
    ycov = np.clip(YY - top + 0.5, 0.0, 1.0)
    slab = xcov * ycov
    t = np.clip((XX - x0) / (x1 - x0), 0.0, 1.0)
    if night:
        col = rgb("#303642")[None, None, :] * (1 - t[..., None]) + rgb("#07090C")[None, None, :] * t[..., None]
        # Cold rim light on the lit bevel.
        rim = np.exp(-(((XX - x0 - 3) / 4.0) ** 2)) * ycov * 0.75
        col += rgb("#86B7E8") * rim[..., None]
    else:
        col = rgb("#F1E8DB")[None, None, :] * (1 - t[..., None]) + rgb("#EFE4D4")[None, None, :] * t[..., None]
        col = mix(col, rgb("#9C948C")[None, None, :], sstep(0.10, 0.42, t))
        col = mix(col, rgb("#4849A0") * 0 + rgb("#444753")[None, None, :], sstep(0.42, 1.0, t) * 0.94)
        rim = np.exp(-(((XX - x0 - 2) / 2.8) ** 2)) * ycov * 0.55
        col += rgb("#FFFFFF") * rim[..., None]
    # Fine stone mottling, stronger on the shaded half.
    rng = np.random.default_rng(194)
    mott = rng.normal(0, 1, (H // 5, W // 5)).astype(np.float32)
    mott_img = Image.fromarray(np.uint8(np.clip(mott * 28 + 128, 0, 255)), "L").resize((W, H), Image.Resampling.BICUBIC)
    mottf = (np.asarray(mott_img, dtype=np.float32) - 128.0) / 128.0
    col *= 1.0 + mottf[..., None] * (0.085 if night else 0.06) * (0.35 + t[..., None] * 0.65)
    arr = arr * (1 - slab[..., None]) + col * slab[..., None]
    # Copper / ember fissure inset in the slab.
    fx = 691.0
    fy0, fy1 = 382.0, 1880.0
    fdx = np.abs(XX - fx)
    slit = np.exp(-((fdx / 2.2) ** 2)) * sstep(fy0 - 20, fy0 + 38, YY) * (1 - sstep(fy1 - 24, fy1 + 10, YY))
    core = np.exp(-((fdx / 0.95) ** 2)) * sstep(fy0, fy0 + 12, YY) * (1 - sstep(fy1 - 8, fy1, YY))
    if night:
        b = np.exp(-(((XX - fx) / 14.0) ** 2)) * sstep(fy0 - 40, fy0 + 60, YY) * (1 - sstep(fy1 - 80, fy1 + 10, YY))
        arr += rgb("#FF812E") * (b * 0.25)[..., None]
        arr += rgb("#FFB05A") * (slit * 0.74)[..., None]
        arr += rgb("#FFE7BD") * (core * 0.60)[..., None]
    else:
        arr = arr * (1 - slit[..., None] * 0.66) + rgb("#B7643E") * slit[..., None] * 0.66
        arr = arr * (1 - core[..., None] * 0.28) + rgb("#ECB88D") * core[..., None] * 0.28
    return arr


def monolith_day() -> None:
    finish(monolith_pair(False), "monolith_day.webp", grain=0.008)


def monolith_night() -> None:
    finish(monolith_pair(True), "monolith_night.webp", grain=0.008, vignette=0.18)


# ───────────────────────────── 05 · 棋盘 DRAPE ─────────────────────────────

def drape_pair(night: bool) -> np.ndarray:
    # A checkerboard mapped through a smooth, asymmetric wave — fabric under
    # tension rather than a flat board. Colours are only two inks plus one accent.
    if night:
        ink_a, ink_b = rgb("#09090C"), rgb("#24232F")
        accent = rgb("#FF4D2E")
        bg = rgb("#09090C")
    else:
        # Tonal daytime drape: warm ivory and mushroom-taupe inks keep the
        # editorial section labels dark-on-light and let frosted glass stay calm.
        ink_a, ink_b = rgb("#F4EADA"), rgb("#A79788")
        accent = rgb("#F04B2E")
        bg = rgb("#ECE4D4")
    # Only the lower "drape" carries the checker; the upper field is calm for type.
    top = 0.335
    # Smooth curtain waves.
    shift_x = 0.08 * np.sin(V * math.pi * 2.0 * 1.18 + 0.5) + 0.035 * np.sin(V * math.pi * 2.0 * 2.4 + 0.9)
    shift_y = 0.062 * np.sin(U * math.pi * 2.0 * 1.5 + V * 5.4) + 0.024 * np.sin(U * math.pi * 2.0 * 2.9 - V * 4.3 + 0.8)
    u = U + shift_x
    v = V * 1.04 + shift_y + 0.08 * (U - 0.5) ** 2
    cell_u, cell_v = 0.118, 0.106
    fu, fv = u / cell_u, v / cell_v
    # Anti-aliased analytic squares using the distance to integer lines.
    du = np.abs(fu - np.floor(fu) - 0.5)
    dv = np.abs(fv - np.floor(fv) - 0.5)
    width_u = 3.2 / (cell_u * W)
    width_v = 3.2 / (cell_v * H)
    parity = (np.floor(fu) + np.floor(fv)).astype(np.int32) & 1
    color = np.where((parity == 0)[..., None], ink_a[None, None, :], ink_b[None, None, :]).astype(np.float32)
    # Edge AA.
    aa = np.clip((0.5 - du) / width_u, 0.0, 1.0) * np.clip((0.5 - dv) / width_v, 0.0, 1.0)
    # Fold shading: light rolls across the cloth.
    if night:
        light = 0.80 + 0.20 * (0.5 + 0.5 * np.cos(V * 2 * math.pi * 2.2 + U * 4.2 + 0.9))
    else:
        light = 0.87 + 0.13 * (0.5 + 0.5 * np.cos(V * 2 * math.pi * 2.2 + U * 4.2 + 0.9))
    color *= light[..., None]
    # A single accent red square woven into the drape.
    iu, iv = np.floor(fu).astype(np.int32), np.floor(fv).astype(np.int32)
    accent_cell = (iu == 3) & (iv == 8)
    color[accent_cell] = accent * light[accent_cell, None]
    # Top fade into calm paper / ink; drape begins with a curved hem.
    hem = top + 0.05 * np.sin(U * math.pi * 1.65 + 0.2) + 0.025 * np.sin(U * math.pi * 3.4)
    cov = sstep(-0.001, 0.002, V - hem)
    arr = np.repeat(bg[None, None, :], H, axis=0).repeat(W, axis=1).astype(np.float32)
    if night:
        glow(arr, 0.2, 0.15, 430, "#251C38", 0.52)
    else:
        glow(arr, 0.22, 0.16, 500, "#FBF5EA", 0.40)
    arr = arr * (1 - cov[..., None]) + color * cov[..., None]
    # Shallow top sheen / bottom plinth gradient to keep it photographic.
    arr *= (1.0 - 0.18 * sstep(0.82, 1.0, V))[..., None]
    return arr


def drape_day() -> None:
    finish(drape_pair(False), "drape_day.webp", grain=0.006)


def drape_night() -> None:
    finish(drape_pair(True), "drape_night.webp", grain=0.0065, vignette=0.12)


# ───────────────────────────── 06 · 液铬 CHROME ─────────────────────────────

_CHROME: dict[str, np.ndarray] | None = None


def _rotation(rx: float, ry: float, rz: float) -> np.ndarray:
    cx, sx = math.cos(rx), math.sin(rx)
    cy, sy = math.cos(ry), math.sin(ry)
    cz, sz = math.cos(rz), math.sin(rz)
    mx = np.array([[1, 0, 0], [0, cx, -sx], [0, sx, cx]], dtype=np.float32)
    my = np.array([[cy, 0, sy], [0, 1, 0], [-sy, 0, cy]], dtype=np.float32)
    mz = np.array([[cz, -sz, 0], [sz, cz, 0], [0, 0, 1]], dtype=np.float32)
    return mz @ my @ mx


def _chrome_geometry() -> dict[str, np.ndarray]:
    """Orthographic ray-march of a tilted, thick liquid-chrome torus.

    Only the bounding square is evaluated (about 1M pixels), in row chunks so
    the working set stays cache-friendly and memory-light.
    """
    global _CHROME
    if _CHROME is not None:
        return _CHROME
    scale, cx, cy = 346.0, 648.0, 1170.0
    major, minor = 1.0, 0.385
    rot = _rotation(0.99, 0.33, -0.44)
    x0, x1, y0, y1 = 128, 1080, 648, 1690
    rh, rw = y1 - y0, x1 - x0
    hit = np.zeros((rh, rw), dtype=bool)
    normals = np.zeros((rh, rw, 3), dtype=np.float32)
    depth = np.zeros((rh, rw), dtype=np.float32)
    xs = ((np.arange(x0, x1, dtype=np.float32) - cx) / scale)
    d_world = np.array([0.0, 0.0, 1.0], dtype=np.float32)
    d_obj = rot.T @ d_world
    for row0 in range(0, rh, 48):
        row1 = min(rh, row0 + 48)
        ys = ((cy - np.arange(y0 + row0, y0 + row1, dtype=np.float32)) / scale)
        gx, gy = np.meshgrid(xs, ys)
        ro_x, ro_y, ro_z = gx, gy, np.full_like(gx, -3.8)
        # Rotate ray origin into object space.
        ox = rot[0, 0] * ro_x + rot[1, 0] * ro_y + rot[2, 0] * ro_z
        oy = rot[0, 1] * ro_x + rot[1, 1] * ro_y + rot[2, 1] * ro_z
        oz = rot[0, 2] * ro_x + rot[1, 2] * ro_y + rot[2, 2] * ro_z
        t = np.full(gx.shape, 2.25, dtype=np.float32)
        active = np.ones(gx.shape, dtype=bool)
        for _ in range(72):
            px = ox + t * d_obj[0]
            py = oy + t * d_obj[1]
            pz = oz + t * d_obj[2]
            rho = np.sqrt(px * px + py * py)
            q = rho - major
            sd = np.sqrt(q * q + pz * pz) - minor
            close = (sd < 0.0014) & active
            active &= ~close
            t = np.where(active, t + np.maximum(sd * 0.9, 0.0007), t)
            active &= t < 7.2
            if not active.any():
                break
        px = ox + t * d_obj[0]
        py = oy + t * d_obj[1]
        pz = oz + t * d_obj[2]
        rho = np.sqrt(px * px + py * py)
        q = rho - major
        sd = np.sqrt(q * q + pz * pz) - minor
        good = sd < 0.003
        nx, ny, nz = (q * px / rho) / minor, (q * py / rho) / minor, pz / minor
        nlen = np.sqrt(nx * nx + ny * ny + nz * nz) + 1e-8
        nx, ny, nz = nx / nlen, ny / nlen, nz / nlen
        wx = rot[0, 0] * nx + rot[0, 1] * ny + rot[0, 2] * nz
        wy = rot[1, 0] * nx + rot[1, 1] * ny + rot[1, 2] * nz
        wz = rot[2, 0] * nx + rot[2, 1] * ny + rot[2, 2] * nz
        hit[row0:row1] = good
        normals[row0:row1, :, 0] = np.where(good, wx, 0)
        normals[row0:row1, :, 1] = np.where(good, wy, 0)
        normals[row0:row1, :, 2] = np.where(good, wz, 0)
        depth[row0:row1] = np.where(good, t, 0)
    _CHROME = {"hit": hit, "normals": normals, "depth": depth, "box": np.array([x0, x1, y0, y1])}
    return _CHROME


def _lobe(r: np.ndarray, dx: float, dy: float, dz: float, power: float) -> np.ndarray:
    n = math.sqrt(dx * dx + dy * dy + dz * dz)
    return np.clip((r[..., 0] * dx + r[..., 1] * dy + r[..., 2] * dz) / n, 0.0, 1.0) ** power


def _chrome_shade(night: bool) -> np.ndarray:
    geo = _chrome_geometry()
    x0, x1, y0, y1 = geo["box"]
    n = geo["normals"]
    # Camera ray d=(0,0,1), reflection of d about normal n.
    dn = n[..., 2]
    r = np.stack([-2.0 * dn * n[..., 0], -2.0 * dn * n[..., 1], 1.0 - 2.0 * dn * n[..., 2]], axis=2).astype(np.float32)
    ry = r[..., 1]
    col = np.zeros((*ry.shape, 3), dtype=np.float32)
    if not night:
        # A high-contrast studio: obsidian-violet floor, ultramarine horizon,
        # then a hard band of cold white studio light overhead.
        below = sstep(-0.90, -0.04, ry)
        low = mix(rgb("#03030B")[None, None, :], rgb("#2B115D")[None, None, :], below)
        sky = mix(rgb("#04061A")[None, None, :], rgb("#1537B4")[None, None, :], sstep(0.0, 0.32, ry))
        high = mix(sky, rgb("#738CBF")[None, None, :], sstep(0.42, 0.98, ry))
        col = np.where((ry < 0.0)[..., None], low, high).astype(np.float32)
        col += rgb("#FFFFFF") * (np.exp(-(((ry - 0.47) / 0.055) ** 2)) * 0.64)[..., None]
        col += rgb("#FF5CAB") * (np.exp(-(((ry + 0.30) / 0.085) ** 2)) * 0.48)[..., None]
        col += rgb("#FF62B5") * (_lobe(r, 0.72, 0.08, 0.69, 19) * 1.28)[..., None]
        col += rgb("#20DEFF") * (_lobe(r, -0.78, 0.06, 0.62, 17) * 1.05)[..., None]
        col += rgb("#FFD09A") * (_lobe(r, 0.18, 0.69, 0.70, 24) * 1.12)[..., None]
        col += rgb("#BDFF48") * (_lobe(r, 0.45, -0.55, 0.70, 15) * 0.68)[..., None]
        col += rgb("#FFFFFF") * (_lobe(r, -0.38, 0.52, 0.76, 86) * 2.75)[..., None]
        # Mirror-like grazing edge throws violet and ice.
        fres = (1.0 - np.clip(n[..., 2], 0.0, 1.0)) ** 2.1
        col += rgb("#A7BFFF") * (fres * 0.52)[..., None]
    else:
        below = sstep(-0.94, -0.02, ry)
        low = mix(rgb("#010104")[None, None, :], rgb("#190C40")[None, None, :], below)
        high = mix(rgb("#020310")[None, None, :], rgb("#20178D")[None, None, :], sstep(0.02, 0.46, ry))
        high = mix(high, rgb("#5869C9")[None, None, :], sstep(0.66, 1.0, ry))
        col = np.where((ry < 0.0)[..., None], low, high).astype(np.float32)
        col += rgb("#FFFFFF") * (np.exp(-(((ry - 0.38) / 0.040) ** 2)) * 0.36)[..., None]
        col += rgb("#FF1C9B") * (_lobe(r, -0.68, 0.15, 0.72, 34) * 2.40)[..., None]
        col += rgb("#16E9FF") * (_lobe(r, 0.72, -0.02, 0.69, 33) * 2.15)[..., None]
        col += rgb("#6F4DFF") * (_lobe(r, 0.06, 0.66, 0.75, 26) * 1.45)[..., None]
        col += rgb("#DFF4FF") * (_lobe(r, -0.30, 0.52, 0.80, 96) * 3.15)[..., None]
        col += rgb("#FFD27D") * (_lobe(r, 0.46, -0.55, 0.70, 22) * 0.92)[..., None]
        fres = (1.0 - np.clip(n[..., 2], 0.0, 1.0)) ** 1.8
        col += rgb("#587CFF") * (fres * 0.58)[..., None]
    # Filmic compression keeps bright softboxes white-hot without flattening the dark studio bands.
    col = 1.0 - np.exp(-col * (1.12 if night else 1.20))
    return np.clip(col, 0.0, 1.0)


def _chrome_layer(night: bool) -> Image.Image:
    geo = _chrome_geometry()
    x0, x1, y0, y1 = [int(v) for v in geo["box"]]
    rgbm = _chrome_shade(night)
    alpha = (geo["hit"].astype(np.float32) * 255.0)
    rgba = np.zeros((H, W, 4), dtype=np.uint8)
    rgba[y0:y1, x0:x1, :3] = np.uint8(rgbm * 255.0 + 0.5)
    rgba[y0:y1, x0:x1, 3] = np.uint8(alpha + 0.5)
    layer = Image.fromarray(rgba, "RGBA")
    # Small optical feather so the silhouette melts into the studio instead of stair-stepping.
    r, g, b, a = layer.split()
    a = a.filter(ImageFilter.GaussianBlur(0.55))
    return Image.merge("RGBA", (r, g, b, a))


def _chrome_backdrop(night: bool, layer: Image.Image) -> np.ndarray:
    if night:
        arr = canvas([(0.0, "#070914"), (0.36, "#0C0D20"), (0.66, "#0A0A18"), (1.0, "#06070E")])
        glow(arr, 0.80, 0.28, 390, "#155C9E", 0.38, additive=True)
        glow(arr, 0.15, 0.67, 420, "#722273", 0.27, additive=True)
        glow(arr, 0.48, 0.50, 490, "#243B95", 0.23, additive=True)
    else:
        arr = canvas([(0.0, "#F1F2F8"), (0.37, "#EAE8F4"), (0.67, "#ECE3ED"), (1.0, "#F4EBE6")])
        glow(arr, 0.82, 0.30, 380, "#B6D8FF", 0.34)
        glow(arr, 0.16, 0.64, 430, "#F7C4DE", 0.33)
        glow(arr, 0.46, 0.49, 500, "#FBF6FF", 0.33)
    # Atmospheric bloom / drop shadow from the silhouette itself.
    alpha = layer.getchannel("A")
    if night:
        glowmask = alpha.filter(ImageFilter.GaussianBlur(54))
        g = np.asarray(glowmask, dtype=np.float32) / 255.0
        arr += (rgb("#5869FF")[None, None, :] * 0.24 + rgb("#24C9FF")[None, None, :] * 0.10) * g[..., None]
    else:
        sh = alpha.filter(ImageFilter.GaussianBlur(36))
        shifted = Image.new("L", (W, H), 0)
        shifted.paste(sh, (24, 46))
        s = np.asarray(shifted, dtype=np.float32) / 255.0
        arr *= 1.0 - (s * 0.27)[..., None]
        arr += rgb("#8E73C7") * (np.asarray(sh, dtype=np.float32) / 255.0 * 0.055)[..., None]
    return arr


def chrome_day() -> None:
    layer = _chrome_layer(False)
    arr = _chrome_backdrop(False, layer)
    composite(arr, layer)
    finish(arr, "chrome_day.webp", grain=0.0052)


def chrome_night() -> None:
    layer = _chrome_layer(True)
    arr = _chrome_backdrop(True, layer)
    composite(arr, layer)
    finish(arr, "chrome_night.webp", grain=0.0062, vignette=0.12)


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    registry = {k: v for k, v in list(globals().items()) if callable(v) and k in {
        "editorial_day", "editorial_night", "construct_day", "construct_night",
        "acid_day", "acid_night", "monolith_day", "monolith_night", "drape_day", "drape_night",
        "chrome_day", "chrome_night",
    }}
    wanted = sys.argv[1:] or list(registry)
    for name in wanted:
        print("painting", name, flush=True)
        registry[name]()
    print("done", OUT)
