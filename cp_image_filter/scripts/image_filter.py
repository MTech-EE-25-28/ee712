
import cv2
import numpy as np

def grayscale_convert(img_rgb_flat, width, height):
    """
    Convert a flat list of [R, G, B] triples (row-major) to a flat grayscale list.
    In hardware, we can directly get gray values from Y
    Parameters:
        img_rgb_flat : list of [R, G, B]  (length = width * height)
        width, height: image dimensions

    Returns:
        gray : flat list of uint8 gray values (length = width * height)
    """
    gray = [0] * (width * height)
    for idx in range(width * height):
        r, g, b = img_rgb_flat[idx][0], img_rgb_flat[idx][1], img_rgb_flat[idx][2]
        gray[idx] = int(0.301 * r + 0.586 * g + 0.113 * b)
    return gray

#  SORTING NETWORK  —  Odd-Even Transposition Sort (9 elements)
#
#  Total comparators: 36 — 4 per stage × 9 stages
#
#  Even stages:  cs(0,1)  cs(2,3)  cs(4,5)  cs(6,7)   — index 8 unpaired
#  Odd  stages:  cs(1,2)  cs(3,4)  cs(5,6)  cs(7,8)   — index 0 unpaired

def compare_and_swap(a, b):
    """One hardware comparator cell: returns (min, max)."""
    return (b, a) if a > b else (a, b)

def sort9(v):
    """
    Sort a 9-element list using odd-even transposition sort.
    Returns a new sorted list (ascending).
    """
    v = list(v)

    def cs(i, j):
        v[i], v[j] = compare_and_swap(v[i], v[j])

    # 9 stages — comparators within each stage are fully parallel in HW
    cs(0,1); cs(2,3); cs(4,5); cs(6,7)   # stage 1 (even)
    cs(1,2); cs(3,4); cs(5,6); cs(7,8)   # stage 2 (odd)
    cs(0,1); cs(2,3); cs(4,5); cs(6,7)   # stage 3 (even)
    cs(1,2); cs(3,4); cs(5,6); cs(7,8)   # stage 4 (odd)
    cs(0,1); cs(2,3); cs(4,5); cs(6,7)   # stage 5 (even)
    cs(1,2); cs(3,4); cs(5,6); cs(7,8)   # stage 6 (odd)
    cs(0,1); cs(2,3); cs(4,5); cs(6,7)   # stage 7 (even)
    cs(1,2); cs(3,4); cs(5,6); cs(7,8)   # stage 8 (odd)
    cs(0,1); cs(2,3); cs(4,5); cs(6,7)   # stage 9 (even)
    # print(v)  # debug: print sorted list
    return v

def median9(v):
    """Return the median of a flat 9-element list (5th of 9 after sorting)."""
    return sort9(v)[4]

#  3×3 MEDIAN FILTER  —  Streaming line-buffer architecture
#
#  Hardware model:
#    line_buf_1  →  Row RAM 1  (previous row,   age = 1)
#    line_buf_2  →  Row RAM 2  (oldest row,      age = 2)
#    shift regs  →  bot0/bot1/bot2 = cols c-2, c-1, c of current row
#    win[0..8]   →  3×3 pixel register window (9 flip-flops)
#    sort9 block →  Combinational odd-even transposition network
#
#  Border policy (matches Verilog interior = row_count>=2 && col_count>=2):
#    Rows 0, 1           : pass through unchanged
#    Cols 0, 1 (rows≥2)  : pass through unchanged
#    All other positions : median of rows[r-2..r], cols[c-2..c]  (bottom-right anchored)
#
#  Output is in row-major streaming order: output[r][c] corresponds to input[r][c].
def median_filter(gray, width, height):
    """
    3x3 median filter — exact hardware model.
    Window: bottom-right anchored at (r,c) using rows r-2..r, cols c-2..c.
    Border: rows 0,1 and cols 0,1 pass through unchanged.

    Parameters:
    gray   : flat list of uint8 pixel values, row-major (length = width * height)
    width  : image width  in pixels
    height : image height in pixels

    Returns:
    out : filtered flat list of uint8 pixel values (same length)
    """
    out = [0] * (width * height)

    for r in range(height):
        for c in range(width):
            idx = r * width + c
            if r < 2 or c < 2:
                # Border: pass through unchanged
                out[idx] = gray[idx]
            else:
                # Interior: 3×3 window bottom-right anchored at (r, c)
                # rows r-2, r-1, r  ×  cols c-2, c-1, c
                win = [
                    gray[(r-2)*width + c-2], gray[(r-2)*width + c-1], gray[(r-2)*width + c],
                    gray[(r-1)*width + c-2], gray[(r-1)*width + c-1], gray[(r-1)*width + c],
                    gray[ r   *width + c-2], gray[ r   *width + c-1], gray[ r   *width + c],
                ]
                out[idx] = median9(win)

    return out

def save_hex(gray, file_path):
    """
    Write one hex byte per line
    """
    with open(file_path, 'w') as f:
        for val in gray:
            f.write(f'{val:02X}\n')

def flat_to_cv2_gray(gray, width, height):
    """Reconstruct a cv2-compatible uint8 grayscale numpy array from a flat list."""
    return np.array(gray, dtype=np.uint8).reshape((height, width))

#  main function
def main():
    image_path = './scripts/assets/noisy.jpeg'

    bgr_img = cv2.imread(image_path, cv2.IMREAD_COLOR)
    if bgr_img is None:
        raise FileNotFoundError(f"Could not load image: {image_path}")

    height, width = bgr_img.shape[:2]

    # Convert BGR → flat list of [R, G, B]
    img_rgb_flat = bgr_img[:, :, ::-1].reshape(-1, 3).tolist()

    # Grayscale conversion
    gray = grayscale_convert(img_rgb_flat, width, height)
    save_hex(gray, './Verilog/dumps/gray_input.hex')

    # 3×3 median filter (border pixels pass through unchanged)
    filtered = median_filter(gray, width, height)
    save_hex(filtered, './Verilog/dumps/gray_filtered.hex')   # $readmemh golden reference

    # Verify pixel counts
    expected = width * height
    for label, path in [('gray_input.hex',    './Verilog/dumps/gray_input.hex'),
                        ('gray_filtered.hex', './Verilog/dumps/gray_filtered.hex')]:
        with open(path) as fh:
            count = sum(1 for line in fh if line.strip())
        status = 'OK' if count == expected else 'MISMATCH!'
        print(f"{label}: {count} entries (expected {width}x{height}={expected}) — {status}")

    # Reconstruct numpy arrays for display
    gray_img     = flat_to_cv2_gray(gray, width, height)
    filtered_img = flat_to_cv2_gray(filtered, width, height)

    cv2.imshow('Grayscale', gray_img)
    cv2.imshow('Median Filtered (3x3)', filtered_img)
    cv2.waitKey(0)
    cv2.destroyAllWindows()

if __name__ == '__main__':
    main()
