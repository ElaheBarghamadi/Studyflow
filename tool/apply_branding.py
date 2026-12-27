#!/usr/bin/env python3
"""One-shot branding step for the generated Android project.

`flutter create` runs in CI (android/ is git-ignored), so the launcher icon and
the splash screen have to be patched into the freshly generated project before
the APK is built. This script is idempotent and only uses assets committed in
this repository:

    assets/app_icon.png             1024x1024 opaque, full-bleed black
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
BLACK = "#0A0A0C"
SILVER = "#F2F0EC"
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
    """Adaptive icon: black background + transparent foreground layer (108dp)."""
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
        f'    <color name="ic_launcher_background">{BLACK}</color>\n'
        "</resources>\n"
    )


def make_splash() -> None:
    """Splash art: black field with the silver wordmark card, drawn at each density."""
    for name, factor in DENSITIES.items():
        w, h = int(360 * factor), int(640 * factor)
        img = Image.new("RGB", (w, h), BLACK)
        d = ImageDraw.Draw(img)
        side = int(min(w * 0.54, h * 0.30))
        cx, cy = w // 2, int(h * 0.44)
        left, top = cx - side // 2, cy - side // 2
        radius = int(side * 0.26)
        off = max(2, int(side * 0.055))
        d.rounded_rectangle(
            [left + off, top + off, left + side + off, top + side + off],
            radius=radius,
            fill="#3A3A44",
        )
        d.rounded_rectangle(
            [left, top, left + side, top + side],
            radius=radius,
            fill=SILVER,
        )
        font = ImageFont.truetype(
            str(ROOT / "assets/fonts/Vazirmatn-Black.ttf"), int(side * 0.5)
        )
        d.text((cx, cy), "SF", font=font, fill=BLACK, anchor="mm")
        word = ImageFont.truetype(
            str(ROOT / "assets/fonts/Vazirmatn-Bold.ttf"), max(10, int(24 * factor))
        )
        lb = d.textbbox((0, 0), "StudyFlow", font=word)
        d.text(
            (w // 2 - (lb[2] - lb[0]) // 2, cy + side // 2 + int(22 * factor)),
            "StudyFlow",
            font=word,
            fill=SILVER,
        )
        img.save(RES / f"drawable-{name}" / "splash_art.png")


def patch_launch_background() -> None:
    """Point Flutter's LaunchTheme drawable at the splash art."""
    xml = (
        '<?xml version="1.0" encoding="utf-8"?>\n'
        f"<layer-list {NS}>\n"
        "    <!-- Solid black first, so odd aspect ratios never show a band. -->\n"
        "    <item>\n"
        "        <shape android:shape=\"rectangle\">\n"
        f'            <solid android:color="{BLACK}"/>\n'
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


def patch_manifest() -> None:
    """Notifications need a mail-style status icon, the Android 13 permission,
    a boot receiver (so a scheduled reminder survives a restart) and exact
    alarms for the quiet-hours-aware 9 o'clock reminders."""
    icons = {
        "mdpi": 24,
        "hdpi": 36,
        "xhdpi": 48,
        "xxhdpi": 72,
        "xxxhdpi": 96,
    }
    for name, size in icons.items():
        folder = RES / f"drawable-{name}"
        folder.mkdir(parents=True, exist_ok=True)
        art = Image.open(ROOT / "assets" / "app_icon_foreground.png").convert("RGBA")
        art = art.resize((size * 3, size * 3), Image.LANCZOS)
        # Status icons are drawn by the system as a flat silhouette.
        alpha = art.split()[3].point(lambda a: 255 if a > 40 else 0)
        glyph = Image.new("RGBA", art.size, (255, 255, 255, 255))
        glyph.putalpha(alpha)
        glyph = glyph.resize((size, size), Image.LANCZOS)
        glyph.save(folder / "ic_notification.png")

    manifest = ROOT / "android" / "app" / "src" / "main" / "AndroidManifest.xml"
    if not manifest.exists():
        return
    xml = manifest.read_text()
    xml = xml.replace('android:label="studyflow"', 'android:label="StudyFlow"')
    # Only what the reminders actually use: no exact-alarm permission (they are
    # scheduled inexactly, which needs no OS grant and no store review).
    perms = [
        "android.permission.POST_NOTIFICATIONS",
        "android.permission.RECEIVE_BOOT_COMPLETED",
    ]
    missing = [p for p in perms if p not in xml]
    if missing:
        block = "".join(
            f'    <uses-permission android:name="{p}"/>\n' for p in missing
        )
        # after the last existing uses-permission, else right after <manifest ...>
        idx = xml.rfind("<uses-permission")
        if idx >= 0:
            end = xml.index("/>", idx) + 2
            xml = xml[: end + 1] + block + xml[end + 1 :]
        else:
            end = xml.index(">", xml.index("<manifest")) + 1
            xml = xml[: end + 1] + "\n" + block + xml[end + 1 :]

    receivers = """
        <receiver android:exported="false"
            android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationReceiver" />
        <receiver android:exported="false"
            android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationBootReceiver">
            <intent-filter>
                <action android:name="android.intent.action.BOOT_COMPLETED"/>
                <action android:name="android.intent.action.MY_PACKAGE_REPLACED"/>
                <action android:name="android.intent.action.QUICKBOOT_POWERON" />
                <action android:name="com.htc.intent.action.QUICKBOOT_POWERON"/>
            </intent-filter>
        </receiver>
"""
    if "ScheduledNotificationReceiver" not in xml:
        xml = xml.replace("</application>", receivers + "    </application>")
    manifest.write_text(xml)


def patch_gradle() -> None:
    """flutter_local_notifications needs core-library desugaring and a newer
    compileSdk than Flutter's default. Patched into the generated project
    (android/ is not in the repository)."""
    app = ROOT / "android" / "app" / "build.gradle.kts"
    kotlin_dsl = app.exists()
    if not kotlin_dsl:
        app = ROOT / "android" / "app" / "build.gradle"
    if not app.exists():
        return
    text = app.read_text()
    if "coreLibraryDesugaring" in text:
        return

    text = text.replace(
        "compileSdk = flutter.compileSdkVersion", "compileSdk = 37"
    ).replace(
        "compileSdkVersion flutter.compileSdkVersion", "compileSdkVersion 37"
    )

    if kotlin_dsl:
        # Release lint crashes inside one of the plugin's Java files (a newer
        # JDK API in the lint detector), failing the whole APK build. Lint is
        # not part of this project's gate -- analyze/test are -- so release
        # builds skip it.
        text = text.replace(
            "android {",
            "android {\n    lint {\n        checkReleaseBuilds = false\n"
            "        abortOnError = false\n    }",
            1,
        )
        text = text.replace(
            "    compileOptions {\n        sourceCompatibility",
            "    compileOptions {\n"
            "        isCoreLibraryDesugaringEnabled = true\n"
            "        sourceCompatibility",
            1,
        )
        text = text.replace(
            "    defaultConfig {",
            "    defaultConfig {\n        multiDexEnabled = true",
            1,
        )
        if "dependencies {" in text:
            text = text.replace(
                "dependencies {",
                "dependencies {\n"
                '    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")',
                1,
            )
        else:
            text += (
                "\ndependencies {\n"
                '    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")\n'
                "}\n"
            )
    else:
        text = text.replace(
            "android {",
            "android {\n    lint {\n        checkReleaseBuilds false\n"
            "        abortOnError false\n    }",
            1,
        )
        text = text.replace(
            "compileOptions {",
            "compileOptions {\n        coreLibraryDesugaringEnabled true",
            1,
        )
        text = text.replace(
            "defaultConfig {", "defaultConfig {\n        multiDexEnabled true", 1
        )
        text += (
            "\ndependencies {\n"
            "    coreLibraryDesugaring 'com.android.tools:desugar_jdk_libs:2.1.4'\n"
            "}\n"
        )
    app.write_text(text)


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
    patch_manifest()
    patch_gradle()
    print("branding applied to", RES)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
