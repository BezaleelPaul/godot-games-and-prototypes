#!/usr/bin/env python3
"""Generate assets/icon.icns from icon.svg for the macOS export.

Requires ImageMagick (`magick` or `convert`) and Pillow.
"""
from io import BytesIO
from pathlib import Path
import shutil
import struct
import subprocess
import tempfile

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
SVG = ROOT / "icon.svg"
OUT = ROOT / "assets" / "icon.icns"

# Modern PNG-based ICNS entries: type, pixel size.
ICNS_TYPES = [
    ("ic07", 128),
    ("ic08", 256),
    ("ic09", 512),
    ("ic10", 1024),
    ("ic11", 32),
    ("ic12", 64),
    ("ic13", 256),
    ("ic14", 512),
]


def main() -> None:
    magick = shutil.which("magick") or shutil.which("convert")
    if magick is None:
        raise SystemExit("ImageMagick (magick/convert) is required to render icon.svg")
    if not SVG.exists():
        raise SystemExit(f"missing {SVG}")

    with tempfile.TemporaryDirectory() as tmp:
        png = Path(tmp) / "icon1024.png"
        subprocess.run(
            [magick, "-background", "none", "-density", "1024", str(SVG),
             "-resize", "1024x1024", str(png)],
            check=True,
        )
        source = Image.open(png).convert("RGBA")

    entries = []
    for typ, size in ICNS_TYPES:
        resized = source.resize((size, size), Image.LANCZOS)
        buf = BytesIO()
        resized.save(buf, format="PNG")
        data = buf.getvalue()
        entries.append(typ.encode("ascii") + struct.pack(">I", len(data) + 8) + data)

    body = b"".join(entries)
    payload = b"icns" + struct.pack(">I", len(body) + 8) + body
    OUT.parent.mkdir(parents=True, exist_ok=True)
    OUT.write_bytes(payload)
    print(f"wrote {OUT} ({len(payload)} bytes)")


if __name__ == "__main__":
    main()
