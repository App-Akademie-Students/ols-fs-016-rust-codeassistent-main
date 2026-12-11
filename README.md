# Rust-Codeassistent – automatisierter Entwicklungslauf mit Claude Code

Der PowerShell-Runner `run-entwicklung.ps1` baut mit Claude Code aus 14 vorbereiteten Aufträgen schrittweise einen Rust-Codeassistenten auf. D00 startet eine neue Claude-Sitzung. D01 bis D13 und alle Folgeprompts verwenden dieselbe Sitzungs-ID. So lässt sich beobachten, welche Aufgaben Claude mit fortlaufendem Gesprächsverlauf selbst erledigt, wo ein Eingriff nötig wird und wie viel Zeit und Tokens der Aufbau beansprucht.

## Ziel der Anwendung und der Messung

Im Browser stellt der Nutzer eine Rust-Frage. Das TypeScript-Frontend sendet sie an `POST /api/ask`. Das Rust-Backend wählt per Schlagwortsuche passende Markdown-Kursnotizen aus und übergibt Frage, Notizen und Antwortregeln an das lokale Ollama-Modell. Das Frontend zeigt Antwort und Quellen. Bei fehlendem Kurswissen soll der Assistent darauf hinweisen.

| Betrachtung | Was wird erfasst? | Ergebnis im Zielprojekt |
|---|---|---|
| Entwicklung mit Claude Code | Aufträge, Folgeprompts, Modell, Input, Output, geschriebene und gelesene Cache-Tokens, Dauer bis zur Abnahme und Prüfergebnis | `eval/prompts/` und `eval/dev-evaluation.md` |
| Laufzeit mit Ollama | Fünf Rust-Fragen je dreimal, ausgewählte Quellen, fachliche Richtigkeit, Eingabe- und Ausgabetokens, API-Antwortzeit und aktive Kontextgröße, soweit verfügbar | `eval/questions.json` und `eval/runtime-evaluation.md` |
| Auswertung | Vergleich der dokumentierten Messwerte, bei mehreren Messreihen nach Datum und Variante | Offline-Bericht `eval/report.html` aus Python und Plotly |

## 1. Einen neuen Lauf vorbereiten

Lege das Skript, die JSON-Konfiguration und beide Ordner im selben übergeordneten Verzeichnis ab. Öffne dort **PowerShell 7.3 oder neuer**. Die folgenden Beispiele verwenden die Ordnernamen des zweiten Entwicklungslaufs.

| Pfad | Inhalt vor dem Start |
|---|---|
| `run-entwicklung.ps1` | PowerShell-Runner |
| `run-entwicklung.config.json` | Modell für Ollama, Browser-Testumgebung, Werkzeugfreigaben und Hinweise pro Schritt |
| `rust-codeassistent-exp-lauf2/` | Frisches Zielprojekt mit der für diesen Versuch vorgesehenen `CLAUDE.md` |
| `rust-codeassistent-vorlagen/` | `D00.md` bis `D13.md`, je Datei ein ausführbarer UTF-8-Auftrag |
| `rust-codeassistent-exp-lauf2-runner/` | Entsteht beim ersten echten Start. Enthält Sitzungs-ID, Fortschritt und Einzelversuche. |

Für den nächsten unabhängigen Entwicklungslauf einen neuen Zielordner wählen. Für die Wiederholung nur der Ollama-Messung am fertigen Projekt genügt ein weiterer D12-Durchlauf. Ein kompletter Neustart bei D00 würde auch die Anwendung neu aufbauen.

**Startbedingungen:** Claude Code muss als `claude` im Terminal verfügbar und angemeldet sein. Für die jeweiligen Schritte werden Git, Rust/Cargo, Node.js mit npm/npx, ein Browser für den Frontendtest, lokales Ollama mit dem vorgesehenen Modell und Python mit Plotly benötigt. Der Runner verwendet standardmäßig `claude-sonnet-5-5`; für die bisherigen Laufzeitmessungen wurde `qwen3-instruct:4b` verwendet.

**Git-Konvention:** D01 initialisiert das lokale Repository und prüft den Status. Alle Änderungen bleiben für diesen Versuch uncommittet. Halte dies in der Start-`CLAUDE.md` oder der D01-Vorlage fest, damit Claude auch bei Folgeaufträgen entsprechend arbeitet.

## 2. Prüfen und starten

Der Runner lädt `run-entwicklung.config.json` neben dem Skript. Mit `-Konfigurationsdatei` kannst du eine andere JSON-Datei angeben. Definiere die Projektpfade einmal im Terminal.

```powershell
$lauf = @{
    Projekt  = '.\projekt-lauf-01'
    Vorlagen = '.\rust-codeassistent-vorlagen'
}

# Prüft CLAUDE.md, Pfade und Vorlagen. Startet keinen Modellaufruf.
.\run-entwicklung.ps1 @lauf -Plan

# Startet D00 und arbeitet bis einschließlich D13.
.\run-entwicklung.ps1 @lauf
```

