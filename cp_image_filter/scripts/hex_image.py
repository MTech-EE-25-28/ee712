import numpy as np
import cv2

file_path = "./Verilog/dumps/gray_input.hex"
width = 225
height = 225

with open(file_path, "r") as f:   # read as text, not binary
    hex_values = f.read().split()

# Convert hex strings → integers
pixels = [int(x, 16) for x in hex_values]

# Convert to numpy array
img = np.array(pixels, dtype=np.uint8)

# Check size
expected_size = width * height
if img.size != expected_size:
    raise ValueError(f"Size mismatch: expected {expected_size}, got {img.size}")

# Reshape
img = img.reshape((height, width))

# Display
cv2.imshow("Grayscale Image", img)
cv2.waitKey(0)
cv2.destroyAllWindows()