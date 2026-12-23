#!/usr/bin/env python3
"""Split the painted Black Lake into depth layers. No pixel of the art is repainted
except the areas hidden behind cut-outs, which are inpainted."""
from pathlib import Path
import cv2
import numpy as np

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "assets/battle_lab/backdrops/black-lake-painted.png"
OUT = ROOT / "assets/battle_lab/backdrops/black-lake-3d"
OUT.mkdir(parents=True, exist_ok=True)

art = cv2.imread(str(SRC))
H, W = art.shape[:2]


def poly(*shapes):
    m = np.zeros((H, W), np.uint8)
    for s in shapes:
        cv2.fillPoly(m, [np.array(s, np.int32)], 255)
    return m


# --- trees: thick parts by polygon, thin branches by contrast against the sky
trunk_l = poly([(0, 0), (22, 0), (40, 130), (62, 215), (95, 190), (130, 150), (142, 158),
                (112, 195), (82, 235), (80, 300), (104, 352), (60, 356), (24, 345), (20, 265), (0, 215)])
crown_l = poly([(0, 0), (400, 0), (450, 85), (330, 190), (200, 215), (80, 300), (0, 250)])
trunk_r = poly([(1508, 0), (1600, 0), (1668, 55), (1700, 0), (1768, 0), (1700, 80), (1690, 170),
                (1668, 260), (1668, 305), (1622, 305), (1642, 250), (1645, 130), (1632, 80), (1560, 45)])

lab = cv2.cvtColor(art, cv2.COLOR_BGR2LAB).astype(np.float32)
smooth = cv2.cvtColor(cv2.medianBlur(art, 31), cv2.COLOR_BGR2LAB).astype(np.float32)
diff = np.linalg.norm(lab - smooth, axis=2)
purple = lab[:, :, 1] - 128  # magenta-green axis: the bark is purple, the sky is not
branches = (((diff > 9) & (purple > 4)) | ((diff > 16) & (lab[:, :, 0] < smooth[:, :, 0]))).astype(np.uint8) * 255
moon = poly([(385, 100), (490, 100), (490, 195), (385, 195)])
branches[moon > 0] = 0
tree_l = trunk_l | (branches & crown_l)
tree_r = trunk_r

# --- foreground stones and grass along the bottom edge
front = poly(
    [(0, 738), (60, 733), (115, 755), (150, 800), (185, 775), (230, 768), (275, 815), (300, 850),
     (420, 866), (455, 815), (505, 785), (560, 795), (600, 855), (680, 872), (720, 830), (790, 828),
     (850, 887), (0, 887)],
    [(975, 850), (990, 815), (1040, 780), (1100, 785), (1140, 825), (1150, 850), (1185, 887), (985, 887)],
    [(1140, 887), (1180, 850), (1240, 842), (1300, 887)],
    [(1360, 887), (1385, 800), (1430, 765), (1475, 800), (1485, 850), (1560, 815), (1640, 770),
     (1700, 735), (1773, 715), (1773, 887)],
)

# --- side stones: stay on the ground, but rise out of the water
stones = [
    [(0, 320), (20, 318), (22, 345), (0, 345)], [(175, 318), (215, 307), (290, 316), (295, 332), (180, 333)],
    [(175, 378), (215, 345), (265, 342), (345, 357), (372, 400), (300, 415), (240, 428), (180, 410)],
    [(0, 410), (50, 390), (130, 396), (170, 440), (120, 455), (60, 432), (0, 440)],
    [(0, 440), (55, 428), (100, 440), (135, 490), (95, 515), (0, 515)],
    [(170, 525), (195, 508), (245, 512), (260, 545), (215, 552), (172, 547)],
    [(0, 545), (100, 530), (155, 535), (170, 565), (120, 580), (90, 590), (0, 595)],
    [(0, 640), (60, 620), (120, 585), (190, 598), (217, 640), (150, 665), (60, 680), (0, 680)],
    [(50, 682), (150, 675), (170, 700), (60, 705)],
    [(1322, 300), (1400, 278), (1480, 285), (1550, 305), (1480, 322), (1400, 325), (1335, 318)],
    [(1425, 335), (1500, 305), (1580, 312), (1625, 345), (1540, 362), (1430, 352)],
    [(1525, 375), (1570, 342), (1650, 355), (1700, 385), (1630, 400), (1530, 392)],
    [(1455, 445), (1500, 427), (1590, 430), (1615, 470), (1550, 478), (1470, 462)],
    [(1595, 415), (1650, 392), (1750, 405), (1773, 450), (1700, 460), (1600, 450)],
    [(1495, 525), (1545, 485), (1600, 488), (1632, 535), (1570, 548), (1500, 540)],
    [(1590, 478), (1650, 462), (1730, 468), (1773, 500), (1773, 530), (1660, 540), (1610, 515)],
    [(1680, 585), (1705, 550), (1773, 520), (1773, 610), (1720, 600)],
    [(1598, 660), (1650, 605), (1720, 592), (1773, 625), (1773, 720), (1700, 715), (1600, 680)],
]
height = np.zeros((H, W), np.float32)
for s in stones:
    m = poly(s)
    d = cv2.distanceTransform(m, cv2.DIST_L2, 5)
    if d.max() > 0:
        height = np.maximum(height, np.sqrt(np.clip(d / d.max(), 0, 1)))
height = cv2.GaussianBlur(height, (0, 0), 4)
cv2.imwrite(str(OUT / "relief.png"), (height * 255).astype(np.uint8))


def cutout(name, mask):
    mask = cv2.morphologyEx(mask, cv2.MORPH_CLOSE, np.ones((3, 3), np.uint8))
    alpha = cv2.GaussianBlur(mask, (0, 0), 0.8)
    # bleed colour outwards so filtering never picks up a dark fringe
    cv2.imwrite(str(OUT / f"{name}.png"), np.dstack([art, alpha]))


cutout("tree_left", tree_l)
cutout("tree_right", tree_r)
cutout("front", front)

hole = cv2.dilate(tree_l | tree_r | front, np.ones((11, 11), np.uint8))
back = cv2.inpaint(art, hole, 9, cv2.INPAINT_TELEA)
cv2.imwrite(str(OUT / "back.png"), back)
print("layers written to", OUT)
