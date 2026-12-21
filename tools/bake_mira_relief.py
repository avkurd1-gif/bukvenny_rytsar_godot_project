#!/usr/bin/env python3
"""Запекает карту рельефа для атласа Миры (аналог bake_relief.gd рыцаря).

Вход:  mira-walk.webp (5 колонок x 3 ряда по 64x64, как в игре).
Выход: mira-walk_relief.png
Каналы: R,G = нормаль XY (как у рыцаря), B = металл (0.04 = ткань), A = золото.
Запуск: python3 bake_mira_relief.py mira-walk.webp mira-walk_relief.png
Нужны: numpy, scipy, pillow.
"""
import sys
import numpy as np
from PIL import Image
from scipy import ndimage as ndi

CELL, COLS, ROWS = 64, 5, 3
SCALE = CELL / 128.0          # как в stand_relief.gd: высоты заданы в системе 128 px
RADIUS = 7.0                  # на какой глубине от края «надувание» выходит на плато (px)
DOME = 7.5                    # высота купола, в тех же единицах, что у рыцаря
FOLDS = 6.0                   # вклад яркости краски (складки плаща) в высоту
OUTLINE_MAX_LUMA = 0.13       # пиксели темнее этого на краю считаем контуром


def luminance(rgb):
    return rgb @ np.array([0.2126, 0.7152, 0.0722], np.float32)


def local_value(lum, mask):
    """Среднее по крестику из 5 точек; вне фигуры подставляется собственное значение."""
    acc = lum.copy()
    for dy, dx in [(0, -1), (0, 1), (-1, 0), (1, 0)]:
        sh = np.roll(np.roll(lum, dy, 0), dx, 1)
        shm = np.roll(np.roll(mask, dy, 0), dx, 1)
        acc += np.where(shm, sh, lum)
    return acc * 0.2


def body_mask(frame):
    """Тело без контура: непрозрачные пиксели, кроме тёмных на границе силуэта."""
    alpha = frame[..., 3] > 0
    lum = luminance(frame[..., :3] / 255.0)
    border = alpha & ~ndi.binary_erosion(alpha, border_value=0)
    return alpha & ~(border & (lum < OUTLINE_MAX_LUMA))


def bake_frame(frame):
    rgba = frame.astype(np.float32)
    alpha = rgba[..., 3] > 0
    body = body_mask(frame)
    out = np.zeros((CELL, CELL, 4), np.float32)
    out[..., 0] = out[..., 1] = 0.5
    out[..., 2] = 0.04                      # ткань
    if not body.any():
        out[~alpha] = 0
        return out
    rgb = rgba[..., :3] / 255.0
    lum = luminance(rgb)
    dist = ndi.distance_transform_edt(body)
    t = np.clip(dist / RADIUS, 0, 1)
    dome = DOME * (1 - (1 - t) ** 2)
    detail = local_value(lum, body) * FOLDS
    h = np.where(body, dome + detail, 0.0)
    h = np.where(body, ndi.gaussian_filter(h, 0.6), 0.0)

    def covered(sample, centre):
        return np.where(sample > 0.001, sample, np.maximum(0, centre - 1.2))

    hp = np.pad(h, 1)
    dx = covered(hp[1:-1, 2:], h) - covered(hp[1:-1, :-2], h)
    dy = covered(hp[2:, 1:-1], h) - covered(hp[:-2, 1:-1], h)
    nx, ny, nz = -dx * 0.5 * SCALE, dy * 0.5 * SCALE, np.ones_like(h)
    n = np.sqrt(nx * nx + ny * ny + nz * nz)
    out[..., 0] = np.where(body, 0.5 + nx / n * 0.5, 0.5)
    out[..., 1] = np.where(body, 0.5 + ny / n * 0.5, 0.5)

    # Золото/латунь: редкие пуговицы и застёжка. Порог строгий, чтобы не задеть коричневую ткань.
    import colorsys
    ys, xs = np.where(body)
    for y, x in zip(ys, xs):
        hh, ss, vv = colorsys.rgb_to_hsv(*rgb[y, x])
        if 0.08 <= hh <= 0.15 and ss > 0.5 and vv > 0.55:
            out[y, x, 2] = 1.0
            out[y, x, 3] = 1.0
    return out


def main(src, dst):
    art = np.array(Image.open(src).convert("RGBA"))
    if art.shape[:2] != (ROWS * CELL, COLS * CELL):
        sys.exit(f"Ожидался атлас {COLS * CELL}x{ROWS * CELL}, получен {art.shape[1]}x{art.shape[0]}")
    surface = np.zeros_like(art, np.float32)
    for r in range(ROWS):
        for c in range(COLS):
            fr = art[r * CELL:(r + 1) * CELL, c * CELL:(c + 1) * CELL]
            surface[r * CELL:(r + 1) * CELL, c * CELL:(c + 1) * CELL] = bake_frame(fr)
    img = (surface * 255 + 0.5).clip(0, 255).astype(np.uint8)
    Image.fromarray(img, "RGBA").save(dst, optimize=True)
    print("saved", dst, img.shape)


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
