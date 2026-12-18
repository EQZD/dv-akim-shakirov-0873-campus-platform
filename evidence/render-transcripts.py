import textwrap
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

root = Path(__file__).parent
font = ImageFont.load_default(size=16)

for stem, title in [
    ("live-postgres-privilege-audit-20261218", "PostgreSQL live privilege audit - captured SSM output"),
    ("postgres-role-audit-source-20261218", "Repository PostgreSQL audit script - live SSM output"),
    ("restore-role-validation-20261218", "Isolated PostgreSQL restore - captured SSM output"),
    ("live-health-20261218", "Public application health check - captured HTTP output"),
]:
    raw = (root / f"{stem}.txt").read_bytes()
    encoding = "utf-16" if raw.startswith((b"\xff\xfe", b"\xfe\xff")) else "utf-8-sig"
    lines = raw.decode(encoding).splitlines()
    wrapped = []
    for line in lines:
        wrapped.extend(textwrap.wrap(line, width=135, replace_whitespace=False, drop_whitespace=False) or [""])
    line_height = 21
    image = Image.new("RGB", (1600, 94 + line_height * len(wrapped)), "#111827")
    draw = ImageDraw.Draw(image)
    draw.rectangle((0, 0, 1600, 48), fill="#1f2937")
    draw.text((22, 15), title, font=font, fill="#93c5fd")
    for i, line in enumerate(wrapped):
        draw.text((22, 62 + i * line_height), line, font=font, fill="#e5e7eb")
    image.save(root / f"{stem}.png")
