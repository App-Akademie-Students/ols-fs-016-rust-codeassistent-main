#Requires -Version 7.3
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$Projekt,
    [Parameter(Mandatory)][string]$Vorlagen,
    [string]$Modell = 'claude-sonnet-5-5',
    [ValidateRange(0,13)][int]$Bis = 13,
    [switch]$Plan,
    [switch]$Fortsetzen,
    [string]$Folgeprompt,
    [string]$Konfigurationsdatei = (Join-Path $PSScriptRoot "run-entwicklung.config.json"),
    [string[]]$ErlaubteTools = @(
        'Read', 'Write', 'Edit', 'Glob',
        'Bash(mkdir -p *)', 'Bash(date -u *)',
        'Bash(npx ccusage@latest claude session --id *)'
    )
)

$ErrorActionPreference = 'Stop'
$OutputEncoding = [System.Text.UTF8Encoding]::new($false)
[Console]::OutputEncoding = $OutputEncoding
$PSNativeCommandUseErrorActionPreference = $false
$projektPfad = (Resolve-Path -LiteralPath $Projekt).ProviderPath
$vorlagenPfad = (Resolve-Path -LiteralPath $Vorlagen).ProviderPath
$log = "$projektPfad-runner"
$konfiguration = @{}
if (Test-Path -LiteralPath $Konfigurationsdatei -PathType Leaf) {
    $konfiguration = Get-Content -Raw -Encoding utf8 -LiteralPath $Konfigurationsdatei | ConvertFrom-Json -AsHashtable
    if ($konfiguration -isnot [System.Collections.IDictionary]) {
        throw 'Die Konfigurationsdatei muss ein JSON-Objekt enthalten.'
    }
} elseif ($PSBoundParameters.ContainsKey('Konfigurationsdatei')) {
    throw "Konfigurationsdatei fehlt: $Konfigurationsdatei"
}
if (-not (Test-Path -LiteralPath (Join-Path $projektPfad 'CLAUDE.md') -PathType Leaf)) {
    throw 'Im Startverzeichnis fehlt CLAUDE.md.'
}
$relativ = [IO.Path]::GetRelativePath($projektPfad, $vorlagenPfad)
if ($relativ -eq '.' -or (-not [IO.Path]::IsPathRooted($relativ) -and $relativ -notmatch '^\.\.([\\/]|$)')) {
    throw 'Die Vorlagen bitte außerhalb des Zielprojekts ablegen.'
}
$prompts = @{}
foreach ($nummer in 0..$Bis) {
    $id = 'D{0:D2}' -f $nummer
    $datei = Join-Path $vorlagenPfad "$id.md"
    $inhalt = Get-Content -LiteralPath $datei -Encoding utf8 -Raw
    if ([string]::IsNullOrWhiteSpace($inhalt)) { throw "$id ist leer." }
    if ($id -eq 'D12') {
        $messConfig = $konfiguration.Messung
        if ($messConfig.Laufnummer -and $messConfig.Variante) {
            $inhalt = $inhalt.Replace('<Nr.>', [string]$messConfig.Laufnummer).Replace('<Variante>', [string]$messConfig.Variante)
        }
        if ($inhalt -match '<(?:Nr\.|Variante)>') {
            throw 'D12 enthält offene Platzhalter. Setze Messung.Laufnummer und Messung.Variante in der JSON-Konfiguration oder fülle die D12-Vorlage aus.'
        }
    }
    $prompts[$id] = $inhalt
}
if ($Plan) {
    Write-Host "Ziel: $projektPfad | Modell: $Modell | Protokolle: $log"
    if ($konfiguration.Count) { Write-Host "Konfiguration: $Konfigurationsdatei" }
    $prompts.Keys | Sort-Object
    return
}
$cli = (Get-Command claude -ErrorAction Stop).Source
if ($Folgeprompt -and -not $Fortsetzen) { throw 'Ein Folgeprompt erfordert -Fortsetzen.' }
$null = [IO.Directory]::CreateDirectory($log)
$lock = [IO.File]::Open((Join-Path $log 'runner.lock'), 'OpenOrCreate', 'ReadWrite', 'None')
$statePath = Join-Path $log 'stand.json'
function Save-State {
    $tmp = "$statePath.tmp"
    [IO.File]::WriteAllText($tmp, ($stand | ConvertTo-Json))
    [IO.File]::Move($tmp, $statePath, $true)
}
Push-Location -LiteralPath $projektPfad
try {
    if ($Fortsetzen) {
        $stand = Get-Content -LiteralPath $statePath -Raw | ConvertFrom-Json -AsHashtable
        if ($stand.Modell -ne $Modell -or $stand.Vorlagen -ne $vorlagenPfad) {
            throw 'Modell oder Vorlagenpfad weicht vom gestarteten Lauf ab.'
        }
        if (-not $stand.Offen -and $Folgeprompt) { throw 'Kein offener Schritt für diesen Folgeprompt.' }
    } else {
        if (Test-Path -LiteralPath $statePath) { throw 'Lauf existiert bereits. Nutze -Fortsetzen oder ein neues Zielprojekt.' }
        if ((Test-Path 'backend/Cargo.toml') -or (Test-Path 'frontend/package.json')) {
            throw 'Ziel enthält bereits eine Anwendung. Für D00 ein frisches Ziel wählen.'
        }
        $stand = @{ Sitzung = [guid]::NewGuid().ToString(); Modell = $Modell
            Vorlagen = $vorlagenPfad; Naechster = 0; Versuch = 0; Offen = $false }
        Save-State
    }
    $schema = '{"type":"object","properties":{"status":{"type":"string","enum":["erledigt","fachlicher_befund","rueckfrage","blockiert"],"description":"fachlicher_befund nur bei abgeschlossener Messung mit fachlich falscher Modellantwort. Bei ausstehender Nutzerfreigabe rueckfrage."},"bericht":{"type":"string","description":"Prüfungen, Ergebnisse und offene Punkte."}},"required":["status","bericht"],"additionalProperties":false}'
    while ($stand.Naechster -le $Bis) {
        $id = 'D{0:D2}' -f $stand.Naechster
        if ($stand.Offen -and -not $Folgeprompt) {
            $basis = Join-Path $log ("{0}-v{1:D2}" -f $id, [int]$stand.Versuch)
            Write-Host "Prüfe vorhandenen Versuch: $basis.json"
            $zeit = Get-Content -Raw -LiteralPath "$basis.zeit.json" | ConvertFrom-Json
            if ($null -eq $zeit.exitcode -or $zeit.sitzung -ne $stand.Sitzung -or $zeit.schritt -ne $id) {
                throw "Kein gültiges Abschlussprotokoll für $id."
            }
            $exitCode = $zeit.exitcode
        } else {
            $text = $prompts[$id]
            $istFolgeprompt = -not [string]::IsNullOrWhiteSpace($Folgeprompt)
            if ($istFolgeprompt) { $text = $Folgeprompt }
            $schrittConfig = $null
            if ($konfiguration.Schritte) { $schrittConfig = $konfiguration.Schritte[$id] }
            $tools = @($ErlaubteTools) + @($konfiguration.ErlaubteTools) + @($schrittConfig.ErlaubteTools)
            $usageBefehl = "npx ccusage@latest claude session --id $($stand.Sitzung) --json"
            $tools += @("Bash($usageBefehl)", "PowerShell($usageBefehl)")
            $hinweise = @(
                'Alle Änderungen bleiben während dieses Testlaufs uncommittet.'
                "Für das Entwicklungsprotokoll nutze bei Bedarf exakt: npx ccusage@latest claude session --id $($stand.Sitzung) --json"
                'Falls nur die Tokenabfrage scheitert, dokumentiere den Grund und offene Werte. Setze den Abschlussstatus anhand der fachlichen und technischen Kriterien.'
            )
            if ($schrittConfig.Hinweis) { $hinweise += $schrittConfig.Hinweis }
            if ($id -eq 'D12') {
                $katalogVorhanden = Test-Path -LiteralPath 'eval/questions.json' -PathType Leaf
                if ($konfiguration.Messung.FragenkatalogFreigegeben -eq $true -and $katalogVorhanden) {
                    $hinweise += 'Der vorhandene vollständige Fragenkatalog ist laut Konfiguration freigegeben. Bei fehlenden Fällen oder Änderungen gilt weiterhin die Freigabe aus der Vorlage.'
                }
            }
            $browserPfad = $null
            $browser = $konfiguration.Browser
            if ($browser.Aktiv -and $id -in $browser.Schritte) {
                $browserPfad = Join-Path $log 'browser'
                $paket = Join-Path $browserPfad 'node_modules/playwright-core/package.json'
                if (-not (Test-Path -LiteralPath $paket -PathType Leaf)) {
                    $null = [IO.Directory]::CreateDirectory($browserPfad)
                    Write-Host 'Installiere playwright-core im Runner-Ordner.'
                    & npm install playwright-core --prefix $browserPfad --ignore-scripts
                    if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $paket -PathType Leaf)) {
                        throw "playwright-core konnte nicht installiert werden: $browserPfad"
                    }
                }
                $testskript = (Join-Path $browserPfad "$id-test.cjs").Replace('\', '/')
                $nodeBefehl = 'node "' + $testskript + '"'
                $tools += @("Bash($nodeBefehl)", "PowerShell($nodeBefehl)")
                if ($testskript -notmatch '\s') { $tools += @("Bash(node $testskript)", "PowerShell(node $testskript)") }
                $hinweise += "playwright-core ist unter $browserPfad installiert. Write und Node stehen für $testskript bereit. Lege das Browser-Testskript dort an, nutze den Kanal $($browser.Kanal) und führe exakt $nodeBefehl aus."
            }
            $text += "`n`nAusführung im PowerShell-Runner`n" + ($hinweise -join "`n")
            $tools = @($tools | Where-Object { $_ } | Select-Object -Unique)
            $stand.Versuch++
            $stand.Offen = $true
            Save-State
            $basis = Join-Path $log ("{0}-v{1:D2}" -f $id, [int]$stand.Versuch)
            [IO.File]::WriteAllText("$basis.prompt.md", $text)
            $argumente = @('-p','--model',$Modell,'--output-format','json','--json-schema',$schema)
            if ($stand.Naechster -eq 0 -and $stand.Versuch -eq 1) {
                $argumente += @('--session-id',$stand.Sitzung)
            } else {
                $argumente += @('--resume',$stand.Sitzung)
            }
            if ($browserPfad) { $argumente += @('--add-dir', $browserPfad) }
            $argumente += @('--disallowedTools', 'Bash(git commit *)', 'PowerShell(git commit *)')
            if ($tools.Count) { $argumente += '--allowedTools'; $argumente += $tools }
            Write-Host "$id | Versuch $($stand.Versuch) | Sitzung $($stand.Sitzung)"
            $start = [DateTimeOffset]::UtcNow
            $uhr = [Diagnostics.Stopwatch]::StartNew()
            $vorherigeUrl = $env:OLLAMA_URL
            $vorherigesModell = $env:OLLAMA_MODEL
            try {
                if ($id -eq 'D10' -and $browser.SimulatorUrl) {
                    $env:OLLAMA_URL = $browser.SimulatorUrl
                }
                if ($id -in 'D10','D11','D12' -and $konfiguration.OllamaModell) {
                    $env:OLLAMA_MODEL = $konfiguration.OllamaModell
                }
                $text | & $cli @argumente 2> "$basis.stderr.txt" | Set-Content -LiteralPath "$basis.json" -Encoding utf8
                $exitCode = $LASTEXITCODE
            } finally {
                $env:OLLAMA_URL = $vorherigeUrl
                $env:OLLAMA_MODEL = $vorherigesModell
            }
            if ($istFolgeprompt) { $Folgeprompt = '' }
            $uhr.Stop()
            $messung = [ordered]@{ schritt=$id; sitzung=$stand.Sitzung; start_utc=$start.ToString('o')
                dauer_cli_ms=$uhr.ElapsedMilliseconds; exitcode=$exitCode }
            $messung | ConvertTo-Json | Set-Content -LiteralPath "$basis.zeit.json"
        }
        if ($exitCode -ne 0) { throw "$id gestoppt (Exit $exitCode). Siehe $basis.stderr.txt" }
        $antwort = Get-Content -Raw -LiteralPath "$basis.json" | ConvertFrom-Json
        if ($antwort.session_id -ne $stand.Sitzung -or $antwort.is_error) { throw "Ungültiges Sitzungsergebnis: $basis.json" }
        $befund = $antwort.structured_output
        Write-Host $befund.bericht
        $ablehnungen = @($antwort.permission_denials | Where-Object { $_ })
        foreach ($ablehnung in $ablehnungen) {
            Write-Warning "Abgelehnter Werkzeugaufruf: [$($ablehnung.tool_name)] $($ablehnung.tool_input.command)"
        }
        $ok = $befund.status -eq 'erledigt' -or ($id -in 'D11','D12' -and $befund.status -eq 'fachlicher_befund')
        if (-not $ok) {
            $automatisch = $konfiguration.EinmalBeiWerkzeugblockadeFortsetzen -eq $true
            if ($automatisch -and $id -ne 'D12' -and $stand.Versuch -eq 1 -and $befund.status -eq 'blockiert' -and $ablehnungen.Count) {
                Write-Host "$id ist durch einen Werkzeugaufruf blockiert. Ein Folgeversuch mit den vorhandenen Freigaben."
                $Folgeprompt = "Zu ${id}: Setze beim vorhandenen Arbeitsstand fort. Nutze nur freigegebene Einzelbefehle und die Hinweise zur Ausführung. Wenn ein notwendiger Befehl weiterhin fehlt, nenne ihn konkret und melde blockiert."
                continue
            }
            throw "$id offen ($($befund.status)). Bericht und Folgeprompt prüfen: $basis.json"
        }
        $protokoll = 'eval/dev-evaluation.md'
        $promptLog = Join-Path 'eval/prompts' "$($id.ToLowerInvariant()).md"
        if (-not (Test-Path -LiteralPath $promptLog) -and -not (Test-Path -LiteralPath "eval/prompts/$id.md")) {
            throw "$id ohne Promptprotokoll."
        }
        if (-not (Select-String -LiteralPath $protokoll -Pattern "^\s*\|\s*[*\x60]*$id\b" -Quiet)) {
            throw "$id fehlt in $protokoll."
        }
        if ($id -eq 'D00') {
            $dateien = @(
                'CLAUDE.md', '.gitignore', 'docs/requirements.md', 'docs/architecture.md',
                'backend/Cargo.toml', 'backend/Cargo.lock', 'backend/context/answer-instructions.md',
                'frontend/package.json', 'frontend/package-lock.json', 'frontend/tsconfig.json',
                'frontend/vite.config.ts', 'frontend/index.html'
            )
            $dateien += 'main','models','api','assistant','retrieval','context','ollama' | ForEach-Object { "backend/src/$_.rs" }
            $dateien += 'ownership','copy','references','option-result' | ForEach-Object { "backend/context/notes/$_.md" }
            $dateien += 'main.ts','api.ts','style.css' | ForEach-Object { "frontend/src/$_" }
            $fehlend = @($dateien | Where-Object { -not (Test-Path -LiteralPath $_ -PathType Leaf) })
            if ($fehlend.Count) { throw "D00 unvollständig. Fehlende Dateien: $($fehlend -join ', ')" }
        }
        # Nur die für diesen Schritt passende technische Prüfung erneut ausführen.
        if ($id -in 'D01','D05','D06','D07','D08','D09','D11') {
            Push-Location backend
            try {
                & cargo test
                if ($LASTEXITCODE -ne 0) { throw "cargo test für $id fehlgeschlagen." }
            } finally { Pop-Location }
        }
        if ($id -in 'D02','D10') {
            Push-Location frontend
            try {
                & npm run build
                if ($LASTEXITCODE -ne 0) { throw "Frontend-Build für $id fehlgeschlagen." }
            } finally { Pop-Location }
        }
        $stand.Naechster++
        $stand.Versuch = 0
        $stand.Offen = $false
        Save-State
    }
    Write-Host "Bis D$('{0:D2}' -f $Bis) verarbeitet. Protokolle: $log"
} finally {
    Pop-Location
    $lock.Dispose()
}
