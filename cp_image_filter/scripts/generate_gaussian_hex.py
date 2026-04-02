"""
scripts/generate_gaussian_hex.py
=================================
Software golden reference for the Verilog Gaussian filter.

Gaussian kernel (matches gaussian_core.v exactly):
    [ 1  2  1 ]
    [ 2  4  2 ]  × (1/16)
    [ 1  2  1 ]

Border policy (matches gaussian_top.v interior flag):
    Rows 0, 1           : pass through unchanged
    Cols 0, 1 (rows≥2)  : pass through unchanged

Usage:
    python scripts/generate_gaussian_hex.py [image_path]

If no image path is given, a synthetic 225×225 test image is generated.

Outputs:
    Verilog/dumps/gray_input.hex       — grayscale input  (one hex byte/line)
    Verilog/dumps/gray_filtered.hex    — blurred output   (one hex byte/line)
"""

import os
import sys
import numpy as np

# Optional cv2 — only needed for real image loading / display
try:
    import cv2
    HAS_CV2 = True
except ImportError:
    HAS_CV2 = False


# ─── Colour → grayscale conversion (matches image_filter.v reference script) ──
def grayscale_convert(img_rgb_flat, width, height):
    gray = [0] * (width * height)
    for idx in range(width * height):
        r, g, b = img_rgb_flat[idx]
        gray[idx] = int(0.301 * r + 0.586 * g + 0.113 * b)
    return gray


# ─── 3×3 Gaussian filter — software model ─────────────────────────────────────
def gaussian_filter(gray, width, height):
    """
    Exact software model of gaussian_top.v + gaussian_core.v.

    Kernel weights: corners×1, edge-centres×2, centre×4, divisor=16.
    Window: bottom-right anchored at (r, c) → rows r-2..r, cols c-2..c.
    Border: rows 0,1 and cols 0,1 pass through unchanged.
    Truncation: integer right-shift (>> 4), matching Verilog truncation.
    """
    out = list(gray)   # copy; border pixels are already correct

    for r in range(2, height):
        for c in range(2, width):
            p = [
                gray[(r-2)*width + (c-2)], gray[(r-2)*width + (c-1)], gray[(r-2)*width + c],
                gray[(r-1)*width + (c-2)], gray[(r-1)*width + (c-1)], gray[(r-1)*width + c],
                gray[ r   *width + (c-2)], gray[ r   *width + (c-1)], gray[ r   *width + c],
            ]
            raw = (p[0] + 2*p[1] + p[2]
                 + 2*p[3] + 4*p[4] + 2*p[5]
                 + p[6] + 2*p[7] + p[8])
            out[r * width + c] = raw >> 4   # integer truncation = Verilog >> 4
    return out


# ─── Hex file I/O ─────────────────────────────────────────────────────────────
def save_hex(data, path):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, 'w') as f:
        for v in data:
            f.write(f'{int(v) & 0xFF:02X}\n')
    print(f"Wrote {len(data)} entries → {path}")


def load_hex(path):
    with open(path) as f:
        return [int(line.strip(), 16) for line in f if line.strip()]


# ─── Synthetic test image (no cv2 required) ───────────────────────────────────
def make_synthetic(width, height):
    """Checkerboard with noise spikes — same as testbench."""
    img = []
    for r in range(height):
        for c in range(width):
            img.append(200 if (r + c) % 2 == 0 else 50)

    # Noise spikes
    if width > 6 and height > 5:
        img[1 * width + 1] = 255
        img[3 * width + 4] = 0
        img[5 * width + 6] = 240
    return img


# ─── Main ─────────────────────────────────────────────────────────────────────
def main():
    out_dir = './Verilog/dumps'

    if len(sys.argv) > 1 and HAS_CV2:
        # Real image path provided
        image_path = sys.argv[1]
        bgr = cv2.imread(image_path, cv2.IMREAD_COLOR)
        if bgr is None:
            raise FileNotFoundError(f"Cannot load: {image_path}")
        height, width = bgr.shape[:2]
        img_rgb_flat = bgr[:, :, ::-1].reshape(-1, 3).tolist()
        gray = grayscale_convert(img_rgb_flat, width, height)
        print(f"Loaded {image_path}: {width}×{height}")
    else:
        # Synthetic 225×225 test image
        width, height = 225, 225
        gray = make_synthetic(width, height)
        print(f"Using synthetic {width}×{height} checkerboard image")

    filtered = gaussian_filter(gray, width, height)

    save_hex(gray,     f'{out_dir}/gray_input.hex')
    save_hex(filtered, f'{out_dir}/gray_filtered.hex')

    # Verify pixel counts
    expected = width * height
    for label, path in [('gray_input.hex',    f'{out_dir}/gray_input.hex'),
                        ('gray_filtered.hex', f'{out_dir}/gray_filtered.hex')]:
        with open(path) as fh:
            count = sum(1 for line in fh if line.strip())
        status = 'OK' if count == expected else 'MISMATCH!'
        print(f"  {label}: {count} entries (expected {width}×{height}={expected}) — {status}")

    # Optional: display with cv2
    if HAS_CV2:
        gray_arr     = np.array(gray,     dtype=np.uint8).reshape((height, width))
        filtered_arr = np.array(filtered, dtype=np.uint8).reshape((height, width))
        cv2.imshow('Grayscale Input', gray_arr)
        cv2.imshow('Gaussian Filtered (3×3)', filtered_arr)
        cv2.waitKey(0)
        cv2.destroyAllWindows()


if __name__ == '__main__':
    main()
