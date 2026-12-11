#!/usr/bin/env python3
"""Wire a release signing config into the generated Android project.

`android/` is produced by `flutter create` in CI and never committed, so the
signing block has to be injected before the APK is built. The keystore itself is
created (or restored from a secret) by the workflow, and this script only tells
Gradle where it is.

Why bother: Android replaces an installed app only when the new APK is signed by
the same key. Without this, every build was signed with the local debug key of
whatever machine built it, so installing a newer version failed with
`INSTALL_FAILED_UPDATE_INCOMPATIBLE` and the only way forward was to uninstall -
losing every study session. With one stable key, the new APK simply updates the
app and all the data stays.

Usage:
    python3 tool/apply_signing.py .ci/sign.env
"""
from __future__ import annotations

import re
import sys
from pathlib import Path

ROOT = Path.cwd()
APP = ROOT / "android" / "app"


def env(path: Path) -> dict[str, str]:
    out: dict[str, str] = {}
    if path.exists():
        for line in path.read_text().splitlines():
            if "=" in line:
                k, v = line.split("=", 1)
                out[k.strip()] = v.strip()
    return out


def _show(text: str) -> None:
    """Print the buildTypes block: the one place a debug key can sneak back in."""
    start = text.find("buildTypes {")
    if start >= 0:
        print("--- buildTypes ---")
        print(text[start : start + 600])


def main() -> int:
    values = env(Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT / ".ci" / "sign.env")
    store = values.get("STUDYFLOW_STORE_PASSWORD", "")
    key = values.get("STUDYFLOW_KEY_PASSWORD", "")

    properties = ROOT / "android" / "key.properties"
    properties.write_text(
        "storePassword=%s\n"
        "keyPassword=%s\n"
        "keyAlias=studyflow\n"
        "storeFile=../studyflow.jks\n" % (store, key)
    )

    kts = APP / "build.gradle.kts"
    groovy = APP / "build.gradle"
    if kts.exists():
        text = kts.read_text()
        if "signingConfigs" in text:
            return 0
        # Kotlin DSL: read key.properties and add a release signing config.
        head = (
            "import java.util.Properties\n"
            "import java.io.FileInputStream\n\n"
            "val keystoreProperties = Properties()\n"
            "val keystorePropertiesFile = rootProject.file(\"key.properties\")\n"
            "if (keystorePropertiesFile.exists()) {\n"
            "    keystoreProperties.load(FileInputStream(keystorePropertiesFile))\n"
            "}\n\n"
        )
        text = head + text
        text = text.replace(
            "android {",
            "android {\n"
            "    signingConfigs {\n"
            "        create(\"release\") {\n"
            "            keyAlias = keystoreProperties[\"keyAlias\"] as String?\n"
            "            keyPassword = keystoreProperties[\"keyPassword\"] as String?\n"
            "            storeFile = keystoreProperties[\"storeFile\"]?.let { file(it) }\n"
            "            storePassword = keystoreProperties[\"storePassword\"] as String?\n"
            "        }\n"
            "    }",
            1,
        )
        text = text.replace(
            "buildTypes {",
            "buildTypes {\n"
            "        getByName(\"release\") {\n"
            "            signingConfig = signingConfigs.getByName(\"release\")\n"
            "        }",
            1,
        )
        # The template's release type already points at the debug key, and it
        # sits *after* our block, so it wins. Android then rejects the APK when
        # installed over a build signed with the release key. Drop the line -
        # the template spells it two ways depending on the Flutter version.
        text = re.sub(
            r"\n[ \t]*signingConfig[ \t]*=[ \t]*signingConfigs"
            r"(\.debug|(\.)?getByName\(\"debug\"\))",
            "",
            text,
        )
        kts.write_text(text)
        print("signing config added (kotlin dsl)")
        _show(text)
        return 0

    if groovy.exists():
        text = groovy.read_text()
        if "signingConfigs" in text:
            return 0
        text = (
            "def keystoreProperties = new Properties()\n"
            "def keystorePropertiesFile = rootProject.file('key.properties')\n"
            "if (keystorePropertiesFile.exists()) {\n"
            "    keystoreProperties.load(new FileInputStream(keystorePropertiesFile))\n"
            "}\n\n" + text
        )
        text = text.replace(
            "android {",
            "android {\n"
            "    signingConfigs {\n"
            "        release {\n"
            "            keyAlias keystoreProperties['keyAlias']\n"
            "            keyPassword keystoreProperties['keyPassword']\n"
            "            storeFile keystoreProperties['storeFile'] ? file(keystoreProperties['storeFile']) : null\n"
            "            storePassword keystoreProperties['storePassword']\n"
            "        }\n"
            "    }",
            1,
        )
        text = text.replace(
            "buildTypes {",
            "buildTypes {\n"
            "        release {\n"
            "            signingConfig signingConfigs.release\n"
            "        }",
            1,
        )
        text = re.sub(
            r"\n[ \t]*signingConfig[ \t]+signingConfigs(\.debug|.*getByName\('debug'\))",
            "",
            text,
        )
        groovy.write_text(text)
        print("signing config added (groovy)")
        _show(text)
        return 0

    print("no app build file found", file=sys.stderr)
    return 1


if __name__ == "__main__":
    raise SystemExit(main())
