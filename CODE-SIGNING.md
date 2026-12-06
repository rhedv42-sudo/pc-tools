# Code signing policy

> **Status (November 2026):** Noch nicht in Kraft. Die Dateien sind derzeit unsigniert; ein Antrag bei der
> [SignPath Foundation](https://signpath.org) für kostenlose Open-Source-Signatur ist geplant. Sobald er erteilt ist, gilt:
> Free code signing provided by [SignPath.io](https://about.signpath.io), certificate by [SignPath Foundation](https://signpath.org).

Signiert werden nur Dateien, die in diesem Repository aus dem Quellcode gebaut werden
(GitHub Actions, `.github/workflows/release.yml`, `build/Build-Packages.ps1`). Jede Signatur wird einzeln freigegeben.

## Team

| Rolle | Person |
|---|---|
| Autor (Committer) | René Hütt ([@rhedv42-sudo](https://github.com/rhedv42-sudo)) |
| Prüfer (Reviewer) – prüft jeden Beitrag von außen | René Hütt |
| Freigabe (Approver) – gibt jede Signatur frei | René Hütt |

Alle Konten nutzen Zwei-Faktor-Anmeldung (GitHub und SignPath).

## Datenschutz

Dieses Programm überträgt keine Informationen an andere vernetzte Systeme, außer wenn der Benutzer
es ausdrücklich verlangt bzw. die Funktion selbst eingeschaltet hat. Einzelheiten: [DATENSCHUTZ.md](DATENSCHUTZ.md).

## Systemänderungen und Deinstallation

PC-Tools ist ein Wartungsprogramm und ändert Windows nur, wenn der Benutzer eine Funktion startet oder einen Zeitplan
selbst einschaltet. Jede Änderung wird vorher angezeigt bzw. bestätigt, Wichtiges wird gesichert (Wiederherstellungspunkt,
Registry-Sicherung, Rückgängig-Dateien) und im Protokoll festgehalten. Beispiele: Aufräumen, Updates und Treiber,
Energie- und Starteinstellungen, BIOS-Einstellungen bei Lenovo/HP/Dell (mit Vorschau und Rückgängig).

PC-Tools schaltet **keinen** Virenschutz, keine Firewall und keinen Manipulationsschutz ab und umgeht keine
Sicherheitsfunktionen. Netzwerk- und Sicherheitsprüfungen laufen nur im eigenen privaten Netz (siehe [ZWECK.md](ZWECK.md)).
Experten-Funktionen (z. B. direkter Zugriff auf den Embedded Controller über den separat zu installierenden, signierten
Treiber PawnIO) sind standardmäßig gesperrt und nur nach ausdrücklicher Freischaltung mit Warnhinweisen nutzbar.

Deinstallation: Windows-Einstellungen > Apps > „PC-Tools“ deinstallieren. Geplante Aufgaben und Autostart-Einträge
von PC-Tools werden dabei entfernt.
