#!/usr/bin/env python3
"""Стандарт стиля для атласов рыцаря (ходилка и диорама): мягкая цветокоррекция
и ОДИН цвет внешнего контура, такой же как у Миры.
Запуск: python3 restyle_knight.py <исходный atlas.png> <выход atlas.png>"""
import sys, numpy as np, cv2
from PIL import Image
OUTLINE = np.array([12, 11, 28], np.float32)

def grade(a, blue_sat=.80, blue_val=.88, gold_sat=.78, gold_val=.96, contrast=1.10):
    a = a.astype(np.float32); m = a[..., 3] > 0
    hsv = cv2.cvtColor(np.ascontiguousarray(a[..., :3] / 255.0), cv2.COLOR_RGB2HSV)
    h, s, v = hsv[..., 0], hsv[..., 1], hsv[..., 2]
    blue = (h > 195) & (h < 270); gold = (h > 25) & (h < 62)
    s = np.where(blue, s * blue_sat, s); v = np.where(blue, v * blue_val, v)
    s = np.where(gold, s * gold_sat, s); v = np.where(gold, v * gold_val, v)
    v = np.clip((v - .5) * contrast + .5, 0, 1)
    res = cv2.cvtColor(np.stack([h, np.clip(s, 0, 1), v], -1).astype(np.float32), cv2.COLOR_HSV2RGB)
    o = a.copy(); o[m, :3] = (res[m] * 255).clip(0, 255); return o

def outline(img):
    H, W = img.shape[:2]; o = img.copy()
    for r in range(H // 64):
        for c in range(W // 64):
            fr = o[r * 64:(r + 1) * 64, c * 64:(c + 1) * 64]
            al = fr[..., 3] > 0; pad = np.pad(al, 1); edge = np.zeros_like(al)
            for dy, dx in [(-1, 0), (1, 0), (0, -1), (0, 1)]:
                edge |= pad[1 + dy:65 + dy, 1 + dx:65 + dx]
            edge &= ~al
            fr[edge, :3] = OUTLINE; fr[edge, 3] = 255
    return o

if __name__ == "__main__":
    a = np.array(Image.open(sys.argv[1]).convert("RGBA"))
    out = outline(grade(a))
    Image.fromarray(out.clip(0, 255).astype(np.uint8)).save(sys.argv[2], optimize=True)
    print("saved", sys.argv[2], "colors:", len(np.unique(out[out[..., 3] > 0][:, :3], axis=0)))
