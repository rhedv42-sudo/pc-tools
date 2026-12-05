# PC-Tools Classic - schlanke Version für Windows 7, 8 und 8.1
# Läuft mit Windows PowerShell 2.0 (in Windows 7 enthalten) und .NET Framework 2.0/3.5 - keine Zusatzinstallation nötig.
# Wird automatisch gestartet, wenn PC-Tools ein Windows älter als 10 erkennt.
# Bewusst nur PowerShell-2.0-Befehle: kein [ordered], kein ::new(), kein -in, kein ConvertTo-Json, kein Get-CimInstance.

$ClassicVersion = '1.1'
$ErrorActionPreference = 'Continue'

# ---- Als Administrator neu starten (Aufräumen, Autostart für alle Benutzer, Systemprüfung brauchen das)
$id = [Security.Principal.WindowsIdentity]::GetCurrent()
$isAdmin = (New-Object Security.Principal.WindowsPrincipal $id).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) {
    try { Start-Process powershell.exe -Verb RunAs -ArgumentList ('-NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File "' + $MyInvocation.MyCommand.Path + '"') } catch { }
    exit
}

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
[System.Windows.Forms.Application]::EnableVisualStyles()

$script:DataDir = Join-Path $env:ProgramData 'PCToolsClassic'
if (-not (Test-Path $script:DataDir)) { New-Item -Path $script:DataDir -ItemType Directory -Force | Out-Null }
$script:LogFile = Join-Path $script:DataDir 'protokoll.txt'
function Write-CLog([string]$t) { try { Add-Content -Path $script:LogFile -Value ((Get-Date).ToString('yyyy-MM-dd HH:mm:ss') + '  ' + $t) } catch { } }

