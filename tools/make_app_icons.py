#!/usr/bin/env python3
"""Build the sign-in screen logos from the brand logos (D-080, D-081).

Usage:  python -I tools/make_app_icons.py
Needs:  Pillow.
Input:  docs/design/brand/logo-admin.png (DM Admin) and logo-guard.png (DM Guard):
        square, transparent background, the mark centred.
Output: app/packages/dm_core/assets/brand/logo-admin.png and logo-guard.png,
        192 px (48 dp at 4x), shown in the white tile on the sign-in screen.
The launcher icons stay the Flutter default (D-081). Re-run after changing a logo; the output is committed.
"""
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
BRAND = ROOT / "docs" / "design" / "brand"
CORE_ASSETS = ROOT / "app" / "packages" / "dm_core" / "assets" / "brand"
LOGOS = ("logo-admin.png", "logo-guard.png")
SIZE = 192


def build(name: str) -> None:
    mark = Image.open(BRAND / name).convert("RGBA")
    mark.thumbnail((SIZE, SIZE), Image.LANCZOS)
    CORE_ASSETS.mkdir(parents=True, exist_ok=True)
    mark.save(CORE_ASSETS / name, optimize=True)
    print(f"{name}: written")


if __name__ == "__main__":
    for logo in LOGOS:
        build(logo)