**Alternative für einen ersten Probelauf:** Verwende beim ersten echten Start `.\run-entwicklung.ps1 @lauf -Bis 0`. Nach erfolgreichem D00 geht es mit `.\run-entwicklung.ps1 @lauf -Fortsetzen` bei D01 weiter. In einem neuen Terminal den Parameterblock erneut ausführen.

Falls Windows die geprüfte, heruntergeladene Skriptdatei wegen der Download-Markierung sperrt, lässt sie sich bei der Richtlinie `RemoteSigned` gezielt mit `Unblock-File -LiteralPath .\run-entwicklung.ps1` freigeben.

### Freigaben und Browserprüfung konfigurieren

| JSON-Feld | Wirkung |
|---|---|
| `ErlaubteTools` | Zusätzliche Werkzeugfreigaben für alle Schritte |
| `Schritte.Dxx.ErlaubteTools` | Zusätzliche Freigaben für einen einzelnen Schritt |
| `Schritte.Dxx.Hinweis` | Ergänzung, die Claude zusammen mit der Vorlage oder dem Folgeprompt erhält |
| `Browser` | Aktivierung, Schritte, Browserkanal und URL des D10-Simulators |
| `OllamaModell` | Modell, das der Runner für D10 bis D12 als `OLLAMA_MODEL` übergibt |
| `Messung` | D12-Laufnummer und Variante für die Platzhalter `<Nr.>` und `<Variante>`. Mit `FragenkatalogFreigegeben: true` bestätigst du einen vorhandenen und vollständigen Katalog. |
| `EinmalBeiWerkzeugblockadeFortsetzen` | Bei einem ersten blockierten Versuch mit abgelehntem Werkzeugaufruf probiert der Runner denselben Schritt einmal mit den vorhandenen Freigaben erneut. D12 folgt der Freigabelogik des Prompts. |

Für D12 sind Laufnummer 1 und die Variante „Basis“ voreingestellt. Der Runner prüft offene Platzhalter bereits mit `-Plan`. Die Katalogfreigabe steht standardmäßig auf `false`. Setze sie auf `true`, wenn du die vorhandene `eval/questions.json` für die Messung freigegeben hast.


Die Freigaben aus der JSON-Datei ergänzen die Skriptvorgaben. Übergibst du `-ErlaubteTools`, ersetzt diese Liste die eingebauten Standardwerkzeuge. Die JSON-Freigaben werden weiterhin ergänzt. Claude erhält bei jedem neuen Versuch die Sitzungs-ID und den dazu passenden `ccusage`-Aufruf.

Für D10 und D11 installiert der Runner bei Bedarf `playwright-core` in `rust-codeassistent-exp-lauf2-runner/browser/`. Chrome muss lokal installiert sein, wenn der Kanal `chrome` verwendet wird. Claude erhält den absoluten Pfad zum Testskript und die passende Freigabe. Beim D10-Aufruf setzt der Runner `OLLAMA_URL` temporär auf den Simulator. D11 verwendet die reguläre Ollama-Adresse des Projekts oder der Umgebung.

## 3. Was der Runner je Schritt macht

| Schritt | Aufgabe |
|---|---|
| D00–D03 | Projektgerüst, Git/Cargo, Vite/TypeScript, Anforderungen und Architektur |
| D04–D06 | Kursnotizen und Antwortregeln, Schlagwortsuche, Aufbau der Modellnachrichten |
| D07–D10 | Ollama-Client, Ablaufsteuerung, HTTP-Endpunkt und Frontend zunächst mit simuliertem Ollama prüfen |
| D11 | Gesamtablauf im Browser mit echtem Ollama und fachlichen Prüfkriterien testen |
| D12 | Laufzeitmessung der Anwendung durchführen und die Einzelantworten bewerten |
| D13 | HTML-Bericht aus vorhandenen Entwicklungs- und Laufzeitdaten erzeugen |

Der Runner liest die Vorlagen bis zum gewählten Endschritt beim Start ein. Claude arbeitet im **Zielprojekt** und protokolliert nach dessen `CLAUDE.md`. Nach jedem Aufruf liest der Runner den strukturierten Status und prüft das Promptprotokoll sowie die Tabellenzeile zum Schritt. Für D00 kontrolliert er zusätzlich die Gerüstdateien. Bei D01, D05–D09 und D11 führt er selbst `cargo test` aus, bei D02 und D10 `npm run build`.

Bei `erledigt` und bestandenen Prüfungen geht es weiter. Bei D11/D12 darf auch eine abgeschlossene Messung mit `fachlicher_befund` weiterlaufen: Eine falsche Modellantwort bleibt ein dokumentierter Befund. Bei einer offenen Rückfrage oder einer fehlgeschlagenen Prüfung pausiert der Runner. Eine Werkzeugblockade kann je nach Konfiguration einen Folgeversuch auslösen.

## 4. Einen pausierten Lauf fortsetzen

**Zuerst den letzten Versuch lesen.** Der folgende Block ermittelt Schritt und Versuchsnummer aus dem Laufstand. Er führt keinen Modellaufruf aus.

