"""Compile learner databases from immutable public Boulingua trees. Python 3.12, PyYAML."""
import argparse
import base64
import hashlib
import io
import json
import lzma
from pathlib import Path
import re
import sqlite3
import subprocess
import tarfile

import yaml

ROOT = Path(__file__).resolve().parents[1]
PINS = json.loads((ROOT / "tools/sources.json").read_text())
ART = (ROOT / "tools/illustrations.rev").read_text().strip()
LICENCE = "https://creativecommons.org/licenses/by-sa/4.0/"
SITE = "https://boulingua.github.io"
LANG = {"daf": ("de", "Deutsch"), "efl": ("en", "Englisch"), "fle": ("fr", "Französisch")}
SCHEMA = """
PRAGMA user_version=2;
PRAGMA foreign_keys=ON;
CREATE TABLE sources(repo TEXT PRIMARY KEY, rev TEXT, author TEXT, url TEXT, licence TEXT,
  changes TEXT, notices TEXT);
CREATE TABLE courses(course TEXT PRIMARY KEY, repo TEXT REFERENCES sources, lang TEXT,
  language TEXT, label TEXT);
CREATE TABLE illustrations(id TEXT PRIMARY KEY, svg TEXT NOT NULL, sha256 TEXT UNIQUE NOT NULL,
  source TEXT NOT NULL, credit TEXT NOT NULL, licence TEXT NOT NULL);
CREATE TABLE units(unit TEXT PRIMARY KEY, course TEXT REFERENCES courses, number INTEGER,
  title TEXT, level TEXT, skills TEXT, website TEXT, worksheet TEXT, slides TEXT,
  exam_site TEXT, exam_pdf TEXT, source TEXT, reading TEXT, solutions TEXT, refs TEXT,
  cartoon TEXT NOT NULL REFERENCES illustrations, cartoon_alt TEXT NOT NULL,
  UNIQUE(course,number));
CREATE TABLE steps(unit TEXT REFERENCES units, position INTEGER, phase TEXT, body TEXT, stimulus TEXT,
  PRIMARY KEY(unit,phase), UNIQUE(unit,position));
CREATE TABLE fields(unit TEXT, phase TEXT, position INTEGER, field TEXT PRIMARY KEY,
  kind TEXT, prompt TEXT, expected TEXT, FOREIGN KEY(unit,phase) REFERENCES steps);
CREATE INDEX tasks ON fields(unit,phase,position);
"""
BLOCK = re.compile(r'{{< (callout|details)([^}]*)>}}(.*?){{< /\1 >}}', re.S)
ANCHOR = re.compile(r"^## [^\n]*?\{#([a-z-]+)\}\s*$", re.M)


def tree(folder, rev):
    def git(*args):
        return subprocess.check_output(["git", "-C", folder, *args])
    files = set(git("ls-tree", "-r", "--name-only", rev, "static").decode().splitlines())
    data = git("archive", rev, "content", "NOTICE.md", "LICENSE-CONTENT.md")
    with tarfile.open(fileobj=io.BytesIO(data)) as archive:
        texts = {f.name: archive.extractfile(f).read().decode() for f in archive
                 if f.isfile() and f.name.endswith(".md")}
    return texts, files


def page(text):
    _, front, body = text.split("---\n", 2)
    return yaml.load(front, Loader=getattr(yaml, "CSafeLoader", yaml.SafeLoader)), body


def clean(text):
    text = re.sub(r"{{<.*?>}}|</?(?:span|div)\b[^>]*>", "", text)
    text = re.sub(r"^## (?:Solutions|Lösungen|Corrigé[^\n]*)\s*$", "", text, flags=re.M)
    return re.sub(r"\n{3,}", "\n\n", text.strip())


def rehearsal(text):
    # Withhold all assessment solutions, marking notes and teacher scripts.
    def keep(match):
        if match[1] == "details" or 'type="tip"' in match[2] or 'role="key"' in match[2]:
            if re.search(r"Listening script|Vorlesetext|à lire", match[2]):
                return "\n\n*Höraufgabe mit Vorlesepartner. Die Vorlage ist auf der Kursseite verlinkt.*\n"
            return ""
        return match[3]
    text = BLOCK.sub(keep, text)
    if re.search(r"{{< (?:details|callout)|role=\"key\"", text):
        raise ValueError("Check unmatched assessment block")
    return clean(text)


