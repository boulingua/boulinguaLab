"""Build the worksheet index for the illustration repository from pinned sources."""
import argparse
import hashlib
import json
from pathlib import Path
import subprocess

from courses import LANG, PINS, SITE, page, tree


def refresh(root, output):
    art = root / "illustrations"
    plates = {p["id"]: p for p in json.loads((art / "plates.json").read_text())}
    # The first edition predates explicit drawing IDs in the source files.
    original = json.loads(subprocess.check_output(
        ["git", "-C", art, "show", "v1.1.0:worksheets.json"]))
    earlier = {row["worksheet"]: row for row in original}
    result = []
    for repo, rev in PINS.items():
        texts, files = tree(root / repo, rev)
        for path, text in sorted(texts.items()):
            if "/units/" not in path or not path.endswith("/index.md"):
                continue
            meta, _ = page(text)
            if meta["page_type"] == "exam":
                continue
            assert meta["page_type"] == "unit" and not meta.get("draft")
            url = SITE + meta["worksheet"]["file"]
            file = "static/" + meta["worksheet"]["file"].split("/", 2)[2]
            assert file in files
            pdf = subprocess.check_output(["git", "-C", root / repo, "show", f"{rev}:{file}"])
            checksum = hashlib.sha256(pdf).hexdigest()
            if url in earlier:
                old = earlier.pop(url)
                assert old["source"].endswith("/" + path), path
                if old["sha256"] != checksum:
                    # Year 7 E gained a separate extension task for every unit.
                    assert repo == "efl" and path.startswith("content/track-e/kl07/units/"), path
                drawing = old["id"]
            else:
                drawing = str(meta["cartoon"]).zfill(3)
            result.append(dict(id=drawing, worksheet=url,
                               source=f"https://github.com/boulingua/{repo}/blob/{rev}/{path}",
                               sha256=checksum, alt=plates[drawing]["title"][LANG[repo][0]]))
    assert not earlier and len(result) == len({row["worksheet"] for row in result}) == 720
    assert {row["id"] for row in result} == set(plates)
    output.write_text(json.dumps(result, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("sources", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    refresh(args.sources, args.output)
