#!/usr/bin/env python3
"""LOST WORLD Phase 4 placeholder sprites (PIL). NPCs 32x48, Pip 24x24,
hut 96x80, crate 32x32, icons 32x32. Original, drawn here for this project."""
from PIL import Image, ImageDraw
import os

BASE = os.path.expanduser("~/workspace/lost-world/game/assets/sprites")


def px(d, x, y, w, h, c):
    d.rectangle([x, y, x + w - 1, y + h - 1], fill=c)


def save(img, path):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    img.save(path)
    print("wrote", path)


# --- Elder Nara (32x48): long grey-blue robe, white hair, wooden staff ---
img = Image.new("RGBA", (32, 48), (0, 0, 0, 0))
d = ImageDraw.Draw(img)
px(d, 11, 4, 10, 9, (230, 230, 225, 255))    # white hair/head
px(d, 11, 4, 10, 3, (245, 245, 240, 255))
px(d, 13, 8, 2, 2, (30, 30, 30, 255))        # eyes
px(d, 18, 8, 2, 2, (30, 30, 30, 255))
px(d, 9, 14, 14, 30, (90, 100, 130, 255))    # robe
px(d, 9, 14, 14, 4, (110, 120, 150, 255))    # shoulders
px(d, 14, 18, 4, 20, (200, 180, 120, 255))   # robe sash
px(d, 24, 8, 3, 36, (120, 85, 45, 255))      # staff
px(d, 23, 4, 5, 5, (220, 190, 80, 255))      # staff top crystal
px(d, 11, 44, 4, 3, (70, 55, 35, 255))       # feet
px(d, 17, 44, 4, 3, (70, 55, 35, 255))
save(img, f"{BASE}/nara.png")

# --- Bram the Trader (32x48): wide-brim hat, purple coat, big pack ---
img = Image.new("RGBA", (32, 48), (0, 0, 0, 0))
d = ImageDraw.Draw(img)
px(d, 6, 6, 20, 3, (90, 60, 30, 255))        # hat brim
px(d, 11, 1, 10, 6, (110, 75, 40, 255))      # hat top
px(d, 12, 6, 8, 8, (220, 180, 140, 255))     # face
px(d, 13, 9, 2, 2, (30, 30, 30, 255))        # eyes
px(d, 18, 9, 2, 2, (30, 30, 30, 255))
px(d, 14, 12, 4, 2, (90, 60, 40, 255))       # beard
px(d, 9, 15, 14, 26, (110, 70, 130, 255))    # purple coat
px(d, 9, 15, 14, 4, (140, 95, 160, 255))
px(d, 14, 19, 4, 18, (220, 190, 90, 255))    # gold trim
px(d, 4, 18, 4, 12, (90, 60, 30, 255))       # pack (left)
px(d, 24, 18, 4, 12, (90, 60, 30, 255))      # pack (right)
px(d, 11, 41, 4, 4, (60, 40, 20, 255))       # boots
px(d, 17, 41, 4, 4, (60, 40, 20, 255))
save(img, f"{BASE}/bram.png")

# --- Pip (24x24): small round green forest creature, big eyes, leaf ears ---
img = Image.new("RGBA", (24, 24), (0, 0, 0, 0))
d = ImageDraw.Draw(img)
px(d, 5, 8, 14, 12, (110, 180, 90, 255))     # body
px(d, 7, 5, 4, 5, (90, 160, 70, 255))        # leaf ears
px(d, 13, 5, 4, 5, (90, 160, 70, 255))
px(d, 8, 11, 3, 4, (20, 20, 20, 255))        # big eyes
px(d, 13, 11, 3, 4, (20, 20, 20, 255))
px(d, 10, 16, 4, 2, (60, 40, 25, 255))       # mouth
px(d, 7, 20, 3, 3, (90, 160, 70, 255))       # feet
px(d, 14, 20, 3, 3, (90, 160, 70, 255))
save(img, f"{BASE}/pip.png")

# --- Hut (96x80): small wooden hut with shingle roof and door ---
img = Image.new("RGBA", (96, 80), (0, 0, 0, 0))
d = ImageDraw.Draw(img)
px(d, 14, 34, 68, 42, (140, 100, 60, 255))   # walls
px(d, 14, 34, 68, 4, (165, 120, 70, 255))
px(d, 18, 42, 60, 2, (110, 80, 45, 255))     # planks
px(d, 18, 52, 60, 2, (110, 80, 45, 255))
px(d, 18, 62, 60, 2, (110, 80, 45, 255))
px(d, 6, 30, 84, 8, (100, 60, 35, 255))      # roof edge
px(d, 14, 14, 68, 16, (130, 70, 40, 255))     # roof
px(d, 22, 6, 52, 10, (110, 58, 32, 255))
px(d, 30, 0, 36, 8, (90, 48, 28, 255))
px(d, 40, 50, 16, 26, (80, 50, 25, 255))     # door
px(d, 52, 62, 3, 3, (220, 190, 80, 255))      # knob
px(d, 20, 42, 12, 10, (220, 200, 130, 255))  # window
px(d, 64, 42, 12, 10, (220, 200, 130, 255))
px(d, 70, 8, 8, 14, (120, 120, 120, 255))    # chimney
save(img, f"{BASE}/hut.png")

# --- Crate (32x32): wooden crate ---
img = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
d = ImageDraw.Draw(img)
px(d, 4, 6, 24, 22, (150, 105, 60, 255))
px(d, 4, 6, 24, 4, (175, 125, 70, 255))
px(d, 4, 15, 24, 3, (120, 85, 45, 255))
px(d, 14, 6, 3, 22, (120, 85, 45, 255))
px(d, 4, 6, 3, 22, (120, 85, 45, 255))
px(d, 25, 6, 3, 22, (120, 85, 45, 255))
save(img, f"{BASE}/crate.png")

# --- Sun Relic icon (32x32): golden sun disc ---
img = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
d = ImageDraw.Draw(img)
d.ellipse([8, 8, 24, 24], fill=(255, 200, 60, 255))
d.ellipse([12, 12, 20, 20], fill=(255, 230, 130, 255))
for x, y in [(14, 2), (14, 27), (2, 14), (27, 14), (6, 6), (23, 6), (6, 23), (23, 23)]:
    px(d, x, y, 3, 3, (255, 200, 60, 255))
save(img, f"{BASE}/items/icon_sun_relic.png")

# --- Health Potion icon (32x32): red flask ---
img = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
d = ImageDraw.Draw(img)
px(d, 13, 4, 6, 4, (180, 140, 90, 255))      # cork
px(d, 12, 8, 8, 4, (200, 200, 210, 255))     # neck
d.ellipse([8, 12, 24, 29], fill=(220, 60, 60, 255))
d.ellipse([11, 15, 17, 22], fill=(255, 120, 120, 255))
save(img, f"{BASE}/items/icon_health_potion.png")
print("done")
