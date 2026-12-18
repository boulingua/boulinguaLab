# Building and checking course data

The compiler uses immutable commits from [sources.json](../tools/sources.json) and [illustrations.rev](../tools/illustrations.rev). Place the public `daf`, `efl`, `fle`, `illustrations` and `boulinguaLab` checkouts side by side. Install Python 3.12 with PyYAML, Git, R, Pandoc, the package dependencies and `pkgload`. From the package root, choose a fresh output directory.

```sh
python3 tools/courses.py .. /path/to/new/output
Rscript -e 'testthat::test_local()'
Rscript tools/verify-catalog.R
R CMD build .
R CMD check --no-manual boulinguaLab_0.3.0.tar.gz
```

For an editorial update, first pin the three course revisions. Use `python3 tools/refresh-illustrations.py .. /path/to/worksheets.json` to prepare a reviewed worksheet index. Run the illustration repository's `verify.py` with that index and pin the resulting published revision before compiling. The compiler checks the source unit, worksheet link, PDF digest, SVG digest, translated title and visible licence line. The French picture discussion retains its own stimulus. Teacher notes, assessment keys and PDF files stay outside the package.

| Table | Contents |
|---|---|
| `sources` | Revision, author, licence, adaptation and source notices |
| `courses` | Course identifier, language and level or school year |
| `units` | Sequence, skills, sources, answer guidance and website links |
| `illustrations` | Drawing identifier, credited SVG, SHA-256, source and licence |
| `steps` | Ordered activities, texts and any separate image stimulus |
| `fields` | Form fields, prompts and expected words for quizzes |

The archive holds one catalogue and 60 standalone course databases. For each file the tests check SHA-256 on export, SQLite integrity, foreign keys, illustration coverage and the absence of private tables. SQLite versions can produce different binary layouts. Publish the exact files used for the package and their matching manifest together.

`tools/verify-catalog.R` renders every activity, rotates the interface language, verifies the embedded drawing and form fields, and submits sample answers to complete every course in an in-memory learning record. The automated test suite also checks navigation, draft recovery, review scheduling and model selection with simulated resource limits.

The [documentation site](https://boulingua.github.io/boulinguaLab/) uses [themakR](https://github.com/CTTIR/themakR). Install the package and website dependencies before running `Rscript tools/build-site.R`.

## Version 0.3.0

- 5,481 activity views and 17,985 form fields cover 720 units. The 324 added units have 324 distinct readings. All 720 practice task sets and all 720 practice assessment texts are distinct.
- The two English school tracks sometimes share readings. The twelve Year 7 E units add specific extension tasks. All 10,323 field definitions and all 2,889 activity records from version 0.2.0 are retained.
- A CPU trial using a locally installed Mistral model corrected a German verb in all three interface languages. Suggested explanations and follow-up tasks varied in quality and sometimes switched language. A synthetic English recording was transcribed locally and received written feedback. Hardware selection was tested with simulated limits. Physical microphones and GPU inference require separate testing.

The checks establish technical consistency. They cannot establish curriculum approval, exam readiness, speech accuracy or reliable feedback for every language and device.
