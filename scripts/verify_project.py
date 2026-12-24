#!/usr/bin/env python3
"""Verify VisualTimer localization, Store/Apple compliance, assets, and Swift key references."""

import json
import os
import plistlib
import re
import struct
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
REQUIRED_LOCALES = [
    "en", "es-ES", "es-419", "de", "fr", "it", "ja", "ko", "pt-BR", "nl", "zh-Hant"
]
DISALLOWED_LOCALES = {"ru", "ru-RU"}
MAX_ASSETS_BYTES = 6 * 1024 * 1024  # 6 MB hard budget

errors = []


def check_xcstrings(path: Path) -> set[str]:
    if not path.exists():
        errors.append(f"Missing string catalog: {path}")
        return set()
    data = json.loads(path.read_text(encoding="utf-8"))
    strings = data.get("strings", {})
    keys = set(strings.keys())
    for key, entry in strings.items():
        locs = entry.get("localizations", {})
        for bad in DISALLOWED_LOCALES:
            if bad in locs:
                errors.append(f"{path.name}: disallowed locale '{bad}' found in key '{key}'")
        for loc in REQUIRED_LOCALES:
            if loc not in locs:
                errors.append(f"{path.name}: missing locale '{loc}' for key '{key}'")
                continue
            val = locs[loc].get("stringUnit", {}).get("value", "")
            if not isinstance(val, str) or not val.strip():
                errors.append(f"{path.name}: empty translation for '{key}' [{loc}]")
            # Compliance checks on all localized values
            if "$3.99" in val:
                errors.append(f"{path.name}: hardcoded '$3.99' in '{key}' [{loc}]")
            low = val.lower()
            if "for kids" in low or "for children" in low:
                errors.append(f"{path.name}: disallowed kids/children wording in '{key}' [{loc}]")
            if re.search(r"\bAI\b", val):
                errors.append(f"{path.name}: standalone 'AI' found in '{key}' [{loc}]")
    return keys


def check_swift_files(valid_keys: set[str]):
    swift_dirs = [ROOT / "Shared", ROOT / "VisualTimer", ROOT / "VisualTimerWidget"]
    key_patterns = [
        re.compile(r'String\(localized:\s*"([a-z0-9_\.]+)"\)'),
        re.compile(r'LocalizedStringResource\("([a-z0-9_\.]+)"\)'),
        re.compile(r'LocalizedStringKey\("([a-z0-9_\.]+)"\)'),
        re.compile(r'(?:Text|Button|Label)\("([a-z]+\.[a-z0-9_\.]+)"'),
        re.compile(r'labelKey:\s*"([a-z]+\.[a-z0-9_\.]+)"'),
        re.compile(r'statusMessageKey\s*=\s*"([a-z]+\.[a-z0-9_\.]+)"'),
        re.compile(r'return\s+"((?:permission|pro|settings|running|setup|alert|unit|widget|style|sound)\.[a-z0-9_\.]+)"'),
    ]
    checked_refs = 0
    for sdir in swift_dirs:
        for path in sorted(sdir.rglob("*.swift")):
            text = path.read_text(encoding="utf-8")
            rel = path.relative_to(ROOT)
            if "$3.99" in text:
                errors.append(f"{rel}: hardcoded '$3.99' in Swift source")
            low = text.lower()
            if "for kids" in low or "for children" in low:
                errors.append(f"{rel}: disallowed kids/children wording in Swift source")
            if re.search(r'"[^"]*\bAI\b[^"]*"', text):
                errors.append(f"{rel}: standalone 'AI' inside string literal")
            for pat in key_patterns:
                for m in pat.finditer(text):
                    key = m.group(1)
                    checked_refs += 1
                    if key not in valid_keys:
                        errors.append(f"{rel}: localized key '{key}' missing from Localizable.xcstrings")
    print(f"Verified {checked_refs} Swift localization key references.")


def check_plists_and_json():
    for plist_path in [
        ROOT / "VisualTimer/Info.plist",
        ROOT / "VisualTimer/PrivacyInfo.xcprivacy",
        ROOT / "VisualTimerWidget/Info.plist",
        ROOT / "VisualTimerWidget/PrivacyInfo.xcprivacy",
    ]:
        try:
            with plist_path.open("rb") as fh:
                plistlib.load(fh)
        except Exception as exc:
            errors.append(f"Invalid plist {plist_path.relative_to(ROOT)}: {exc}")

    try:
        sk = json.loads((ROOT / "VisualTimer.storekit").read_text(encoding="utf-8"))
        pids = [p.get("productID") for p in sk.get("products", [])]
        if "orehruoy.visualtimer.pro" not in pids:
            errors.append("VisualTimer.storekit missing product orehruoy.visualtimer.pro")
    except Exception as exc:
        errors.append(f"Invalid VisualTimer.storekit JSON: {exc}")


def check_assets():
    icon_path = ROOT / "VisualTimer/Assets.xcassets/AppIcon.appiconset/AppIcon.png"
    if not icon_path.exists():
        errors.append("Missing AppIcon.png")
    else:
        header = icon_path.read_bytes()[:26]
        if len(header) < 26 or header[:8] != b"\x89PNG\r\n\x1a\n" or header[12:16] != b"IHDR":
            errors.append("AppIcon.png is not a valid PNG file")
        else:
            width, height, _bit_depth, color_type = struct.unpack(">IIBB", header[16:26])
            if (width, height) != (1024, 1024):
                errors.append(f"AppIcon.png must be 1024x1024, got {(width, height)}")
            if color_type != 2:
                errors.append(f"AppIcon.png must be RGB without alpha (PNG color_type=2), got {color_type}")

    sounds_dir = ROOT / "VisualTimer/Resources/Sounds"
    expected_sounds = ["chime.caf", "bell.caf", "pulse.caf", "bright.caf", "warm.caf"]
    total_bytes = 0
    for s in expected_sounds:
        sp = sounds_dir / s
        if not sp.exists():
            errors.append(f"Missing sound file: {s}")
        else:
            total_bytes += sp.stat().st_size

    icon_bytes = icon_path.stat().st_size if icon_path.exists() else 0
    combined = total_bytes + icon_bytes
    if combined >= MAX_ASSETS_BYTES:
        errors.append(f"Bundled assets too large: {combined} bytes (limit {MAX_ASSETS_BYTES})")
    print(f"Bundled sounds: {total_bytes / 1024:.1f} KB, AppIcon: {icon_bytes / 1024:.1f} KB, Total assets: {combined / 1024:.1f} KB")


def main():
    loc_keys = check_xcstrings(ROOT / "VisualTimer/Resources/Localizable.xcstrings")
    info_keys = check_xcstrings(ROOT / "VisualTimer/Resources/InfoPlist.xcstrings")
    print(f"Localizable.xcstrings: {len(loc_keys)} keys x {len(REQUIRED_LOCALES)} locales")
    print(f"InfoPlist.xcstrings: {len(info_keys)} keys x {len(REQUIRED_LOCALES)} locales")
    check_swift_files(loc_keys)
    check_plists_and_json()
    check_assets()

    if errors:
        print("\nFAILED with errors:", file=sys.stderr)
        for e in errors:
            print(f"  - {e}", file=sys.stderr)
        sys.exit(1)
    print("ALL CHECKS PASSED (0 errors).")


if __name__ == "__main__":
    main()
