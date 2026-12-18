# Local models, speech and privacy

## Enable feedback

1. Install [Ollama](https://ollama.com/download) and start the local service. You can run `ollama serve` from a terminal. To disable its cloud features, set `OLLAMA_NO_CLOUD=1` before starting it.
2. Run `install.packages("ollamar")` in R, then `boulinguaLab::run_app()`.
3. Open **Local models**. Check the estimated resource budget. Select an installed model or confirm a download. The selection lasts for the current session. Ollama keeps the weights.
4. Type an answer. Choose **Review this answer** to see a suggested correction, an explanation, a next task and a practice score. You can also request feedback on all filled fields in this activity. CPU processing can take several minutes per response.
5. Under **Study plan**, request three practice sessions. The model receives a summary of prioritised units, scores and activity counts. Individual answers stay out of this request.

```r
library(boulinguaLab)
local_status()
# Optional download of several gigabytes, only if the tag fits the device
install_model("ministral-3:3b")
review_answer("Stelle dich kurz auf Deutsch vor.",
              "Hallo, ich kommen aus Italien.", "Deutsch",
              feedback_language = "en")
learning_advice("daf-a1", feedback_language = "fr")
```

The estimator uses reported physical cores, available RAM and optionally the free memory of a single NVIDIA GPU. GPU selection requires at least two cores and 4 GiB of available RAM. CPU mode is the default. Actual offloading depends on Ollama. The estimates below describe the app's selection rules for [Ministral 3](https://ollama.com/library/ministral-3).

| Tag | Approximate download | CPU cores | Free RAM for CPU | Free GPU memory |
|---|---:|---:|---:|---:|
| ministral-3:3b | 3 GB | 2 | 6.9 GiB | 5.5 GiB |
| ministral-3:8b | 6 GB | 4 | 10.8 GiB | 8.5 GiB |
| ministral-3:14b | 9.1 GB | 8 | 14.9 GiB | 11.6 GiB |

Installed `mistral:7b` and `mistral:latest` tags are checked using their reported sizes. Keep additional free disk space for the download. Cancelling a download can leave partial files in Ollama. No model is downloaded on startup.

The model client uses `127.0.0.1`. For a different local port, set `Sys.setenv(BOULINGUA_OLLAMA_PORT = "11435")` before launching. Use a trusted local service and local weights. Compare proposed corrections with the task and answer guide.

## Speak an answer

Install [whisper.cpp](https://github.com/ggml-org/whisper.cpp) and put `whisper-cli` on your path. Choose a multilingual model and set its actual location before starting the app.

```r
Sys.setenv(BOULINGUA_WHISPER_MODEL = "/path/to/ggml-base.bin")
boulinguaLab::local_status()$speech
boulinguaLab::run_app()
```

Speech requires two CPU cores and available RAM exceeding 1.5 GiB plus twice the size of the model file. Select **Record answer** and grant microphone access. Stop within 60 seconds. Check the transcript before requesting correction. The temporary recording is removed after local processing. The editable transcript can be saved like any other answer. Only the wording, grammar and content can be reviewed. Recording quality, language and background noise affect recognition.

`transcribe_answer()` accepts mono 16 kHz, 16-bit PCM WAV files, leaving the supplied file in place.

## Protect your learning record

`progress_path()` returns the location of your personal SQLite file. The file contains drafts, submitted text, scores and feedback in readable form. Store it privately. Use separate files or operating system accounts on a shared computer. Back up the file while the app is closed. To start over without losing prior work, pass a new path to `run_app(progress = "new-record.sqlite")`.

The website, linked PDFs and model downloads need network access. The interactive course and its progress tracker run locally without a model.