def words(text):
    # Match the word lists and first suitable table in Boulingua's print layout.
    for line in text.splitlines():
        match = re.fullmatch(r"\*([^*]+)\*\.?", line.strip())
        if match:
            terms = [v.strip(" .") for v in match[1].split(",") if v.strip(" .")]
            if len(terms) >= 4 and max(map(len, terms)) <= 28:
                return terms
    for table in re.findall(r"(?:^[ \t]*\|.*(?:\n|$))+", text, re.M):
        terms = [row.strip().strip("|").split("|")[0].strip().replace("*", "").replace(chr(96), "")
                 for row in table.splitlines()[2:]]
        terms = [t for t in terms if t and set(t) - set(":- ")]
        if len(terms) >= 4 and max(map(len, terms)) <= 28:
            return terms
    return []


def groups(text, pattern):
    starts = [m.start() for m in re.finditer(pattern, text, re.M | re.I)]
    bounds = [0, *starts[1:], len(text)]
    return [text[i:j].strip() for i, j in zip(bounds, bounds[1:]) if text[i:j].strip()]


def lesson(repo, meta, body, exam):
    parts = ANCHOR.split(body)
    sections = dict(zip(parts[1::2], parts[2::2]))
    if set(sections) != {"activate", "input", "practise", "apply", "reflect", "exam", "teacher-notes"}:
        raise ValueError(meta["title"])
    refs = re.split(r"(?m)(?=^## (?:Quellen|Sources|Further reading))", sections["teacher-notes"])[-1]
    assert refs.startswith("## ")
    keys = []

    def hide(match):
        if re.search("Lösungen|Solutions|Answer key", match[2]):
            keys.append(clean(match[3]))
            return ""
        return match[3]
    practice = clean(BLOCK.sub(hide, sections["practise"]))
    if not keys:
        BLOCK.sub(hide, sections["teacher-notes"])
    assert len(keys) == 1 and keys[0] and practice, (meta["title"],len(keys),practice[-350:])
    pattern = {"daf": r"^(?:### |\*\*)Aufgabe\s+\d",
               "efl": r"^### ",
               "fle": r"^\*\*(?:Ex\.|Exercice)\s*\d"}[repo]
    tasks = groups(practice, pattern)
    reading = clean(sections["input"])
    terms = words(sections["input"])
    reflection = clean(sections["reflect"])
    checks = re.findall(r"^- \[ \] (.*(?:\n(?![-*\n]).+)*)", reflection, re.M)
    assert checks
    steps = [
        ("activate", clean(parts[0] + "\n\n" + sections["activate"]),
         [("note", "Deine Ideen zum Einstieg", "")]),
        ("input", reading, [("note", "Was möchtest du dir merken?", "")]),
    ]
    if terms:
        steps.append(("words", "Notiere die Bedeutung oder schreibe einen Beispielsatz.",
                      [("word", term, "") for term in terms]))
    steps.extend([
        ("practise", "", [("answer", task, "") for task in tasks]),
        ("apply", clean(sections["apply"]), [("answer", "Dein Beitrag", "")]),
        ("reflect", re.sub(r"^- \[ \] .*(?:\n(?![-*\n]).+)*", "", reflection, flags=re.M).strip(),
         [("check", line, "") for line in checks] + [("note", "Dein Merksatz", "")]),
        ("exam", rehearsal(exam), [("answer", "Deine Antworten mit Aufgabennummern", "")])
    ])
    drill = [(t, re.sub(r"(?<=\w)\w", "▢", t)) for t in dict.fromkeys(terms) if len(t) >= 3]
    if any("▢" in mask for _, mask in drill):
        steps.append(("recall", "Schreibe die Begriffe vom Lernblatt in der ursprünglichen Reihenfolge. "
                      "Die Anfangsbuchstaben helfen dir.", [("recall", mask, t) for t, mask in drill if "▢" in mask]))
    return steps, keys[0], clean(refs)


