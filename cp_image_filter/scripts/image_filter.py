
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
#    line_buf_0  →  Row RAM 0  (oldest row,   age = 2)
#    line_buf_1  →  Row RAM 1  (previous row, age = 1)
#    cur_row     →  Input pixel shift register (current row, age = 0)
#    win[0..8]   →  3×3 pixel register window (9 flip-flops)
#    sort9 block →  Combinational odd-even transposition network
#
#  Latency  : 1 row — output for row r is produced when row r+1 arrives.
#  Borders  : first/last row and first/last column pass through unchanged.
def median_filter(gray, width, height):
    """
    3x3 median filter — pure integer arithmetic, zero library calls.

    Parameters:
    gray   : flat list of uint8 pixel values, row-major (length = width * height)
    width  : image width  in pixels
    height : image height in pixels

    Returns:
    out : filtered flat list of uint8 pixel values (same length)
    """
    out = [0] * (width * height)

    # Initialise line buffers (HW: pre-load first two rows into row RAMs)
    line_buf_0 = list(gray[0 * width : 1 * width])   # row 0  (oldest)
    line_buf_1 = list(gray[1 * width : 2 * width])   # row 1  (previous)

    # Border: first row passes through unchanged
    for col in range(width):
        out[col] = gray[col]

    # Stream rows 2 … height-1; produce output for rows 1 … height-2
    for row in range(2, height):
        cur_row = list(gray[row * width : (row + 1) * width])
        out_row = row - 1           # the row whose output we produce this cycle

        # Border columns pass through unchanged (HW: mux selects bypass)
        out[out_row * width]             = gray[out_row * width]
        out[out_row * width + width - 1] = gray[out_row * width + width - 1]

        for col in range(1, width - 1):
            # Build 3×3 window — row-major, top-left → bottom-right
            # win[0..2] = top row (line_buf_0), win[3..5] = mid (line_buf_1),
            # win[6..8] = bottom row (cur_row)
            win = [
                line_buf_0[col - 1], line_buf_0[col], line_buf_0[col + 1],
                line_buf_1[col - 1], line_buf_1[col], line_buf_1[col + 1],
                cur_row   [col - 1], cur_row   [col], cur_row   [col + 1],
            ]
            out[out_row * width + col] = median9(win)

        # Advance line buffers (HW: ping-pong / circular row-RAM pointer)
        line_buf_0 = line_buf_1
        line_buf_1 = cur_row

    # Border: last row passes through unchanged
    for col in range(width):
        out[(height - 1) * width + col] = gray[(height - 1) * width + col]

    return out

def save_gray_txt(gray, width, height, file_path):
    """Write pixel values to a text file, one row per line (human-readable)."""
    with open(file_path, 'w') as f:
        for row in range(height):
            line = ' '.join(str(gray[row * width + col]) for col in range(width))
            f.write(line + '\n')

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
    image_path = 'assets/noisy.jpeg'

    bgr_img = cv2.imread(image_path, cv2.IMREAD_COLOR)
    if bgr_img is None:
        raise FileNotFoundError(f"Could not load image: {image_path}")

    height, width = bgr_img.shape[:2]

    # Convert BGR → flat list of [R, G, B]
    img_rgb_flat = bgr_img[:, :, ::-1].reshape(-1, 3).tolist()

    # Grayscale conversion
    gray = grayscale_convert(img_rgb_flat, width, height)
    save_gray_txt(gray, width, height, 'assets/grayscale_image.txt')
    save_hex(gray, 'assets/gray_input.hex')

    # 3×3 median filter (sorting network, no libraries)
    filtered = median_filter(gray, width, height)
    save_hex(filtered, 'assets/gray_filtered.hex')   # $readmemh expected output (golden reference)

    # Reconstruct numpy arrays for display
    gray_img     = flat_to_cv2_gray(gray, width, height)
    filtered_img = flat_to_cv2_gray(filtered, width, height)

    cv2.imshow('Grayscale', gray_img)
    cv2.imshow('Median Filtered (3x3)', filtered_img)
    cv2.waitKey(0)
    cv2.destroyAllWindows()

if __name__ == '__main__':
    main()
