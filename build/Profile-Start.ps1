# Erzeugt eine Mess-Kopie von PCPflege.ps1: vor jeder Anweisung der obersten Ebene wird die Zeit festgehalten.
# Nur für den Oberflächentest (GitHub Actions) - die echte Programmdatei bleibt unverändert.
param([string]$Source, [string]$Target)
$src = [IO.File]::ReadAllText($Source, [Text.Encoding]::UTF8)
$t = $null; $e = $null; $ast = [Management.Automation.Language.Parser]::ParseInput($src, [ref]$t, [ref]$e)
if ($e.Count) { throw 'Programmdatei hat Syntaxfehler' }
$st = @($ast.EndBlock.Statements)
$first = ($st | Where-Object { $_.Extent.Text -like '$Script:StartSw = *' } | Select-Object -First 1).Extent.EndOffset
$sb = New-Object Text.StringBuilder $src.Length
$pos = 0
foreach ($s in $st) {
    $o = $s.Extent.StartOffset
    if ($o -le $first) { continue }
    [void]$sb.Append($src.Substring($pos, $o - $pos))
    [void]$sb.Append(('$Script:PrT.Add([long[]]@({0}, [Diagnostics.Stopwatch]::GetTimestamp())); ' -f $s.Extent.StartLineNumber))
    $pos = $o
}
[void]$sb.Append($src.Substring($pos))
$out = $sb.ToString()
$out = $out.Insert($first, "`n`$Script:PrT = [System.Collections.Generic.List[long[]]]::new()`n")
# beim Messende (PCTOOLS_STARTMESSUNG) die Zeiten speichern
$out = $out.Replace('if ($env:PCTOOLS_STARTMESSUNG) { [Environment]::Exit(0) }', 'if ($env:PCTOOLS_STARTMESSUNG) { try { $f = [Diagnostics.Stopwatch]::Frequency; $r = for ($i = 0; $i -lt $Script:PrT.Count - 1; $i++) { [pscustomobject]@{ Zeile = $Script:PrT[$i][0]; Ms = [math]::Round(($Script:PrT[$i + 1][1] - $Script:PrT[$i][1]) * 1000.0 / $f, 1) } }; $r | ConvertTo-Json -Compress | Set-Content -LiteralPath (Join-Path $DataDir ''profil.json'') -Encoding UTF8 } catch { }; [Environment]::Exit(0) }')
[IO.File]::WriteAllText($Target, $out, (New-Object Text.UTF8Encoding $true))
$t2 = $null; $e2 = $null; $null = [Management.Automation.Language.Parser]::ParseInput($out, [ref]$t2, [ref]$e2)
if ($e2.Count) { throw ('Mess-Kopie fehlerhaft: ' + $e2[0].Message + ' Zeile ' + $e2[0].Extent.StartLineNumber) }
Write-Host ('Mess-Kopie: {0} Messpunkte' -f ($st.Count))
