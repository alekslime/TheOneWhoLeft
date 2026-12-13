"""Generates ui/hud/occult/rank_frame.png: engraved double frame (78x58 sheet units, drawn at 4x)
for the style-rank letter. python3 tools/gen_rank_frame.py"""
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

K = 4
W, H = 78 * K, 58 * K
BONE = (237, 219, 201)
rng = np.random.default_rng(5)
img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
d = ImageDraw.Draw(img)


def octagon(inset, cut):
    i, c = inset * K, cut * K
    return [(i + c, i), (W - i - c, i), (W - i, i + c), (W - i, H - i - c),
            (W - i - c, H - i), (i + c, H - i), (i, H - i - c), (i, i + c)]


# outer heavy line, inner fine line
d.polygon(octagon(2, 9), outline=BONE + (255,), width=int(2.2 * K))
d.polygon(octagon(6, 6), outline=BONE + (200,), width=int(0.9 * K))

# engraved hatch ticks in the gap, only along the four cut corners
def ticks(p0, p1, n):
    for t in np.linspace(0.12, 0.88, n):
        x = p0[0] + (p1[0] - p0[0]) * t
        y = p0[1] + (p1[1] - p0[1]) * t
        d.line([(x - 1.6 * K, y - 1.6 * K), (x + 1.6 * K, y + 1.6 * K)], fill=BONE + (170,), width=int(0.7 * K))

o = octagon(4, 7.5)
for a, b in [(0, 7), (1, 2), (3, 4), (5, 6)]:
    pass
ticks(o[7], o[0], 4)      # top-left cut
ticks(o[1], o[2], 4)      # top-right cut
ticks(o[3], o[4], 4)      # bottom-right cut
ticks(o[5], o[6], 4)      # bottom-left cut

# thorn diamonds at the left / right middle and a notch top & bottom
def diamond(cx, cy, r):
    d.polygon([(cx, cy - r), (cx + r * 0.7, cy), (cx, cy + r), (cx - r * 0.7, cy)], fill=BONE + (255,))

diamond(2 * K, H / 2, 5 * K)
diamond(W - 2 * K, H / 2, 5 * K)
for cx in (W / 2,):
    d.polygon([(cx - 5 * K, 2 * K), (cx, 6.5 * K), (cx + 5 * K, 2 * K)], fill=BONE + (255,))
    d.polygon([(cx - 5 * K, H - 2 * K), (cx, H - 6.5 * K), (cx + 5 * K, H - 2 * K)], fill=BONE + (255,))

# engraved grain: speckle the alpha so the lines look inked, not vector-clean
a = np.array(img).astype(float)
grain = 0.72 + 0.28 * rng.random(a.shape[:2])
a[..., 3] *= grain
img = Image.fromarray(a.clip(0, 255).astype(np.uint8), "RGBA").filter(ImageFilter.GaussianBlur(0.6))
img.save("ui/hud/occult/rank_frame.png")
print("wrote rank_frame.png", img.size)