def illustrations(folder, db):
    def read(path):
        return subprocess.check_output(["git", "-C", folder, "show", f"{ART}:{path}"])

    links = json.loads(read("worksheets.json"))
    drawings = json.loads(read("plates.json"))
    titles = {d["id"]: d["title"] for d in drawings}
    assert len(links) == len({row["source"] for row in links}) == 720
    assert len(drawings) == len(titles) == 254 and set(titles) == {row["id"] for row in links}
    for d in drawings:
        assert re.fullmatch(r"\d{3}", d["id"]) and d["path"] == f'plates/{d["id"]}.svg'
        data = read(d["path"])
        assert hashlib.sha256(data).hexdigest() == d["sha256"]
        svg = data.decode()
        assert LICENCE in svg and "S. Le Boulanger · Boulingua · CC BY-SA 4.0" in svg
        url = f'https://github.com/boulingua/illustrations/blob/{ART}/{d["path"]}'
        db.execute("INSERT INTO illustrations VALUES (?,?,?,?,?,?)",
                   (d["id"], svg, d["sha256"], url, "S. Le Boulanger · Boulingua", LICENCE))
    for row in links:
        repo = row["source"].split("/")[4]
        assert row["alt"] == titles[row["id"]][LANG[repo][0]]
    return {row["source"]: row for row in links}


