#!/usr/bin/env python3
"""Build an unsigned Web Clip configuration profile for Folia (instant home-screen icon)."""
import base64
import os
import plistlib
import uuid

from PIL import Image

ROOT = os.path.join(os.path.dirname(__file__), "..")
ICON_SRC = os.path.join(ROOT, "FoliaPad", "Assets.xcassets", "AppIcon.appiconset", "AppIcon-1024.png")
OUT = os.path.join(ROOT, "dist", "Folia-WebClip.mobileconfig")
TARGET_URL = "https://folia-ce.cn"


def main():
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    icon = Image.open(ICON_SRC).convert("RGB").resize((256, 256), Image.LANCZOS)
    tmp_icon = os.path.join(os.path.dirname(OUT), "_webclip_icon.png")
    icon.save(tmp_icon, "PNG")
    with open(tmp_icon, "rb") as f:
        icon_bytes = f.read()
    os.remove(tmp_icon)

    clip = {
        "PayloadType": "com.apple.webClip.managed",
        "PayloadIdentifier": "com.foliapad.webclip.clip",
        "PayloadUUID": str(uuid.uuid4()).upper(),
        "PayloadVersion": 1,
        "Label": "Folia",
        "URL": TARGET_URL,
        "Icon": icon_bytes,
        "IsRemovable": True,
        "FullScreen": True,
    }
    profile = {
        "PayloadType": "Configuration",
        "PayloadIdentifier": "com.foliapad.webclip.profile",
        "PayloadUUID": str(uuid.uuid4()).upper(),
        "PayloadVersion": 1,
        "PayloadDisplayName": "Folia 主屏幕图标",
        "PayloadDescription": "在 iPad 主屏幕添加 Folia 网页版图标（全屏 Web Clip，指向 %s）。" % TARGET_URL,
        "PayloadOrganization": "FoliaPad",
        "PayloadContent": [clip],
    }
    with open(OUT, "wb") as f:
        plistlib.dump(profile, f, fmt=plistlib.FMT_XML)
    print("wrote", os.path.abspath(OUT))


if __name__ == "__main__":
    main()
