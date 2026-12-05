# PC-Tools

[![Download](https://img.shields.io/github/v/release/rhedv42-sudo/pc-tools?label=Download&color=22c55e)](https://github.com/rhedv42-sudo/pc-tools/releases/latest)
[![Webseite](https://img.shields.io/badge/Webseite-rhedv42--sudo.github.io%2Fpc--tools-1c4fa6)](https://rhedv42-sudo.github.io/pc-tools/)
[![Lizenz](https://img.shields.io/github/license/rhedv42-sudo/pc-tools)](LICENSE)
[![Stars](https://img.shields.io/github/stars/rhedv42-sudo/pc-tools?style=social)](https://github.com/rhedv42-sudo/pc-tools/stargazers)

**[⬇ Download](https://github.com/rhedv42-sudo/pc-tools/releases/latest)** · **[Webseite](https://rhedv42-sudo.github.io/pc-tools/)** · **[Fragen & Ideen](https://github.com/rhedv42-sudo/pc-tools/discussions)** · Gefällt es dir? Ein ★ hilft anderen, PC-Tools zu finden.

<p align="center"><a href="https://rhedv42-sudo.github.io/pc-tools/#bilder"><img src="docs/img/uebersicht.png" width="820" alt="PC-Tools Übersicht mit Ampel, Zustands-Score und Schnellaktionen"></a></p>

<table><tr>
<td width="33%"><img src="docs/img/einfach-klein.webp" alt="Einfach-Modus"><br><b>Einfach-Modus</b> – eine Ampel, zwei Knöpfe</td>
<td width="33%"><img src="docs/img/meine-pcs-klein.webp" alt="Meine PCs"><br><b>Meine PCs</b> – die ganze Familie im Blick</td>
<td width="33%"><img src="docs/img/bitlocker-klein.webp" alt="BitLocker-Assistent"><br><b>BitLocker-Assistent</b> – Schlüssel sicher, auch als PDF</td>
</tr><tr>
<td><img src="docs/img/hilfe-klein.webp" alt="Hilfe holen"><br><b>Hilfe holen</b> – Bericht an den Helfer mit einem Klick</td>
<td colspan="2"><img src="docs/img/android-klein.webp" alt="Android-App"><br><b>Android-App</b> – Hilferufe und Aufträge über Home Assistant</td>
</tr></table>

<sub>Abbildungen: nachgebaute Darstellungen der Oberfläche (Version 14.6) mit Beispieldaten.</sub>

Kostenloses, quelloffenes Wartungs- und Diagnosewerkzeug für Windows 10/11 und Windows Server
(PowerShell + WPF, eine einzige nachvollziehbare Skriptdatei).

- **Pflege:** Aufräumen, Optimieren, Windows-, Treiber-, Programm- und Store-Updates (winget, optional Chocolatey/Ninite Pro)
- **Reparatur:** Fehlersuche mit Ursache, Dienste, Store-Apps, Geräte-Manager, Windows-Reparatur (DISM/SFC/WinRE), Komplett-Reparatur
- **Sicherheit:** Virenschutz-, Firewall- und BitLocker-Prüfung, Sicherheitslücken in installierter Software, Netzwerk-Sicherheit
- **Netzwerk:** Diagnose, WLAN-Optimierung, Netzwerk-Dokumentation mit PDF-Bericht (Geräte, Router, Access Points, Smart Home/KNX)
- **Sicherung:** Datensicherung, Komplettsicherung, PC-Umzug, Notfall-Stick
- **Einrichten:** neue PCs, Apps entfernen, Tuning, nicht genutzte Programme entfernen u.v.m.

Alle Änderungen werden vorher angezeigt bzw. bestätigt, Wichtiges wird gesichert (Wiederherstellungspunkt,
Registry-Sicherung, Papierkorb). Ausnahme sind bewusst die Ein-Klick-Knöpfe wie „Alles automatisch“ und die
Treiber-Optimierung: Sie arbeiten ohne Rückfrage, legen aber vorher einen Wiederherstellungspunkt an und starten nie von selbst neu. Es gibt keine Telemetrie – siehe [DATENSCHUTZ.md](DATENSCHUTZ.md).

Die Sicherheits- und Netzwerkprüfungen dienen dem **Finden und Beheben** von Schwachstellen im eigenen Netz –
PC-Tools ist kein Angriffswerkzeug: [ZWECK.md](ZWECK.md).

## Bildschirmfotos und Videos

Echte Aufnahmen aus dem automatischen Oberflächentest – **alle Seiten mit Beschreibung und kurze Rundgang-Videos:**
**[➜ Bildschirmfotos und Videos ansehen](https://rhedv42-sudo.github.io/pc-tools/bildschirmfotos.html)** (wird bei jeder Version automatisch neu erstellt)

| PC-Tools (Windows 10/11) | | PC-Tools Classic (Windows 7/8/8.1) | |
|---|---|---|---|
| <img src="docs/screens/TabOverview-klein.webp" width="200" alt="Übersicht"><br>Übersicht | <img src="docs/screens/TabTune-klein.webp" width="200" alt="Tuning"><br>Tuning | <img src="docs/screens/classic-uebersicht-klein.webp" width="200" alt="Classic Übersicht"><br>Übersicht | <img src="docs/screens/classic-updates-klein.webp" width="200" alt="Classic Updates"><br>Updates |

### PC-Tools Classic für Windows 7, 8 und 8.1

Auf Windows älter als 10 startet automatisch **PC-Tools Classic** (`PCToolsClassic.ps1`) – gleicher Download, keine
Zusatzinstallation, läuft mit PowerShell 2.0. Funktionen: Aufräumen, Autostart, Windows-Updates und Treiber über
Windows Update, Programm-Updates (NinitePro, Chocolatey oder Ninite), Datensicherung, Systemprüfung und
Umstiegs-Check für Windows 10/11. Diese Windows-Versionen bekommen keine Sicherheitsupdates mehr – Classic hilft
beim Pflegen und beim Umstieg, ersetzt aber kein aktuelles Windows.

## Download und Installation

Ausführlich mit Bildern: **[Erste Schritte](https://rhedv42-sudo.github.io/pc-tools/erste-schritte.html)**.

1. **[PC-Tools-Setup.exe](https://github.com/rhedv42-sudo/pc-tools/releases/latest/download/PC-Tools-Setup.exe)** laden und starten
   (oder `PC-Tools-<Version>.zip` aus den [Releases](../../releases) entpacken und `PCPflege.cmd` doppelklicken).
2. Windows-Hinweis „Der Computer wurde durch Windows geschützt“: *Weitere Informationen* → *Trotzdem ausführen* (noch nicht signiert, siehe [CODE-SIGNING.md](CODE-SIGNING.md)).
3. Beim ersten Start Lite oder Vollversion wählen.

Über die Kommandozeile mit [Scoop](https://scoop.sh) (eigener Bucket in diesem Repository):

```powershell
scoop bucket add pc-tools https://github.com/rhedv42-sudo/pc-tools
scoop install pc-tools/pc-tools
```
winget und Chocolatey: Pakete sind vorbereitet (`packaging/`), die Aufnahme ist beantragt bzw. in Vorbereitung.

Portabel (USB-Stick): `PC-Tools-<Version>-portabel.zip` entpacken und `PC-Tools starten.cmd` starten –
Einstellungen und Protokolle bleiben im Ordner `Daten` auf dem Stick.

**Deinstallation:** PC-Tools installiert keine Treiber oder Dienste. Entfernen in einer PowerShell als Administrator:

```powershell
Get-ScheduledTask | Where-Object { $_.TaskName -like 'PC-Tools*' -or $_.TaskName -like 'PC-Pflege*' -or $_.TaskName -like 'PCPflege*' } | Unregister-ScheduledTask -Confirm:$false
Remove-Item 'C:\ProgramData\PCPflege' -Recurse -Force
```
Danach ggf. die Desktop-Verknüpfung „PC-Tools“ löschen. (Eine Entfernen-Schaltfläche im Programm folgt mit Version 14.)

PC-Tools aktualisiert sich selbst aus diesem Repository (Zweig `stable`, nur veröffentlichte Versionen,
Prüfsumme in `version.json`). Abschaltbar unter *Einstellungen > Beim Start nach neuer Version suchen*.

## Ninite Pro (optional)

Ninite Pro ist lizenzierte Fremdsoftware und **nicht** Teil dieses Projekts. Programm-Updates laufen auch ohne
(winget). Wer eine eigene Lizenz hat: [Zubehoer/Ninite-Pro-einbinden.txt](Zubehoer/Ninite-Pro-einbinden.txt).

## Virenschutz-Fehlalarme

Große PowerShell-Skripte mit Systemfunktionen werden manchmal fälschlich gemeldet. Hintergrund und Meldeweg:
[SICHERHEIT.md](SICHERHEIT.md).

## Code signing policy

**Stand:** Die Programmdateien sind derzeit **nicht code-signiert** – deshalb warnt Windows SmartScreen beim ersten Start.
Eine kostenlose Open-Source-Signatur über die [SignPath Foundation](https://signpath.org) ist geplant, aber noch nicht erteilt.
Jede Version wird öffentlich per GitHub Actions aus diesem Quelltext gebaut. Richtlinie für die spätere Signatur: [CODE-SIGNING.md](CODE-SIGNING.md).

## Wer steckt dahinter

PC-Tools wird von René Hütt ([@rhedv42-sudo](https://github.com/rhedv42-sudo)) entwickelt und betreut – mit KI-Unterstützung
durch Claude (Anthropic). Ältere Commits stehen unter „Claude“, neuere unter René Hütt mit Claude als Mitautor.
Jede Version wird vor der Veröffentlichung auf echten PCs geprüft.

## Mitmachen

Fehler und Wünsche gern als [Issue](../../issues). Pull Requests werden vor dem Übernehmen geprüft.

## Lizenz

[Apache License 2.0](LICENSE) – © René Hütt (by RH).
