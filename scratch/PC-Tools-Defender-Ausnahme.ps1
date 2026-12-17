<#
    PC-Tools-Defender-Ausnahme.ps1

    Nimmt den PC-Tools-Ordner dauerhaft von Microsoft Defender aus und raeumt
    den Bedrohungsverlauf auf. Gedacht fuer den Fehlalarm
    "Trojan:PowerShell/Killav" auf PCPflege.ps1 - das ist dein eigenes,
    bekanntes Programm.

    Nur fuer deinen eigenen PC und dein eigenes Programm gedacht.
    Es wird NUR der PC-Tools-Ordner ausgenommen, keine Schutzfunktion
    abgeschaltet.

    Rechtsklick -> "Mit PowerShell ausfuehren" oder in einer Administrator-
    PowerShell starten. Das Skript holt sich bei Bedarf selbst Adminrechte.
#>

[CmdletBinding()]
param(
    # Zusaetzliche Ordner, die ebenfalls ausgenommen werden sollen (optional)
    [string[]]$ZusaetzlicheOrdner = @(),
    # Nur Ausnahme setzen, Verlauf nicht aufraeumen
    [switch]$NurAusnahme,
    # Nur Verlauf aufraeumen, keine Ausnahme setzen
    [switch]$NurVerlauf
)

$ErrorActionPreference = 'Stop'

