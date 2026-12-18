# Kursdaten und Prüfungen

## Bestand neu aufbauen

Der Compiler liest aus den drei öffentlichen Kurs-Repositories die in [sources.json](../tools/sources.json) festgeschriebenen Commits. Für die Bilder benötigt er außerdem das öffentliche Repository [illustrations](https://github.com/boulingua/illustrations) im [festgeschriebenen Stand](../tools/illustrations.rev). Benötigt werden Python ab 3.12 mit PyYAML, Git, R und für den vollständigen Durchlauf das R-Paket `pkgload`. Die Befehle gehen von fünf benachbarten Checkouts aus. Das Ausgabeverzeichnis muss neu sein.

```sh
python3 tools/courses.py .. /pfad/zur/neuen/ausgabe
Rscript -e 'testthat::test_local()'
Rscript tools/verify-catalog.R
R CMD build .
R CMD check --no-manual boulinguaR_0.2.0.tar.gz
```

Der Compiler erzeugt eine Gesamtdatenbank und 33 Einzeldateien. Er prüft PDF-Pfade im jeweiligen Git-Baum, Lernphasen, Zuordnungen und SQLite-Integrität. Er schreibt komprimierte Kopien und SHA-256-Prüfsummen ins Paket. Bei einer Aktualisierung müssen die Quellversionen, das Paket und die zugehörigen Download-Dateien gemeinsam geprüft und veröffentlicht werden. SQLite-Versionen können byteweise verschiedene Datenbanken erzeugen.

| Tabelle | Inhalt |
|---|---|
| `sources` | Git-Revision, Autor, Lizenz, Bearbeitungsvermerk und Quellenhinweise |
| `courses` | Kurs-ID, Sprache und Klassenstufe bzw. Sprachniveau |
| `units` | Einheit, Reihenfolge, Fertigkeiten, Quellen, Lösungshinweise und Weblinks |
| `illustrations` | Nummer, SVG mit Lizenzzeile, SHA-256, Herkunft, Namensnennung und Lizenz |
| `steps` | Lernphasen mit Text und Reihenfolge sowie der zugehörige Bildimpuls für eine Prüfungsaufgabe |
| `fields` | Eingabefelder mit Aufgabenstellung und bei Worttests dem erwarteten Begriff |

Die PDFs werden weder heruntergeladen noch in die Datenbank eingebettet. Gedrucktes Lernblatt und Online-Formular beruhen auf demselben Quelltext. Zusammenhängende Teilaufgaben werden in einem Eingabefeld bearbeitet. Die Karteikarten der Worttests maskieren Buchstaben und prüfen nach Normalisierung der Groß- und Kleinschreibung. Akzente bleiben relevant.

Lernstand und Kursmaterial sind getrennt. Zur Aufgaben-ID gehören unter anderem Einheit, Phase, Feldposition und Inhalt. Ändert sich die Aufgabe, werden ältere Versuche nicht automatisch auf die neue Fassung übertragen. Lösungshinweise für das selbstständige Üben sind in der Kursdatenbank enthalten. Sie ist für offene Übungssituationen gedacht.

## Geprüfter Stand 0.2.0

- 254 Motive in 396 Einheiten. Der Compiler gleicht die Quellversion der Einheit, den PDF-Link, die SHA-256-Prüfsumme der Druckfassung und den Bildtitel in der Kurssprache ab. Jeder Einzelkurs enthält genau die verwendeten Zeichnungen.
- Alle 2.889 Ansichten wurden mit R gerendert und die Bilddaten der zugehörigen Einheit geprüft. Bei den französischen Prüfungsaufgaben ist der Bildimpuls zur Diskussion über einen Stadtplatz separat eingebettet.
- Die 34 SQLite-Downloads wurden mit der Vorversion verglichen. Alle bisherigen Tabellenspalten mit den Aufgaben und 10.323 Feldkennungen sind unverändert. Die App prüft die Dateisumme und öffnet die zugehörige aktuelle Paketkopie. Begleitdateien eines fremden SQLite-Programms bleiben außen vor.
- In Chromium unter Linux wurden alle 396 Einheiten mit ihren sichtbaren Bildern und Alternativtexten gegen das Bildverzeichnis geprüft. Zusätzlich wurden die schmale Ansicht, Bildvergrößerung, SVG-Download, Kursdownload, Eingabe, Speichern, Wiederaufnahme und der französische Bildimpuls geprüft.

## Geprüfter Stand 0.1.0

- 33 Kurse mit jeweils zwölf Einheiten. Alle 2.889 Ansichten wurden mit R gerendert. Testabgaben schlossen alle 396 Einheiten ab. Die Prüfung umfasst die technische Zuordnung und Vollständigkeit.
- Für alle 396 Lernblätter wurde das Vorhandensein der Wortschatzabschnitte mit den Druckfassungen verglichen. Die normalisierten alphanumerischen Einträge ließen sich in Reihenfolge im PDF-Text wiederfinden. Reine Symbole wurden von diesem Textvergleich ausgenommen. Die ersten Lernblätter aller drei Sprachen wurden stichprobenartig inhaltlich verglichen.
- Die 852 verlinkten PDFs lieferten am 18. Dezember 2026 HTTP 200 und den Typ `application/pdf`. Die Sitemaps umfassten alle 792 Einheiten- und Übungsseiten.
- In Chromium unter Linux wurden der komplette A1-Durchlauf mit Testeingaben, Entwürfe, Wiederaufnahme, ein Worttest, Kurswechsel und ein bytegleicher Einzelexport geprüft. Die Smartphone-Ansicht wurde im Browser in schmaler Breite kontrolliert.
- Ein synthetischer englischer Sprachbeitrag wurde über einen simulierten Mikrofoneingang im Browser aufgenommen, von whisper.cpp transkribiert und von einem lokal vorhandenen Mistral-Modell über Ollama und ollamar auf der CPU kommentiert. Eine deutsche Testantwort erhielt eine Verbkorrektur. Die Erkennung kann stark von der Aufnahme abhängen. Bei einer separaten synthetischen deutschen Kursaufnahme war das Transkript unbrauchbar.
- Der Modell-Download wurde mit einem lokalen Testdienst geprüft. Es wurden keine neuen Gewichte geladen. Die Ressourcenregeln wurden mit simulierten Grenzfällen getestet. Ein nativer GPU-Lauf, reale Mikrofone und andere Betriebssysteme bleiben gesondert zu prüfen.

Die Versuche bewerten weder die Zuverlässigkeit der Rückmeldungen über alle Sprachen noch die pädagogische Eignung oder den Lernerfolg. Die im Ursprungsmaterial teilweise noch ausstehende fachliche Prüfung wird dadurch nicht ersetzt.
