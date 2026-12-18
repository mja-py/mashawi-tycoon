#!/usr/bin/env python3
"""Tileable surface textures for the street: python3 -I tools/make_world_textures.py

Writes assets/textures/world/grain.png, a 512 px greyscale multiplier that every flat
surface (ModelLib.flat_material) and every building (scripts/world/facade.gdshader)
samples in world space. It is made from filtered white noise in the frequency domain, so
it tiles seamlessly by construction, and from a fixed seed, so it is the same every run.

Three layers, all subtle (the street is stylised, not photographic):
  * blotches  - sun-bleached and dusty patches a metre or two across
  * mottle    - the trowel and render texture of plaster and concrete
  * grain     - sand and aggregate, a pixel or two
Values sit around 0.94 (white = 1.0, after the sRGB decode every reader applies) so a
tinted surface loses only a few percent.

It also writes assets/textures/world/buildings-classes.png: for each texel of the Kenney city
kit's palette (assets/models/buildings/Textures/colormap.png) what material it stands for,
r = white band (limestone), g = dark trim (bronze), b = slate wall (curtain-wall glass),
a = blue window pane (glass). The facade shader reads these instead of judging colours at
run time, because WebGL decodes the shared palette as sRGB while desktop GL may not, and
the same texel then fell on different sides of a threshold in each renderer.
Run `Godot --headless --path . --import` afterwards.
"""
import os
import sys

import numpy as np
from PIL import Image

SIZE = 512
SEED = 20261218
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "textures", "world")


def band_noise(rng, size, wavelength, sharpness=2.0):
    """White noise kept to features about `wavelength` pixels across; periodic in both axes."""
    white = rng.standard_normal((size, size))
    f = np.fft.fftfreq(size)
    fx, fy = np.meshgrid(f, f)
    r = np.sqrt(fx * fx + fy * fy)
    centre = 1.0 / wavelength
    weight = np.exp(-((np.log((r + 1e-6) / centre)) ** 2) * sharpness)
    weight[0, 0] = 0.0
    out = np.real(np.fft.ifft2(np.fft.fft2(white) * weight))
    return out / (out.std() + 1e-9)


def smooth(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def building_classes():
    src = os.path.join(os.path.dirname(__file__), "..", "assets", "models", "buildings", "Textures", "colormap.png")
    rgb = np.asarray(Image.open(src).convert("RGB")).astype(np.float64) / 255.0
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    sat = rgb.max(-1) - rgb.min(-1)
    lum = rgb @ np.array([0.299, 0.587, 0.114])
    neutral = 1.0 - smooth(0.16, 0.24, sat)
    white = neutral * smooth(0.70, 0.80, lum)
    dark = neutral * (1.0 - smooth(0.24, 0.30, lum))
    slate = neutral * (1.0 - white) * (1.0 - dark)
    # saturated blue panes, never the purples (whose red outweighs green)
    pane = smooth(0.22, 0.32, b - r) * smooth(-0.05, 0.0, g - r)
    out = np.stack([white, dark, slate, pane], -1)
    path = os.path.join(OUT, "buildings-classes.png")
    Image.fromarray(np.round(out * 255.0).astype(np.uint8), mode="RGBA").save(path, optimize=True)
    print("buildings-classes.png white %.2f dark %.2f slate %.2f pane %.2f (share of texels)" % tuple(out.reshape(-1, 4).mean(0)))


def main():
    rng = np.random.default_rng(SEED)
    blotch = band_noise(rng, SIZE, 170.0, 1.2)
    mottle = band_noise(rng, SIZE, 26.0, 1.6)
    grain = band_noise(rng, SIZE, 2.5, 0.8)
    # blotches only darken (dust in the low spots), mottle and grain go both ways
    v = 0.955 - 0.035 * np.clip(blotch, 0.0, None) - 0.012 * np.clip(-blotch, 0.0, None)
    v += 0.018 * mottle + 0.022 * grain
    v = np.clip(v, 0.80, 1.0)
    os.makedirs(OUT, exist_ok=True)
    path = os.path.join(OUT, "grain.png")
    # Every reader decodes the file as sRGB (StandardMaterial3D's albedo, and the facade and
    # paving shaders' source_color samplers), so store the sRGB encoding of the linear
    # multiplier we want: all three surfaces then lose the same few percent.
    enc = np.where(v <= 0.0031308, v * 12.92, 1.055 * np.power(v, 1.0 / 2.4) - 0.055)
    Image.fromarray(np.round(enc * 255.0).astype(np.uint8), mode="L").save(path, optimize=True)
    # seam check: the texture must wrap without a visible step at the edges
    a = v.astype(np.float64)
    seam = max(np.abs(a[0, :] - a[-1, :]).mean(), np.abs(a[:, 0] - a[:, -1]).mean())
    inner = np.abs(np.diff(a, axis=0)).mean()
    print("grain.png mean %.3f min %.3f max %.3f seam %.4f (inner step %.4f)" % (a.mean(), a.min(), a.max(), seam, inner))
    if seam > inner * 1.5:
        print("seam too strong", file=sys.stderr)
        return 1
    building_classes()
    return 0


if __name__ == "__main__":
    sys.exit(main())
