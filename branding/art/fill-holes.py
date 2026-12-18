#!/usr/bin/env python3
# SPDX-License-Identifier: MIT
"""Fill the masked areas of an image smoothly from their edges (harmonic fill).

Developer-only helper of branding/art/cut-layers (design.md D2, task 2.2): it hides the logo
in the splash reference to make swoosh.png. Every masked pixel becomes the average of its
neighbors (Laplace's equation, solved coarse to fine), so the fill meets the surrounding
image with no step, unlike a blur or a block average. The result is blended over the source
with the mask, so a soft mask edge stays soft.

    fill-holes.py SOURCE MASK OUTPUT

SOURCE is RGB; MASK is grayscale, white where the image is to be replaced. Needs numpy and
Pillow.
"""

import sys

import numpy as np
from PIL import Image

# Jacobi sweeps per pyramid level; the coarse levels carry the low frequencies.
SWEEPS = 200
COARSEST = 8


def neighbor_mean(u: np.ndarray) -> np.ndarray:
    """Mean of the four neighbors of each pixel, the image edge repeated outward."""
    p = np.pad(u, ((1, 1), (1, 1), (0, 0)), mode="edge")
    return (p[:-2, 1:-1] + p[2:, 1:-1] + p[1:-1, :-2] + p[1:-1, 2:]) * 0.25


def downsample(img: np.ndarray, known: np.ndarray) -> tuple[np.ndarray, np.ndarray]:
    """Halve the size: each 2x2 block is the mean of its known pixels."""
    h, w = known.shape
    h2, w2 = (h + 1) // 2, (w + 1) // 2
    img = np.pad(img, ((0, h2 * 2 - h), (0, w2 * 2 - w), (0, 0)), mode="edge")
    k = np.pad(known, ((0, h2 * 2 - h), (0, w2 * 2 - w)), mode="edge").astype(np.float32)
    weighted = (img * k[..., None]).reshape(h2, 2, w2, 2, -1).sum(axis=(1, 3))
    count = k.reshape(h2, 2, w2, 2).sum(axis=(1, 3))
    small = weighted / np.maximum(count, 1)[..., None]
    return small, count > 0


def solve(img: np.ndarray, known: np.ndarray) -> np.ndarray:
    """Harmonic fill of the pixels where known is False."""
    if known.all():
        return img
    h, w = known.shape
    if min(h, w) > COARSEST and known.any():
        small, small_known = downsample(img, known)
        coarse = solve(small, small_known)
        u = np.repeat(np.repeat(coarse, 2, axis=0), 2, axis=1)[:h, :w]
    else:
        mean = img[known].mean(axis=0) if known.any() else np.zeros(img.shape[2])
        u = np.broadcast_to(mean, img.shape).astype(np.float32)
    u = np.where(known[..., None], img, u)
    for _ in range(SWEEPS):
        u = np.where(known[..., None], img, neighbor_mean(u))
    return u


def main() -> None:
    if len(sys.argv) != 4:
        sys.exit(__doc__)
    src = np.asarray(Image.open(sys.argv[1]).convert("RGB"), dtype=np.float32)
    mask = np.asarray(Image.open(sys.argv[2]).convert("L"), dtype=np.float32) / 255.0
    filled = solve(src, mask == 0)
    out = src * (1 - mask[..., None]) + filled * mask[..., None]
    Image.fromarray(np.clip(out + 0.5, 0, 255).astype(np.uint8)).save(sys.argv[3])


if __name__ == "__main__":
    main()