# ---- 1. Adminrechte sicherstellen (sonst neu starten mit Rechteerhoehung) ----
$istAdmin = ([Security.Principal.WindowsPrincipal] [Security.Principal.WindowsIdentity]::GetCurrent()
).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $istAdmin) {
    Write-Host 'Starte das Skript mit Administratorrechten neu ...' -ForegroundColor Yellow
    $args = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$PSCommandPath`"")
    if ($NurAusnahme) { $args += '-NurAusnahme' }
    if ($NurVerlauf) { $args += '-NurVerlauf' }
    if ($ZusaetzlicheOrdner.Count) { $args += @('-ZusaetzlicheOrdner', ($ZusaetzlicheOrdner -join ',')) }
    Start-Process powershell.exe -Verb RunAs -ArgumentList $args
    return
}

function Schritt($t) { Write-Host "`n==> $t" -ForegroundColor Cyan }
function Ok($t)      { Write-Host "    [ok] $t"   -ForegroundColor Green }
function Warnung($t) { Write-Host "    [!]  $t"   -ForegroundColor Yellow }
function Fehler($t)  { Write-Host "    [x]  $t"   -ForegroundColor Red }

Write-Host '========================================================' -ForegroundColor White
Write-Host ' PC-Tools: Defender-Ausnahme setzen und Verlauf aufraeumen' -ForegroundColor White
Write-Host '========================================================' -ForegroundColor White

# ---- 2. Defender ueberhaupt da? ----
if (-not (Get-Command Add-MpPreference -ErrorAction SilentlyContinue)) {
    Fehler 'Microsoft Defender (Befehl Add-MpPreference) ist auf diesem PC nicht verfuegbar.'
    Warnung 'Laeuft ein anderer Virenschutz? Dann die Ausnahme dort eintragen.'
    return
}

# ---- 3. PC-Tools-Ordner ermitteln ----
$ordner = [System.Collections.Generic.List[string]]::new()
$standard = Join-Path $env:ProgramData 'PCPflege'   # = C:\ProgramData\PCPflege
if (Test-Path -LiteralPath $standard) { [void]$ordner.Add($standard) }

# Falls per Setup an einen anderen Ort installiert: aus der Deinstallations-Liste lesen
foreach ($wurzel in 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall',
    'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall') {
    try {
        Get-ChildItem $wurzel -ErrorAction Stop | ForEach-Object {
            $p = Get-ItemProperty $_.PSPath -ErrorAction SilentlyContinue
            if ($p.DisplayName -match 'PC-Tools|PCPflege' -and $p.InstallLocation -and (Test-Path -LiteralPath $p.InstallLocation)) {
                $d = $p.InstallLocation.TrimEnd('\')
                if ($ordner -notcontains $d) { [void]$ordner.Add($d) }
            }
        }
    } catch { }
}

foreach ($z in $ZusaetzlicheOrdner) {
    $z = $z.Trim(); if ($z -and (Test-Path -LiteralPath $z) -and ($ordner -notcontains $z)) { [void]$ordner.Add($z) }
}

if (-not $ordner.Count) {
    Warnung "PC-Tools-Ordner nicht gefunden. Nehme Standard: $standard"
    [void]$ordner.Add($standard)
}

# ---- 4. Manipulationsschutz pruefen (blockiert das Setzen der Ausnahme) ----
$tamper = $false
try { $tamper = [bool](Get-MpComputerStatus -ErrorAction Stop).IsTamperProtected } catch { }

# ---- 5. Ausnahme setzen ----
if (-not $NurVerlauf) {
    Schritt 'Ordner als Ausnahme eintragen'
    if ($tamper) {
        Warnung 'Der Manipulationsschutz ist AN. Defender laesst neue Ausnahmen dann evtl. nicht zu.'
        Warnung 'Wenn unten ein Fehler kommt: Windows-Sicherheit > Viren- & Bedrohungsschutz >'
        Warnung 'Einstellungen verwalten > Manipulationsschutz kurz aus, Skript erneut, danach wieder an.'
    }
    $vorhanden = @()
    try { $vorhanden = @((Get-MpPreference).ExclusionPath) } catch { }
    foreach ($d in $ordner) {
        if ($vorhanden -contains $d) { Ok "Bereits ausgenommen: $d"; continue }
        try {
            Add-MpPreference -ExclusionPath $d -ErrorAction Stop
            Ok "Ausgenommen: $d"
        } catch {
            Fehler "Konnte nicht ausnehmen: $d"
            Fehler "  Grund: $($_.Exception.Message)"
        }
    }
    # Kontrolle
    try {
        $jetzt = @((Get-MpPreference).ExclusionPath)
        $fehlt = @($ordner | Where-Object { $jetzt -notcontains $_ })
        if (-not $fehlt.Count) { Ok 'Alle Ordner stehen jetzt in der Ausnahmeliste.' }
        else { Warnung ('Noch nicht eingetragen: ' + ($fehlt -join ', ')) }
    } catch { }
}

# ---- 6. Bedrohungsverlauf aufraeumen ----
if (-not $NurAusnahme) {
    Schritt 'Bedrohungsverlauf aufraeumen'

    # 6a. Aktive/gemerkte Funde aus der Defender-Liste entfernen
    try {
        $funde = @(Get-MpThreat -ErrorAction SilentlyContinue)
        if ($funde.Count) {
            Remove-MpThreat -ErrorAction SilentlyContinue
            Ok ("$($funde.Count) Eintrag/Eintraege ueber Defender entfernt (Remove-MpThreat).")
        } else {
            Ok 'Defender meldet aktuell keine aktiven Funde.'
        }
    } catch { Warnung "Remove-MpThreat: $($_.Exception.Message)" }

    # 6b. Angezeigten Verlauf (Schutzverlauf) loeschen
    #     Liegt unter ...\Windows Defender\Scans\History\{Service,Store}
    $histBasis = Join-Path $env:ProgramData 'Microsoft\Windows Defender\Scans\History'
    $zielOrdner = @('Service', 'Store', 'CacheManager') | ForEach-Object { Join-Path $histBasis $_ }
    $geloescht = 0; $gesperrt = 0
    foreach ($zo in $zielOrdner) {
        if (-not (Test-Path -LiteralPath $zo)) { continue }
        Get-ChildItem -LiteralPath $zo -Recurse -Force -ErrorAction SilentlyContinue | ForEach-Object {
            try { Remove-Item -LiteralPath $_.FullName -Recurse -Force -ErrorAction Stop; $geloescht++ }
            catch { $gesperrt++ }
        }
    }
    if ($geloescht) { Ok "$geloescht Verlauf-Datei(en) geloescht." }
    if ($gesperrt) {
        Warnung "$gesperrt Datei(en) waren gesperrt - Defender hat sie gerade offen."
        Warnung 'Das ist normal. Nach dem naechsten Neustart ist der Verlauf leer.'
    }
    if (-not $geloescht -and -not $gesperrt) { Ok 'Es war kein Verlauf zum Loeschen da.' }

    # 6c. Windows-Sicherheit die Anzeige neu aufbauen lassen
    try { Restart-Service -Name WinDefend -Force -ErrorAction Stop; Ok 'Defender-Dienst neu gestartet.' }
    catch { Warnung 'Defender-Dienst liess sich nicht neu starten (Manipulationsschutz) - Neustart des PCs genuegt auch.' }
}

Write-Host "`nFertig." -ForegroundColor Green
Write-Host 'Pruefen: Windows-Sicherheit > Viren- & Bedrohungsschutz > Schutzverlauf.' -ForegroundColor Gray
Write-Host 'Ausnahme pruefen: in PowerShell  (Get-MpPreference).ExclusionPath' -ForegroundColor Gray
Write-Host ''
Write-Host 'Hinweis: Besser als eine Ausnahme ist, die Datei bei Microsoft als' -ForegroundColor Gray
Write-Host 'Fehlalarm zu melden - dann verschwindet die Erkennung fuer alle:' -ForegroundColor Gray
Write-Host 'https://www.microsoft.com/en-us/wdsi/filesubmission' -ForegroundColor Gray
if (-not $NurVerlauf) { Read-Host "`n[Enter] zum Schliessen" }
