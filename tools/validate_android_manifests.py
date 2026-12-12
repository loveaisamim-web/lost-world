#!/usr/bin/env python3
"""Validate every AndroidManifest that the Gradle manifest merger will read.

Why this exists (2026-12-12): the CI build failed at
:processStandardReleaseMainManifest with
  SAXParseException: Content is not allowed in prolog (line 1, column 1)
but the log never named WHICH manifest was malformed. Every manifest
stored in the repo was checked by hand and was clean, so the bad file
had to be one produced during the build (template install, plugin AAR).
This script runs in CI after the plugin AAR is built and the export
templates are in place, BEFORE the export, and fails loudly naming the
exact file (plus its first bytes) if any merger input is not parseable
XML. It also checks the AAR manifests (binary AXML or text XML).

Run locally from the project root:
  python3 tools/validate_android_manifests.py
Exits 0 when all manifests are valid, 1 otherwise.
Env: GODOT_ANDROID_SOURCE_ZIP overrides the templates zip path.
"""
import os
import sys
import xml.etree.ElementTree as ET
import zipfile

BINARY_AXML_MAGIC = b"\x03\x00\x08\x00"
TEMPLATES_ZIP = os.environ.get(
    "GODOT_ANDROID_SOURCE_ZIP",
    os.path.expanduser(
        "~/.local/share/godot/export_templates/4.5.stable/android_source.zip"
    ),
)


def check_xml_bytes(raw, label):
    print(f"{label}: first bytes {raw[:24]!r}")
    if raw.startswith(b"\xef\xbb\xbf"):
        print(f"FAIL: {label} starts with a UTF-8 BOM — remove it.")
        return False
    if raw.startswith(b"\xff\xfe") or raw.startswith(b"\xfe\xff"):
        print(f"FAIL: {label} starts with a UTF-16 BOM — save as UTF-8 without BOM.")
        return False
    if raw[:4] == BINARY_AXML_MAGIC:
        print(f"OK binary AXML manifest: {label}")
        return True
    if not raw.lstrip().startswith(b"<"):
        print(f"FAIL: {label} does not start with '<' — not XML.")
        return False
    try:
        ET.fromstring(raw)
    except ET.ParseError as e:
        print(f"FAIL: {label} is not parseable XML: {e}")
        return False
    print(f"OK text XML: {label}")
    return True


def check_file(path):
    try:
        raw = open(path, "rb").read()
    except OSError as e:
        print(f"FAIL: cannot read {path}: {e}")
        return False
    return check_xml_bytes(raw, path)


def check_aar_manifest(aar_path):
    try:
        with zipfile.ZipFile(aar_path) as z:
            raw = z.read("AndroidManifest.xml")
    except (OSError, KeyError) as e:
        print(f"FAIL: cannot read AndroidManifest.xml from {aar_path}: {e}")
        return False
    return check_xml_bytes(raw, f"{aar_path} AndroidManifest.xml")


def check_inside_templates_zip(member, label):
    try:
        with zipfile.ZipFile(TEMPLATES_ZIP) as z:
            raw = z.read(member)
    except (OSError, KeyError) as e:
        print(f"FAIL: cannot read {member} from {TEMPLATES_ZIP}: {e}")
        return False
    return check_xml_bytes(raw, f"android_source.zip:{label}")


def check_aar_inside_templates_zip(member, label):
    try:
        with zipfile.ZipFile(TEMPLATES_ZIP) as z:
            aar_bytes = z.read(member)
    except (OSError, KeyError) as e:
        print(f"FAIL: cannot read {member} from {TEMPLATES_ZIP}: {e}")
        return False
    import io

    try:
        with zipfile.ZipFile(io.BytesIO(aar_bytes)) as aar:
            raw = aar.read("AndroidManifest.xml")
    except (OSError, KeyError) as e:
        print(f"FAIL: cannot read AndroidManifest.xml from {label}: {e}")
        return False
    return check_xml_bytes(raw, f"android_source.zip:{label} AndroidManifest.xml")


def main():
    ok = True
    # 1. The plugin AAR built fresh in CI (or the prebuilt one locally).
    ok &= check_aar_manifest(
        "addons/LostWorldUpdater/bin/release/LostWorldUpdater-release.aar"
    )
    # 2. The Godot template manifest and godot-lib AAR manifest, as
    # shipped in the export templates (these are what the template
    # install unpacks into android/build).
    ok &= check_inside_templates_zip(
        "AndroidManifest.xml", "AndroidManifest.xml"
    )
    ok &= check_aar_inside_templates_zip(
        "libs/release/godot-lib.template_release.aar",
        "godot-lib.template_release.aar",
    )
    # 3. The installed template manifest, when it already exists
    # (after --install-android-build-template ran).
    if os.path.exists("android/build/AndroidManifest.xml"):
        ok &= check_file("android/build/AndroidManifest.xml")
    else:
        print("NOTE: android/build/AndroidManifest.xml not present yet "
              "(template not installed) — skipping that check.")
    if ok:
        print("All Android manifests valid.")
        return 0
    print("MANIFEST VALIDATION FAILED — see FAIL lines above.")
    return 1


if __name__ == "__main__":
    sys.exit(main())
