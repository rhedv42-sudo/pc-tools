# Zieht die Homepage (docs/index.html) auf die aktuelle Version nach:
# Abschnitt "Neuigkeiten" mit ALLEN Versionen aus $ManualNews in PCPflege.ps1 (plus ältere, die nur auf der Homepage stehen)
# und die Versionsnummer in den Suchmaschinen-Daten.
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$idx = Join-Path (Join-Path $root 'docs') 'index.html'
$src = [IO.File]::ReadAllText((Join-Path $root 'PCPflege.ps1'))
$html = [IO.File]::ReadAllText($idx)
$ver = [regex]::Match($src, "(?m)^\`$AppVersion = '([^']+)'").Groups[1].Value
$cver = [regex]::Match([IO.File]::ReadAllText((Join-Path $root 'PCToolsClassic.ps1')), "(?m)^\`$ClassicVersion = '([^']+)'").Groups[1].Value

$news = [ordered]@{}
$block = [regex]::Match($src, "(?s)\`$ManualNews = @\((.*?)\r?\n\)").Groups[1].Value
foreach ($m in [regex]::Matches($block, "(?m)^\s*'Version ([0-9][0-9.]*): ((?:[^']|'')*)'")) {
    $v = $m.Groups[1].Value.TrimEnd('.'); if (-not $news.Contains($v)) { $news[$v] = (($m.Groups[2].Value -replace "''", "'").Replace('&', '&amp;').Replace('<', '&lt;').Replace('>', '&gt;').Replace('"', '&quot;')) }
}
# Versionen, die nur noch auf der Homepage stehen (ältere), behalten
$sec = [regex]::Match($html, '(?s)<section id="neu".*?</div></section>')
if (-not $sec.Success) { throw 'Abschnitt <section id="neu"> nicht gefunden' }
foreach ($m in [regex]::Matches($sec.Value, '(?s)<summary><b>Version ([0-9.]+)</b></summary><p>(.*?)</p></details>')) {
    if (-not $news.Contains($m.Groups[1].Value)) { $news[$m.Groups[1].Value] = $m.Groups[2].Value }
}
function Get-VerKey([string]$v) { (($v -split '\.') + @('0', '0', '0') | Select-Object -First 4 | ForEach-Object { '{0:D4}' -f [int]$_ }) -join '.' }
$keys = @($news.Keys | Sort-Object { Get-VerKey $_ } -Descending)
$top = 12
$sb = New-Object Text.StringBuilder
[void]$sb.AppendLine('<section id="neu" style="padding-top:0"><div class="wrap">')
[void]$sb.AppendLine(' <h2>Neuigkeiten</h2>')
[void]$sb.AppendLine((' <p class="lead">PC-Tools wird laufend weiterentwickelt. Aktuell: <b>Version {0}</b> (für Windows 10/11) und <b>PC-Tools Classic {1}</b> (für Windows 7/8/8.1). Alle {2} Versionen:</p>' -f $ver, $cver, $keys.Count))
for ($i = 0; $i -lt $keys.Count; $i++) {
    if ($i -eq $top) { [void]$sb.AppendLine((' <details><summary><b>Ältere Versionen ({0} bis {1})</b></summary>' -f $keys[$i], $keys[-1])) }
    [void]$sb.AppendLine(('<details{0}><summary><b>Version {1}</b></summary><p>{2}</p></details>' -f $(if ($i -eq 0) { ' open' } else { '' }), $keys[$i], $news[$keys[$i]]))
}
if ($keys.Count -gt $top) { [void]$sb.AppendLine(' </details>') }
[void]$sb.AppendLine(' <p><a href="bildschirmfotos.html">Bildschirmfotos und Videos der aktuellen Version</a> · <a href="https://github.com/rhedv42-sudo/pc-tools/releases">Alle Versionen auf GitHub</a></p>')
[void]$sb.Append('</div></section>')
$html = $html.Substring(0, $sec.Index) + $sb.ToString() + $html.Substring($sec.Index + $sec.Length)
$html = [regex]::Replace($html, '"softwareVersion": "[^"]*"', ('"softwareVersion": "{0}"' -f $ver))
[IO.File]::WriteAllText($idx, $html, (New-Object Text.UTF8Encoding $false))
Write-Host ("Neuigkeiten: {0} Versionen, neueste {1}" -f $keys.Count, $keys[0])
