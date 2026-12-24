#!/usr/bin/env python3
"""packt cc0-fotos von ambientcg für den boden nach assets/ground/ (quellen in assets.md).
aufruf: pip install numpy opencv-python; python3 tools/boden_fotos.py <ordner mit den originalen> [zielordner]
der ordner enthält je sorte <name>_color, <name>_normal und, wenn vorhanden, <name>_height (png oder jpg).
geschrieben werden <name>.png (farbe) und <name>_relief.png (r, g = normale x, z; b = höhe)."""
import glob
import sys

import cv2
import numpy as np

N = 1024
SOURCE = sys.argv[1]
OUT = sys.argv[2] if len(sys.argv) > 2 else "assets/ground"


def read(name, part):
    found = sorted(glob.glob(f"{SOURCE}/{name}_{part}.*"))
    if not found:
        return None
    return cv2.resize(cv2.imread(found[0], cv2.IMREAD_COLOR), (N, N), interpolation=cv2.INTER_AREA)


def height_from_normal(x, down):
    """höhe aus der normale zurückgerechnet (nahtlos), wenn das foto keine höhenkarte hat."""
    slope_x, slope_y = -(x / 127.5 - 1.0), -(down / 127.5 - 1.0)
    fx, fy = np.meshgrid(np.fft.fftfreq(N) * 2j * np.pi, np.fft.fftfreq(N) * 2j * np.pi)
    size = np.abs(fx) ** 2 + np.abs(fy) ** 2
    size[0, 0] = 1.0
    wave = (np.conj(fx) * np.fft.fft2(slope_x) + np.conj(fy) * np.fft.fft2(slope_y)) / size
    wave[size < (2 * np.pi * 6 / N) ** 2] = 0.0
    return np.real(np.fft.ifft2(wave))


for name in ["grass", "dry", "gravel", "scree", "rock", "snow"]:
    color, normal, height = read(name, "color"), read(name, "normal").astype(np.float32), read(name, "height")
    x, down = normal[..., 2], normal[..., 1]
    if height is None:
        # ohne höhenkarte kommt die normale in der schreibweise opengl: grün zeigt nach oben
        down = 255.0 - down
        height = height_from_normal(x, down)
    else:
        height = height[..., 0].astype(np.float32)
        smooth = cv2.GaussianBlur(height, (0, 0), 1.5)
        # opengl oder directx? grün muss dorthin zeigen, wo es im bild nach unten abfällt
        if np.corrcoef((np.roll(smooth, 1, 0) - np.roll(smooth, -1, 0)).ravel(), down.ravel())[0, 1] < 0:
            down = 255.0 - down
    low, high = np.percentile(height, (0.5, 99.5))
    height = np.clip((height - low) / (high - low) * 255.0, 0, 255)
    cv2.imwrite(f"{OUT}/{name}.png", color)
    cv2.imwrite(f"{OUT}/{name}_relief.png", np.dstack([height, down, x]).round().astype(np.uint8))
    print(name, "mittel", (color.reshape(-1, 3).mean(0)[::-1] / 255).round(3))
