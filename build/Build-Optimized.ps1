# Erzeugt die schnelle Release-Fassung von PCPflege.ps1 (16.0):
# Funktionen, die beim Start nicht gebraucht werden, werden komprimiert abgelegt und erst beim ersten Aufruf geladen.
# An ihrer Stelle steht ein kleiner Platzhalter mit demselben Namen - Aufrufe funktionieren also unverändert.
# Quelltext zum Bearbeiten bleibt PCPflege.ps1 im Repository; nur die veröffentlichte Datei ist optimiert.
param([string]$Source = (Join-Path (Split-Path -Parent $PSScriptRoot) 'PCPflege.ps1'), [string]$Target = '', [int]$GroupChars = 60000)
$ErrorActionPreference = 'Stop'
if (-not $Target) { $Target = $Source }
$src = [IO.File]::ReadAllText($Source, [Text.Encoding]::UTF8)
if ($src.Contains('$script:LazyGroups = @(')) { Write-Host 'Bereits optimiert - nichts zu tun.'; if ($Target -ne $Source) { Copy-Item -LiteralPath $Source -Destination $Target -Force }; return }
$tok = $null; $err = $null
$ast = [Management.Automation.Language.Parser]::ParseInput($src, [ref]$tok, [ref]$err)
if ($err.Count) { throw ('Quelltext hat Syntaxfehler: ' + $err[0].Message) }
$st = @($ast.EndBlock.Statements)
$fns = @($st | Where-Object { $_ -is [Management.Automation.Language.FunctionDefinitionAst] })
$byName = @{}; $dup = @{}
foreach ($f in $fns) { if ($byName.ContainsKey($f.Name)) { $dup[$f.Name] = 1 } else { $byName[$f.Name] = $f } }

# ---- 1. Was beim Start (vor dem Anzeigen des Fensters) aufgerufen wird, bleibt sofort geladen
$deferCmd = @{ 'Add-AfterShow' = 1; 'Register-LazyTab' = 1; 'Add-SearchEntry' = 1; 'Add-LateWire' = 1; 'Invoke-Bg' = 1; 'Invoke-UiWait' = 1 }
function Test-Deferred($node, $stmt) {
    $p = $node.Parent
    while ($p -and $p -ne $stmt) {
        if ($p -is [Management.Automation.Language.ScriptBlockExpressionAst]) {
            $pp = $p.Parent
            if ($pp -is [Management.Automation.Language.InvokeMemberExpressionAst]) { return $true }   # .Add_Click({...}), .AddHandler(...)
            if ($pp -is [Management.Automation.Language.ConvertExpressionAst]) { return $true }        # [Windows.RoutedEventHandler]{...}
            if ($pp -is [Management.Automation.Language.CommandAst] -and $deferCmd.ContainsKey([string]$pp.GetCommandName())) { return $true }
            if ($pp -is [Management.Automation.Language.CommandParameterAst]) { return $true }
        }
        $p = $p.Parent
    }
    return $false
}
$roots = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
foreach ($s in $st) {
    if ($s -is [Management.Automation.Language.FunctionDefinitionAst]) { continue }
    foreach ($c in $s.FindAll({ param($n) $n -is [Management.Automation.Language.CommandAst] }, $true)) {
        $n = [string]$c.GetCommandName(); if (-not $n -or -not $byName.ContainsKey($n)) { continue }
        if (-not (Test-Deferred $c $s)) { [void]$roots.Add($n) }
    }
    # Funktionsnamen, die als Text weitergegeben werden (z.B. in Listen für Hintergrund-Threads), sicherheitshalber auch
}
# Abhängigkeiten der Startfunktionen (statisch, großzügig)
$rx = '(?<![\w$\-])[A-Z][A-Za-z0-9]*-[A-Za-z0-9]+'
$eager = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
$q = [System.Collections.Generic.Queue[string]]::new(); foreach ($r in $roots) { $q.Enqueue($r) }
while ($q.Count) {
    $n = $q.Dequeue(); if (-not $eager.Add($n)) { continue }
    foreach ($m in [regex]::Matches($byName[$n].Extent.Text, $rx)) { $d = $m.Value; if ($byName.ContainsKey($d) -and -not $eager.Contains($d)) { $q.Enqueue($d) } }
}
# ---- 2. Funktionen, die nicht über einen Platzhalter laufen dürfen
$forced = 0
foreach ($f in $fns) {
    $t = $f.Extent.Text
    if ($dup.ContainsKey($f.Name) -or $f.IsFilter -or $f.Name -match ':' -or
        $t -match '\$PSScriptRoot|\$PSCommandPath|\$MyInvocation|\$PSCmdlet|-Scope\s+[1-9]|Scope\s*=\s*[1-9]|ValueFromPipeline|\$input\b|(?m)^\s*(begin|process|end)\s*\{' -or
        $f.Body.BeginBlock -or $f.Body.ProcessBlock -or $f.Body.DynamicParamBlock) {
        if ($eager.Add($f.Name)) { $forced++ }
    }
}
# Funktionen, die laut Messung (Oberflächentest, startzeit.json > FruehGeladen) schon vor dem Anzeigen gebraucht werden
$sf = Join-Path $PSScriptRoot 'start-funktionen.txt'
if (Test-Path -LiteralPath $sf) { foreach ($l in Get-Content -LiteralPath $sf -Encoding UTF8) { $l = $l.Trim(); if ($l -and -not $l.StartsWith('#') -and $byName.ContainsKey($l)) { $q.Enqueue($l) } } }
while ($q.Count) {
    $n = $q.Dequeue(); if (-not $eager.Add($n)) { continue }
    foreach ($m in [regex]::Matches($byName[$n].Extent.Text, $rx)) { $d = $m.Value; if ($byName.ContainsKey($d) -and -not $eager.Contains($d)) { $q.Enqueue($d) } }
}
foreach ($n in 'Import-LazyGroup', 'Get-BgFnClosure', 'Invoke-Bg', 'Invoke-UiWait', 'Set-BgCommonVars', 'Add-AfterShow', 'Add-LateWire', 'Register-LazyTab', 'Invoke-LazyLoad', 'Add-StartMark', 'Add-CachedType', 'Get-TypeCacheDir', 'Get-CachedXaml') { [void]$eager.Add($n) }