def compile_all(folder, target):
    if not __debug__:
        raise RuntimeError("Run without -O")
    with sqlite3.connect(":memory:") as db:
        db.executescript(SCHEMA)
        artwork = illustrations(folder / "illustrations", db)
        for repo, rev in PINS.items():
            texts, files = tree(folder / repo, rev)
            base = f"https://github.com/boulingua/{repo}/blob/{rev}/"
            db.execute("INSERT INTO sources VALUES (?,?,?,?,?,?,?)", (
                repo, rev, "S. Le Boulanger", base, texts["LICENSE-CONTENT.md"],
                "Adapted into interactive worksheets and study steps, CC BY-SA 4.0. "
                "Teacher notes and assessment keys removed.", texts["NOTICE.md"]))

            def pdf(item):
                if not item:
                    return ""
                path = item["file"]
                assert path.startswith("/" + repo + "/") and path.endswith(".pdf")
                assert "teacher" not in path and "static/" + path.split("/", 2)[2] in files, path
                return SITE + path

            for path, text in sorted(texts.items()):
                if "/units/" not in path or not path.endswith("/index.md"):
                    continue
                meta, body = page(text)
                if meta["page_type"] == "exam":
                    continue
                assert meta["page_type"] == "unit" and not meta.get("draft")
                section, leaf = path[8:-9].split("/units/")
                course = repo + "-" + re.sub(r"[/_]", "-", section).replace("kurs-", "")
                unit = course + "/" + leaf
                label = meta["cefr_level"] if section.startswith(("kurs-", "kurs_")) else (
                    "Klasse " + str(meta["klassenstufe"]) + " · " +
                    ("G + M" if "gm" in section else "E"))
                db.execute("INSERT OR IGNORE INTO courses VALUES (?,?,?,?,?)",
                           (course, repo, *LANG[repo], label))
                exam, exam_body = page(texts["content/" + meta["exam"]["page"] + "/index.md"])
                assert exam["page_type"] == "exam" and not exam.get("draft")
                prefix = f"{SITE}/{repo}/{section}/units/"
                steps, key, refs = lesson(repo, meta, body, exam_body)
                drawing = artwork.pop(base + path)
                assert drawing["worksheet"] == pdf(meta["worksheet"])
                worksheet = "static/" + meta["worksheet"]["file"].split("/", 2)[2]
                data = subprocess.check_output(["git", "-C", folder / repo, "show", f"{rev}:{worksheet}"])
                assert hashlib.sha256(data).hexdigest() == drawing["sha256"]
                db.execute("INSERT INTO units VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)", (
                    unit, course, int(meta["unit_nr"]), re.sub(r"^.*?\d+\s*[—–:-]\s*", "", meta["title"]),
                    meta["curriculum"]["level"], ", ".join(meta["skills_focus"]),
                    prefix + meta.get("slug", leaf) + "/", pdf(meta["worksheet"]), pdf(meta["presentation"]),
                    prefix + exam.get("slug", meta["exam"]["page"].split("/")[-1]) + "/",
                    pdf(exam.get("assessment")), base + path, steps[1][1], key, refs,
                    drawing["id"], drawing["alt"]))
                for i, (phase, content, fields) in enumerate(steps, 1):
                    assert fields and (content or phase in ("practise", "reflect")), (unit, phase)
                    stimulus = ""
                    if "![" in content:
                        assert phase == "exam" and repo == "fle"
                        assert re.findall(r"!\[.*?\]\((.+?)\)", content) == ["stimulus-place.png"]
                        source = "content/" + meta["exam"]["page"] + "/stimulus-place.png"
                        figure = subprocess.check_output(
                            ["git", "-C", folder / repo, "show", f"{rev}:{source}"])
                        assert figure.startswith(b"\x89PNG\r\n\x1a\n")
                        stimulus = "data:image/png;base64," + base64.b64encode(figure).decode("ascii")
                    db.execute("INSERT INTO steps VALUES (?,?,?,?,?)", (unit, i, phase, content, stimulus))
                    for j, (kind, prompt, expected) in enumerate(fields, 1):
                        token = hashlib.sha256("\0".join([unit, phase, str(j), content, prompt,
                                                        expected, key if phase == "practise" else ""]).encode()).hexdigest()[:24]
                        db.execute("INSERT INTO fields VALUES (?,?,?,?,?,?,?)",
                                   (unit, phase, j, token, kind, prompt, expected))
        assert not artwork
        assert not db.execute("PRAGMA foreign_key_check").fetchall()
        counts = db.execute("SELECT course,count(*) FROM units GROUP BY course ORDER BY course").fetchall()
        expected = {"a1", "a2", "b1", "b2", "c1"}
        for track, last in (("gm", 10), ("e", 13)):
            expected.update(f"track-{track}-kl{n:02}" for n in range(5, last + 1))
        assert {k for k, _ in counts} == {f"{r}-{c}" for r in PINS for c in expected}
        assert set(n for _, n in counts) == {12}
        assert not db.execute("SELECT course FROM units GROUP BY course HAVING min(number)<>1 OR max(number)<>12").fetchall()
        print(db.execute("SELECT kind, count(*) FROM fields GROUP BY kind").fetchall())
        db.commit()
        target.mkdir(exist_ok=True, parents=True)
        hashes = []
        for name in ["boulingua"] + [course for course, _ in counts]:
            path = target / (name + ".sqlite")
            if path.exists():
                raise FileExistsError(path)
            with sqlite3.connect(path) as out:
                db.backup(out)
                if name != "boulingua":
                    for table in ("fields", "steps"):
                        out.execute(f"DELETE FROM {table} WHERE unit IN (SELECT unit FROM units WHERE course<>?)", (name,))
                    out.execute("DELETE FROM units WHERE course<>?", (name,))
                    out.execute("DELETE FROM illustrations WHERE id NOT IN (SELECT cartoon FROM units)")
                    out.execute("DELETE FROM courses WHERE course<>?", (name,))
                    out.execute("DELETE FROM sources WHERE repo NOT IN (SELECT repo FROM courses)")
                    out.commit()
                    out.execute("VACUUM")
                assert not out.execute("PRAGMA foreign_key_check").fetchall()
                assert out.execute("PRAGMA integrity_check").fetchone() == ("ok",)
            out.close()
            hashes.append(hashlib.sha256(path.read_bytes()).hexdigest() + "  " + path.name)
        ext = ROOT / "inst/extdata"
        # A single XZ dictionary can share identical content across exports.
        # Files stay byte-identical to their individually downloadable copies.
        sizes = []
        with lzma.open(ext / "catalog.xz", "wb", preset=8) as stream:
            for row in hashes:
                sizes.append(stream.write((target / row[66:]).read_bytes()))
        (ext / "SIZES").write_text("".join(f"{size}\n" for size in sizes))
        for parent in (target, ext):
            (parent / "SHA256SUMS").write_text("\n".join(hashes) + "\n")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("sources", type=Path, help="directory containing daf, efl, fle and illustrations")
    parser.add_argument("output", type=Path, help="new directory for the downloadable databases")
    args = parser.parse_args()
    compile_all(args.sources, args.output)
