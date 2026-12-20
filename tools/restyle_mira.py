#!/usr/bin/env python3
"""Приводит атлас Миры к стилю рыцаря: ограниченная палитра, плоские ступени тона,
тени уходят в синий, чёткий контур. Исходный рисунок не меняется по форме.
Запуск: python3 restyle_mira.py <исходный mira-walk.webp> <выход mira-walk.webp>
Нужны: numpy, opencv-python, pillow. Работает с ИСХОДНЫМ атласом 192x192 (3x3 кадра)."""
import sys, numpy as np, cv2
from PIL import Image

# ---- СТАНДАРТ СТИЛЯ (см. docs/STYLE_STANDARD.md) ----
PALETTE_COLORS = 26                        # цветов на персонажа, плоские ступени
OUTLINE = np.array([12, 11, 28], np.float32)   # внешний контур 1 px, один цвет для всех
KNIGHT_HEIGHT_PX = 54                      # рост рыцаря в кадре 64x64
CHILD_RATIO = 0.72                         # Мира ~ 72% от роста рыцаря
EDGE_DARK_L = 52                           # у рыцаря внешний слой тела тёмный лишь на ~40%

def binarize(fr):
    o = fr.copy(); m = fr[..., 3] >= 87
    o[..., 3] = np.where(m, 255, 0); o[~m, :3] = 0; return o

def shift_up(fr, n=1):
    o = np.zeros_like(fr); o[:64 - n] = fr[n:]; return o

def breath(fr):
    m = fr[..., 3] > 0; ys = np.where(m.any(1))[0]; top, bot = ys.min(), ys.max()
    mid = int(top + (bot - top) * .45)
    o = np.zeros_like(fr); o[:mid] = fr[1:mid + 1]; o[mid] = fr[mid]; o[mid + 1:] = fr[mid + 1:]; return o

def smooth(x, a, b):
    t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)

def tone(rgb):
    """rgb 0..1 -> rgb 0..1: светлее верхние полутона, тени холоднее и глубже."""
    lab = cv2.cvtColor(rgb.astype(np.float32), cv2.COLOR_RGB2LAB)
    L = lab[..., 0] / 100
    L2 = L + .09 * smooth(L, .22, .65) - .05 * (1 - smooth(L, .0, .30))
    L2 = np.clip((L2 - .5) * 1.10 + .5, 0, .80)
    lab[..., 0] = L2 * 100
    out = cv2.cvtColor(lab, cv2.COLOR_LAB2RGB)
    deep = np.array([.075, .09, .22], np.float32)          # синий для теней, как у рыцаря
    w = (1 - smooth(L2, .10, .42))[..., None] * .38
    out = out * (1 - w) + deep * w
    hi = smooth(L2, .58, .80)[..., None] * .08               # тёплый блик на верхних тонах
    out = out * (1 - hi) + np.array([1.0, .90, .74], np.float32) * hi
    return np.clip(out, 0, 1)

def build_palette(frames):
    px = np.concatenate([f[f[..., 3] > 0][:, :3] for f in frames]) / 255.0
    uniq, cnt = np.unique(np.round(px * 255).astype(np.uint8), axis=0, return_counts=True)
    lab = cv2.cvtColor((uniq[None].astype(np.float32) / 255), cv2.COLOR_RGB2LAB)[0]
    w = np.sqrt(cnt).astype(np.float32)
    # кластеризуем уникальные цвета с весом sqrt(частоты): редкие оттенки (кожа, пуговицы) не теряются
    rep = np.repeat(lab, np.maximum(1, np.round(w / w.min()).astype(int)), axis=0)
    crit = (cv2.TERM_CRITERIA_EPS + cv2.TERM_CRITERIA_MAX_ITER, 60, .2)
    _, _, centers = cv2.kmeans(rep, PALETTE_COLORS, None, crit, 6, cv2.KMEANS_PP_CENTERS)
    return centers

def quantize(rgb, mask, centers):
    lab = cv2.cvtColor(rgb.astype(np.float32), cv2.COLOR_RGB2LAB)
    d = ((lab[:, :, None, :] - centers[None, None]) ** 2).sum(-1)
    idx = d.argmin(-1)
    q = cv2.cvtColor(centers[idx].astype(np.float32)[None] if False else centers[idx].astype(np.float32), cv2.COLOR_LAB2RGB)
    return np.where(mask[..., None], q, 0)

def outline(fr):
    H, W = fr.shape[:2]; al = fr[..., 3] > 0
    pad = np.pad(al, 1); edge = np.zeros_like(al)
    for dy, dx in [(-1, 0), (1, 0), (0, -1), (0, 1)]:
        edge |= pad[1 + dy:H + 1 + dy, 1 + dx:W + 1 + dx]
    edge &= ~al
    o = fr.copy(); o[edge, :3] = OUTLINE; o[edge, 3] = 255; return o