# ---- 3. Gruppen bilden (in Dateireihenfolge) und Platzhalter einsetzen
$lazy = @($fns | Where-Object { -not $eager.Contains($_.Name) -and -not $dup.ContainsKey($_.Name) })
$groups = [System.Collections.Generic.List[object]]::new(); $cur = [System.Collections.Generic.List[object]]::new(); $size = 0
foreach ($f in $lazy) { $cur.Add($f); $size += $f.Extent.Text.Length; if ($size -ge $GroupChars) { $groups.Add($cur.ToArray()); $cur = [System.Collections.Generic.List[object]]::new(); $size = 0 } }
if ($cur.Count) { $groups.Add($cur.ToArray()) }
$gOf = @{}; $blobs = @()
for ($g = 0; $g -lt $groups.Count; $g++) {
    $sb = New-Object Text.StringBuilder
    foreach ($f in $groups[$g]) {
        $gOf[$f.Name] = $g
        $t = $f.Extent.Text
        $i = $t.IndexOf($f.Name); $t = $t.Substring(0, $i) + 'script:' + $t.Substring($i)
        [void]$sb.AppendLine($t)
    }
    $bytes = [Text.Encoding]::UTF8.GetBytes($sb.ToString())
    $ms = New-Object IO.MemoryStream; $gz = New-Object IO.Compression.GZipStream($ms, [IO.Compression.CompressionLevel]::Optimal); $gz.Write($bytes, 0, $bytes.Length); $gz.Close()
    $blobs += [Convert]::ToBase64String($ms.ToArray())
}
$out = New-Object Text.StringBuilder $src.Length
$pos = 0
foreach ($f in ($lazy | Sort-Object { $_.Extent.StartOffset })) {
    [void]$out.Append($src.Substring($pos, $f.Extent.StartOffset - $pos))
    [void]$out.Append(('function {0} {{ Import-LazyGroup {1} ''{0}''; {0} @args }}' -f $f.Name, $gOf[$f.Name]))
    $pos = $f.Extent.EndOffset
}
[void]$out.Append($src.Substring($pos))
$res = $out.ToString()

# ---- 4. Tabelle und Lader direkt nach der Startzeit-Messung einsetzen (die Versionsnummer bleibt in den ersten Zeilen)
$anchor = ($st | Where-Object { $_.Extent.Text -like '$Script:StartSw = *' } | Select-Object -First 1)
if (-not $anchor) { throw 'Einfügestelle ($Script:StartSw) nicht gefunden' }
$loader = @"

# ---- 16.0 Release-Fassung: $($lazy.Count) Funktionen werden erst beim ersten Aufruf geladen (Quelltext: PCPflege.ps1 im Repository)
`$script:LazyGroups = @(
$((($blobs | ForEach-Object { "'" + $_ + "'" }) -join ",`n"))
)
`$script:LazyMap = @{ $((($gOf.GetEnumerator() | Sort-Object Name | ForEach-Object { "'{0}' = {1}" -f $_.Name, $_.Value }) -join '; ')) }
`$script:LazyLoaded = @{}
`$script:LazyEarly = [System.Collections.Generic.List[string]]::new()
function Import-LazyGroup([int]`$G, [string]`$Fn = '') {
    if (`$script:LazyLoaded.ContainsKey(`$G)) { return }
    if (-not `$script:VisibleMs -and `$Fn) { `$script:LazyEarly.Add(`$Fn) }
    `$ms = New-Object IO.MemoryStream (, [Convert]::FromBase64String(`$script:LazyGroups[`$G]))
    `$sr = New-Object IO.StreamReader ((New-Object IO.Compression.GZipStream (`$ms, [IO.Compression.CompressionMode]::Decompress)), [Text.Encoding]::UTF8)
    `$t = `$sr.ReadToEnd(); `$sr.Dispose()
    . ([scriptblock]::Create(`$t))
    `$script:LazyLoaded[`$G] = `$true
}
"@
# Platzhalter-Aufrufe: nach dem Laden ist die echte Funktion unter demselben Namen definiert
$ins = $anchor.Extent.EndOffset
# Offsets in $res verschieben sich nur hinter den ersetzten Funktionen; der Anker liegt vor allen Funktionen
if (@($lazy | Where-Object { $_.Extent.StartOffset -lt $ins }).Count) { throw 'Funktionen vor der Einfügestelle - Aufbau prüfen' }
$res = $res.Insert($ins, $loader)
$t2 = $null; $e2 = $null; $null = [Management.Automation.Language.Parser]::ParseInput($res, [ref]$t2, [ref]$e2)
if ($e2.Count) { throw ('Optimierte Fassung fehlerhaft: ' + $e2[0].Message + ' (Zeile ' + $e2[0].Extent.StartLineNumber + ')') }
[IO.File]::WriteAllText($Target, $res, (New-Object Text.UTF8Encoding $true))
Write-Host ('Optimiert: {0} Funktionen gesamt, {1} sofort geladen ({2} wegen Besonderheiten), {3} nachladbar in {4} Gruppen. Größe {5:N1} MB -> {6:N1} MB' -f $fns.Count, ($fns.Count - $lazy.Count), $forced, $lazy.Count, $groups.Count, ($src.Length / 1MB), ($res.Length / 1MB))
