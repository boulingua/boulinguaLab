# Architektur und Prüfplan

Stand 18. Dezember 2026

## Kurs und Lernstand

Die App läuft für eine Person auf dem eigenen Rechner. R und Shiny teilen eine API.
Jeder Kurs behält die Reihenfolge der Boulingua-Einheiten. Die App verbindet die
fünf Lernphasen mit den Aufgaben der Lernblätter, den zugehörigen Texten und
optionalen Prüfungsübungen. Die digitale Fassung darf Aufgaben gruppieren.
Publizierte PDFs bleiben auf den Kurswebsites. Jede Einheit verweist in SQLite
auf eine Zeichnung mit sichtbarer Lizenz. Die App bettet sie lokal als Bild ein.
Die vergrößerte Ansicht und der SVG-Download verwenden die gleichen Bytes.
Die Zuordnung basiert auf dem vollständigen Quellpfad und der Prüfsumme des
verlinkten Lernblatts. Gleichlautende Titel sind kein Zuordnungsschlüssel.

Ein Compiler liest festgeschriebene öffentliche Git-Versionen. Er behandelt
die drei Quellformate getrennt, prüft die Vollständigkeit und baut SQLite.
Dies kostet Platz gegenüber einer Live-Abfrage, ermöglicht aber reproduzierbare
Offline-Einheiten und weitergebbare Kurse. Zum Aktualisieren wird der Bestand
neu gebaut und geprüft. Eigene Entwürfe der Quellprojekte bleiben unberührt.

Eine separate SQLite-Datei hält Versuche, Entwürfe und Lernposition lokal.
Kurs, Einheit und Aufgabe haben stabile IDs. Änderungen am Aufgabentext
erzeugen eine neue Aufgabenfassung. Ein Download enthält keine Lerndaten.
Das Programm ist für einen lokalen Arbeitsplatz ausgelegt. Mehrpersonenbetrieb
auf einem geteilten Server würde Anmeldung und getrennte Datenspeicher erfordern.

## Rückmeldung

Ohne Modelle bleiben alle Lernphasen, Lösungshinweise, Selbsteinschätzung,
Verlauf und Planung verfügbar. Die lokale Modelloption prüft den verfügbaren
Speicher und die Rechenkapazität vor dem Einsatz. Aufnahmen werden lokal in
Text umgewandelt. Lernende prüfen das Transkript vor der Korrektur.
Bewertet wird der sprachliche Inhalt. Aussprache und offizielle Prüfungsnoten
liegen außerhalb dieser Aussage. Hinweise und Selbsteinschätzungen bleiben
als unterschiedliche Quellen erkennbar.

## Prüfplan

- Jede Einheit mit den fünf Phasen, Aufgaben, Materialien und Quellen abgleichen.
- Digitale Formulare stichprobenartig mit den Lernblättern vergleichen.
- Eingaben, Speichern, Wiederaufnahme, Kurswechsel, Export und Abschluss prüfen.
- Ressourcenmangel, ungültige Antworten und fehlende Dienste simulieren.
- Mikrofonpfad, Transkription und lokale Rückmeldung mit Beispieldaten prüfen.
- Installation in einer frischen Bibliothek, Paketprüfung und Browserlauf.
