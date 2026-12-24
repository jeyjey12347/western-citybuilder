#!/usr/bin/env python3
"""zeichnet die karte des tals im stil der 1860er: tusche und bergschraffen auf papier.
aufruf: siehe tools/karte_hoehen.gd; python3 tools/karte_malen.py <höhendatei> [zielordner]
braucht numpy, opencv-python, cairocffi und die schrift lora (ofl). schreibt tal.webp (alles) und papier.webp (was unerkundet ist)."""
import math
import sys

import cairocffi as cairo
import cv2
import numpy as np

N = 2048
OUT = sys.argv[2] if len(sys.argv) > 2 else "assets/map"
raw = np.fromfile(sys.argv[1], np.float32)
SIDE, HALF = int(raw[0]), float(raw[1])
height = raw[2:2 + SIDE * SIDE].reshape(SIDE, SIDE)
forest = raw[2 + SIDE * SIDE:2 + 2 * SIDE * SIDE].reshape(SIDE, SIDE)
creek = raw[2 + 2 * SIDE * SIDE:]
METRES = 2 * HALF / N
VALLEY = 7500.0
EDGE = (HALF - VALLEY) / METRES
rng = np.random.default_rng(1865)
INK = (0.17, 0.12, 0.08)


def noise(cells, octaves=4):
    total, weight = np.zeros((N, N), np.float32), 1.0
    for _ in range(octaves):
        total += cv2.resize(rng.uniform(-1, 1, (cells + 1, cells + 1)).astype(np.float32), (N, N), interpolation=cv2.INTER_CUBIC) * weight
        weight, cells = weight * 0.5, min(cells * 2, 512)
    return total / 1.6


def paper():
    base = np.empty((N, N, 3), np.float32)
    base[:] = (0.90, 0.83, 0.68)
    cloud, fibre = noise(5), cv2.GaussianBlur(rng.normal(0, 1, (N, N)).astype(np.float32), (0, 0), 1.1)
    base *= (1 + cloud * 0.05 + fibre * 0.045)[..., None]
    # nachgedunkelt am rand, zwei falze wie bei einer karte aus der satteltasche
    y, x = np.mgrid[0:N, 0:N].astype(np.float32) / N
    border = np.minimum(np.minimum(x, 1 - x), np.minimum(y, 1 - y))
    base *= (1 - 0.22 * np.exp(-border * 22))[..., None]
    for fold in (1 / 3, 2 / 3):
        for axis in (x, y):
            base *= (1 - 0.07 * np.exp(-np.abs(axis - fold) * N / 2.2))[..., None]
    return base


def canvas(image):
    data = np.empty((N, N, 4), np.uint8)
    data[..., :3] = np.clip(image[..., ::-1] * 255, 0, 255)
    data[..., 3] = 255
    buffer = bytearray(data.tobytes())
    surface = cairo.ImageSurface.create_for_data(buffer, cairo.FORMAT_RGB24, N, N)
    return surface, cairo.Context(surface), buffer


def save(surface, buffer, name):
    surface.flush()
    cv2.imwrite(f"{OUT}/{name}.webp", np.frombuffer(buffer, np.uint8).reshape(N, N, 4)[..., :3], [cv2.IMWRITE_WEBP_QUALITY, 90])


def frame(c):
    c.set_source_rgb(*INK)
    for inset, width in ((EDGE - 12, 1.4), (EDGE - 17, 4.0)):
        c.set_line_width(width)
        c.rectangle(inset, inset, N - 2 * inset, N - 2 * inset)
        c.stroke()
    c.select_font_face("Lora", cairo.FONT_SLANT_ITALIC, cairo.FONT_WEIGHT_NORMAL)

    def words(text, x, y, size):
        c.set_font_size(size)
        extent = c.text_extents(text)
        c.move_to(x - extent[2] / 2, y)
        c.show_text(text)

    words("Das Tal des Larkspur Creek, Territorium Montana", N / 2, EDGE - 25, 36)
    # maßstab: fünf kilometer
    km = 1000.0 / METRES
    left, y = N / 2 - 2.5 * km, N - EDGE + 40
    for i in range(5):
        c.rectangle(left + i * km, y, km, 8)
        c.set_line_width(1.4)
        c.stroke_preserve()
        if i % 2 == 0:
            c.fill()
        c.new_path()
    words("0", left, y - 5, 20)
    words("5 km", left + 5 * km, y - 5, 20)


def sample(field, x, y):
    return field[min(max(int(y * SIDE / N), 0), SIDE - 1), min(max(int(x * SIDE / N), 0), SIDE - 1)]


