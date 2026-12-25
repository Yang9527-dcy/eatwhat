"""Paint 日尝's original launcher icon: a sunlit citrus wheel on a warm plate."""

from __future__ import annotations

import math
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
RES = ROOT / "android" / "app" / "src" / "main" / "res"
ART = ROOT / "artifacts"


def rgb(h: str) -> np.ndarray:
    h = h.lstrip("#")
    return np.array([int(h[i : i + 2], 16) for i in (0, 2, 4)], dtype=np.float32) / 255.0


def sstep(a: float, b: float, x: np.ndarray) -> np.ndarray:
    t = np.clip((x - a) / (b - a), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def gradient_background(n: int) -> Image.Image:
    yy, xx = np.mgrid[0:n, 0:n].astype(np.float32) / (n - 1)
    t = np.clip(xx * 0.38 + yy * 0.68, 0.0, 1.0)
    c0, c1, c2 = rgb("#FFB060"), rgb("#F46A4D"), rgb("#DA3E4A")
    col = np.where(t[..., None] < 0.5, c0 + (c1 - c0) * (t[..., None] / 0.5), c1 + (c2 - c1) * ((t[..., None] - 0.5) / 0.5))
    # Warm sun pool in the upper-left, a rosy bounce in the lower-right.
    pool = np.exp(-(((xx - 0.20) ** 2 + (yy - 0.12) ** 2) / 0.16))
    col = col + rgb("#FFE0A0") * (pool * 0.33)[..., None]
    bounce = np.exp(-(((xx - 0.95) ** 2 + (yy - 0.92) ** 2) / 0.11))
    col = col + rgb("#FF8E82") * (bounce * 0.25)[..., None]
    return Image.fromarray(np.uint8(np.clip(col, 0, 1) * 255 + 0.5), "RGB").convert("RGBA")


def motif(n: int, scale: float) -> Image.Image:
    """Transparent motif at n x n, scaled around the canvas centre."""
    arr = np.zeros((n, n, 4), dtype=np.float32)
    yy, xx = np.mgrid[0:n, 0:n].astype(np.float32)
    cx = cy = (n - 1) / 2.0
    dx = (xx - cx) / (n / 1024.0)
    dy = (yy - cy) / (n / 1024.0)

    def composite(mask: np.ndarray, col: np.ndarray, alpha: float = 1.0) -> None:
        m = np.clip(mask * alpha, 0.0, 1.0)
        a = arr[..., 3:4]
        src_a = m[..., None]
        out_a = src_a + a * (1.0 - src_a)
        premul = col * src_a + arr[..., :3] * a * (1.0 - src_a)
        arr[..., :3] = premul / np.maximum(out_a, 1e-6)
        arr[..., 3:4] = out_a

    # Contact shadow under the plate.
    sh_d = np.sqrt((dx / 302.0) ** 2 + ((dy - 34.0) / 288.0) ** 2)
    shadow = (1.0 - sstep(0.82, 1.08, sh_d)) * 0.35
    composite(shadow, np.broadcast_to(rgb("#7A2229"), (n, n, 3)), 1.0)

    # Ceramic plate: warm cream with a lit upper-left edge.
    rr = np.sqrt(dx * dx + dy * dy)
    plate = 1.0 - sstep(298.0, 304.0, rr)
    grad = np.clip(rr / 304.0, 0.0, 1.0)
    plate_col = rgb("#FFFEF3") * (1.0 - grad[..., None]) + rgb("#FFE4BC") * grad[..., None]
    rim = np.exp(-(((rr - 281.0) / 15.0) ** 2))
    plate_col = plate_col + rgb("#FFFFFF") * (rim * 0.22)[..., None]
    composite(plate, plate_col)

    # Soft inner well shadow.
    well = (1.0 - sstep(0.0, 235.0, rr)) * 0.0
    del well

    # Citrus rind, pith and jewel-like flesh.
    rind_r = 224.0
    rind = 1.0 - sstep(rind_r - 2.0, rind_r + 2.0, rr)
    lgrad = np.clip(0.5 - dx * 0.25 - dy * 0.32, 0.0, 1.0)
    rind_col = rgb("#FFBE4F") * lgrad[..., None] + rgb("#EE642D") * (1.0 - lgrad[..., None])
    composite(rind, rind_col)
    pith_r = 200.0
    pith = 1.0 - sstep(pith_r - 1.5, pith_r + 1.5, rr)
    pith_col = rgb("#FFF3D2") * np.ones((n, n, 1), dtype=np.float32)
    composite(pith, pith_col)
    flesh_r = 181.0
    flesh = 1.0 - sstep(flesh_r - 1.2, flesh_r + 1.2, rr)
    g = np.clip(rr / flesh_r, 0.0, 1.0)
    flesh_col = rgb("#FFE37B") * (1.0 - sstep(0.0, 1.0, g))[..., None] + rgb("#FF8739") * sstep(0.0, 1.0, g)[..., None]
    theta = np.arctan2(dy, dx)
    segs = 10
    sweep = 2.0 * math.pi / segs
    shifted = theta + 0.16
    seg_local = np.mod(shifted + sweep * 0.5, sweep) - sweep * 0.5
    ang_px = np.abs(seg_local) * np.maximum(rr, 1e-3)
    membrane = 1.0 - sstep(3.0, 6.2, ang_px)
    membrane = np.maximum(membrane, 1.0 - sstep(19.0, 23.0, rr))
    flesh_col = flesh_col * (1.0 - membrane[..., None] * 0.92) + rgb("#FFF2CB") * (membrane[..., None] * 0.92)
    # Specular crescent on the rind.
    spec = np.exp(-(((rr - 216.0) / 3.5) ** 2)) * np.clip(-dx * 0.55 - dy * 0.8, 0.0, 1.0) ** 1.3
    flesh_col = flesh_col + rgb("#FFFFFF") * (spec * 0.52)[..., None]
    composite(flesh, flesh_col)

    # Two fresh mint leaves tucked behind the citrus.
    def leaf(base: tuple[float, float], tip: tuple[float, float], half_w: float, dark: str, light: str) -> None:
        bx, by = base
        tx, ty = tip
        ux, uy = tx - bx, ty - by
        length = math.hypot(ux, uy)
        px, py = -uy / length, ux / length
        s = ((dx - bx) * ux + (dy - by) * uy) / (length * length)
        v = ((dx - bx) * px + (dy - by) * py) / length
        sc = np.clip(s, 0.0, 1.0)
        half = (half_w / length) * np.clip(np.sin(np.pi * sc), 0, 1) ** 0.82 * (1.0 - 0.24 * sc)
        edge = np.abs(v) - half
        cov = (1.0 - sstep(-0.004, 0.004, edge)) * sstep(-0.005, 0.025, s) * (1.0 - sstep(0.97, 1.01, s))
        shade = np.clip(0.28 + sc * 0.58 + (v / np.maximum(half, 1e-4)) * -0.20, 0.0, 1.0)
        col = rgb(dark) * (1.0 - shade[..., None]) + rgb(light) * shade[..., None]
        mid = np.exp(-((v * length) / max(2.0, half_w * 0.055)) ** 2) * sstep(0.03, 0.2, s) * (1.0 - sstep(0.82, 0.99, s))
        col = col * (1.0 - mid[..., None] * 0.6) + rgb("#E3F4B0") * (mid[..., None] * 0.6)
        # A tiny shadow separates the leaves from the plate.
        shadow_mask = (1.0 - sstep(-0.004, 0.004, edge)) * sstep(-0.005, 0.025, s) * (1.0 - sstep(0.97, 1.01, s))
        composite(shadow_mask, np.broadcast_to(rgb("#7A2A24"), (n, n, 3)), 0.0)
        composite(cov, col)

    # Coordinates are relative to the plate centre (1024-unit design space).
    leaf((138.0, -140.0), (346.0, -292.0), 66.0, "#236149", "#9ED677")
    leaf((158.0, -120.0), (274.0, 38.0), 48.0, "#2B7054", "#79C578")

    # Scale the motif around the centre.
    src = Image.fromarray(np.uint8(np.clip(arr, 0.0, 1.0) * 255.0 + 0.5), "RGBA")
    scaled = int(round(n * scale))
    resized = src.resize((scaled, scaled), Image.Resampling.LANCZOS)
    out = Image.new("RGBA", (n, n), (0, 0, 0, 0))
    off = (n - scaled) // 2
    out.alpha_composite(resized, (off, off))
    return out


def rounded_mask(n: int, radius: float) -> Image.Image:
    yy, xx = np.mgrid[0:n, 0:n].astype(np.float32)
    half = n / 2.0
    qx = np.abs(xx + 0.5 - half) - (half - radius)
    qy = np.abs(yy + 0.5 - half) - (half - radius)
    d = np.sqrt(np.maximum(qx, 0) ** 2 + np.maximum(qy, 0) ** 2) + np.minimum(np.maximum(qx, qy), 0) - radius
    return Image.fromarray(np.uint8((1.0 - sstep(-1.2, 1.2, d)) * 255), "L")


def main() -> None:
    ART.mkdir(exist_ok=True)
    n = 1024
    bg = gradient_background(n)
    legacy = bg.copy()
    legacy.alpha_composite(motif(n, 0.88))
    legacy.putalpha(rounded_mask(n, 226.0))
    legacy.save(ART / "app-icon-master.png")

    densities = {"mdpi": 48, "hdpi": 72, "xhdpi": 96, "xxhdpi": 144, "xxxhdpi": 192}
    for name, size in densities.items():
        folder = RES / f"mipmap-{name}"
        folder.mkdir(parents=True, exist_ok=True)
        legacy.resize((size, size), Image.Resampling.LANCZOS).save(folder / "ic_launcher.png")
    fg_densities = {"mdpi": 108, "hdpi": 162, "xhdpi": 216, "xxhdpi": 324, "xxxhdpi": 432}
    for name, size in fg_densities.items():
        folder = RES / f"mipmap-{name}"
        folder.mkdir(parents=True, exist_ok=True)
        motif(size, 0.70).save(folder / "ic_launcher_foreground.png")
    # A clean master for the store/readme.
    legacy.resize((512, 512), Image.Resampling.LANCZOS).save(ART / "app-icon-512.png")
    print("icons written")


if __name__ == "__main__":
    main()