```powershell
$log = "$($lauf.Projekt)-runner"
$stand = Get-Content "$log/stand.json" -Raw | ConvertFrom-Json
$versuch = 'D{0:D2}-v{1:D2}' -f [int]$stand.Naechster, [int]$stand.Versuch
$r = Get-Content "$log/$versuch.json" -Raw -Encoding utf8 | ConvertFrom-Json
$r.structured_output.bericht
$r.permission_denials | ForEach-Object { "[$($_.tool_name)] $($_.tool_input.command)" }
```

Eine Werkzeugwarnung kann auch bei einem erfolgreichen Schritt auftreten. Entscheidend sind Abschlussstatus und Prüfungen. Bei einem CLI-Fehler geben zusätzlich `<Versuch>.stderr.txt` und `<Versuch>.zeit.json` Auskunft.

**Beispiel D05:** Wenn laut Bericht nur der Rust-Test fehlt, verwende den in der JSON-Datei freigegebenen exakten Befehl. `-Bis 5` hält nach D05 an.

```powershell
$auftrag = "Zu D05: Führe cargo test --manifest-path backend/Cargo.toml aus. Dokumentiere Prüfergebnis und Abnahme."
.\run-entwicklung.ps1 @lauf -Fortsetzen -Bis 5 -Folgeprompt $auftrag
```

Braucht Claude eine weitere Berechtigung, ergänze nach Prüfung die passende Regel unter `Schritte.Dxx.ErlaubteTools` in der JSON-Datei. Beispielsweise verlangt `git init -b main` eine passende Regel für den Aufruf mit diesen Argumenten. Eine Berechtigung für Bash und eine Berechtigung für dasselbe Kommando über das PowerShell-Werkzeug sind getrennt.

| Gewünschte Aktion | Befehl |
|---|---|
| Offenen D05-Versuch lokal erneut prüfen, etwa nach Behebung eines lokalen Buildfehlers | `.\run-entwicklung.ps1 @lauf -Fortsetzen -Bis 5` |
| Claude eine Rückfrage beantworten oder einen weiteren Versuch auslösen | `.\run-entwicklung.ps1 @lauf -Fortsetzen -Folgeprompt 'Zu D05: …'` |
| Nach einem erfolgreich abgeschlossenen Teillauf bis D13 weiterarbeiten | `.\run-entwicklung.ps1 @lauf -Fortsetzen` |

Bei offenem Schritt prüft `-Fortsetzen` allein zuerst das gespeicherte Ergebnis. Ein gespeicherter Status `rueckfrage` braucht eine Antwort per `-Folgeprompt`. Jeder Folgeprompt zählt als weiterer Versuch in derselben Sitzung.

### Pausierten D10-Test fortsetzen

Für einen bestehenden D10-Versuch lege die aktuelle Skript- und JSON-Datei nebeneinander und verwende dieselben Projekt- und Vorlagenpfade. Der folgende Aufruf übernimmt die vorhandene Sitzung, bereitet die Browserumgebung vor und hält nach D10 an.

```powershell
.\run-entwicklung.ps1 @lauf -Fortsetzen -Bis 10 -Folgeprompt 'Zu D10: Nutze die vorbereitete Playwright-Umgebung und führe die vier ausstehenden Browserprüfungen durch. Dokumentiere die Abnahme.'
```

Der Browserlauf prüft leere Eingabe, Ladezustand, die Antwort mit Ownership-Quelle und Stand sowie den Fehlerfall bei beendetem Simulator. Wenn der Runner „Bis D10 verarbeitet“ meldet, setzt `.\run-entwicklung.ps1 @lauf -Fortsetzen` bei D11 fort.

## 5. Ergebnisse richtig lesen

- **Sitzungswerte sind kumulativ.** Enthält der Wert bei D05 bereits D00–D04, zählt er für die Gesamtsumme einmal. Für einen Schritt lässt sich die Differenz zweier belegter, aufeinanderfolgender Sitzungsstände je Tokenkategorie ausweisen. Fehlende Messpunkte bleiben offen.
- **Zeitmessungen:** `dauer_cli_ms` in der Runner-Datei `Dxx-vNN.zeit.json` misst den einzelnen Claude-Aufruf. Die Dauer bis zur Abnahme in `eval/dev-evaluation.md` folgt den Start- und Endzeiten des Entwicklungsschritts. Die API-Antwortzeit in D12 bezieht sich wiederum auf eine einzelne Anfrage an die fertige Anwendung.
- **Nachvollziehbarkeit:** Im Runner-Ordner stehen pro Versuch der gesendete Prompt (`.prompt.md`), die CLI-Antwort mit Sitzungsdaten (`.json`), CLI-Dauer und Exitcode (`.zeit.json`) sowie die Fehlerausgabe (`.stderr.txt`). Die Datei `stand.json` hält fest, wo dieser Projektlauf fortgesetzt wird.
- **Vergleich:** Halte bei wiederholten Entwicklungsläufen die verwendete Fassung von `CLAUDE.md`, die Vorlagen, das Modell und die Freigaben fest. Zusätzliche Rückfragen und Wiederholungen gehören zum gemessenen Aufwand.
