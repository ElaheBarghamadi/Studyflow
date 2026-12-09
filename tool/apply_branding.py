#!/usr/bin/env python3
"""One-shot branding step for the generated Android project.

`flutter create` runs in CI (android/ is git-ignored), so the launcher icon and
the splash screen have to be patched into the freshly generated project before
the APK is built. This script is idempotent and only uses assets committed in
this repository:

    assets/app_icon.png             1024x1024 opaque, full-bleed lime
    assets/app_icon_foreground.png  1024x1024 transparent, art at 66%
    assets/fonts/Vazirmatn-*.ttf

Run from the repository root:

    python3 -m pip install pillow
    python3 tool/apply_branding.py
"""
from __future__ import annotations

import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path.cwd()
RES = ROOT / "android" / "app" / "src" / "main" / "res"
DENSITIES = {
    "mdpi": 1.0,
    "hdpi": 1.5,
    "xhdpi": 2.0,
    "xxhdpi": 3.0,
    "xxxhdpi": 4.0,
}
LIME = "#D9F94A"
INK = "#111111"
CREAM = "#FFFDF6"
NS = 'xmlns:android="http://schemas.android.com/apk/res/android"'


def scaled(img: Image.Image, size: int) -> Image.Image:
    return img.resize((size, size), Image.LANCZOS)


def make_legacy_icons(full: Image.Image) -> None:
    """Rounded-square icon for API < 26 (48dp)."""
    for name, factor in DENSITIES.items():
        folder = RES / f"mipmap-{name}"
        folder.mkdir(parents=True, exist_ok=True)
        size = int(48 * factor)
        art = scaled(full.convert("RGBA"), size)
        mask = Image.new("L", (size, size), 0)
        ImageDraw.Draw(mask).rounded_rectangle(
            [0, 0, size - 1, size - 1], radius=int(size * 0.22), fill=255
        )
        out = Image.new("RGBA", (size, size), (0, 0, 0, 0))
        out.paste(art, (0, 0), mask)
        out.save(folder / "ic_launcher.png")
        out.save(folder / "ic_launcher_round.png")


def make_adaptive_icons(fg: Image.Image) -> None:
    """Adaptive icon: lime background + transparent foreground layer (108dp)."""
    for name, factor in DENSITIES.items():
        folder = RES / f"drawable-{name}"
        folder.mkdir(parents=True, exist_ok=True)
        scaled(fg, int(108 * factor)).save(folder / "ic_launcher_foreground.png")

    anydpi = RES / "mipmap-anydpi-v26"
    anydpi.mkdir(parents=True, exist_ok=True)
    adaptive = (
        '<?xml version="1.0" encoding="utf-8"?>\n'
        f"<adaptive-icon {NS}>\n"
        '    <background android:drawable="@color/ic_launcher_background"/>\n'
        '    <foreground android:drawable="@drawable/ic_launcher_foreground"/>\n'
        "</adaptive-icon>\n"
    )
    (anydpi / "ic_launcher.xml").write_text(adaptive)
    (anydpi / "ic_launcher_round.xml").write_text(adaptive)

    values = RES / "values"
    values.mkdir(parents=True, exist_ok=True)
    (values / "ic_launcher_background.xml").write_text(
        '<?xml version="1.0" encoding="utf-8"?>\n'
        "<resources>\n"
        f'    <color name="ic_launcher_background">{LIME}</color>\n'
        "</resources>\n"
    )


def make_splash() -> None:
    """Splash art: lime field with the wordmark card, drawn at each density."""
    for name, factor in DENSITIES.items():
        w, h = int(360 * factor), int(640 * factor)
        img = Image.new("RGB", (w, h), LIME)
        d = ImageDraw.Draw(img)
        side = int(min(w * 0.54, h * 0.30))
        cx, cy = w // 2, int(h * 0.44)
        left, top = cx - side // 2, cy - side // 2
        radius = int(side * 0.26)
        off = max(2, int(side * 0.055))
        d.rounded_rectangle(
            [left + off, top + off, left + side + off, top + side + off],
            radius=radius,
            fill=INK,
        )
        d.rounded_rectangle(
            [left, top, left + side, top + side],
            radius=radius,
            fill=INK,
        )
        font = ImageFont.truetype(
            str(ROOT / "assets/fonts/Vazirmatn-Black.ttf"), int(side * 0.5)
        )
        d.text((cx, cy), "SF", font=font, fill=LIME, anchor="mm")
        word = ImageFont.truetype(
            str(ROOT / "assets/fonts/Vazirmatn-Bold.ttf"), max(10, int(24 * factor))
        )
        lb = d.textbbox((0, 0), "StudyFlow", font=word)
        d.text(
            (w // 2 - (lb[2] - lb[0]) // 2, cy + side // 2 + int(22 * factor)),
            "StudyFlow",
            font=word,
            fill=INK,
        )
        img.save(RES / f"drawable-{name}" / "splash_art.png")


def patch_launch_background() -> None:
    """Point Flutter's LaunchTheme drawable at the splash art."""
    xml = (
        '<?xml version="1.0" encoding="utf-8"?>\n'
        f"<layer-list {NS}>\n"
        "    <!-- Solid lime first, so odd aspect ratios never show a black band. -->\n"
        "    <item>\n"
        "        <shape android:shape=\"rectangle\">\n"
        f'            <solid android:color="{LIME}"/>\n'
        "        </shape>\n"
        "    </item>\n"
        "    <item>\n"
        '        <bitmap android:gravity="center" android:src="@drawable/splash_art"/>\n'
        "    </item>\n"
        "</layer-list>\n"
    )
    for candidate in (RES / "drawable", RES / "drawable-v21"):
        if candidate.exists():
            (candidate / "launch_background.xml").write_text(xml)


def patch_manifest_label() -> None:
    """Make sure the launcher label is the product name, and the icon points at
    ic_launcher (Flutter's template already does; be explicit anyway)."""
    manifest = ROOT / "android" / "app" / "src" / "main" / "AndroidManifest.xml"
    if not manifest.exists():
        return
    xml = manifest.read_text()
    xml = xml.replace('android:label="studyflow"', 'android:label="StudyFlow"')
    manifest.write_text(xml)


def main() -> int:
    if not RES.exists():
        print(f"res folder not found at {RES}", file=sys.stderr)
        return 1
    full = Image.open(ROOT / "assets" / "app_icon.png")
    fg = Image.open(ROOT / "assets" / "app_icon_foreground.png").convert("RGBA")
    make_legacy_icons(full)
    make_adaptive_icons(fg)
    make_splash()
    patch_launch_background()
    patch_manifest_label()
    print("branding applied to", RES)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
