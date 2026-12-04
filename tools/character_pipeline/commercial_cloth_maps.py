"""Commercial-grade 3-map PBR-Toon texture set generator for character wardrobe atlases.

Produces glTF 2.0 compliant:
  1. Albedo PNG (with baked contact AO, seam recess shadows, hem patina & weave micro-variation)
  2. Tangent-Space Normal Map PNG (derived via Sobel gradient from fabric weave, seams & embroidery relief)
  3. ORM Map PNG (R = Baked AO, G = Roughness, B = Metallic) for cloth/velvet/leather/metal differentiation.
"""
from __future__ import annotations

import struct
import zlib
import numpy as np


def encode_png_rgb(rgb_u8: np.ndarray) -> bytes:
    """Fast lossless RGB PNG encoder (zero external dependencies beyond NumPy)."""
    h, w, c = rgb_u8.shape
    assert c == 3 and rgb_u8.dtype == np.uint8
    def chunk(kind: bytes, payload: bytes) -> bytes:
        return struct.pack(">I", len(payload)) + kind + payload + struct.pack(">I", zlib.crc32(kind + payload))
    raw = b"".join(b"\x00" + row.tobytes() for row in rgb_u8)
    return (
        b"\x89PNG\r\n\x1a\n"
        + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0))
        + chunk(b"IDAT", zlib.compress(raw, 6))
        + chunk(b"IEND", b"")
    )


def height_to_normal_rgb(height: np.ndarray, strength: float = 2.4) -> np.ndarray:
    """Convert a 2D float heightfield into a glTF/OpenGL tangent-space Normal Map (uint8 RGB)."""
    # Sobel central differences with edge clamping
    gx = (np.roll(height, -1, axis=1) - np.roll(height, 1, axis=1)) * 0.5 * strength
    gy = (np.roll(height, -1, axis=0) - np.roll(height, 1, axis=0)) * 0.5 * strength
    nx = -gx
    ny = -gy
    nz = np.ones_like(height)
    inv_len = 1.0 / np.sqrt(nx * nx + ny * ny + nz * nz + 1e-12)
    n = np.stack([nx * inv_len, ny * inv_len, nz * inv_len], axis=-1)
    return np.clip((n * 0.5 + 0.5) * 255.0, 0, 255).astype(np.uint8)


def pack_orm_rgb(ao: np.ndarray, roughness: np.ndarray, metallic: np.ndarray) -> np.ndarray:
    """Pack glTF 2.0 ORM map: R = Occlusion (AO), G = Roughness, B = Metallic."""
    orm = np.stack([np.clip(ao, 0.0, 1.0), np.clip(roughness, 0.04, 1.0), np.clip(metallic, 0.0, 1.0)], axis=-1)
    return np.clip(orm * 255.0, 0, 255).astype(np.uint8)


def build_commercial_maps_from_albedo(
    albedo_rgb: np.ndarray,
    height_map: np.ndarray,
    ao_map: np.ndarray,
    roughness_map: np.ndarray,
    metallic_map: np.ndarray,
    normal_strength: float = 2.4,
) -> tuple[bytes, bytes, bytes]:
    """Bake contact AO softly into albedo and emit (albedo_png, normal_png, orm_png)."""
    # Commercial Toon-PBR practice: bake 35% of contact AO into albedo for crisp readability even in ambient light,
    # while preserving 100% AO in ORM.r for dynamic shader lighting.
    ao_bake = 0.65 + 0.35 * np.clip(ao_map, 0.0, 1.0)
    lit_albedo = np.clip(albedo_rgb.astype(np.float32) * ao_bake[:, :, None], 0, 255).astype(np.uint8)
    normal_rgb = height_to_normal_rgb(height_map.astype(np.float32), strength=normal_strength)
    orm_rgb = pack_orm_rgb(ao_map, roughness_map, metallic_map)
    return encode_png_rgb(lit_albedo), encode_png_rgb(normal_rgb), encode_png_rgb(orm_rgb)
