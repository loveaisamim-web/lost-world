#!/usr/bin/env python3
"""LOST WORLD Phase 3 placeholder sprites (PIL, same style as Phases 1-2).
Boar / wolf (32x32 quadrupeds), skeleton (32x48 humanoid), item icons 32x32.
All original, drawn here for this project. Run from anywhere; writes into
~/workspace/lost-world/game/assets/sprites/."""
from PIL import Image, ImageDraw
import os

BASE = os.path.expanduser("~/workspace/lost-world/game/assets/sprites")


def px(d, x, y, w, h, c):
    d.rectangle([x, y, x + w - 1, y + h - 1], fill=c)


def save(img, path):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    img.save(path)
    print("wrote", path)


# --- Boar (32x32): dark brown body, snout, tusks, bristles, legs ---
img = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
d = ImageDraw.Draw(img)
px(d, 5, 12, 22, 12, (90, 60, 35, 255))      # body
px(d, 5, 12, 22, 3, (110, 75, 45, 255))      # back highlight
px(d, 24, 14, 6, 8, (80, 52, 30, 255))       # head
px(d, 28, 17, 4, 4, (150, 110, 80, 255))     # snout
px(d, 29, 21, 2, 2, (255, 255, 255, 255))    # tusk
px(d, 3, 14, 3, 6, (70, 45, 25, 255))        # tail
px(d, 8, 24, 3, 6, (60, 40, 22, 255))        # legs
px(d, 20, 24, 3, 6, (60, 40, 22, 255))
px(d, 25, 15, 2, 2, (20, 10, 5, 255))        # eye
px(d, 8, 9, 14, 3, (60, 42, 26, 255))        # bristles
save(img, f"{BASE}/boar.png")

# --- Wolf (32x32): grey body, pointed ears, tail, legs ---
img = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
d = ImageDraw.Draw(img)
px(d, 5, 12, 20, 10, (110, 115, 125, 255))   # body
px(d, 5, 12, 20, 3, (140, 145, 155, 255))    # back
px(d, 23, 12, 7, 8, (95, 100, 110, 255))     # head
px(d, 28, 15, 4, 4, (70, 75, 85, 255))       # snout
px(d, 24, 9, 3, 4, (95, 100, 110, 255))      # ears
px(d, 27, 9, 3, 4, (95, 100, 110, 255))
px(d, 2, 14, 4, 4, (130, 135, 145, 255))     # tail
px(d, 8, 22, 3, 7, (80, 85, 95, 255))        # legs
px(d, 18, 22, 3, 7, (80, 85, 95, 255))
px(d, 25, 14, 2, 2, (255, 200, 40, 255))     # amber eye
save(img, f"{BASE}/wolf.png")

# --- Skeleton (32x48): white skull, ribs, arms, legs ---
img = Image.new("RGBA", (32, 48), (0, 0, 0, 0))
d = ImageDraw.Draw(img)
px(d, 11, 3, 10, 9, (235, 235, 225, 255))    # skull
px(d, 13, 6, 2, 3, (20, 20, 20, 255))        # eye sockets
px(d, 18, 6, 2, 3, (20, 20, 20, 255))
px(d, 15, 10, 2, 2, (20, 20, 20, 255))       # nose
px(d, 13, 13, 6, 2, (200, 200, 190, 255))    # jaw
px(d, 12, 16, 8, 14, (220, 220, 210, 255))   # ribcage
px(d, 13, 19, 6, 2, (120, 120, 110, 255))    # ribs
px(d, 13, 23, 6, 2, (120, 120, 110, 255))
px(d, 13, 27, 6, 2, (120, 120, 110, 255))
px(d, 8, 17, 3, 12, (220, 220, 210, 255))    # arms
px(d, 21, 17, 3, 12, (220, 220, 210, 255))
px(d, 8, 29, 3, 3, (200, 200, 190, 255))     # hands
px(d, 21, 29, 3, 3, (200, 200, 190, 255))
px(d, 12, 30, 3, 14, (210, 210, 200, 255))   # legs
px(d, 17, 30, 3, 14, (210, 210, 200, 255))
px(d, 24, 14, 6, 3, (180, 180, 170, 255))    # rusty sword
px(d, 28, 10, 3, 8, (150, 150, 140, 255))
save(img, f"{BASE}/skeleton.png")

# --- Item icons 32x32 ---
# Leather: brown hide square with stitching
img = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
d = ImageDraw.Draw(img)
px(d, 5, 6, 22, 20, (139, 94, 60, 255))
px(d, 5, 6, 22, 4, (165, 115, 75, 255))
px(d, 8, 9, 16, 1, (90, 60, 35, 255))
px(d, 8, 14, 16, 1, (90, 60, 35, 255))
px(d, 8, 19, 16, 1, (90, 60, 35, 255))
save(img, f"{BASE}/items/icon_leather.png")

# Bone: white bone
img = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
d = ImageDraw.Draw(img)
px(d, 8, 13, 16, 6, (235, 235, 225, 255))
px(d, 5, 10, 6, 6, (235, 235, 225, 255))
px(d, 5, 16, 6, 6, (235, 235, 225, 255))
px(d, 21, 10, 6, 6, (235, 235, 225, 255))
px(d, 21, 16, 6, 6, (235, 235, 225, 255))
save(img, f"{BASE}/items/icon_bone.png")

# Wooden sword: brown blade + guard + handle
img = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
d = ImageDraw.Draw(img)
px(d, 14, 3, 4, 16, (150, 105, 60, 255))
px(d, 14, 3, 4, 3, (190, 140, 85, 255))
px(d, 9, 19, 14, 3, (120, 85, 45, 255))
px(d, 14, 22, 4, 7, (90, 60, 30, 255))
save(img, f"{BASE}/items/icon_wooden_sword.png")

# Wooden shield: round wooden shield with boss
img = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
d = ImageDraw.Draw(img)
d.ellipse([5, 4, 27, 28], fill=(150, 105, 60, 255))
d.ellipse([8, 7, 24, 25], fill=(175, 125, 70, 255))
d.ellipse([13, 12, 19, 20], fill=(120, 85, 45, 255))
px(d, 15, 4, 2, 24, (120, 85, 45, 255))
px(d, 5, 15, 22, 2, (120, 85, 45, 255))
save(img, f"{BASE}/items/icon_wooden_shield.png")
print("done")
