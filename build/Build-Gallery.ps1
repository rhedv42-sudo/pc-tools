# Baut die Seite docs/bildschirmfotos.html aus echten Bildschirmfotos des Oberflächentests (PC-Tools und PC-Tools Classic)
# Aufruf (GitHub Actions): Build-Gallery.ps1 -UiDir <Ordner mit NN-TabX.png> -ClassicDir <Ordner mit NN-Name.png> - die Rundgang-Videos entstehen aus den Bildern
param([string]$UiDir, [string]$ClassicDir, [string]$Ffmpeg = 'ffmpeg')
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$out = Join-Path (Join-Path $root 'docs') 'screens'
New-Item -ItemType Directory -Path $out -Force | Out-Null
Get-ChildItem $out -Include *.webp, *.mp4 -Recurse -ErrorAction SilentlyContinue | Remove-Item -Force
$ver = (Select-String -Path (Join-Path $root 'PCPflege.ps1') -Pattern "^\`$AppVersion = '([^']+)'").Matches[0].Groups[1].Value
$cver = (Select-String -Path (Join-Path $root 'PCToolsClassic.ps1') -Pattern "^\`$ClassicVersion = '([^']+)'").Matches[0].Groups[1].Value

# Titel und Beschreibung jeder Seite direkt aus dem Handbuch-Teil von PCPflege.ps1
$src = [IO.File]::ReadAllText((Join-Path $root 'PCPflege.ps1'))
$info = @{}; $details = @{}
foreach ($m in [regex]::Matches($src, "@\{ Tab = '(Tab\w+)';[^\n]*?Title = '((?:[^']|'')*)'; Intro = '((?:[^']|'')*)'\s*\r?\n\s*Items = @\(([^\n]*)\)")) {
    $tab = $m.Groups[1].Value
    if (-not $info.ContainsKey($tab)) { $info[$tab] = @(($m.Groups[2].Value -replace "''", "'"), ($m.Groups[3].Value -replace "''", "'")); $details[$tab] = @() }
    foreach ($it in [regex]::Matches($m.Groups[4].Value, "'((?:[^']|'')*)'")) { $details[$tab] += ($it.Groups[1].Value -replace "''", "'") }
}
$classicInfo = [ordered]@{
    'bersicht'      = @('Übersicht', 'System, Prozessor, Arbeitsspeicher, freier Platz, Virenschutz, TPM und Secure Boot auf einen Blick - mit deutlicher Warnung, wenn das Windows keine Sicherheitsupdates mehr bekommt. Der Knopf „Alles pflegen“ räumt auf, aktualisiert Programme, Windows und Treiber und prüft die Systemdateien.')
    'Aufrumen'      = @('Aufräumen', 'Temporäre Dateien, Update-Reste, Miniaturansichten, Fehlerberichte, Browser-Cache und Papierkorb - mit Anzeige, wie viel Platz frei wurde. Eigene Dateien werden nie angefasst.')
    'Autostart'     = @('Autostart', 'Alle Programme, die mit Windows starten, mit Haken an- und ausschalten. Nichts wird gelöscht - ausgeschaltete Einträge lassen sich jederzeit wieder einschalten.')
    'Updates'       = @('Updates', 'Windows-Updates und Treiber direkt über Windows Update suchen und installieren. Programme werden mit NinitePro oder Chocolatey aktualisiert, sonst führt der Knopf zu Ninite. Unter Windows 7 prüft Classic, ob die nötigen SHA-2-Pakete installiert sind.')
    'Treiber'       = @('Treiber', 'Geräte mit Problem finden, Hardware-ID kopieren und den passenden Treiber im Microsoft-Update-Katalog suchen.')
    'Sicherung'     = @('Sicherung', 'Desktop, Dokumente, Bilder, Musik, Videos, Downloads und Favoriten auf eine USB-Festplatte oder ein NAS kopieren - vor dem Umstieg auf ein neues Windows das Wichtigste.')
    'Systemprfung'  = @('Systemprüfung', 'Systemdateien prüfen und reparieren, Festplatte beim Neustart prüfen, Arbeitsspeicher testen und Wiederherstellungspunkt anlegen.')
    'Umstieg'       = @('Umstieg', 'Prüft, ob der PC Windows 11 oder 10 kann (64-Bit, Arbeitsspeicher, Festplatte, TPM 2.0, Prozessor) und erklärt den Umstieg Schritt für Schritt.')
}