def draw():
    base = paper()
    smooth = cv2.GaussianBlur(height, (0, 0), 1.6)
    cell = 2 * HALF / SIDE
    gy, gx = np.gradient(smooth, cell)
    steep = np.sqrt(gx * gx + gy * gy)
    big = lambda a: cv2.resize(a, (N, N), interpolation=cv2.INTER_CUBIC)
    # von hand laviert: wiesen am bach grünlich, berge bräunlich, gipfel hell
    high, green = big(np.clip((smooth - 60) / 700, 0, 1)), big(cv2.GaussianBlur(np.clip(forest, 0, 1), (0, 0), 3))
    low = big(np.clip(1 - (smooth - 5) / 25, 0, 1))
    tops = big(np.clip((smooth - 900) / 250, 0, 1))
    inside = np.zeros((N, N), np.float32)
    inside[int(EDGE) - 10:N - int(EDGE) + 10, int(EDGE) - 10:N - int(EDGE) + 10] = 1.0
    wash = (1 + noise(24) * 0.25) * inside
    for amount, color in ((low * 0.30, (0.80, 0.90, 0.70)), (green * 0.32, (0.74, 0.84, 0.66)), (high * 0.42 * (1 - tops), (0.86, 0.74, 0.60))):
        base *= 1 - (amount * wash)[..., None] * (1 - np.array(color, np.float32))
    base += (tops * inside * 0.10)[..., None] * (1 - base)
    surface, c, buffer = canvas(base)
    c.set_line_cap(cairo.LINE_CAP_ROUND)
    c.rectangle(EDGE - 10, EDGE - 10, N - 2 * EDGE + 20, N - 2 * EDGE + 20)
    c.clip()
    # bergschraffen: striche in falllinie, je steiler desto dichter und kräftiger
    step = 5.2
    for row in np.arange(EDGE - 8, N - EDGE + 8, step):
        for col in np.arange(EDGE - 8, N - EDGE + 8, step):
            x, y = col + rng.uniform(-2.4, 2.4), row + rng.uniform(-2.4, 2.4)
            slope = sample(steep, x, y)
            if slope < 0.13 or rng.random() > min(0.25 + slope * 1.1, 1.0):
                continue
            dx, dy = sample(gx, x, y) / slope, sample(gy, x, y) / slope
            length = 5.0 + 5.5 * min(slope, 1.2) * rng.uniform(0.8, 1.2)
            # schattenseite im südosten, licht von nordwesten wie damals üblich
            shade = 0.75 + 0.45 * max(-(dx + dy) * 0.707, -0.6)
            c.set_source_rgba(*INK, min(0.42 + 0.5 * slope, 0.95) * min(shade, 1.0))
            c.set_line_width((0.55 + 1.25 * min(slope, 1.3)) * shade)
            c.move_to(x + dx * length / 2, y + dy * length / 2)
            bend = rng.normal(0, 0.7)
            c.curve_to(x - dy * bend, y + dx * bend, x - dy * bend, y + dx * bend, x - dx * length / 2, y - dy * length / 2)
            c.stroke()
    # wald: kleine nadelbäume
    for row in np.arange(EDGE, N - EDGE, 11.0):
        for col in np.arange(EDGE, N - EDGE, 11.0):
            x, y = col + rng.uniform(-4, 4), row + rng.uniform(-4, 4)
            if sample(forest, x, y) < rng.uniform(0.3, 0.75):
                continue
            size = rng.uniform(3.6, 5.2)
            c.set_source_rgba(0.13, 0.17, 0.09, 0.8)
            c.set_line_width(0.9)
            c.move_to(x, y + size * 0.55)
            c.line_to(x, y - size)
            for part in (0.1, 0.45, 0.8):
                wide = size * (0.62 - part * 0.42)
                c.move_to(x - wide, y + size * 0.3 - part * size * 1.2)
                c.line_to(x + wide, y + size * 0.3 - part * size * 1.2)
            c.stroke()
    # prärie: hier und da ein grasbüschel
    for _ in range(5200):
        x, y = rng.uniform(EDGE, N - EDGE, 2)
        if sample(steep, x, y) > 0.1 or sample(forest, x, y) > 0.25:
            continue
        c.set_source_rgba(0.25, 0.22, 0.1, 0.45)
        c.set_line_width(0.7)
        for lean in (-1.6, 0.0, 1.6):
            c.move_to(x, y)
            c.line_to(x + lean, y - rng.uniform(2.2, 3.6))
        c.stroke()
    # bach
    points = [((value + HALF) / METRES, (i + 0.5) * N / len(creek)) for i, value in enumerate(creek)]
    for width, color in ((4.4, (*INK, 0.6)), (2.8, (0.42, 0.58, 0.67, 1.0))):
        c.set_source_rgba(*color)
        c.set_line_width(width)
        c.move_to(*points[0])
        for point in points[1:]:
            c.line_to(*point)
        c.stroke()
    c.reset_clip()
    frame(c)
    save(surface, buffer, "tal")
    rng_paper, c2, buffer2 = canvas(PAPER)
    frame(c2)
    save(rng_paper, buffer2, "papier")


rng = np.random.default_rng(7)
PAPER = paper()
rng = np.random.default_rng(7)
draw()
