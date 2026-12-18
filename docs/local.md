# Lokal lernen

## Korrekturen aktivieren

1. [Ollama](https://ollama.com/download) installieren und die lokale Anwendung starten. Alternativ im Terminal `ollama serve` ausführen. Für einen rein lokalen Dienst lässt sich vor dem Start `OLLAMA_NO_CLOUD=1` setzen.
2. In R einmal `install.packages("ollamar")` ausführen. Danach `boulinguaR::run_app()` starten.
3. Unter **Lokale Modelle** die Empfehlung prüfen. Ein bereits vorhandenes passendes Modell auswählen oder den Download in der App bestätigen. Die Auswahl gilt für die Sitzung. Der Modellordner von Ollama bleibt erhalten.
4. Eine Aufgabe bearbeiten. **Einzeln korrigieren** liefert eine überarbeitete Fassung, eine Begründung und eine nächste Übung. Für mehrere Antworten gibt es **Ausgefüllte Felder korrigieren**. Auf der CPU kann jede Rückmeldung mehrere Minuten dauern.
5. Unter **Lernplan** lässt sich ein Vorschlag für die nächsten drei Übungstermine erzeugen. Das Modell bekommt dafür die priorisierten Kurseinheiten, Übungswerte und zusammengefasste Aktivitäten. Die einzelnen Antworten bleiben aus dieser Anfrage heraus.

```r
library(boulinguaR)
local_status()
# Optional, lädt mehrere GB in den lokalen Ollama-Dienst
install_model("ministral-3:3b")
review_answer("Stelle dich kurz auf Deutsch vor.",
              "Hallo, ich kommen aus Italien.", "Deutsch")
learning_advice("daf-a1")
```

Die Schätzung verwendet die gemeldete Zahl physischer CPU-Kerne, verfügbaren Arbeitsspeicher und auf Wunsch den freien Speicher einer einzelnen NVIDIA-GPU. Auf anderen Systemen bleibt die CPU-Option. Ollama entscheidet über die tatsächliche Auslagerung. Die Werte sind konservative Richtwerte für die [Ministral-3-Modelle](https://ollama.com/library/ministral-3), keine Leistungsgarantie.

| Modell | Download ungefähr | CPU-Kerne ab | Freier RAM für CPU ab | Freier GPU-Speicher ab |
|---|---:|---:|---:|---:|
| ministral-3:3b | 3 GB | 2 | 6,9 GiB | 5,5 GiB |
| ministral-3:8b | 6 GB | 4 | 10,8 GiB | 8,5 GiB |
| ministral-3:14b | 9,1 GB | 8 | 14,9 GiB | 11,6 GiB |

Für GPU-Betrieb sind zusätzlich mindestens zwei Kerne und 4 GiB freier RAM vorgesehen. Vorhandene lokale Tags `mistral:7b` und `mistral:latest` werden anhand der gemeldeten Größe geprüft. Halte im Modellverzeichnis zusätzlichen Platz für den Download frei. Ein Klick auf Abbrechen beendet den lokalen Auftrag. Bereits von Ollama geladene Daten können verbleiben.

Die App spricht ausschließlich `127.0.0.1` an. Bei einem abweichenden lokalen Port vor dem Start etwa `Sys.setenv(BOULINGUA_OLLAMA_PORT = "11435")` setzen. Verwende einen eigenen vertrauenswürdigen lokalen Ollama-Dienst mit lokalen Gewichten. Prüfe Modellantworten anhand der Aufgaben und Lösungshinweise. Die Übungswerte sind Schätzungen und können irren.

## Antworten sprechen

Installiere [whisper.cpp](https://github.com/ggml-org/whisper.cpp) mit `whisper-cli` im Suchpfad. Wähle ein [mehrsprachiges Modell](https://github.com/ggml-org/whisper.cpp/tree/master/models) wie `ggml-base.bin` oder `ggml-small.bin`. Englische Spezialmodelle mit `.en` sind für Deutsch und Französisch ungeeignet.

```r
Sys.setenv(BOULINGUA_WHISPER_MODEL = "/pfad/zum/ggml-base.bin")
boulinguaR::local_status()$speech
boulinguaR::run_app()
```

Bei ausreichender Kapazität erscheint **Antwort sprechen** unter den großen Textfeldern. Erlaube im Browser den Mikrofonzugriff. Stoppe nach spätestens 60 Sekunden. Der Browser wandelt die Aufnahme lokal in Mono-PCM mit 16 kHz um. Die Erkennung läuft mit höchstens sechs CPU-Threads. Der Text ergänzt eine vorhandene Antwort. Prüfe besonders Namen, Zahlen und ähnlich klingende Wörter.

## Was wird gespeichert?

- Im lokalen Benutzerverzeichnis liegen Entwürfe, Abgaben, Transkripte, Rückmeldungen, Lernposition und Lernplan in einer unverschlüsselten SQLite-Datei. Betriebssystemzugriffe gelten auch für diese Datei. Die App ist für eine einzelne Person auf ihrem Gerät vorgesehen.
- Die Aufnahme wird während der Erkennung zwischengespeichert und beim regulären Abschluss oder Abbruch entfernt. Bei einem Prozessabsturz können temporäre Dateien zurückbleiben. Es gibt kein Tonarchiv.
- Nur beim gewählten Korrekturauftrag gehen Text, Aufgabe und passender Kontext an den lokalen Dienst. Der Betrieb des Dienstes und dessen Protokollierung liegen außerhalb der App.
- Zur Sicherung nach dem Beenden die Datei aus `boulinguaR::progress_path()` kopieren. Für einen Neustart mit leerem Lernstand einen neuen Dateinamen wählen. Die Downloads bleiben frei von persönlichen Daten.
