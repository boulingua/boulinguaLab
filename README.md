# Boulingua Lab <picture class="cttir-readme-logo"><source class="cttir-logo-dark-source" media="(prefers-color-scheme: dark)" srcset="man/figures/logo-dark.svg" /><img src="man/figures/logo.svg" align="right" alt="Boulingua Lab logo" width="120" height="139" /></picture>

<!-- badges: start -->
[![Package checks](https://github.com/boulingua/boulinguaLab/actions/workflows/check.yaml/badge.svg)](https://github.com/boulingua/boulinguaLab/actions/workflows/check.yaml)
[![Documentation](https://github.com/boulingua/boulinguaLab/actions/workflows/pkgdown.yaml/badge.svg)](https://boulingua.github.io/boulinguaLab/)
[![Code licence](https://img.shields.io/badge/code-MIT-blue.svg)](https://github.com/boulingua/boulinguaLab/blob/main/LICENSE.md)
[![Course licence](https://img.shields.io/badge/materials-CC_BY--SA_4.0-green.svg)](https://creativecommons.org/licenses/by-sa/4.0/)
<!-- badges: end -->

Practise **German, English or French** in a Shiny app that runs on your computer. Read a dialogue, fill in an illustrated worksheet and return to your last exercise the next time you open R. The 60 bundled courses work offline after installation. Download practice editions for 15 more languages separately. No account is required.

[English guide](https://boulingua.github.io/boulinguaLab/articles/getting-started.html) · [Deutsche Anleitung](https://boulingua.github.io/boulinguaLab/articles/getting-started-de.html) · [Guide en français](https://boulingua.github.io/boulinguaLab/articles/getting-started-fr.html)

![German A1 with English controls, an illustrated greeting and twelve units in the sidebar.](https://raw.githubusercontent.com/boulingua/boulinguaLab/main/docs/learn.png)

## Start in R

Use R 4.1 or later. Installation, linked originals and new model downloads need an internet connection. Set `build_vignettes = TRUE` with Pandoc available to install the three guides locally.

```r
install.packages("remotes")
remotes::install_github("boulingua/boulinguaLab@main", upgrade = "never")
boulinguaLab::run_app()
```

Use the **DE · FR · EN** slider to change the interface. This also sets the language requested for new feedback. The course menu changes what you study. You can work on a German exercise with French controls.

Select **German → A1 → Begrüßung und Name**. In **Practise**, enter the five verb forms in the first box. Choose **Submit answers** and open the answer guide. In **Apply**, introduce yourself in your own words. You can use a fictional name.

![The digital worksheet with a reference text, exercises and an editable answer field.](https://raw.githubusercontent.com/boulingua/boulinguaLab/main/docs/worksheet.png)

## Included courses

Each language offers five CEFR courses and two school tracks. Every course has twelve units. The same lessons appear on the linked teaching sites and in the package.

| Original collection | Courses | Units | CEFR | G + M | E |
|---|---:|---:|---|---|---|
| [German](https://boulingua.github.io/daf/) | 20 | 240 | A1–C1 | Years 5–10 | Years 5–13 |
| [English](https://boulingua.github.io/efl/) | 20 | 240 | A1–C1 | Years 5–10 | Years 5–13 |
| [French](https://boulingua.github.io/fle/) | 20 | 240 | A1–C1 | Years 5–10 | Years 5–13 |

- **720 digital worksheets** include readings, grouped exercises, a personal response, reflection and answer guidance. Vocabulary practice follows the source materials. 580 units have word quizzes.
- **[254 illustrations](https://github.com/boulingua/illustrations)** are reused across related topics. Select a drawing to enlarge it or save a credited SVG.
- **720 optional practice assessments** include tasks that may require a partner, a reader or the original website. Level and curriculum mappings are proposals. Teacher review remains necessary before using assessments for grading.
- **Study plan** shows your next task, review dates and the latest 50 answers. Submit every Practise and Apply field to complete a unit. Drafts remain editable. `practice_history()` returns the full history for the selected catalogue.

## Fifteen more languages

DaF, EFL and FLE have been editorially reviewed. The 15 additional editions
adapt situations and exercises from those courses using machine translation
and locally hosted language models. Their language review and classroom
trials are still pending. The [course notes](https://boulingua.github.io/website/about/)
describe the approach used by CTTIR, including the [KISSKI service at GWDG](https://kisski.gwdg.de/leistungen/2-02-llm-service/).

The development version on GitHub adds 300 courses in 15 optional editions. Each download contains 20 courses, 240 units and 240 open practice assessments with German instructions. The Latin edition focuses on reading and translation. Recording is available only in the three bundled languages.

In the reading step, **Read with device voice** appears when the browser reports a matching local voice. It reads the passage only. Computer pronunciation may vary. These editions do not include reviewed recordings.

| Collection | Code | Collection | Code | Collection | Code |
|---|---|---|---|---|---|
| Arabic | afl | Greek | gfl | Persian | pfa |
| Chinese | cfl | Italian | ils | Polish | pfl |
| Dutch | nvt | Japanese | jfl | Portuguese | ple |
| Latin | lle | Norwegian | nsf | Russian | rki |
| Spanish | ele | Turkish | tfl | Ukrainian | ufl |

Download one edition while connected. Keep its file to return to the course offline. The bundled catalogue, each additional edition and each single-course export remember their own last lesson and activity. Drafts and submitted work still follow the same exercise across files. The app checks the file against the edition shipped in the package. Learner records remain separate.

~~~r
library(boulinguaLab)
practice_editions()
download_practice("ele", "ele.sqlite")
courses("ele.sqlite")
run_app(db = "ele.sqlite", interface = "de")
~~~

## Download or inspect the bundled data

[All 60 bundled courses in one SQLite database](https://github.com/boulingua/boulinguaLab/releases/download/v0.3.0/boulingua.sqlite) · [Individual course downloads](https://github.com/boulingua/boulinguaLab/blob/main/docs/downloads.md) · [SHA-256 checksums](https://github.com/boulingua/boulinguaLab/releases/download/v0.3.0/SHA256SUMS)

```r
library(boulinguaLab)
courses()
unit <- lesson("daf-a1", 1)
unit$info$title
unit$info$cartoon_alt
subset(unit$fields, phase == "practise", select = c(position, prompt))

export_course("german-a1.sqlite", "daf-a1")
run_app(db = "german-a1.sqlite", interface = "fr")
```

Exports contain teaching materials only. PDFs stay on the original course sites. The app recognises unmodified exports from versions 0.1.0 through 0.3.0 by checksum and opens the corresponding current course data. `progress_path()` locates your private record and recognises an existing record from `boulinguaR`. For separate learners, use separate operating system accounts or give each learner a different `progress` file.

## Optional local feedback

Under **Local models**, check the available memory and CPU resources. You can opt into GPU use. With [Ollama](https://ollama.com/) and [ollamar](https://cran.r-project.org/package=ollamar), select a compatible Mistral model to review one answer, a set of completed fields or your next three practice sessions. Always check its suggestions.

With [whisper.cpp](https://github.com/ggml-org/whisper.cpp), record an answer of up to 60 seconds and edit the transcript before requesting feedback. The model reviews the text. It cannot assess pronunciation, accent or intonation.

[Setup and privacy](https://github.com/boulingua/boulinguaLab/blob/main/docs/local.md) · [Architecture](https://github.com/boulingua/boulinguaLab/blob/main/docs/architecture.md) · [Data checks](https://github.com/boulingua/boulinguaLab/blob/main/docs/verification.md) · [Source revisions](https://github.com/boulingua/boulinguaLab/blob/main/tools/sources.json)

## Credits and reuse

Original teaching materials by **S. Le Boulanger**. Course content, illustrations, adaptations and course databases are shared under [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/). The software uses the [MIT licence](https://github.com/boulingua/boulinguaLab/blob/main/LICENSE.md). See the [notices](https://github.com/boulingua/boulinguaLab/blob/main/NOTICE.md) and each database's `sources` table for details.
