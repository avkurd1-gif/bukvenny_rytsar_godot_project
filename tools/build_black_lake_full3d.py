#!/usr/bin/env python3
"""Data for the full-3D Black Lake: solid outlines of stones and trees cut from
the painting, plus the water and sky textures with those objects removed."""
import json
import runpy
from pathlib import Path
import cv2
import numpy as np

ROOT = Path(__file__).resolve().parent.parent
base = runpy.run_path(str(ROOT / "tools/build_black_lake_3d.py"))  # shares the hand-drawn masks
art, poly, H, W = base["art"], base["poly"], base["H"], base["W"]
OUT = ROOT / "assets/battle_lab/backdrops/black-lake-full3d"
OUT.mkdir(parents=True, exist_ok=True)
STEP = 4

objects, union = [], np.zeros((H, W), np.uint8)


def add(mask, base_row=None, thickness=0.5):
    """thickness: depth of the solid relative to the half width of its outline."""
    global union
    n, labels, stats, _ = cv2.connectedComponentsWithStats(mask)
    for k in range(1, n):
        x, y, w, h, area = stats[k]
        if area < 200:
            continue
        part = (labels == k).astype(np.uint8) * 255
        union |= part
        dist = cv2.distanceTransform(part, cv2.DIST_L2, 5)
        radius = float(max(dist.max(), 1.0))
        bulge = np.sqrt(np.clip(dist * (2 * radius - dist), 0, None))  # round cross-section
        near = cv2.dilate(part, np.ones((STEP * 2 + 1, STEP * 2 + 1), np.uint8))
        xs, ys = np.arange(x - STEP, x + w + STEP * 2, STEP), np.arange(y - STEP, y + h + STEP * 2, STEP)
        t = [[round(float(bulge[min(max(j, 0), H - 1), min(max(i, 0), W - 1)]) * thickness, 2)
              if near[min(max(j, 0), H - 1), min(max(i, 0), W - 1)] else -1 for i in xs] for j in ys]
        objects.append({"x": int(xs[0]), "y": int(ys[0]), "step": STEP, "t": t,
                        "base": int(base_row or (y + h - 4))})


for s in base["stones"]:
    add(poly(s), thickness=0.9)
add(base["front"], base_row=885, thickness=0.8)
add(base["tree_l"], base_row=352, thickness=1.0)
add(base["tree_r"], base_row=303, thickness=1.0)

alpha = cv2.GaussianBlur(union, (0, 0), 0.8)
cv2.imwrite(str(OUT / "objects.png"), np.dstack([art, alpha]))
X = np.arange(W)


def fold(x0, width):
    """Columns x0..x0+width repeated back and forth across the whole image."""
    t = np.mod(X - x0, 2 * width)
    return x0 + np.where(t < width, t, 2 * width - 1 - t)


# Holes under the stones are refilled with clean water from the same image row,
# so perspective stays right and nothing smears.
donor = art[:, fold(560, 400)].astype(np.float32)
hole = cv2.GaussianBlur(cv2.dilate(union, np.ones((21, 21), np.uint8)), (0, 0), 7)[:, :, None] / 255.0
ground = (art * (1 - hole) + donor * hole).astype(np.uint8)
cv2.imwrite(str(OUT / "ground.png"), ground)

# Sky: one with the moon for the painted area, one without it for the surroundings.
clean = art[:, fold(760, 560)].astype(np.float32)
side = np.zeros((H, W), np.float32)
side[:, :330] = 1
side[:, 1490:] = 1
side = cv2.GaussianBlur(side, (0, 0), 30)[:, :, None]
painted_sky = art * (1 - side) + clean * side
branch = np.zeros((H, W), np.float32)
branch[:215, 300:500] = 1
branch[95:205, 372:505] = 0   # keep the moon itself
branch = cv2.GaussianBlur(branch, (0, 0), 10)[:, :, None]
painted_sky = painted_sky * (1 - branch) + clean * branch
cv2.imwrite(str(OUT / "sky.png"), painted_sky.astype(np.uint8))
cv2.imwrite(str(OUT / "sky_around.png"), clean.astype(np.uint8))
(OUT / "solids.json").write_text(json.dumps(objects, separators=(",", ":")))
print(len(objects), "solids")
