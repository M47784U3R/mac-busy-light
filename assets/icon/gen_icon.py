from PIL import Image, ImageDraw

size = 1024
img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
d = ImageDraw.Draw(img)

# rounded-square dark background, macOS-style
pad = 40
d.rounded_rectangle([pad, pad, size - pad, size - pad], radius=220, fill=(28, 30, 34, 255))

# traffic light body
body_w, body_h = 340, 620
bx0 = (size - body_w) // 2
by0 = (size - body_h) // 2 - 20
bx1 = bx0 + body_w
by1 = by0 + body_h
d.rounded_rectangle([bx0, by0, bx1, by1], radius=70, fill=(52, 55, 62, 255))

r = 110
cx = size // 2
red_cy = by0 + 150
green_cy = by1 - 150
d.ellipse([cx - r, red_cy - r, cx + r, red_cy + r], fill=(255, 59, 48, 255))
d.ellipse([cx - r, green_cy - r, cx + r, green_cy + r], fill=(48, 209, 88, 255))

img.save("/Users/matt/Dev/mac-busy-light/assets/icon/icon_1024.png")
