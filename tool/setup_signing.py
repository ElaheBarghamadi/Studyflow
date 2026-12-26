#!/usr/bin/env python3
"""Recreate the Android signing keystore from the committed release key.

`tool/release/studyflow.p12` is the study app's one and only release key. This
script is the escape hatch for a fresh machine or a lost `android/` folder:

    python3 tool/setup_signing.py            # writes android/studyflow.jks
    python3 tool/setup_signing.py --print    # only show the certificate

Android only installs an APK over an existing app when both are signed by the
same key, so this file must never be regenerated from scratch: a new key means
the installed app has to be uninstalled (and its data restored from a backup).
"""
from __future__ import annotations

import subprocess
import sys
from pathlib import Path

ROOT = Path.cwd()
SOURCE = ROOT / "tool" / "release" / "studyflow.p12"
TARGET = ROOT / "android" / "studyflow.jks"
PASS = "studyflow-ci"
ALIAS = "studyflow"


def main() -> int:
    cmd = [
        "keytool",
        "-list",
        "-v",
        "-keystore",
        str(SOURCE if "--print" in sys.argv else TARGET),
        "-alias",
        ALIAS,
        "-storepass",
        PASS,
    ]
    if "--print" not in sys.argv:
        TARGET.parent.mkdir(parents=True, exist_ok=True)
        subprocess.run(
            [
                "keytool",
                "-importkeystore",
                "-noprompt",
                "-srckeystore",
                str(SOURCE),
                "-srcstoretype",
                "PKCS12",
                "-srcstorepass",
                PASS,
                "-srcalias",
                ALIAS,
                "-destkeystore",
                str(TARGET),
                "-deststoretype",
                "JKS",
                "-deststorepass",
                PASS,
                "-destkeypass",
                PASS,
                "-destalias",
                ALIAS,
            ],
            check=True,
        )
    return subprocess.run(cmd).returncode


if __name__ == "__main__":
    raise SystemExit(main())
