#!/usr/bin/env python3
"""malt die bodentexturen nach assets/ground/ (nahtlos, eigenes werk, cc0).
im spiel gemalt ist nur noch der waldboden, der rest sind fotos (tools/boden_fotos.py).
aufruf: pip install numpy scipy opencv-python cairocffi; python3 tools/boden_texturen.py [zielordner für alle sorten]
je sorte zwei bilder: <name>.png (farbe) und <name>_relief.png (r, g = normale x, z; b = höhe)."""
import math
import os
import sys

import cairocffi as cairo
import cv2
import numpy as np
from scipy.spatial import cKDTree

N = 1024
OUT = sys.argv[1] if len(sys.argv) > 1 else "assets/ground"


def noise(rng, cells, octaves=4, cells_y=None):
    """nahtloses rauschen, etwa -1 bis 1."""
    total = np.zeros((N, N), np.float32)
    weight = 1.0
    cx, cy = cells, cells_y or cells
    for _ in range(octaves):
        grid = rng.uniform(-1, 1, (cy, cx)).astype(np.float32)
        pad = 3
        big = np.pad(grid, pad, mode="wrap")
        x = (np.arange(N) + 0.5) / N * cx - 0.5 + pad
        y = (np.arange(N) + 0.5) / N * cy - 0.5 + pad
        mx, my = np.meshgrid(x.astype(np.float32), y.astype(np.float32))
        total += cv2.remap(big, mx, my, cv2.INTER_CUBIC) * weight
        weight *= 0.5
        cx, cy = min(cx * 2, N), min(cy * 2, N)
    return total / 1.4


def blur(a, sigma):
    pad = int(sigma * 4) + 1
    return cv2.GaussianBlur(np.pad(a, pad, mode="wrap"), (0, 0), sigma)[pad:-pad, pad:-pad]


def relief(height, strength):
    """höhe 0 bis 1 -> normale in r, g und höhe in b."""
    dx = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) * strength
    dy = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) * strength
    length = np.sqrt(dx * dx + dy * dy + 1.0)
    return np.dstack([-dx / length * 0.5 + 0.5, -dy / length * 0.5 + 0.5, height])


def save(name, color, height, strength):
    height = (height - np.percentile(height, 0.5)) / (np.percentile(height, 99.5) - np.percentile(height, 0.5))
    height = np.clip(height, 0, 1)
    for suffix, image in (("", color), ("_relief", relief(height, strength))):
        data = np.clip(image * 255 + 0.5, 0, 255).astype(np.uint8)
        cv2.imwrite(os.path.join(OUT, name + suffix + ".png"), cv2.cvtColor(data, cv2.COLOR_RGB2BGR))
    print(name, "mittel", np.round(color.reshape(-1, 3).mean(0), 3))


def mix(a, b, t):
    t = t[..., None] if np.ndim(t) == 2 else t
    return np.asarray(a, np.float32) * (1 - t) + np.asarray(b, np.float32) * t


class Brush:
    """zwei leinwände, farbe und höhe, mit denselben strichen; über den rand gemalt wird gegenüber weitergemalt."""

    def __init__(self, color, height):
        self.pages = []
        for data in (color, np.dstack([height] * 3)):
            raw = np.zeros((N, N, 4), np.uint8)
            raw[..., :3] = np.clip(data[..., ::-1] * 255, 0, 255)
            raw[..., 3] = 255
            page = cairo.ImageSurface.create_for_data(bytearray(raw.tobytes()), cairo.FORMAT_RGB24, N, N)
            self.pages.append((page, cairo.Context(page)))

    def shape(self, points, color, height, reach):
        """gefüllte form aus kurven: [(x, y), (c1, c2, ziel), ...]"""
        x0, y0 = points[0]
        for ox in (0, N if x0 < reach else (-N if x0 > N - reach else 0)):
            for oy in (0, N if y0 < reach else (-N if y0 > N - reach else 0)):
                for (_, ctx), tone in zip(self.pages, (color, (height,) * 3)):
                    ctx.move_to(x0 + ox, y0 + oy)
                    for a, b, c in points[1:]:
                        ctx.curve_to(a[0] + ox, a[1] + oy, b[0] + ox, b[1] + oy, c[0] + ox, c[1] + oy)
                    ctx.close_path()
                    ctx.set_source_rgb(*np.clip(tone, 0, 1))
                    ctx.fill()
                if oy == 0 and (N if y0 < reach else (-N if y0 > N - reach else 0)) == 0:
                    break
            if ox == 0 and (N if x0 < reach else (-N if x0 > N - reach else 0)) == 0:
                break

    def blade(self, x, y, angle, length, width, bend, color, height):
        """ein halm: unten breit, oben spitz, leicht gebogen."""
        dx, dy = math.cos(angle), math.sin(angle)
        px, py = -dy, dx
        mid = (x + dx * length * 0.5 + px * bend, y + dy * length * 0.5 + py * bend)
        tip = (x + dx * length + px * bend * 2.2, y + dy * length + py * bend * 2.2)
        w = width / 2
        a, b = (x + px * w, y + py * w), (x - px * w, y - py * w)
        left, right = (mid[0] + px * w, mid[1] + py * w), (mid[0] - px * w, mid[1] - py * w)
        self.shape([a, (left, left, tip), (right, right, b)], color, height, length * 1.6)

    def read(self):
        result = []
        for page, _ in self.pages:
            page.flush()
            raw = np.frombuffer(page.get_data(), np.uint8).reshape(N, N, 4)
            result.append(raw[..., 2::-1].astype(np.float32) / 255)
        return result[0], result[1][..., 0]


