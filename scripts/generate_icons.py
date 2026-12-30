#!/usr/bin/env python3
"""Generate futuristic OLED Emerald/Cyan/Violet HEALTHOS AppIcon assets."""
import json
import math
import os
from PIL import Image, ImageDraw, ImageFilter

OUT_DIR = os.path.join(
    os.path.dirname(os.path.dirname(os.path.abspath(__file__))),
    "HEALTHOS",
    "Resources",
    "Assets.xcassets",
    "AppIcon.appiconset",
)
os.makedirs(OUT_DIR, exist_ok=True)


def render_icon(size: int = 1024) -> Image.Image:
    img = Image.new("RGBA", (size, size), (5, 7, 11, 255))
    px = img.load()
    cx, cy = size * 0.5, size * 0.5
    max_r = size * 0.72

    # Deep OLED radial gradient with subtle emerald/cyan/violet aura
    for y in range(size):
        for x in range(size):
            dx = (x - cx) / max_r
            dy = (y - cy) / max_r
            d = math.hypot(dx, dy)
            glow = max(0.0, 1.0 - d) ** 2.2
            # Top-right cyan tint, bottom-left violet tint, center emerald
            nx = x / size
            ny = y / size
            r = int(5 + glow * 14 + (1 - nx) * ny * 26)
            g = int(8 + glow * 52 + nx * (1 - ny) * 28)
            b = int(14 + glow * 44 + (1 - nx) * ny * 54 + nx * (1 - ny) * 42)
            px[x, y] = (min(255, r), min(255, g), min(255, b), 255)

    # Glow layer
    glow_layer = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    gd = ImageDraw.Draw(glow_layer)

    # Outer biometric ring (emerald -> cyan)
    ring_margin = int(size * 0.13)
    gd.ellipse(
        [ring_margin, ring_margin, size - ring_margin, size - ring_margin],
        outline=(16, 185, 129, 220),
        width=max(8, size // 36),
    )

    # Inner hexagonal / medical shield accent ring
    inner_margin = int(size * 0.21)
    gd.ellipse(
        [inner_margin, inner_margin, size - inner_margin, size - inner_margin],
        outline=(6, 182, 212, 160),
        width=max(4, size // 72),
    )

    # Medical cross backdrop (subtle violet/emerald translucent)
    cross_arm_w = int(size * 0.11)
    cross_arm_l = int(size * 0.26)
    gd.rounded_rectangle(
        [cx - cross_arm_w, cy - cross_arm_l, cx + cross_arm_w, cy + cross_arm_l],
        radius=size // 28,
        fill=(16, 185, 129, 48),
    )
    gd.rounded_rectangle(
        [cx - cross_arm_l, cy - cross_arm_w, cx + cross_arm_l, cy + cross_arm_w],
        radius=size // 28,
        fill=(6, 182, 212, 48),
    )

    # Crisp ECG pulse waveform across the center
    pts = [
        (size * 0.17, cy),
        (size * 0.32, cy),
        (size * 0.37, cy - size * 0.06),
        (size * 0.41, cy + size * 0.07),
        (size * 0.48, cy - size * 0.25),
        (size * 0.55, cy + size * 0.22),
        (size * 0.61, cy - size * 0.08),
        (size * 0.66, cy),
        (size * 0.83, cy),
    ]
    gd.line(pts, fill=(16, 230, 155, 255), width=max(10, size // 26), joint="curve")

    # Blurred bloom pass + sharp pass
    bloom = glow_layer.filter(ImageFilter.GaussianBlur(radius=max(6, size // 42)))
    img = Image.alpha_composite(img, bloom)
    img = Image.alpha_composite(img, glow_layer)

    # Highlight core stroke on ECG waveform
    sharp = ImageDraw.Draw(img)
    sharp.line(pts, fill=(215, 255, 245, 255), width=max(4, size // 75), joint="curve")

    # Cardinal telemetry ticks
    tick_len = size * 0.04
    for deg in range(0, 360, 30):
        rad = math.radians(deg)
        r1 = size * 0.395
        r2 = r1 + (tick_len if deg % 90 == 0 else tick_len * 0.55)
        color = (139, 92, 246, 220) if deg % 90 == 0 else (6, 182, 212, 130)
        sharp.line(
            [(cx + r1 * math.cos(rad), cy + r1 * math.sin(rad)),
             (cx + r2 * math.cos(rad), cy + r2 * math.sin(rad))],
            fill=color,
            width=max(3, size // 128),
        )

    # Strip alpha channel (required for App Store / iOS AppIcon)
    rgb = Image.new("RGB", (size, size), (5, 7, 11))
    rgb.paste(img, mask=img.split()[3])
    return rgb


def main():
    master = render_icon(1024)
    master_path = os.path.join(OUT_DIR, "AppIcon-1024.png")
    master.save(master_path, format="PNG", optimize=True)

    # iOS 17+ single-size universal AppIcon works cleanly in Xcode 15/16
    contents = {
        "images": [
            {
                "filename": "AppIcon-1024.png",
                "idiom": "universal",
                "platform": "ios",
                "size": "1024x1024",
            }
        ],
        "info": {"author": "xcode", "version": 1},
    }
    with open(os.path.join(OUT_DIR, "Contents.json"), "w", encoding="utf-8") as f:
        json.dump(contents, f, indent=2)
        f.write("\n")

    print(f"Generated {master_path} ({os.path.getsize(master_path)} bytes)")


if __name__ == "__main__":
    main()
