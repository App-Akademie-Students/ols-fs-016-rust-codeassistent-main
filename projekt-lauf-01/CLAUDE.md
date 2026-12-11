# Rust-Codeassistent

## Projektziel

Wir entwickeln einen Codeassistenten, der Fragen zu Rust anhand von Markdown-Kursnotizen beantwortet. Das Rust-Backend wählt passende Notizen aus und stellt daraus die Anfrage an Ollama zusammen. Das TypeScript-Frontend erfasst Fragen und Rückfragen und zeigt die Antwort mit den verwendeten Quellen an.

## Projektstruktur

- `backend/` enthält die Rust-Anwendung für die HTTP-Schnittstelle, die Schlagwortsuche, den Aufbau der Modellanfrage und den Ollama-Aufruf.
- `backend/context/answer-instructions.md` enthält die Antwortregeln für das Modell in Ollama.
- `backend/context/notes/` enthält die Kursnotizen mit Schlagwörtern, Quellenangabe und Aktualisierungsstand.
- `frontend/` enthält die TypeScript-Oberfläche mit Vite.
- `docs/requirements.md` beschreibt die fachlichen Anforderungen. `docs/architecture.md` beschreibt den technischen Aufbau. Lies die für den aktuellen Auftrag relevanten Abschnitte bei Bedarf.
- `eval/` enthält Testfragen, tatsächlich gesendete Prompts, Messdaten und Auswertungen.

## Arbeitsweise

- Arbeite im aktuellen Projektverzeichnis und halte dich an den Umfang des aktuellen Auftrags. Erhalte bestehende Dateien und Änderungen außerhalb dieses Auftrags.
- Lies gezielt die Dateien, die du zur Umsetzung brauchst. Halte Ausgaben von Werkzeugen und Prüfungen auf die relevanten Ergebnisse beschränkt.
- Halte die Implementierung für den Unterricht verständlich. Verwende für die erste Quellenauswahl eine Schlagwortsuche in den Markdown-Notizen.
- Gib bei einer Anfrage die passenden Notizen und bei Rückfragen den zum Verständnis benötigten Gesprächsverlauf an Ollama weiter. Der Assistent soll verwendete Quellen nennen und auf fehlende Informationen in den Kursnotizen hinweisen.
- Richte die Prüfung am aktuellen Auftrag aus. Prüfe bei einem Verzeichnisgerüst die vorgesehenen Pfade. Prüfe bei lauffähigen Änderungen die betroffene Komponente und die vereinbarten Abnahmekriterien.
- Berichte am Ende kurz, was du geändert hast, welche Prüfungen du ausgeführt hast und was noch offen ist.

## Pflicht für jeden Entwicklungsauftrag (D00, D01, …)

1. Lies als erste Aktion die UTC-Systemzeit und sichere sie als Startzeit mit der Laufkennung in der zugehörigen Promptdatei. Behalte bei Folgeprompts zum selben Lauf die ursprüngliche Startzeit bei. Speichere den Prompt wortgetreu in `eval/prompts/<lauf>.md` (D02 → `d02.md`). Ergänze Folgeprompts in derselben Datei.
2. Aktualisiere vor jeder Abschlussmeldung zu diesem Lauf die Datei `eval/dev-evaluation.md`, auch bei fehlgeschlagener oder ausstehender Abnahme. Verwende genau eine Tabellenzeile je Lauf. Ergänze darin den relativen Prompt-Link und das tatsächliche Prüfergebnis. Bei einer Blockade trage den Grund ein.
3. Frage die Messwerte für die konkrete Sitzung ab, z. B. mit `npx ccusage@latest claude session --id <Sitzungs-ID> --json`. Prüfe Projekt und Zuordnung zum Lauf. Trage Modell, Input, Output, Cache geschrieben, Cache gelesen und Gesamttokens zum Abfragezeitpunkt ein. Lies unmittelbar bei bestandener Abnahme die UTC-Systemzeit ab, bevor du ccusage abfragst. Vermerke die Endzeit bei der Startzeit und trage die Differenz in Minuten und Sekunden unter „Dauer bis Abnahme“ ein. Bei ausstehender Abnahme bleibt die Endzeit offen. Bewahre belegte Werte. Kennzeichne fehlende Werte als „offen“ und nenne den Grund einmal kurz. Bei mehreren Läufen in einer Sitzung kennzeichne gemeinsam gemessene Werte.
4. Lies die gespeicherte Tabellenzeile zur Kontrolle zurück. Bestätige in der Abschlussmeldung kurz den aktualisierten Lauf und gegebenenfalls offene Felder.