def scale_cell(fr, s):
    """Уменьшает кадр 64x64 вокруг центра низа. Работает с полупрозрачным оригиналом (premultiplied)."""
    a = fr[..., 3:4].astype(np.float32) / 255
    pm = np.concatenate([fr[..., :3].astype(np.float32) * a, a * 255], -1)
    n = max(1, int(round(64 * s)))
    r = cv2.resize(pm, (n, n), interpolation=cv2.INTER_AREA)
    al = r[..., 3:4] / 255
    rgb = np.where(al > 1e-3, r[..., :3] / np.maximum(al, 1e-3), 0)
    out = np.zeros((64, 64, 4), np.float32)
    x0, y0 = (64 - n) // 2, 64 - n
    out[y0:y0 + n, x0:x0 + n, :3] = rgb
    out[y0:y0 + n, x0:x0 + n, 3] = r[..., 3]
    return out.clip(0, 255).astype(np.uint8)

def bbox_height(fr):
    ys = np.where((fr[..., 3] >= 87).any(1))[0]; return ys.max() - ys.min() + 1

def relax_edges(q, mask, centers):
    """Светлит слишком тёмный внешний слой тела (оставляем тёмным только контур снаружи)."""
    H, W = mask.shape
    er = np.zeros_like(mask)
    pad = np.pad(mask, 1)
    inner = pad[1:-1, 1:-1].copy()
    for dy, dx in [(-1, 0), (1, 0), (0, -1), (0, 1)]:
        inner &= pad[1 + dy:H + 1 + dy, 1 + dx:W + 1 + dx]
    ring = mask & ~inner
    lum = (q * 255 * np.array([.2126, .7152, .0722], np.float32)).sum(-1)
    dark = ring & (lum < EDGE_DARK_L)
    if not dark.any():
        return q
    qp = np.pad(q, ((1, 1), (1, 1), (0, 0))); ip = np.pad(inner, 1)
    acc = np.zeros_like(q); cnt = np.zeros(mask.shape, np.float32)
    for dy, dx in [(-1, 0), (1, 0), (0, -1), (0, 1)]:
        nb = ip[1 + dy:H + 1 + dy, 1 + dx:W + 1 + dx]
        acc += qp[1 + dy:H + 1 + dy, 1 + dx:W + 1 + dx] * nb[..., None]; cnt += nb
    has = dark & (cnt > 0)
    mean = acc / np.maximum(cnt, 1)[..., None] * .95
    out = q.copy(); out[has] = mean[has]
    return out

def main(src, dst):
    a = np.array(Image.open(src).convert("RGBA"))
    raw = [[a[r * 64:(r + 1) * 64, c * 64:(c + 1) * 64] for c in range(3)] for r in range(3)]
    ref = max(bbox_height(f) for row in raw for f in row)
    scale = KNIGHT_HEIGHT_PX * CHILD_RATIO / ref
    print(f"рост в исходнике {ref}px -> {round(ref * scale)}px (масштаб {scale:.3f})")
    cells = {}
    for r in range(3):
        row = [shift_up(binarize(scale_cell(raw[r][c], scale)), 1) for c in range(3)]
        idle = row[0]
        cells[r] = row + [breath(idle), shift_up(idle, 1)]
    # 1) тон -> 2) общая палитра по всем кадрам -> 3) контур
    toned = {}
    for r in range(3):
        toned[r] = []
        for fr in cells[r]:
            m = fr[..., 3] > 0
            rgb = tone(fr[..., :3].astype(np.float32) / 255)
            t = fr.copy().astype(np.float32); t[..., :3] = rgb * 255; t[~m, :3] = 0
            toned[r].append(t)
    centers = build_palette([f for r in toned for f in toned[r]])
    out = np.zeros((192, 320, 4), np.uint8)
    for r in range(3):
        for c, fr in enumerate(toned[r]):
            m = fr[..., 3] > 0
            q = quantize(fr[..., :3] / 255.0, m, centers)
            q = relax_edges(q, m, centers)
            q = quantize(q, m, centers)               # возвращаем в палитру
            f = fr.copy(); f[..., :3] = q * 255
            f = outline(f)
            out[r * 64:(r + 1) * 64, c * 64:(c + 1) * 64] = f.clip(0, 255).astype(np.uint8)
    Image.fromarray(out).save(dst, lossless=True, quality=100, method=6)
    print("saved", dst, "colors:", len(np.unique(out[out[..., 3] > 0][:, :3], axis=0)))

if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