function Convert-Webp([string]$png, [string]$name) {
    $full = Join-Path $out ($name + '.webp'); $small = Join-Path $out ($name + '-klein.webp')
    & $Ffmpeg -hide_banner -loglevel error -y -i $png -c:v libwebp -quality 82 $full
    & $Ffmpeg -hide_banner -loglevel error -y -i $png -vf 'scale=640:-2' -c:v libwebp -quality 78 $small
}
function New-Slideshow([string[]]$Pngs, [string]$name, [double]$Sec = 3) {
    # Rundgang-Video aus den Bildschirmfotos: jede Seite $Sec Sekunden, einheitlich 1280x800
    $Pngs = @($Pngs | Where-Object { $_ -and (Test-Path $_) }); if (-not $Pngs.Count) { return $false }
    $tmp = Join-Path ([IO.Path]::GetTempPath()) ('pct-show-' + $name); New-Item $tmp -ItemType Directory -Force | Out-Null
    Get-ChildItem $tmp -Filter '*.png' -ErrorAction SilentlyContinue | Remove-Item -Force
    for ($i = 0; $i -lt $Pngs.Count; $i++) { Copy-Item $Pngs[$i] (Join-Path $tmp ('{0:000}.png' -f $i)) }
    $mp4 = Join-Path $out ($name + '.mp4')
    & $Ffmpeg -hide_banner -loglevel error -y -framerate (1 / $Sec).ToString([Globalization.CultureInfo]::InvariantCulture) -i (Join-Path $tmp '%03d.png') -vf 'scale=1280:800:force_original_aspect_ratio=decrease,pad=1280:800:(ow-iw)/2:(oh-ih)/2:color=0x12151C,fps=10,format=yuv420p' -an -c:v libx264 -preset slow -crf 28 -movflags +faststart $mp4
    & $Ffmpeg -hide_banner -loglevel error -y -i $Pngs[0] -vf 'scale=1280:800:force_original_aspect_ratio=decrease,pad=1280:800:(ow-iw)/2:(oh-ih)/2:color=0x12151C' -c:v libwebp -quality 80 (Join-Path $out ($name + '-vorschau.webp'))
    return (Test-Path $mp4)
}
function ConvertTo-Html5([string]$t) { [Net.WebUtility]::HtmlEncode($t) }

$ui = @(); $cl = @(); $uiPng = @(); $clPng = @()
foreach ($f in @(Get-ChildItem $UiDir -Filter '*.png' -ErrorAction SilentlyContinue | Where-Object { $_.Name -match '^\d+-(Tab\w+)\.png$' } | Sort-Object Name)) {
    $tab = ([regex]::Match($f.Name, '^\d+-(Tab\w+)\.png$')).Groups[1].Value
    $t = $(if ($info.ContainsKey($tab)) { $info[$tab] } else { @(($tab -replace '^Tab', ''), '') })
    Convert-Webp $f.FullName $tab; $uiPng += $f.FullName
    $ui += New-Object PSObject -Property @{ Name = $tab; Title = $t[0]; Desc = $t[1]; Items = @($details[$tab]) }
}
foreach ($f in @(Get-ChildItem $ClassicDir -Filter '*.png' -ErrorAction SilentlyContinue | Sort-Object Name)) {
    $key = ([regex]::Match($f.Name, '^\d+-(.+)\.png$')).Groups[1].Value; if (-not $key) { continue }
    $t = $(if ($classicInfo.Contains($key)) { $classicInfo[$key] } else { @($key, '') })
    $n = 'classic-' + ($t[0].ToLower().Replace([string][char]0xFC, 'ue').Replace([string][char]0xE4, 'ae').Replace([string][char]0xF6, 'oe') -replace '[^a-z]', '')
    Convert-Webp $f.FullName $n; $clPng += $f.FullName
    $cl += New-Object PSObject -Property @{ Name = $n; Title = $t[0]; Desc = $t[1]; Items = @() }
}
$uv = New-Slideshow $uiPng 'rundgang-pctools' 3
$cv = New-Slideshow $clPng 'rundgang-classic' 4

