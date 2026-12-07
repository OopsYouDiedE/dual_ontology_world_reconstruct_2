"""Paint a semi-realistic anime eye texture (sclera + iris + highlights) for eyeball UV maps.

UV space: v grows upward, origin bottom-left. Pixel = (u*W, (1-v)*H).
Usage: python -I anime_eye_texture.py OUT.png
"""
import sys
import numpy as np
from PIL import Image

DEFAULT_PALETTE = {
    "sclera": (236, 232, 228), "sclera_tint": (225, 214, 212),
    "iris_top": (54, 45, 42), "iris_mid": (90, 76, 68), "iris_bot": (132, 112, 98),
    "limbal": (30, 25, 24), "pupil": (16, 13, 13),
    "catch_main": (252, 252, 250), "catch_sub": (238, 238, 242),
}


def _smooth(a, b, x):
    """GLSL-style smoothstep; works when a > b too (inverted edge)."""
    t = np.clip((x - a) / (b - a), 0.0, 1.0)
    return t * t * (3 - 2 * t)


def _lerp(a, b, t):
    return a + (b - a) * t[..., None]


def _unit_px(v):
    """UV direction -> pixel-space unit vector (flip y)."""
    d = np.array([v[0], -v[1]], dtype=np.float64)
    return d / np.linalg.norm(d)


def paint_anime_eye(out_path, irises, size=1024, supersample=2, palette=None, catchlights=True) -> None:
    pal = {k: np.array(v, dtype=np.float64) for k, v in {**DEFAULT_PALETTE, **(palette or {})}.items()}
    S = size * supersample
    ys, xs = np.mgrid[0:S, 0:S].astype(np.float64)
    img = np.empty((S, S, 3)) ; img[:] = pal["sclera"]
    rng = np.random.default_rng(7)
    phases = rng.uniform(0, 2 * np.pi, 3)

    for ir in irises:
        r = ir["radius"] * S
        c = np.array([ir["center"][0] * S, (1 - ir["center"][1]) * S])
        up, right = _unit_px(ir["up"]), _unit_px(ir["right"])
        aa = max(0.015 * r, 1e-6)  # edge softness ~1.5% of r
        dx, dy = xs - c[0], ys - c[1]
        d = np.hypot(dx, dy)
        along_up = dx * up[0] + dy * up[1]
        along_right = dx * right[0] + dy * right[1]

        # 2. sclera shade toward the up side + pinkish outer ring
        near = d < 2.2 * r
        t = along_up / (2.2 * r)
        # fade the darkening out toward 2.2r so the shaded disc has no hard rim
        shade = 1.0 - 0.20 * _smooth(-0.2, 1.0, t) * _smooth(2.2 * r, 1.8 * r, d)
        ring = 0.25 * _smooth(1.6 * r, 1.6 * r + aa * 4, d) * _smooth(2.2 * r, 2.2 * r - aa * 4, d)
        shaded = img * shade[..., None]
        shaded = _lerp(shaded, np.broadcast_to(pal["sclera_tint"], img.shape), ring)
        img = np.where(near[..., None], shaded, img)

        # 3. iris: vertical gradient, collarette, fibres, limbal ring
        tv = np.clip(along_up / r, -1, 1)
        top_w, bot_w = np.clip(tv, 0, 1), np.clip(-tv, 0, 1)
        grad = _lerp(_lerp(np.broadcast_to(pal["iris_mid"], img.shape), pal["iris_top"], top_w),
                     np.broadcast_to(pal["iris_bot"], img.shape), bot_w)
        col = grad * (1 + 0.12 * _smooth(0.50 * r - aa, 0.50 * r + aa, d) * _smooth(0.72 * r + aa, 0.72 * r - aa, d))[..., None]
        ang = np.arctan2(dy, dx)
        noise = sum(np.sin(f * ang + p) for f, p in zip((23, 41, 67), phases)) / 3.0
        col = col * (1 + 0.07 * noise)[..., None]
        limbal = _smooth(0.86 * r - 0.06 * r, 0.86 * r + 0.02 * r, d)
        col = _lerp(col, np.broadcast_to(pal["limbal"], img.shape), limbal)

        # 4. pupil
        col = _lerp(col, np.broadcast_to(pal["pupil"], img.shape), _smooth(0.40 * r + aa, 0.40 * r - aa, d))

        # 5. upper-lid shadow over the iris
        lid = 1.0 - 0.28 * _smooth(0.35 * r, 0.65 * r, along_up)
        col = col * lid[..., None]

        iris_mask = _smooth(r + aa, r - aa, d)
        img = _lerp(img, col, iris_mask)

        # 6. catchlights (unshaded, painted last; off when the model carries highlight meshes)
        if not catchlights:
            continue
        def ellipse(off_up, off_right, ra, rb):
            ex = along_right - off_right * r
            ey = along_up - off_up * r
            e = np.hypot(ex / (ra * r), ey / (rb * r))  # 1.0 at the rim
            return _smooth(1 + aa / (rb * r), 1 - aa / (rb * r), e)
        m = ellipse(0.42, -0.34, 0.19, 0.15)
        img = _lerp(img, np.broadcast_to(pal["catch_main"], img.shape), m)
        m = ellipse(-0.40, 0.36, 0.075, 0.075) * 0.7
        img = _lerp(img, np.broadcast_to(pal["catch_sub"], img.shape), m)

    out = Image.fromarray(np.clip(img, 0, 255).astype(np.uint8), "RGB")
    if supersample > 1:
        out = out.resize((size, size), Image.LANCZOS)
    out.save(out_path)


if __name__ == "__main__":
    paint_anime_eye(sys.argv[1], [
        {"center": (0.29, 0.30), "radius": 0.135, "up": (0, 1), "right": (1, 0)},
        {"center": (0.70, 0.70), "radius": 0.135, "up": (0, 1), "right": (-1, 0)},
    ])