# ---------------------------------------------------------------- Systemdaten
function Get-OsInfo {
    $os = Get-WmiObject Win32_OperatingSystem
    $v = [Environment]::OSVersion.Version
    $name = [string]$os.Caption
    $eol = ''; $eolDate = ''
    if ($name -match 'Windows 7') { $eol = 'Windows 7'; $eolDate = '14.01.2020' }
    elseif ($name -match 'Windows 8\.1') { $eol = 'Windows 8.1'; $eolDate = '10.01.2023' }
    elseif ($name -match 'Windows 8') { $eol = 'Windows 8'; $eolDate = '12.01.2016' }
    elseif ($name -match 'Vista') { $eol = 'Windows Vista'; $eolDate = '11.04.2017' }
    $boot = $null; try { $boot = $os.ConvertToDateTime($os.LastBootUpTime) } catch { }
    New-Object PSObject -Property @{
        Name = $name; Build = [string]$os.BuildNumber; ServicePack = [string]$os.CSDVersion
        Bits = $(if ([IntPtr]::Size -eq 8 -or $env:PROCESSOR_ARCHITEW6432) { '64-Bit' } else { '32-Bit' })
        Is64 = ([string]$os.OSArchitecture -match '64')
        RamGB = [math]::Round(([double]$os.TotalVisibleMemorySize) / 1MB, 1)
        Eol = $eol; EolDate = $eolDate; Boot = $boot
    }
}
function Get-CpuName { try { return [string]((Get-WmiObject Win32_Processor | Select-Object -First 1).Name).Trim() } catch { return '' } }
function Get-DiskC {
    $d = Get-WmiObject Win32_LogicalDisk -Filter "DeviceID='C:'"
    New-Object PSObject -Property @{ SizeGB = [math]::Round($d.Size / 1GB, 0); FreeGB = [math]::Round($d.FreeSpace / 1GB, 1); FreePct = [math]::Round($d.FreeSpace * 100 / [math]::Max([double]1, [double]$d.Size), 0) }
}
function Get-AvText {
    try {
        $av = @(Get-WmiObject -Namespace root\SecurityCenter2 -Class AntiVirusProduct -ErrorAction Stop)
        if ($av.Count) { return (($av | ForEach-Object { $_.displayName }) -join ', ') }
    } catch { }
    return 'keiner gefunden'
}
function Get-TpmText {
    try {
        $t = Get-WmiObject -Namespace root\CIMV2\Security\MicrosoftTpm -Class Win32_Tpm -ErrorAction Stop
        if ($t) { return ('vorhanden, Version ' + (([string]$t.SpecVersion) -split ',')[0]) }
    } catch { }
    return 'nicht gefunden (oder im BIOS aus)'
}
function Get-SecureBootText {
    try { $v = (Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\SecureBoot\State' -ErrorAction Stop).UEFISecureBootEnabled; if ($v -eq 1) { return 'an' } else { return 'aus (UEFI vorhanden)' } } catch { }
    return 'nicht verfügbar (altes BIOS/Legacy-Start)'
}

# ---------------------------------------------------------------- Fenster
$form = New-Object Windows.Forms.Form
$form.Text = 'PC-Tools Classic ' + $ClassicVersion + ' - für Windows 7, 8 und 8.1'
$form.Size = New-Object Drawing.Size(900, 640)
$form.StartPosition = 'CenterScreen'
$form.Font = New-Object Drawing.Font('Segoe UI', 9)
$icoPath = Join-Path (Split-Path -Parent $MyInvocation.MyCommand.Path) 'PCPflege.ico'
if (Test-Path $icoPath) { try { $form.Icon = New-Object Drawing.Icon $icoPath } catch { } }

$tabs = New-Object Windows.Forms.TabControl
$tabs.Dock = 'Fill'
$form.Controls.Add($tabs)

$status = New-Object Windows.Forms.StatusStrip
$statusText = New-Object Windows.Forms.ToolStripStatusLabel
$statusText.Text = 'Bereit'
[void]$status.Items.Add($statusText)
$form.Controls.Add($status)
$tabs.BringToFront()
function Set-Status([string]$t) { $statusText.Text = $t; [Windows.Forms.Application]::DoEvents() }

function New-Tab([string]$title) { $p = New-Object Windows.Forms.TabPage; $p.Text = $title; $p.Padding = New-Object Windows.Forms.Padding(10); [void]$tabs.TabPages.Add($p); return $p }
function New-Label($parent, [string]$text, [int]$x, [int]$y, [int]$w, [int]$h, [int]$size = 9, [bool]$bold = $false) {
    $l = New-Object Windows.Forms.Label; $l.Text = $text; $l.Location = New-Object Drawing.Point($x, $y); $l.Size = New-Object Drawing.Size($w, $h)
    $st = [Drawing.FontStyle]::Regular; if ($bold) { $st = [Drawing.FontStyle]::Bold }
    $l.Font = New-Object Drawing.Font('Segoe UI', $size, $st); $parent.Controls.Add($l); return $l
}
function New-Button($parent, [string]$text, [int]$x, [int]$y, [int]$w = 180) {
    $b = New-Object Windows.Forms.Button; $b.Text = $text; $b.Location = New-Object Drawing.Point($x, $y); $b.Size = New-Object Drawing.Size($w, 30); $parent.Controls.Add($b); return $b
}
function New-OutBox($parent, [int]$x, [int]$y, [int]$w, [int]$h) {
    $t = New-Object Windows.Forms.TextBox; $t.Multiline = $true; $t.ScrollBars = 'Vertical'; $t.ReadOnly = $true; $t.BackColor = [Drawing.Color]::White
    $t.Location = New-Object Drawing.Point($x, $y); $t.Size = New-Object Drawing.Size($w, $h); $t.Font = New-Object Drawing.Font('Consolas', 9); $parent.Controls.Add($t); return $t
}

# ================================================================ Übersicht
$tOv = New-Tab 'Übersicht'
$os = Get-OsInfo
New-Label $tOv 'PC-Tools Classic' 10 8 600 32 16 $true | Out-Null
$warn = New-Label $tOv '' 10 48 840 64 10 $true
$warn.ForeColor = [Drawing.Color]::FromArgb(185, 28, 28)
if ($os.Eol) { $warn.Text = ('Achtung: ' + $os.Eol + ' bekommt seit ' + $os.EolDate + ' keine Sicherheitsupdates mehr. Für Internet, E-Mail und Online-Banking ist dieser PC nicht mehr sicher. Auf der Seite "Umstieg" siehst du, ob Windows 10/11 geht und wie du deine Daten vorher sicherst.') }
else { $warn.Text = 'Dieses Windows wird noch unterstützt - für alle Funktionen bitte die normale PC-Tools-Version nutzen.'; $warn.ForeColor = [Drawing.Color]::FromArgb(21, 128, 61) }
$ovBox = New-OutBox $tOv 10 120 840 330
function Show-Overview {
    $o = Get-OsInfo; $c = Get-DiskC
    $lines = @(
        ('System:          ' + $o.Name + ' ' + $o.ServicePack + ' (Build ' + $o.Build + ', ' + $o.Bits + ')'),
        ('Prozessor:       ' + (Get-CpuName)),
        ('Arbeitsspeicher: ' + $o.RamGB + ' GB'),
        ('Laufwerk C:      ' + $c.FreeGB + ' GB frei von ' + $c.SizeGB + ' GB (' + $c.FreePct + ' %)' + $(if ($c.FreePct -lt 15) { '  <- zu wenig, bitte aufräumen' } else { '' })),
        ('Virenschutz:     ' + (Get-AvText)),
        ('TPM-Chip:        ' + (Get-TpmText)),
        ('Secure Boot:     ' + (Get-SecureBootText)),
        ('Letzter Start:   ' + $(if ($o.Boot) { $o.Boot.ToString('dd.MM.yyyy HH:mm') } else { 'unbekannt' })),
        '',
        'Was PC-Tools Classic kann:',
        '  Updates        - Windows-Updates, Treiber und Programme (NinitePro, Chocolatey, Ninite)',
        '  Aufräumen      - Temp-Dateien, Update-Reste, Papierkorb, Miniaturansichten',
        '  Autostart      - Programme, die mit Windows starten, an- und ausschalten (umkehrbar)',
        '  Treiber        - Geräte mit Problem finden, Hardware-ID kopieren, Treiber suchen',
        '  Sicherung      - Eigene Dateien auf USB-Platte oder NAS kopieren',
        '  Systemprüfung  - Systemdateien und Festplatte prüfen',
        '  Umstieg        - Prüfen, ob Windows 10/11 geht, mit Schritt-für-Schritt-Anleitung'
    )
    $ovBox.Lines = $lines
}
$bOvRefresh = New-Button $tOv 'Neu prüfen' 10 460 140
$bOvRefresh.Add_Click({ Show-Overview })
$bOvAll = New-Button $tOv 'Alles pflegen (1 Klick)' 160 460 260
$bOvAll.Add_Click({ $tabs.SelectedTab = $script:tClean; Invoke-Clean; Update-Programs; $tabs.SelectedTab = $tUpd; Find-WuUpdates 'Software'; Install-WuSelected; Find-WuUpdates 'Driver'; Install-WuSelected; Invoke-SfcStart })
Show-Overview

# ================================================================ Aufräumen
$script:tClean = New-Tab 'Aufräumen'
New-Label $script:tClean 'Aufräumen: löscht nur Dateien, die Windows und Programme selbst neu anlegen. Eigene Dateien werden nicht angefasst.' 10 8 840 36 | Out-Null
$cleanItems = @(
    @('Temporäre Dateien (Benutzer)', $env:TEMP),
    @('Temporäre Dateien (Windows)', (Join-Path $env:SystemRoot 'Temp')),
    @('Windows-Update-Downloads', (Join-Path $env:SystemRoot 'SoftwareDistribution\Download')),
    @('Miniaturansichten-Cache', (Join-Path $env:LOCALAPPDATA 'Microsoft\Windows\Explorer')),
    @('Fehlerberichte', (Join-Path $env:ProgramData 'Microsoft\Windows\WER')),
    @('Internet Explorer Cache', (Join-Path $env:LOCALAPPDATA 'Microsoft\Windows\Temporary Internet Files')),
    @('Papierkorb', 'PAPIERKORB')
)
$clList = New-Object Windows.Forms.CheckedListBox
$clList.Location = New-Object Drawing.Point(10, 48); $clList.Size = New-Object Drawing.Size(400, 170); $clList.CheckOnClick = $true
foreach ($ci in $cleanItems) { [void]$clList.Items.Add($ci[0], $true) }
$script:tClean.Controls.Add($clList)
$clOut = New-OutBox $script:tClean 420 48 430 400
function Get-FolderBytes([string]$p) {
    if (-not $p -or -not (Test-Path $p)) { return 0 }
    $s = 0; foreach ($f in @(Get-ChildItem -Path $p -Recurse -Force -ErrorAction SilentlyContinue | Where-Object { -not $_.PSIsContainer })) { $s += $f.Length }
    return $s
}
function Invoke-Clean {
    $clOut.Clear(); $total = 0
    for ($i = 0; $i -lt $cleanItems.Count; $i++) {
        if (-not $clList.GetItemChecked($i)) { continue }
        $n = $cleanItems[$i][0]; $p = $cleanItems[$i][1]
        Set-Status ('Aufräumen: ' + $n + ' ...')
        if ($p -eq 'PAPIERKORB') {
            try { $sh = New-Object -ComObject Shell.Application; $rb = $sh.NameSpace(10); $cnt = 0; foreach ($it in @($rb.Items())) { try { Remove-Item -LiteralPath $it.Path -Recurse -Force -ErrorAction Stop; $cnt++ } catch { } }; $clOut.AppendText(('{0,-34} {1} Element(e) gelöscht' -f $n, $cnt) + "`r`n") } catch { $clOut.AppendText($n + ': nicht möglich' + "`r`n") }
            continue
        }
        if (-not (Test-Path $p)) { continue }
        $before = Get-FolderBytes $p
        if ($n -eq 'Windows-Update-Downloads') { try { Stop-Service wuauserv -Force -ErrorAction SilentlyContinue } catch { } }
        if ($n -eq 'Miniaturansichten-Cache') { Get-ChildItem -Path $p -Filter 'thumbcache_*.db' -Force -ErrorAction SilentlyContinue | Remove-Item -Force -ErrorAction SilentlyContinue }
        else { Get-ChildItem -Path $p -Force -ErrorAction SilentlyContinue | Remove-Item -Recurse -Force -ErrorAction SilentlyContinue }
        if ($n -eq 'Windows-Update-Downloads') { try { Start-Service wuauserv -ErrorAction SilentlyContinue } catch { } }
        $freed = [math]::Max([double]0, [double]($before - (Get-FolderBytes $p))); $total += $freed
        $clOut.AppendText(('{0,-34} {1,8:N1} MB frei' -f $n, ($freed / 1MB)) + "`r`n")
    }
    $clOut.AppendText("`r`n" + ('Insgesamt frei: {0:N1} MB' -f ($total / 1MB)) + "`r`n")
    Write-CLog ('Aufräumen: {0:N1} MB' -f ($total / 1MB)); Set-Status ('Aufräumen fertig: {0:N1} MB frei' -f ($total / 1MB))
}
$bClean = New-Button $script:tClean 'Jetzt aufräumen' 10 228 200
$bClean.Add_Click({ Invoke-Clean })
$bCleanMgr = New-Button $script:tClean 'Windows-Datenträgerbereinigung' 10 266 200
$bCleanMgr.Add_Click({ Start-Process cleanmgr.exe -ArgumentList '/d C:' })
New-Label $script:tClean 'Tipp: In der Datenträgerbereinigung "Systemdateien bereinigen" wählen - dort lassen sich auch alte Service-Pack- und Update-Dateien löschen.' 10 306 400 60 | Out-Null

# ================================================================ Autostart
$tAuto = New-Tab 'Autostart'
New-Label $tAuto 'Programme, die mit Windows starten. Haken entfernen und "Übernehmen" = startet nicht mehr mit. Nichts wird gelöscht - alles lässt sich wieder einschalten.' 10 8 840 36 | Out-Null
$lvA = New-Object Windows.Forms.ListView
$lvA.View = 'Details'; $lvA.CheckBoxes = $true; $lvA.FullRowSelect = $true
$lvA.Location = New-Object Drawing.Point(10, 48); $lvA.Size = New-Object Drawing.Size(840, 380)
[void]$lvA.Columns.Add('Name', 220); [void]$lvA.Columns.Add('Ort', 160); [void]$lvA.Columns.Add('Befehl', 440)
$tAuto.Controls.Add($lvA)
$script:RunKeys = @('HKCU:\Software\Microsoft\Windows\CurrentVersion\Run', 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run', 'HKLM:\SOFTWARE\Wow6432Node\Microsoft\Windows\CurrentVersion\Run')
$script:OffKey = 'HKCU:\Software\PCToolsClassic\AutostartAus'
$script:OffDir = Join-Path $script:DataDir 'AutostartAus'
function Get-StartupDirs { @([Environment]::GetFolderPath('Startup'), (Join-Path $env:ProgramData 'Microsoft\Windows\Start Menu\Programs\Startup')) }
function Show-Autostart {
    $lvA.Items.Clear()
    foreach ($k in $script:RunKeys) {
        if (-not (Test-Path $k)) { continue }
        $p = Get-ItemProperty $k
        foreach ($pr in $p.PSObject.Properties) {
            if ($pr.Name -like 'PS*') { continue }
            $it = New-Object Windows.Forms.ListViewItem([string]$pr.Name); [void]$it.SubItems.Add($(if ($k -like 'HKCU*') { 'Benutzer' } else { 'Alle Benutzer' })); [void]$it.SubItems.Add([string]$pr.Value)
            $it.Checked = $true; $it.Tag = 'REG|' + $k + '|' + $pr.Name; [void]$lvA.Items.Add($it)
        }
    }
    if (Test-Path $script:OffKey) {
        foreach ($sub in @(Get-ChildItem $script:OffKey)) {
            $v = Get-ItemProperty $sub.PSPath
            $it = New-Object Windows.Forms.ListViewItem([string]$v.Name); [void]$it.SubItems.Add('(aus) ' + $(if ([string]$v.Key -like 'HKCU*') { 'Benutzer' } else { 'Alle Benutzer' })); [void]$it.SubItems.Add([string]$v.Command)
            $it.Checked = $false; $it.Tag = 'OFFREG|' + $sub.PSPath; [void]$lvA.Items.Add($it)
        }
    }
    foreach ($d in (Get-StartupDirs)) {
        if (-not (Test-Path $d)) { continue }
        foreach ($f in @(Get-ChildItem $d -Force -ErrorAction SilentlyContinue | Where-Object { -not $_.PSIsContainer -and $_.Name -ne 'desktop.ini' })) {
            $it = New-Object Windows.Forms.ListViewItem($f.Name); [void]$it.SubItems.Add('Autostart-Ordner'); [void]$it.SubItems.Add($f.FullName)
            $it.Checked = $true; $it.Tag = 'FILE|' + $f.FullName + '|' + $d; [void]$lvA.Items.Add($it)
        }
    }
    if (Test-Path $script:OffDir) {
        foreach ($f in @(Get-ChildItem $script:OffDir -Filter '*.ziel' -ErrorAction SilentlyContinue)) {
            $orig = [IO.File]::ReadAllText($f.FullName).Trim(); $file = $f.FullName -replace '\.ziel$', ''
            if (-not (Test-Path $file)) { continue }
            $it = New-Object Windows.Forms.ListViewItem([IO.Path]::GetFileName($file)); [void]$it.SubItems.Add('(aus) Autostart-Ordner'); [void]$it.SubItems.Add($orig)
            $it.Checked = $false; $it.Tag = 'OFFFILE|' + $file + '|' + $orig; [void]$lvA.Items.Add($it)
        }
    }
    Set-Status ('{0} Autostart-Einträge' -f $lvA.Items.Count)
}
function Save-Autostart {
    $chg = 0
    foreach ($it in @($lvA.Items)) {
        $t = ([string]$it.Tag) -split '\|'
        if ($t[0] -eq 'REG' -and -not $it.Checked) {
            $val = (Get-ItemProperty $t[1]).($t[2])
            if (-not (Test-Path $script:OffKey)) { New-Item $script:OffKey -Force | Out-Null }
            $nk = Join-Path $script:OffKey ([guid]::NewGuid().ToString())
            New-Item $nk -Force | Out-Null
            New-ItemProperty $nk -Name Name -Value $t[2] | Out-Null; New-ItemProperty $nk -Name Key -Value $t[1] | Out-Null; New-ItemProperty $nk -Name Command -Value ([string]$val) | Out-Null
            Remove-ItemProperty $t[1] -Name $t[2]; $chg++; Write-CLog ('Autostart aus: ' + $t[2])
        } elseif ($t[0] -eq 'OFFREG' -and $it.Checked) {
            $v = Get-ItemProperty $t[1]
            if (-not (Test-Path ([string]$v.Key))) { New-Item ([string]$v.Key) -Force | Out-Null }
            New-ItemProperty ([string]$v.Key) -Name ([string]$v.Name) -Value ([string]$v.Command) -Force | Out-Null
            Remove-Item $t[1] -Force; $chg++; Write-CLog ('Autostart an: ' + $v.Name)
        } elseif ($t[0] -eq 'FILE' -and -not $it.Checked) {
            if (-not (Test-Path $script:OffDir)) { New-Item $script:OffDir -ItemType Directory -Force | Out-Null }
            $dest = Join-Path $script:OffDir ([IO.Path]::GetFileName($t[1]))
            Move-Item -LiteralPath $t[1] -Destination $dest -Force; [IO.File]::WriteAllText($dest + '.ziel', $t[1]); $chg++
        } elseif ($t[0] -eq 'OFFFILE' -and $it.Checked) {
            Move-Item -LiteralPath $t[1] -Destination $t[2] -Force; Remove-Item -LiteralPath ($t[1] + '.ziel') -Force -ErrorAction SilentlyContinue; $chg++
        }
    }
    Show-Autostart; Set-Status ('{0} Änderung(en) übernommen - wirkt ab dem nächsten Start' -f $chg)
}
$bAutoSave = New-Button $tAuto 'Übernehmen' 10 438 160
$bAutoSave.Add_Click({ Save-Autostart })
$bAutoRef = New-Button $tAuto 'Neu laden' 180 438 120
$bAutoRef.Add_Click({ Show-Autostart })
$bAutoMs = New-Button $tAuto 'Windows-Systemkonfiguration' 310 438 200
$bAutoMs.Add_Click({ Start-Process msconfig.exe })
$tAuto.Add_Enter({ if ($lvA.Items.Count -eq 0) { Show-Autostart } })

# ================================================================ Updates (Windows, Treiber, Programme)
$tUpd = New-Tab 'Updates'
New-Label $tUpd 'Windows-Updates und Treiber über Windows Update, Programme über NinitePro (falls vorhanden), Chocolatey (falls installiert) oder Ninite.' 10 8 840 22 | Out-Null
$lvU = New-Object Windows.Forms.ListView
$lvU.View = 'Details'; $lvU.CheckBoxes = $true; $lvU.FullRowSelect = $true
$lvU.Location = New-Object Drawing.Point(10, 34); $lvU.Size = New-Object Drawing.Size(840, 250)
[void]$lvU.Columns.Add('Update', 560); [void]$lvU.Columns.Add('Art', 90); [void]$lvU.Columns.Add('Größe', 90)
$tUpd.Controls.Add($lvU)
$updOut = New-OutBox $tUpd 10 330 840 140
$script:UpdColl = $null
function Test-Win7Sha2 {
    # Windows 7 findet ohne SHA-2-Unterstützung (KB4474419, KB4490628) seit 2019 keine Updates mehr
    $v = [Environment]::OSVersion.Version
    if (-not ($v.Major -eq 6 -and $v.Minor -eq 1)) { return '' }
    $hf = @(Get-HotFix -ErrorAction SilentlyContinue | ForEach-Object { $_.HotFixID })
    $miss = @(); foreach ($k in 'KB4474419', 'KB4490628') { if (-not ($hf -contains $k)) { $miss += $k } }
    if ($miss.Count) { return ('Windows 7 braucht für Updates zuerst die SHA-2-Pakete ' + ($miss -join ' und ') + ' (Microsoft-Katalog, Knopf "SHA-2-Pakete laden"). Ohne sie findet Windows Update nichts.') }
    return ''
}
function Find-WuUpdates([string]$Type) {
    $lvU.Items.Clear(); $updOut.Clear()
    $w = Test-Win7Sha2; if ($w) { $updOut.AppendText($w + "`r`n`r`n") }
    Set-Status ('Windows Update sucht nach ' + $(if ($Type -eq 'Driver') { 'Treibern' } else { 'Updates' }) + ' ... (kann einige Minuten dauern)')
    try {
        $ses = New-Object -ComObject Microsoft.Update.Session; $ses.ClientApplicationID = 'PC-Tools Classic'
        $sr = $ses.CreateUpdateSearcher()
        $res = $sr.Search("IsInstalled=0 and IsHidden=0 and Type='" + $Type + "'")
        $script:UpdColl = $res.Updates
        for ($i = 0; $i -lt $res.Updates.Count; $i++) {
            $u = $res.Updates.Item($i)
            $it = New-Object Windows.Forms.ListViewItem([string]$u.Title)
            [void]$it.SubItems.Add($(if ($Type -eq 'Driver') { 'Treiber' } elseif ($u.AutoSelectOnWebSites) { 'wichtig' } else { 'optional' }))
            [void]$it.SubItems.Add(('{0:N0} MB' -f ([double]$u.MaxDownloadSize / 1MB)))
            $it.Checked = ($Type -eq 'Driver' -or $u.AutoSelectOnWebSites); $it.Tag = $i; [void]$lvU.Items.Add($it)
        }
        $updOut.AppendText(('{0} {1} gefunden.' -f $res.Updates.Count, $(if ($Type -eq 'Driver') { 'Treiber' } else { 'Update(s)' })) + "`r`n")
        Set-Status ('{0} gefunden - Auswahl prüfen und "Ausgewählte installieren"' -f $res.Updates.Count)
    } catch { $updOut.AppendText('Windows Update nicht erreichbar: ' + $_.Exception.Message + "`r`n"); Set-Status 'Windows Update nicht erreichbar.' }
}
function Install-WuSelected {
    if (-not $script:UpdColl) { Set-Status 'Bitte zuerst suchen.'; return }
    $col = New-Object -ComObject Microsoft.Update.UpdateColl
    foreach ($it in @($lvU.Items)) { if ($it.Checked) { $u = $script:UpdColl.Item([int]$it.Tag); if (-not $u.EulaAccepted) { try { $u.AcceptEula() } catch { } }; [void]$col.Add($u) } }
    if ($col.Count -eq 0) { Set-Status 'Nichts ausgewählt.'; return }
    try {
        $ses = New-Object -ComObject Microsoft.Update.Session; $ses.ClientApplicationID = 'PC-Tools Classic'
        Set-Status ('Lade {0} Update(s) herunter ...' -f $col.Count)
        $dl = $ses.CreateUpdateDownloader(); $dl.Updates = $col; $null = $dl.Download()
        Set-Status ('Installiere {0} Update(s) ...' -f $col.Count)
        $ins = $ses.CreateUpdateInstaller(); $ins.Updates = $col; $r = $ins.Install()
        for ($i = 0; $i -lt $col.Count; $i++) {
            $rc = [int]$r.GetUpdateResult($i).ResultCode
            $txt = 'Code ' + $rc; if ($rc -eq 2) { $txt = 'installiert' } elseif ($rc -eq 3) { $txt = 'installiert (mit Fehlern)' } elseif ($rc -eq 4) { $txt = 'FEHLGESCHLAGEN' } elseif ($rc -eq 5) { $txt = 'abgebrochen' }
            $updOut.AppendText($col.Item($i).Title + ': ' + $txt + "`r`n"); Write-CLog ('Update ' + $col.Item($i).Title + ': ' + $txt)
        }
        if ($r.RebootRequired) { $updOut.AppendText("`r`nNeustart nötig, damit die Updates aktiv werden.`r`n") }
        Set-Status 'Updates fertig.'
    } catch { $updOut.AppendText('Fehler: ' + $_.Exception.Message + "`r`n"); Set-Status 'Updates mit Fehler beendet.' }
}
function Find-NinitePro {
    $c = @((Join-Path (Split-Path -Parent $MyInvocation.ScriptName) 'NinitePro.exe'), (Join-Path $env:ProgramData 'PCPflege\NinitePro.exe'), (Join-Path $script:DataDir 'NinitePro.exe'), 'C:\Tools\PCPflege\NinitePro.exe', 'C:\Tools\NinitePro.exe', (Join-Path ([Environment]::GetFolderPath('Desktop')) 'NinitePro.exe'), (Join-Path $env:USERPROFILE 'Downloads\NinitePro.exe'))
    foreach ($p in $c) { if ($p -and (Test-Path $p)) { return $p } }
    return $null
}
function Update-Programs {
    $updOut.Clear(); $done = $false
    $np = Find-NinitePro
    if ($np) {
        $rep = Join-Path $script:DataDir ('Ninite-' + (Get-Date).ToString('yyyyMMdd-HHmmss') + '.txt')
        Set-Status 'NinitePro aktualisiert alle installierten Programme ... (einige Minuten)'
        $p = Start-Process $np -ArgumentList ('/updateonly /silent "' + $rep + '" /disableshortcuts /nocache') -Wait -PassThru
        $updOut.AppendText('NinitePro fertig (Code ' + $p.ExitCode + ').' + "`r`n")
        if (Test-Path $rep) { $updOut.AppendText(([IO.File]::ReadAllText($rep)) + "`r`n") }
        Write-CLog 'NinitePro Update'; $done = $true
    }
    $choco = Join-Path $env:ProgramData 'chocolatey\bin\choco.exe'
    if (Test-Path $choco) {
        Set-Status 'Chocolatey aktualisiert alle Programme ...'
        $p = Start-Process $choco -ArgumentList 'upgrade all -y --no-progress' -Wait -PassThru -WindowStyle Minimized
        $updOut.AppendText('Chocolatey fertig (Code ' + $p.ExitCode + ').' + "`r`n"); $done = $true
    }
    if (-not $done) {
        $updOut.AppendText("Weder NinitePro noch Chocolatey gefunden.`r`n`r`nSo geht es trotzdem:`r`n- Ninite (kostenlos): auf ninite.com die installierten Programme anhaken, Datei laden und starten - sie installiert neueste Versionen und aktualisiert vorhandene. Die Datei aufheben und später einfach erneut starten = alle Updates.`r`n- NinitePro (kostenpflichtig): NinitePro.exe neben PC-Tools Classic, auf den Desktop oder nach C:\Tools legen - dann aktualisiert dieser Knopf alles automatisch.`r`n")
        Set-Status 'Ninite-Seite wird geöffnet.'
        Start-Process 'https://ninite.com/'
    } else { Set-Status 'Programm-Updates fertig.' }
}
$bUpdWin = New-Button $tUpd 'Windows-Updates suchen' 10 290 180
$bUpdWin.Add_Click({ Find-WuUpdates 'Software' })
$bUpdDrv = New-Button $tUpd 'Treiber suchen' 196 290 130
$bUpdDrv.Add_Click({ Find-WuUpdates 'Driver' })
$bUpdIns = New-Button $tUpd 'Ausgewählte installieren' 332 290 170
$bUpdIns.Add_Click({ Install-WuSelected })
$bUpdProg = New-Button $tUpd 'Programme aktualisieren (Ninite)' 508 290 210
$bUpdProg.Add_Click({ Update-Programs })
$bUpdSha = New-Button $tUpd 'SHA-2-Pakete laden' 724 290 126
$bUpdSha.Add_Click({ Start-Process 'https://www.catalog.update.microsoft.com/Search.aspx?q=KB4474419'; Start-Process 'https://www.catalog.update.microsoft.com/Search.aspx?q=KB4490628' })

# ================================================================ Treiber
$tDrv = New-Tab 'Treiber'
New-Label $tDrv 'Geräte mit Problem (gelbes Ausrufezeichen im Geräte-Manager). Für Windows 7/8 gibt es Treiber meist nur noch beim Hersteller des PCs oder im Microsoft-Update-Katalog.' 10 8 840 36 | Out-Null
$lvD = New-Object Windows.Forms.ListView
$lvD.View = 'Details'; $lvD.FullRowSelect = $true
$lvD.Location = New-Object Drawing.Point(10, 48); $lvD.Size = New-Object Drawing.Size(840, 300)
[void]$lvD.Columns.Add('Gerät', 300); [void]$lvD.Columns.Add('Code', 60); [void]$lvD.Columns.Add('Hardware-ID', 460)
$tDrv.Controls.Add($lvD)
$drvInfo = New-Label $tDrv '' 10 400 840 40
function Show-Drivers {
    $lvD.Items.Clear()
    foreach ($d in @(Get-WmiObject Win32_PnPEntity | Where-Object { $_.ConfigManagerErrorCode -and $_.ConfigManagerErrorCode -ne 0 })) {
        $hw = ''; if ($d.HardwareID) { $hw = [string](@($d.HardwareID)[0]) } else { $hw = [string]$d.PNPDeviceID }
        $nm = [string]$d.Name; if (-not $nm) { $nm = [string]$d.PNPDeviceID }
        $it = New-Object Windows.Forms.ListViewItem($nm); [void]$it.SubItems.Add([string]$d.ConfigManagerErrorCode); [void]$it.SubItems.Add($hw); $it.Tag = $hw; [void]$lvD.Items.Add($it)
    }
    $mk = ''; try { $mk = [string](Get-WmiObject Win32_ComputerSystem).Manufacturer + ' ' + [string](Get-WmiObject Win32_ComputerSystem).Model } catch { }
    if ($lvD.Items.Count) { $drvInfo.Text = ('{0} Gerät(e) mit Problem. PC: {1}. Gerät markieren und "Im Katalog suchen" - oder Treiber auf der Seite des PC-Herstellers laden.' -f $lvD.Items.Count, $mk) }
    else { $drvInfo.Text = 'Alle Geräte haben einen funktionierenden Treiber. PC: ' + $mk }
}
$bDrvRef = New-Button $tDrv 'Neu prüfen' 10 358 120
$bDrvRef.Add_Click({ Show-Drivers })
$bDrvCat = New-Button $tDrv 'Im Microsoft-Katalog suchen' 140 358 210
$bDrvCat.Add_Click({ if ($lvD.SelectedItems.Count) { Start-Process ('https://www.catalog.update.microsoft.com/Search.aspx?q=' + [uri]::EscapeDataString([string]$lvD.SelectedItems[0].Tag)) } else { Set-Status 'Bitte zuerst ein Gerät markieren.' } })
$bDrvCopy = New-Button $tDrv 'Hardware-ID kopieren' 360 358 170
$bDrvCopy.Add_Click({ if ($lvD.SelectedItems.Count) { [Windows.Forms.Clipboard]::SetText([string]$lvD.SelectedItems[0].Tag); Set-Status 'Hardware-ID kopiert.' } })
$bDrvMgr = New-Button $tDrv 'Geräte-Manager' 540 358 140
$bDrvMgr.Add_Click({ Start-Process devmgmt.msc })
$bDrvWu = New-Button $tDrv 'Windows Update' 690 358 160
$bDrvWu.Add_Click({ try { Start-Process wuapp.exe } catch { Start-Process control.exe -ArgumentList '/name Microsoft.WindowsUpdate' } })
$tDrv.Add_Enter({ if ($lvD.Items.Count -eq 0 -and -not $drvInfo.Text) { Show-Drivers } })

# ================================================================ Sicherung
$tBk = New-Tab 'Sicherung'
New-Label $tBk 'Eigene Dateien auf eine USB-Festplatte, einen USB-Stick oder ein NAS kopieren. Vorhandene Dateien im Ziel werden nur ergänzt, nichts wird gelöscht.' 10 8 840 36 | Out-Null
$bkFolders = @(
    @('Desktop', [Environment]::GetFolderPath('Desktop')),
    @('Dokumente', [Environment]::GetFolderPath('MyDocuments')),
    @('Bilder', [Environment]::GetFolderPath('MyPictures')),
    @('Musik', [Environment]::GetFolderPath('MyMusic')),
    @('Videos', (Join-Path $env:USERPROFILE 'Videos')),
    @('Downloads', (Join-Path $env:USERPROFILE 'Downloads')),
    @('Favoriten', [Environment]::GetFolderPath('Favorites'))
)
$bkList = New-Object Windows.Forms.CheckedListBox
$bkList.Location = New-Object Drawing.Point(10, 48); $bkList.Size = New-Object Drawing.Size(300, 160); $bkList.CheckOnClick = $true
foreach ($b in $bkFolders) { [void]$bkList.Items.Add($b[0], (Test-Path $b[1])) }
$tBk.Controls.Add($bkList)
New-Label $tBk 'Ziel:' 330 50 40 20 | Out-Null
$bkTarget = New-Object Windows.Forms.TextBox; $bkTarget.Location = New-Object Drawing.Point(370, 48); $bkTarget.Size = New-Object Drawing.Size(360, 24); $tBk.Controls.Add($bkTarget)
$bBkPick = New-Button $tBk 'Auswählen ...' 740 46 110
$bBkPick.Add_Click({ $d = New-Object Windows.Forms.FolderBrowserDialog; $d.Description = 'Ziel für die Sicherung wählen (z.B. USB-Festplatte)'; if ($d.ShowDialog() -eq 'OK') { $bkTarget.Text = $d.SelectedPath } })
$bkOut = New-OutBox $tBk 330 90 520 330
$bBkRun = New-Button $tBk 'Sicherung starten' 10 220 200
$bBkRun.Add_Click({
    $tgt = $bkTarget.Text.Trim()
    if (-not $tgt -or -not (Test-Path $tgt)) { [Windows.Forms.MessageBox]::Show('Bitte zuerst ein vorhandenes Ziel wählen (z.B. die USB-Festplatte).', 'PC-Tools Classic') | Out-Null; return }
    $root = Join-Path $tgt ('Sicherung-' + $env:COMPUTERNAME + '-' + $env:USERNAME)
    $log = Join-Path $script:DataDir ('sicherung-' + (Get-Date).ToString('yyyyMMdd-HHmm') + '.txt')
    $bkOut.Clear()
    for ($i = 0; $i -lt $bkFolders.Count; $i++) {
        if (-not $bkList.GetItemChecked($i)) { continue }
        $src = $bkFolders[$i][1]; if (-not (Test-Path $src)) { continue }
        $dst = Join-Path $root $bkFolders[$i][0]
        Set-Status ('Sicherung: ' + $bkFolders[$i][0] + ' ... (Fenster nicht schließen)')
        $p = Start-Process robocopy.exe -ArgumentList ('"' + $src + '" "' + $dst + '" /E /R:1 /W:1 /XJ /NP /TEE /LOG+:"' + $log + '"') -Wait -PassThru -WindowStyle Minimized
        $ok = ($p.ExitCode -lt 8)
        $bkOut.AppendText(('{0,-12} {1}' -f $bkFolders[$i][0], $(if ($ok) { 'gesichert' } else { 'FEHLER (Code ' + $p.ExitCode + ')' })) + "`r`n")
    }
    $bkOut.AppendText("`r`nZiel: " + $root + "`r`nProtokoll: " + $log + "`r`n")
    Write-CLog ('Sicherung nach ' + $root); Set-Status 'Sicherung fertig.'
})
$bBkOpen = New-Button $tBk 'Ziel öffnen' 10 258 200
$bBkOpen.Add_Click({ if ($bkTarget.Text -and (Test-Path $bkTarget.Text)) { Start-Process explorer.exe -ArgumentList ('"' + $bkTarget.Text + '"') } })

# ================================================================ Systemprüfung
$tSys = New-Tab 'Systemprüfung'
New-Label $tSys 'Prüft Windows-Systemdateien und die Festplatte. Beides ist sicher und ändert keine eigenen Dateien.' 10 8 840 24 | Out-Null
function Invoke-SfcStart { Start-Process cmd.exe -ArgumentList '/k title PC-Tools Classic - Systemdateien pruefen & sfc /scannow & echo. & echo Fertig - Fenster kann geschlossen werden.'; Set-Status 'Systemdateien werden geprüft (eigenes Fenster, 10-30 Minuten).' }
$bSfc = New-Button $tSys 'Systemdateien prüfen und reparieren' 10 40 280
$bSfc.Add_Click({ Invoke-SfcStart })
$bChk = New-Button $tSys 'Festplatte beim Neustart prüfen' 10 78 280
$bChk.Add_Click({
    if ([Windows.Forms.MessageBox]::Show("Die Festplatte C: wird beim nächsten Neustart gründlich geprüft (kann 10-60 Minuten dauern). Jetzt einplanen?", 'PC-Tools Classic', 'YesNo') -eq 'Yes') { $null = & fsutil.exe dirty set C: 2>&1; Set-Status 'Prüfung beim nächsten Neustart eingeplant.'; Write-CLog 'chkdsk eingeplant' }
})
$bMem = New-Button $tSys 'Arbeitsspeicher testen' 10 116 280
$bMem.Add_Click({ Start-Process mdsched.exe })
$bRp = New-Button $tSys 'Wiederherstellungspunkt erstellen' 10 154 280
$bRp.Add_Click({ try { Checkpoint-Computer -Description 'PC-Tools Classic' -ErrorAction Stop; Set-Status 'Wiederherstellungspunkt erstellt.' } catch { Set-Status ('Wiederherstellungspunkt nicht möglich: ' + $_.Exception.Message) } })
$bEv = New-Button $tSys 'Ereignisanzeige (Fehler)' 10 192 280
$bEv.Add_Click({ Start-Process eventvwr.msc })

# ================================================================ Umstieg
$tUp = New-Tab 'Umstieg'
New-Label $tUp 'Kann dieser PC Windows 10 oder 11? Vorher immer die eigenen Dateien sichern (Seite "Sicherung").' 10 8 840 24 10 $true | Out-Null
$upOut = New-OutBox $tUp 10 40 840 320
function Show-Upgrade {
    $o = Get-OsInfo; $c = Get-DiskC; $cpu = Get-CpuName; $tpm = Get-TpmText; $sb = Get-SecureBootText
    $gen = 0; if ($cpu -match 'i[3579]-(\d{4,5})') { $num = $matches[1]; if ($num.Length -eq 5) { $gen = [int]$num.Substring(0, 2) } else { $gen = [int]$num.Substring(0, 1) } }
    $w11cpu = ($gen -ge 8) -or ($cpu -match 'Ryzen [3579] [2-9]\d{3}')
    $w11 = $o.Is64 -and $o.RamGB -ge 3.5 -and $c.SizeGB -ge 64 -and ($tpm -match '2\.0') -and $w11cpu
    $w10 = $o.RamGB -ge 1.9 -and $c.SizeGB -ge 32
    $L = @(
        ('64-Bit-System:   ' + $(if ($o.Is64) { 'ja' } else { 'nein (Windows 11 braucht 64-Bit)' })),
        ('Arbeitsspeicher: ' + $o.RamGB + ' GB ' + $(if ($o.RamGB -ge 3.5) { '(ok)' } else { '(zu wenig für Windows 11, mindestens 4 GB)' })),
        ('Festplatte:      ' + $c.SizeGB + ' GB ' + $(if ($c.SizeGB -ge 64) { '(ok)' } else { '(zu klein für Windows 11)' })),
        ('TPM-Chip:        ' + $tpm),
        ('Secure Boot:     ' + $sb),
        ('Prozessor:       ' + $cpu + $(if ($w11cpu) { ' (für Windows 11 geeignet)' } elseif ($gen) { ' (Generation ' + $gen + ' - offiziell zu alt für Windows 11)' } else { '' })),
        '',
        ('Ergebnis: ' + $(if ($w11) { 'Windows 11 sollte gehen. Empfohlen: Windows 11 (Sicherheitsupdates bis mindestens 2030).' } elseif ($w10) { 'Windows 11 geht offiziell nicht. Möglich: Windows 10 (Sicherheitsupdates mit ESU bis 2027) - oder ein neuer PC.' } else { 'Für Windows 10/11 zu schwach. Empfehlung: neuer PC, oder für Internet/E-Mail ein leichtes Linux (z.B. Linux Mint).' })),
        '',
        'So geht der Umstieg:',
        '  1. Seite "Sicherung": alle eigenen Dateien auf USB-Festplatte kopieren.',
        '  2. Zugangsdaten notieren (E-Mail, Online-Banking, WLAN-Kennwort).',
        '  3. Unten "Windows 11 laden" bzw. "Windows 10 laden" - dort den Installations-Assistenten bzw. das Media Creation Tool starten.',
        '  4. Nach dem Umstieg die normale PC-Tools-Version installieren - die erledigt Treiber, Updates und Optimierung automatisch.'
    )
    $upOut.Lines = $L
}
$bW11 = New-Button $tUp 'Windows 11 laden' 10 370 180
$bW11.Add_Click({ Start-Process 'https://www.microsoft.com/de-de/software-download/windows11' })
$bW10 = New-Button $tUp 'Windows 10 laden' 200 370 180
$bW10.Add_Click({ Start-Process 'https://www.microsoft.com/de-de/software-download/windows10' })
$bPcT = New-Button $tUp 'PC-Tools (normale Version)' 390 370 220
$bPcT.Add_Click({ Start-Process 'https://github.com/rhedv42-sudo/pc-tools/releases/latest' })
$tUp.Add_Enter({ Show-Upgrade })

# ---- Oberflächentest (GitHub Actions): nur mit Umgebungsvariable PCTOOLS_CLASSIC_UITEST = Ausgabeordner
if ($env:PCTOOLS_CLASSIC_UITEST) {
    $script:TDir = $env:PCTOOLS_CLASSIC_UITEST; if (-not (Test-Path $script:TDir)) { New-Item -Path $script:TDir -ItemType Directory -Force | Out-Null }
    $script:TIdx = -1; $script:TRes = @(); $script:Err0 = $Error.Count
    $script:TTimer = New-Object Windows.Forms.Timer; $script:TTimer.Interval = 2500
    $script:TTimer.Add_Tick({
        try {
            if ($script:TIdx -ge 0) {
                $pg = $tabs.TabPages[$script:TIdx]
                $bmp = New-Object Drawing.Bitmap($form.Width, $form.Height)
                $form.DrawToBitmap($bmp, (New-Object Drawing.Rectangle(0, 0, $form.Width, $form.Height)))
                $bmp.Save((Join-Path $script:TDir ('{0:00}-{1}.png' -f $script:TIdx, ($pg.Text -replace '[^A-Za-z0-9]', ''))), [Drawing.Imaging.ImageFormat]::Png); $bmp.Dispose()
                $script:TRes += ($pg.Text + ': ok')
            }
            $script:TIdx++
            if ($script:TIdx -ge $tabs.TabPages.Count) {
                $script:TTimer.Stop()
                $errs = @(); for ($i = 0; $i -lt ($Error.Count - $script:Err0); $i++) { $errs += [string]$Error[$i] }
                Set-Content -Path (Join-Path $script:TDir 'ergebnis.txt') -Value (@('Seiten: ' + $tabs.TabPages.Count, 'Fehler: ' + $errs.Count) + $script:TRes + @('---') + $errs)
                $form.Close(); return
            }
            $tabs.SelectedIndex = $script:TIdx
        } catch { Add-Content -Path (Join-Path $script:TDir 'test-fehler.txt') -Value ([string]$_) }
    })
    $form.Add_Shown({ $script:TTimer.Start() })
}
Write-CLog ('Start PC-Tools Classic ' + $ClassicVersion + ' auf ' + $os.Name)
[void]$form.ShowDialog()