function Get-Cards($items) {
    ($items | ForEach-Object {
        $li = @($_.Items | Where-Object { $_ } | ForEach-Object { $p = $_ -split '\|', 2; if ($p.Count -eq 2) { '<li><b>{0}</b> – {1}</li>' -f (ConvertTo-Html5 $p[0]), (ConvertTo-Html5 $p[1]) } else { '<li>{0}</li>' -f (ConvertTo-Html5 $p[0]) } })
        $det = $(if ($li.Count) { '<details><summary>Was diese Seite kann ({0})</summary><ul>{1}</ul></details>' -f $li.Count, ($li -join '') } else { '' })
        '<figure class="card"><button type="button" data-full="screens/{0}.webp" data-cap="{1}"><img src="screens/{0}-klein.webp" alt="{1}" loading="lazy" width="640" height="480"></button><figcaption><b>{1}</b><span>{2}</span>{3}</figcaption></figure>' -f $_.Name, (ConvertTo-Html5 $_.Title), (ConvertTo-Html5 $_.Desc), $det
    }) -join "`n"
}
$stand = (Get-Date).ToString('dd.MM.yyyy')
$html = @"
<!DOCTYPE html>
<html lang="de"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">
<title>PC-Tools – Bildschirmfotos und Videos</title>
<meta name="description" content="Echte Bildschirmfotos aller Seiten von PC-Tools $ver (Windows 10/11) und PC-Tools Classic $cver (Windows 7/8/8.1) mit Beschreibung und Rundgang-Videos.">
<link rel="canonical" href="https://rhedv42-sudo.github.io/pc-tools/bildschirmfotos.html">
<link rel="icon" href="img/og.jpg">
<style>
:root{--bg:#F4F6FA;--card:#fff;--ink:#1F2A44;--mute:#5B6B85;--acc:#6D4AE8;--line:#E2E7F0}
@media (prefers-color-scheme:dark){:root{--bg:#12151C;--card:#1B2030;--ink:#E4E8EF;--mute:#9AA6BC;--line:#2B3245}}
*{box-sizing:border-box}body{margin:0;font-family:"Segoe UI",system-ui,sans-serif;background:var(--bg);color:var(--ink);line-height:1.5}
.wrap{max-width:1200px;margin:0 auto;padding:0 16px}header{background:linear-gradient(135deg,#4F46E5,#7C3AED);color:#fff;padding:36px 0 30px}
header a{color:#fff}h1{margin:0 0 6px;font-size:clamp(26px,4vw,38px)}header p{margin:0;opacity:.9;max-width:820px}
nav.top{display:flex;gap:16px;flex-wrap:wrap;margin-bottom:18px;font-size:14px}nav.top a{text-decoration:none;opacity:.9}
h2{margin:38px 0 6px;font-size:26px}.lead{color:var(--mute);margin:0 0 18px;max-width:860px}
video{width:100%;max-width:1000px;border-radius:12px;border:1px solid var(--line);background:#000;display:block}
.grid{display:grid;grid-template-columns:repeat(auto-fill,minmax(270px,1fr));gap:16px;margin:18px 0 10px}
.card{margin:0;background:var(--card);border:1px solid var(--line);border-radius:12px;overflow:hidden;display:flex;flex-direction:column}
.card button{all:unset;cursor:zoom-in;display:block}.card img{width:100%;height:auto;display:block;border-bottom:1px solid var(--line)}
.card figcaption{padding:10px 12px 12px;display:flex;flex-direction:column;gap:4px}.card figcaption span{color:var(--mute);font-size:13.5px}
.note{color:var(--mute);font-size:13px}.btn{display:inline-block;background:var(--acc);color:#fff;text-decoration:none;padding:10px 16px;border-radius:10px;font-weight:600;margin:6px 8px 0 0}
dialog.lb{border:0;padding:0;background:transparent;max-width:96vw}dialog.lb::backdrop{background:rgba(10,12,20,.85)}dialog.lb img{max-width:96vw;max-height:86vh;display:block;border-radius:8px}
dialog.lb p{color:#fff;text-align:center;margin:8px 0 0}dialog.lb .x{position:fixed;top:12px;right:18px;font-size:34px;background:none;border:0;color:#fff;cursor:pointer}
details{font-size:13.5px;margin-top:4px}summary{cursor:pointer;color:var(--acc);font-weight:600}details ul{margin:6px 0 0;padding-left:18px;color:var(--mute)}details li{margin:3px 0}
footer{margin:40px 0 30px;color:var(--mute);font-size:13px}
</style></head><body>
<header><div class="wrap"><nav class="top"><a href="./">← Startseite</a><a href="#pctools">PC-Tools</a><a href="#classic">PC-Tools Classic</a><a href="https://github.com/rhedv42-sudo/pc-tools/releases/latest">Download</a></nav>
<h1>Bildschirmfotos und Videos</h1><p>Echte Aufnahmen aus dem automatischen Oberflächentest – jede Seite, so wie sie in Version $ver aussieht. Die Bilder und Videos werden bei jeder neuen Version automatisch neu erstellt.</p></div></header>
<main class="wrap">
<section id="pctools"><h2>PC-Tools $ver – Windows 10 und 11</h2>
<p class="lead">Der komplette Werkzeugkasten: Pflege, Updates, Treiber, Sicherheit, BitLocker, Sicherung, Netzwerk, Hardware-Tests und Fernhilfe – mit Ein-Klick-Optimierung und Ampel.</p>
$(if ($uv) { '<video controls preload="none" poster="screens/rundgang-pctools-vorschau.webp" src="screens/rundgang-pctools.mp4"></video><p class="note">Rundgang durch alle Seiten – jede Seite drei Sekunden, ohne Ton.</p>' })
<div class="grid">
$(Get-Cards $ui)
</div>
<a class="btn" href="https://github.com/rhedv42-sudo/pc-tools/releases/latest">PC-Tools herunterladen</a><a class="btn" href="erste-schritte.html">Erste Schritte</a>
</section>
<section id="classic"><h2>PC-Tools Classic $cver – Windows 7, 8 und 8.1</h2>
<p class="lead">Die schlanke Version für ältere PCs. Sie startet automatisch, wenn PC-Tools ein Windows älter als 10 erkennt – ohne Zusatzinstallation, mit dem PowerShell 2.0 aus Windows 7. Schwerpunkt: aufräumen, aktualisieren, sichern und sicher umsteigen.</p>
$(if ($cv) { '<video controls preload="none" poster="screens/rundgang-classic-vorschau.webp" src="screens/rundgang-classic.mp4"></video><p class="note">Rundgang durch alle Seiten von PC-Tools Classic, ohne Ton.</p>' })
<div class="grid">
$(Get-Cards $cl)
</div>
<p class="note">Die Bilder entstehen auf einem Windows-Testrechner von GitHub; auf Windows 7/8 sieht das Fenster im jeweiligen Windows-Stil aus.</p>
</section>
<footer>Stand: $stand · PC-Tools $ver · Classic $cver · Aufnahmen: automatischer Oberflächentest (GitHub Actions)</footer>
</main>
<dialog class="lb" id="lb"><button class="x" type="button" aria-label="Schließen">×</button><img alt=""><p></p></dialog>
<script>
const lb=document.getElementById('lb');document.querySelectorAll('[data-full]').forEach(b=>b.addEventListener('click',()=>{lb.querySelector('img').src=b.dataset.full;lb.querySelector('img').alt=b.dataset.cap;lb.querySelector('p').textContent=b.dataset.cap;lb.showModal()}));
lb.addEventListener('click',()=>lb.close());
</script>
</body></html>
"@
[IO.File]::WriteAllText((Join-Path (Join-Path $root 'docs') 'bildschirmfotos.html'), $html, (New-Object Text.UTF8Encoding $false))
Write-Host ("Galerie: {0} PC-Tools-Seiten, {1} Classic-Seiten, Videos: {2}/{3}" -f $ui.Count, $cl.Count, $uv, $cv)
