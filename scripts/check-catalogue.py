"""Check that each benchmark task has a published brief, technical diagram, and reference result."""
from pathlib import Path
import re
import xml.etree.ElementTree as ET

from brief import read_brief

ROOT = Path(__file__).resolve().parents[1]
tasks = {path.parent.name for path in (ROOT / "tasks").glob("*/task.toml")}
pages = {path.stem: path for path in (ROOT / "docs/tasks").glob("*.html")}
index = (ROOT / "docs/index.html").read_text()
links = set(re.findall(r'href="tasks/([^"/]+)\.html"', index))
if tasks != pages.keys() or tasks != links:
    raise SystemExit(f"catalogue mismatch: missing pages={tasks - pages.keys()}, "
                     f"extra pages={pages.keys() - tasks}, missing links={tasks - links}, "
                     f"extra links={links - tasks}")

for name, path in sorted(pages.items()):
    body = path.read_text()
    if "<canvas" in body or "protocol-table" not in body:
        raise SystemExit(f"{name}: expected a measurement table and technical diagram")
    image = f"../assets/diagrams/{name}.svg"
    if f'src="{image}"' not in body or not read_brief(path).strip():
        raise SystemExit(f"{name}: missing diagram or public brief")
    ET.parse(path.parent / image)
    if 'aria-labelledby="reference-heading"' not in body:
        raise SystemExit(f"{name}: missing reference result")
    for reference in re.findall(r'src="(\.\./assets/reference/[^"]+)"', body):
        asset = path.parent / reference
        if not asset.is_file():
            raise SystemExit(f"{name}: missing reference asset {asset.name}")
        if asset.suffix == ".svg":
            ET.parse(asset)
print(f"{len(tasks)} task pages checked")
