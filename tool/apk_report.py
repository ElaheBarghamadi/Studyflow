#!/usr/bin/env python3
"""Writes design/apk-size.txt: what actually occupies the release APK.

Usage: python3 tool/apk_report.py build/app/outputs/flutter-apk/app-release.apk
"""
from __future__ import annotations

import collections
import sys
import zipfile
from pathlib import Path


def category(name: str) -> str:
    if name.startswith("lib/"):
        parts = name.split("/")
        return "lib/ native (" + (parts[1] if len(parts) > 1 else "?") + ")"
    if "/fonts/Vazirmatn" in name:
        return "assets: Vazirmatn (7 weights)"
    if "MaterialIcons" in name:
        return "assets: MaterialIcons font"
    if name.startswith("assets/flutter_assets/"):
        return "assets: other flutter_assets"
    if name.startswith("res/"):
        return "res/ (icon + splash + xml)"
    if name.startswith("META-INF"):
        return "META-INF (signature)"
    if name == "resources.arsc":
        return "resources.arsc"
    if name == "classes.dex":
        return "classes.dex"
    if name == "AndroidManifest.xml":
        return "AndroidManifest.xml"
    return "other"


def main() -> int:
    apk = Path(sys.argv[1] if len(sys.argv) > 1
               else "build/app/outputs/flutter-apk/app-release.apk")
    z = zipfile.ZipFile(apk)
    rows = sorted(z.infolist(), key=lambda i: i.compress_size, reverse=True)
    total = sum(i.compress_size for i in rows)
    out = [f"APK: {apk.name} — {apk.stat().st_size / 1048576:.2f} MiB on disk", ""]

    out.append("== biggest 20 entries (compressed) ==")
    for i in rows[:20]:
        method = "stored " if i.compress_type == 0 else "deflate"
        out.append(
            f"{i.compress_size / 1048576:7.2f} MiB  raw {i.file_size / 1048576:7.2f}"
            f"  {method}  {i.filename}"
        )

    groups: collections.Counter[str] = collections.Counter()
    for i in rows:
        groups[category(i.filename)] += i.compress_size
    out += ["", "== by category (compressed) =="]
    for name, size in groups.most_common():
        out.append(f"{size / 1048576:7.2f} MiB  {100 * size / total:5.1f}%  {name}")

    stored = [i for i in rows
              if i.compress_type == 0 and i.filename.startswith("lib/")]
    if stored:
        out += ["", "== native libraries stored uncompressed =="]
        for i in stored:
            out.append(f"{i.file_size / 1048576:7.2f} MiB  {i.filename}")

    text = "\n".join(out) + "\n"
    Path("design").mkdir(exist_ok=True)
    Path("design/apk-size.txt").write_text(text)
    print(text)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
