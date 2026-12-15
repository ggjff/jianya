#!/usr/bin/env python3
"""Generate Jianya app icons (light/dark/tinted). Skips if PNGs already exist."""
import os
from PIL import Image, ImageDraw, ImageFont

BASE = os.path.join(os.path.dirname(__file__), "..",
                    "Resources/Assets.xcassets/AppIcon.appiconset")
FILES = {
    "icon-1024.png": ((255, 255, 255), (232, 84, 32)),
    "icon-1024-dark.png": ((12, 12, 14), (255, 120, 60)),
    "icon-1024-tinted.png": ((0, 0, 0), (200, 200, 200)),
}

def font(size):
    for path in ["/usr/share/fonts/opentype/noto/NotoSerifCJK-Bold.ttc",
                 "/System/Library/Fonts/PingFang.ttc",
                 "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"]:
        if os.path.exists(path):
            try:
                return ImageFont.truetype(path, size)
            except Exception:
                pass
    return ImageFont.load_default()

def draw(bg, fg):
    img = Image.new("RGB", (1024, 1024), bg)
    d = ImageDraw.Draw(img)
    # sound-wave bars
    heights = [180, 320, 460, 320, 180]
    bar_w, gap = 64, 44
    total = len(heights) * bar_w + (len(heights) - 1) * gap
    x = (1024 - total) // 2
    cy = 400
    for h in heights:
        d.rounded_rectangle([x, cy - h // 2, x + bar_w, cy + h // 2],
                            radius=bar_w // 2, fill=fg)
        x += bar_w + gap
    # 雅 character
    f = font(300)
    text = "雅"
    bbox = d.textbbox((0, 0), text, font=f)
    tw, th = bbox[2] - bbox[0], bbox[3] - bbox[1]
    d.text(((1024 - tw) // 2 - bbox[0], 640 - bbox[1]), text, font=f, fill=fg)
    return img

def main():
    os.makedirs(BASE, exist_ok=True)
    if all(os.path.exists(os.path.join(BASE, name)) for name in FILES):
        print("icons exist, skip")
        return
    for name, (bg, fg) in FILES.items():
        draw(bg, fg).save(os.path.join(BASE, name))
        print("wrote", name)

if __name__ == "__main__":
    main()
# rerun build 2026-12-16
# rerun build 2026-12-16 01:36
# rerun build 2026-12-16 01:55