def at(field, x, y):
    return float(field[int(y) % N, int(x) % N])


def meadow(name, seed, soil, low, high, accent, count, length, width, cover, strength):
    rng = np.random.default_rng(seed)
    ground = noise(rng, 24, 5)
    # nur kleine büschel: große flecken würden sich alle 4 m sichtbar wiederholen, die macht der shader
    clump = noise(rng, 18, 3)
    lean = noise(rng, 4, 2)
    base = mix(np.array(soil) * 0.8, np.array(soil) * 1.15, np.clip(ground * 0.5 + 0.5, 0, 1))
    brush = Brush(base, np.clip(0.1 + ground * 0.06, 0, 1))
    for i in range(count):
        layer = i / count
        x, y = rng.uniform(0, N, 2)
        c = at(clump, x, y)
        if rng.uniform(-1, 1) > c * 0.8 + cover:
            continue
        angle = at(lean, x, y) * 3.0 + rng.normal(0, 1.1)
        tone = np.clip(layer * 0.72 + 0.03 + c * 0.1 + rng.normal(0, 0.14), 0, 1)
        color = np.array(low) * (1 - tone) + np.array(high) * tone
        if rng.random() < 0.09:
            color = color * 0.45 + np.array(accent) * 0.55
        brush.blade(x, y, angle, length * rng.uniform(0.55, 1.3), width * rng.uniform(0.7, 1.3),
                    rng.normal(0, length * 0.13), color, 0.18 + 0.8 * layer * rng.uniform(0.8, 1.0))
    color, height = brush.read()
    save(name, color, blur(height, 0.8), strength)


def forest(seed):
    rng = np.random.default_rng(seed)
    ground, moss = noise(rng, 20, 5), noise(rng, 14, 3)
    base = mix((0.17, 0.12, 0.075), (0.28, 0.2, 0.125), np.clip(ground * 0.5 + 0.5, 0, 1))
    tuft = noise(rng, 70, 3)
    green = mix((0.17, 0.2, 0.08), (0.33, 0.37, 0.15), np.clip(tuft * 0.6 + 0.5, 0, 1))
    base = mix(base, green, np.clip(moss * 2.0 + tuft * 0.5 - 0.5, 0, 0.5))
    brush = Brush(base, np.clip(0.15 + ground * 0.08 + np.clip(moss, 0, 1) * 0.2, 0, 1))
    tones = [(0.42, 0.28, 0.15), (0.34, 0.22, 0.12), (0.52, 0.37, 0.2), (0.27, 0.18, 0.1)]
    for i in range(11000):
        layer = i / 11000
        x, y = rng.uniform(0, N, 2)
        if at(moss, x, y) > rng.uniform(0.05, 0.6):
            continue
        color = np.array(tones[rng.integers(4)]) * rng.uniform(0.75, 1.15)
        brush.blade(x, y, rng.uniform(0, math.tau), rng.uniform(14, 32), rng.uniform(1.6, 3.0), rng.normal(0, 2.0), color, 0.2 + 0.4 * layer)
    for _ in range(26):
        x, y = rng.uniform(0, N, 2)
        color = np.array((0.36, 0.27, 0.19)) * rng.uniform(0.7, 1.2)
        brush.blade(x, y, rng.uniform(0, math.tau), rng.uniform(60, 170), rng.uniform(5, 10), rng.normal(0, 9), color, 0.95)
    color, height = brush.read()
    save("forest", color, blur(height, 1.0), 2.6)


