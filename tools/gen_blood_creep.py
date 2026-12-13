"""Generates ui/hud/occult/blood_creep_right.png: an irregular blood mass on the right
screen edge with veins creeping inward. Re-run to tweak (python3 tools/gen_blood_creep.py)."""
import math
import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import gaussian_filter, gaussian_filter1d

SEED = 11
W, H, SS = 300, 941, 2
rng = np.random.default_rng(SEED)
SRC = "ui/hud/occult/blood_border_right.png"
OUT = "ui/hud/occult/blood_creep_right.png"


def norm(a):
    a = a - a.min()
    return a / max(a.max(), 1e-6)


def noise1d(n, sigmas=(90, 35, 12), weights=(1.0, 0.6, 0.25)):
    out = np.zeros(n)
    for s, w in zip(sigmas, weights):
        out += w * norm(gaussian_filter1d(rng.normal(size=n), s, mode="wrap"))
    return norm(out)


def noise2d(shape, sigma):
    return norm(gaussian_filter(rng.normal(size=shape), sigma)) * 2 - 1


# ---- how deep the mass reaches at each row (irregular: thin stretches, big blooms) ----
depth = 34 + 118 * noise1d(H) ** 1.7
xr = (W - 1 - np.arange(W))[None, :].repeat(H, 0).astype(float)        # distance from right edge
edge = depth[:, None] + 30 * noise2d((H, W), 5) + 14 * noise2d((H, W), 2)
solid = np.clip((edge - xr) / 22.0, 0, 1)
core = np.clip((edge - xr) / 70.0, 0, 1)
alpha = solid * (0.5 + 0.5 * core)

# ---- cell/vein detail from the existing border art, mirrored across the mass ----
src = np.array(Image.open(SRC).convert("RGBA")).astype(float)[:, :71]
lum_min = src[..., :3].min(axis=2)
src[lum_min > 90, :3] = (40, 0, 2)            # drop the white ornament
base = np.array([38, 0, 2], float)
a_s = src[..., 3:4] / 255.0
detail_src = src[..., :3] * a_s + base * (1 - a_s)
tiles = []
flip = False
while sum(t.shape[1] for t in tiles) < W:
    tiles.append(detail_src[:, ::-1] if flip else detail_src)
    flip = not flip
detail = np.concatenate(tiles, axis=1)[:, :W][:, ::-1]
mass_rgb = detail * (0.55 + 0.45 * core[..., None])
mass = np.dstack([mass_rgb, alpha * 255.0]).clip(0, 255).astype(np.uint8)
mass_img = Image.fromarray(mass, "RGBA")

# ---- veins ----
vein = Image.new("RGBA", (W * SS, H * SS), (0, 0, 0, 0))
d = ImageDraw.Draw(vein)


def grow(x, y, ang, length, width, level):
    step = 3.0
    n = int(length / step)
    px, py = x, y
    for i in range(n):
        ang += rng.normal(0, 0.22)
        ang += 0.06 * math.sin(math.pi - ang)         # lean back toward "inward" (left)
        nx, ny = px + math.cos(ang) * step, py + math.sin(ang) * step
        w = max(width * (1 - i / n) ** 0.8, 0.5)
        p0, p1 = (px * SS, py * SS), (nx * SS, ny * SS)
        d.line([p0, p1], fill=(70, 0, 0, 200), width=int(w * SS * 2.2))
        d.line([p0, p1], fill=(176, 8, 8, 245), width=max(int(w * SS), 1))
        if w > 1.6:
            d.line([p0, p1], fill=(225, 38, 30, 180), width=max(int(w * SS * 0.35), 1))
        if level < 3 and rng.random() < 0.05 and w > 0.9:
            grow(nx, ny, ang + rng.choice([-1, 1]) * rng.uniform(0.45, 1.0),
                 (length - i * step) * rng.uniform(0.35, 0.65), w * 0.7, level + 1)
        px, py = nx, ny
        if px < 0:
            break


n_seeds = 30
for _ in range(n_seeds):
    y = rng.uniform(10, H - 10)
    x = W - 1 - depth[int(y)] + rng.uniform(-10, 14)
    length = 80 + 250 * rng.random() ** 1.8          # mostly medium, a few nearly across
    grow(x, y, math.pi + rng.normal(0, 0.45), length, rng.uniform(2.6, 4.4), 0)

vein = vein.resize((W, H), Image.LANCZOS)
va = np.array(vein).astype(float)
fade = 1.0 - 0.45 * (xr / W)                        # a little weaker far from the edge
va[..., 3] *= fade
vein = Image.fromarray(va.clip(0, 255).astype(np.uint8), "RGBA")

out = Image.new("RGBA", (W, H), (0, 0, 0, 0))
out.alpha_composite(mass_img)
out.alpha_composite(vein)
out.save(OUT)
print("wrote", OUT, out.size)
