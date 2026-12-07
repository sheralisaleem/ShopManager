from PIL import Image
import os

source_png = "wwwroot/images/logo-emblem.png"
if not os.path.exists(source_png):
    source_png = "wwwroot/images/logo.png"

img = Image.open(source_png)
if img.mode != "RGBA":
    img = img.convert("RGBA")

# Standard Windows icon dimensions
sizes = [(16, 16), (24, 24), (32, 32), (48, 48), (64, 64), (128, 128), (256, 256)]

# Save to root and wwwroot
root_ico = "nadeem-traders.ico"
favicon_ico = "wwwroot/favicon.ico"

img.save(root_ico, format="ICO", sizes=sizes)
img.save(favicon_ico, format="ICO", sizes=sizes)

print(f"Generated {root_ico} ({os.path.getsize(root_ico)} bytes)")
print(f"Generated {favicon_ico} ({os.path.getsize(favicon_ico)} bytes)")
