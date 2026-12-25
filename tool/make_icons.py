"""Makes the launcher and web icons from assets/brand/agrinex-icon.jpg. Needs Pillow. Run it again when the logo changes."""
import re
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).parents[1]
logo = Image.open(ROOT / "assets/brand/agrinex-icon.jpg").convert("RGB").crop((70, 118, 896, 944))  # the mark, without the empty edge


def icon(path, size, part):
    """The mark on white. `part` is how much of the width it fills."""
    img, w = Image.new("RGB", (size, size), "white"), round(size * part)
    img.paste(logo.resize((w, w), Image.LANCZOS), ((size - w) // 2, (size - w) // 2))
    path.parent.mkdir(parents=True, exist_ok=True)
    img.save(path, optimize=True)


res = ROOT / "app/android/app/src/main/res"
for name, scale in {"mdpi": 1, "hdpi": 1.5, "xhdpi": 2, "xxhdpi": 3, "xxxhdpi": 4}.items():
    icon(res / f"mipmap-{name}/ic_launcher.png", round(48 * scale), .78)
    icon(res / f"mipmap-{name}/ic_launcher_foreground.png", round(108 * scale), .46)  # Android cuts a circle out of the middle
(res / "mipmap-anydpi-v26").mkdir(exist_ok=True)
(res / "mipmap-anydpi-v26/ic_launcher.xml").write_text("""<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@android:color/white" />
    <foreground android:drawable="@mipmap/ic_launcher_foreground" />
</adaptive-icon>
""", encoding="utf8", newline="\n")
for f in (ROOT / "app/ios/Runner/Assets.xcassets/AppIcon.appiconset").glob("*.png"):
    points, times = re.search(r"-([\d.]+)x[\d.]+@(\d)x", f.name).groups()
    icon(f, round(float(points) * int(times)), .78)
for project in ("app", "admin"):
    web = ROOT / project / "web"
    icon(web / "favicon.png", 32, .94)
    for size in (192, 512):
        icon(web / f"icons/Icon-{size}.png", size, .78)
        icon(web / f"icons/Icon-maskable-{size}.png", size, .62)
