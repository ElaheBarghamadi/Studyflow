#!/usr/bin/env python3
"""One-shot branding step for the generated Windows project.

`flutter create` runs in CI (windows/ is git-ignored), so the exe icon has to
be patched into the freshly generated project before the desktop build. This
script is idempotent and only uses assets committed in this repository:

    assets/app_icon.png   1024x1024 opaque

It writes a multi-resolution `.ico` next to the runner, replacing the template
icon (and the `.ico` the runner embeds). Run from the repository root:

    python3 -m pip install pillow
    python3 tool/apply_windows_icon.py
"""
from __future__ import annotations

import sys
from pathlib import Path

from PIL import Image

ROOT = Path.cwd()
WINDOWS = ROOT / "windows" / "runner"
ICON = ROOT / "assets" / "app_icon.png"
SIZES = [16, 24, 32, 48, 64, 128, 256]


def main() -> int:
    if not WINDOWS.exists():
        print(f"windows runner folder not found at {WINDOWS}", file=sys.stderr)
        return 1
    if not ICON.exists():
        print(f"icon asset not found at {ICON}", file=sys.stderr)
        return 1

    source = Image.open(ICON).convert("RGBA")

    # The flutter Windows template embeds its icon as a .ico the runner picks
    # up via the resources tree (runner.rc / .vcxproj). Replace whichever .ico
    # the template left behind with the repo's own, built from the same 1024x1024
    # source as the Android icons: a rounded black square with the silver art.
    target = None
    preferred = WINDOWS / "resources" / "app_icon.ico"
    if preferred.exists():
        target = preferred
    else:
        candidates = sorted(WINDOWS.rglob("*.ico"))
        if candidates:
            target = candidates[0]
    if target is None:
        # Template layout not recognized; create the conventional path so the
        # build picks it up anyway.
        target = WINDOWS / "resources" / "app_icon.ico"
    target.parent.mkdir(parents=True, exist_ok=True)
    source.save(target, format="ICO", sizes=[(side, side) for side in SIZES])
    print("Windows icon applied to", target)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