def stones(rng, count, stretch_x=1.0, warp=0.0, warp_cells=8):
    """nahtlose steine: nummer der zelle, abstand zum rand (px), lage in der zelle."""
    points = rng.uniform(0, N, (count, 2))
    points[:, 0] /= stretch_x
    box = (N / stretch_x, N)
    yy, xx = np.mgrid[0:N, 0:N].astype(np.float32)
    if warp > 0:
        xx = xx + noise(rng, warp_cells, 4) * warp
        yy = yy + noise(rng, warp_cells, 4) * warp
    q = np.column_stack([np.mod(xx.ravel() / stretch_x, box[0]), np.mod(yy.ravel(), box[1])])
    gaps, near = cKDTree(points, boxsize=box).query(q, k=2, workers=-1)
    a, b = points[near[:, 0]], points[near[:, 1]]
    wrap = np.array(box)
    apart = (b - a + wrap / 2) % wrap - wrap / 2
    span = np.maximum(np.hypot(apart[:, 0], apart[:, 1]), 1e-3)
    edge = (gaps[:, 1] ** 2 - gaps[:, 0] ** 2) / (2 * span)
    inside = (q - a + wrap / 2) % wrap - wrap / 2
    return near[:, 0].reshape(N, N), edge.reshape(N, N).astype(np.float32), inside.reshape(N, N, 2).astype(np.float32)


def gravel(seed):
    rng = np.random.default_rng(seed)
    sand = noise(rng, 40, 5)
    color = mix((0.5, 0.42, 0.29), (0.63, 0.55, 0.4), np.clip(sand * 0.5 + 0.5, 0, 1))
    height = 0.12 + sand * 0.05
    tones = np.array([(0.55, 0.5, 0.44), (0.66, 0.62, 0.55), (0.44, 0.42, 0.4), (0.6, 0.48, 0.37), (0.5, 0.38, 0.31), (0.74, 0.7, 0.62)])
    # drei lagen kiesel, die großen obenauf
    for count, share, lift in ((2600, 0.75, 0.25), (700, 0.5, 0.5), (150, 0.33, 0.8)):
        cell, edge, inside = stones(rng, count, 1.0, 5.0, 40)
        size = math.sqrt(N * N / count)
        # vom wasser gerundet: ein ellipsoid je zelle, das an die nachbarn stößt
        turn = rng.uniform(0, math.pi, count)[cell]
        long, short = rng.uniform(0.5, 0.72, count)[cell] * size, rng.uniform(0.34, 0.5, count)[cell] * size
        u = inside[..., 0] * np.cos(turn) + inside[..., 1] * np.sin(turn)
        v = inside[..., 1] * np.cos(turn) - inside[..., 0] * np.sin(turn)
        egg = (1 - np.sqrt((u / long) ** 2 + (v / short) ** 2)) * short
        soft = size * 0.12
        edge = -soft * np.logaddexp(-egg / soft, -(edge + size * 0.05) / soft).astype(np.float32) + size * 0.06
        there = (rng.random(count) < share)[cell]
        rim = size * rng.uniform(0.02, 0.08, count)[cell]
        dome = np.clip((edge - rim) / (size * 0.26), 0, 1)
        dome = np.sqrt(1 - (1 - dome) ** 2) * there
        tone = tones[rng.integers(0, len(tones), count)] * rng.uniform(0.8, 1.12, (count, 1))
        solid = np.clip((edge - rim) / 1.6, 0, 1) * there
        shade = np.clip((edge - rim + size * 0.07) / (size * 0.07), 0, 1) * there
        color = mix(color, color * 0.55, shade * (1 - solid))
        color = mix(color, tone[cell] * (0.74 + 0.34 * dome[..., None] + 0.05 * sand[..., None]), solid)
        height = np.where(solid > 0.5, 0.15 + lift * dome * 0.9, height)
    save("gravel", color, blur(height.astype(np.float32), 1.0), 7.0)


