# boulinguaR · Sprachstudio

Mit **boulinguaR** kannst du in einer lokalen Shiny-App Deutsch, Englisch und Französisch lernen. Wähle einen Kurs, bearbeite das Lernblatt direkt im Browser und steige beim nächsten Start an deiner letzten Stelle wieder ein. Alle 33 Kurse sind im Paket enthalten.

[Gesamte Kursdatenbank herunterladen](https://github.com/boulingua/boulinguaR/releases/download/v0.2.0/boulingua.sqlite) · [Einzelne Kurse](docs/downloads.md) · [Einrichtung und Datenschutz](docs/local.md)

![Das Sprachstudio zeigt die erste Einheit des Deutschkurses A1 mit Kursauswahl, Lernzielen und den Phasen des Lernblatts.](docs/lernen.png)

## Start in R

Für die Installation brauchst du R ab Version 4.1 und einen Internetzugang. Beim Lernen kannst du offline bleiben. Das Öffnen der verlinkten Originale und das Laden neuer Modelle benötigen Internet.

```r
install.packages("remotes")
remotes::install_github("boulingua/boulinguaR@v0.2.0", upgrade = "never")
boulinguaR::run_app()
```

Wähle zum Beispiel **Deutsch → A1 → Begrüßung und Name**. Lies den Dialog und ergänze unter **Üben** die fünf Verbformen im ersten Feld. Nach der Abgabe kannst du die Lösungshinweise aufklappen. Unter **Anwenden** schreibst oder sprichst du einen eigenen Beitrag. Du darfst erfundene Angaben verwenden.

![Digitale Variante des ersten Deutsch-Lernblatts mit Aufgabenstellung und Eingabefeld für die Teilantworten.](docs/lernblatt.png)

## Was enthalten ist

| Sprache und Original | Kurse | Einheiten | Umfang |
|---|---:|---:|---|
| [Deutsch](https://boulingua.github.io/daf/) | 5 | 60 | A1 bis C1 |
| [Englisch](https://boulingua.github.io/efl/) | 15 | 180 | Klassen 5–10 G + M und 5–13 E |
| [Französisch](https://boulingua.github.io/fle/) | 13 | 156 | Klassen 6–10 G + M und 6–13 E |

- **[254 Zeichnungen](https://github.com/boulingua/illustrations/blob/v1.0.0/GALERIE.md)** passend zu den Lernblättern. Klicke auf das Motiv, um es zu vergrößern oder mit Lizenzzeile als SVG zu speichern. Bilder und Bildtitel sind auch offline verfügbar.
- **396 digitale Lernblätter** mit Lesetexten, gruppierten Übungsfeldern, eigenen Beiträgen, Rückblick und Lösungshinweisen. Wo die Druckfassung eine Wortliste anbietet, gibt es Felder für eigene Beispiele. 256 Einheiten enthalten zusätzlich einen Worttest mit direktem Abgleich.
- **396 freiwillige Prüfungsübungen** mit Antwortfeld. Einzelne Aufgaben setzen Vorlesen, Partnerarbeit oder die Originalseite voraus. Die formale Prüfung der Aufgaben durch die Kursredaktion steht teilweise aus. Es gibt keine Zertifizierung oder automatische Einstufung.
- **Lernplan und Verlauf** mit offenen Aufgaben, Wiederholungsterminen, Selbstbewertungen, Worttests und optionalen Modellrückmeldungen. Alle Übungs- und Anwendungsfelder einer Einheit abzugeben zählt als Abschluss. Der Lernplan zeigt die letzten 50 Antworten. Die R-Funktion `practice_history()` liefert den gesamten Verlauf.
- **Optionale lokale Korrektur** mit Mistral über [Ollama](https://ollama.com/) und [ollamar](https://cran.r-project.org/package=ollamar). Du kannst einzelne Antworten, alle ausgefüllten Felder der aktuellen Phase oder einen Plan für die nächsten drei Termine anfordern.
- **Spracheingabe** über [whisper.cpp](https://github.com/ggml-org/whisper.cpp). Prüfe das Transkript vor der Korrektur. Das Modell beurteilt den Inhalt und die sprachliche Form des Texts. Aussprache, Akzent und Intonation werden nicht bewertet.

Weitere angekündigte Boulingua-Sprachen folgen erst mit veröffentlichten Kursen. Die PDFs bleiben über Links auf den Kurswebsites erreichbar. Die Datenbanken enthalten keine PDF- oder Audiodateien.

## Kursdaten in R verwenden

```r
library(boulinguaR)
courses()
unit <- lesson("daf-a1", 1)
unit$info$title
unit$info$cartoon_alt
subset(unit$fields, phase == "practise", select = c(position, prompt))

export_course("deutsch-a1.sqlite", "daf-a1")
run_app(db = "deutsch-a1.sqlite")
```

Der Export enthält ausschließlich Lehrmaterial. Die App erkennt unveränderte Downloads der Versionen 0.1.0 und 0.2.0 an ihrer Prüfsumme und öffnet die aktuelle bebilderte Fassung aus dem Paket. Die bisherigen Eingabefelder und Lernstände bleiben erhalten. Mit `progress_path()` findest du die separate persönliche Lerndatei. Für mehrere Personen am selben Rechner verwende eigene Betriebssystemkonten oder getrennte Dateien mit `run_app(progress = "mein-lernstand.sqlite")`.

## Entwicklung und Nutzungsrechte

[Architektur](docs/architecture.md) · [Datenaufbau und Prüfungen](docs/verification.md) · [Quellversionen](tools/sources.json)

Die Originalkurse stammen von **S. Le Boulanger**. Für die Inhalte, digitalen Bearbeitungen und Kursdatenbanken gilt [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/). Die Software steht unter der [MIT-Lizenz](LICENSE.md). [Weitere Hinweise](NOTICE.md) und die Tabelle `sources` dokumentieren Herkunft und Drittmaterial.