def scree(seed):
    rng = np.random.default_rng(seed)
    dirt = noise(rng, 26, 5)
    color = mix((0.33, 0.27, 0.19), (0.47, 0.4, 0.29), np.clip(dirt * 0.5 + 0.5, 0, 1))
    height = 0.1 + dirt * 0.05
    for count, share, lift in ((1500, 0.6, 0.2), (420, 0.55, 0.45), (90, 0.45, 0.85)):
        cell, edge, inside = stones(rng, count, 1.0, 3.0, 24)
        size = math.sqrt(N * N / count)
        there = (rng.random(count) < share)[cell]
        rim = size * rng.uniform(0.05, 0.14, count)[cell]
        # jeder stein ist eine schräge platte: kantig wie die modelle
        tilt = rng.normal(0, 0.45, (count, 2))[cell]
        plate = (inside * tilt).sum(-1) / size
        solid = np.clip((edge - rim) / 1.4, 0, 1) * there
        bevel = np.clip((edge - rim) / (size * 0.1), 0, 1)
        shade = np.clip((edge - rim + size * 0.08) / (size * 0.08), 0, 1) * there
        tone = np.array([(0.56, 0.5, 0.43)]) * rng.uniform(0.72, 1.16, (count, 1)) + rng.normal(0, 0.007, (count, 3))
        color = mix(color, color * 0.5, shade * (1 - solid))
        color = mix(color, tone[cell] * (0.8 + 0.16 * bevel + plate * 0.5 + 0.06 * dirt)[..., None], solid)
        height = np.where(solid > 0.5, 0.15 + lift * (0.45 + 0.35 * bevel + plate), height)
    save("scree", color, blur(height.astype(np.float32), 1.0), 7.0)


def rock(seed):
    rng = np.random.default_rng(seed)
    grain = noise(rng, 48, 5)
    broad = noise(rng, 3, 4)
    yy = np.mgrid[0:N, 0:N][0].astype(np.float32)
    # waagrechte schichten, leicht gewellt; y im bild ist die höhe in der wand
    level = yy / N + noise(rng, 3, 4) * 0.022
    borders = np.sort(rng.uniform(0, 1, 17))
    tones = rng.uniform(-1, 1, 17)
    index = np.searchsorted(borders, np.mod(level, 1.0)) % 17
    band = blur(tones[index].astype(np.float32), 2.0)
    height = 0.45 + band * 0.12 + broad * 0.08
    color = mix((0.4, 0.35, 0.3), (0.6, 0.545, 0.48), np.clip(0.5 + band * 0.32 + broad * 0.25, 0, 1))
    # wenige lange platten mit bruchkanten, darin flache absplitterungen ohne risse
    broken = np.clip(noise(rng, 6, 3) * 1.2 + 0.45, 0, 1)
    for count, stretch, share, split in ((34, 4.2, 1.0, 1.0), (150, 3.4, 0.7, 0.35), (700, 2.4, 0.4, 0.0)):
        cell, edge, inside = stones(rng, count, stretch, 20.0, 9)
        size = math.sqrt(N * N / count / stretch)
        tilt = rng.normal(0, 1.0, (count, 2))[cell]
        plate = np.clip((inside * tilt).sum(-1) / size, -1, 1) * share
        step = rng.uniform(-1, 1, count)[cell] * share
        crack = np.clip(1 - edge / (size * 0.035 + 1.0), 0, 1) * split * broken
        height += plate * 0.16 + step * 0.14 - crack * 0.16
        color *= (1 + plate * 0.12 + step * 0.1 - crack * 0.34)[..., None]
    # schmale schattenfugen zwischen den schichten
    seam = np.abs(np.gradient(band, axis=0))
    seam = np.clip(blur(seam, 1.0) * 5, 0, 1) * (0.4 + 0.6 * broken)
    color *= (1 - seam * 0.3)[..., None]
    height -= seam * 0.1
    color *= (1 + grain * 0.09)[..., None]
    height += grain * 0.025
    save("rock", color, blur(height.astype(np.float32), 1.2), 11.0)


def snow(seed):
    rng = np.random.default_rng(seed)
    drift = noise(rng, 5, 4, 11)
    fine = noise(rng, 60, 4)
    height = 0.5 + drift * 0.4 + fine * 0.05
    color = mix((0.79, 0.84, 0.92), (0.97, 0.98, 1.0), np.clip(0.5 + drift * 0.6 + fine * 0.12, 0, 1))
    save("snow", color, blur(height, 1.5), 9.0)


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    forest(13)
    # alles andere nur in einen eigenen ordner, sonst wären die fotos weg
    if len(sys.argv) > 1:
        meadow("grass", 11, (0.2, 0.2, 0.09), (0.15, 0.24, 0.07), (0.47, 0.57, 0.24), (0.66, 0.6, 0.3), 26000, 62, 7.5, 0.9, 3.0)
        meadow("dry", 12, (0.4, 0.33, 0.21), (0.4, 0.33, 0.16), (0.78, 0.7, 0.42), (0.46, 0.5, 0.24), 15000, 70, 5.5, 0.35, 3.0)
        gravel(14)
        scree(15)
        rock(16)
        snow(17)
