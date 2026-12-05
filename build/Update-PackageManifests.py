#!/usr/bin/env python3
"""Erzeugt nach einem Release die Paket-Beschreibungen für winget, Scoop und Chocolatey.
Aufruf: python3 build/Update-PackageManifests.py <Version> <SHA256 Setup.exe> <SHA256 portabel.zip> [Datum JJJJ-MM-TT]
Schreibt: packaging/winget/manifests/r/RHEDV/PCTools/<Version>/*, bucket/pc-tools.json (Scoop-Bucket in diesem Repo),
          packaging/chocolatey/pc-tools.nuspec und packaging/chocolatey/tools/chocolateyinstall.ps1
"""
import json, os, re, sys, glob, shutil, datetime

ver, sha_setup, sha_zip = sys.argv[1], sys.argv[2].upper(), sys.argv[3].upper()
date = sys.argv[4] if len(sys.argv) > 4 else datetime.date.today().isoformat()
root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
base = 'https://github.com/rhedv42-sudo/pc-tools/releases/download/v' + ver
setup_url = f'{base}/PC-Tools-Setup-{ver}.exe'
zip_url = f'{base}/PC-Tools-{ver}-portabel.zip'

# ---- winget: neueste vorhandene Fassung als Vorlage
wdir = os.path.join(root, 'packaging', 'winget', 'manifests', 'r', 'RHEDV', 'PCTools')
def vkey(v):
    return [int(x) for x in re.findall(r'\d+', v)]
prev = sorted([d for d in os.listdir(wdir) if d != ver], key=vkey)[-1]
dst = os.path.join(wdir, ver)
os.makedirs(dst, exist_ok=True)
for f in glob.glob(os.path.join(wdir, prev, '*.yaml')):
    t = open(f, encoding='utf-8').read()
    t = re.sub(r'(?m)^PackageVersion: .*$', 'PackageVersion: ' + ver, t)
    t = re.sub(r'(?m)^ReleaseDate: .*$', 'ReleaseDate: ' + date, t)
    t = re.sub(r'(?m)^(\s*InstallerUrl: ).*$', r'\g<1>' + setup_url, t)
    t = re.sub(r'(?m)^(\s*InstallerSha256: ).*$', r'\g<1>' + sha_setup, t)
    t = re.sub(r'(?m)^(ReleaseNotesUrl: ).*$', r'\g<1>https://github.com/rhedv42-sudo/pc-tools/releases/tag/v' + ver, t)
    open(os.path.join(dst, os.path.basename(f)), 'w', encoding='utf-8', newline='\n').write(t)

# ---- Scoop (eigener Bucket in diesem Repository: scoop bucket add pc-tools https://github.com/rhedv42-sudo/pc-tools)
scoop = {
    "version": ver,
    "description": "PC-Tools: kostenloser Open-Source-Werkzeugkasten für Windows - Updates, Treiber, Aufräumen, Reparatur, Sicherheit, Datensicherung.",
    "homepage": "https://rhedv42-sudo.github.io/pc-tools/",
    "license": "Apache-2.0",
    "notes": "PC-Tools braucht Administratorrechte und fragt beim Start danach. Einstellungen liegen im Scoop-Ordner unter persist\\pc-tools\\Daten.",
    "url": zip_url,
    "hash": sha_zip.lower(),
    "extract_dir": "PC-Tools",
    "shortcuts": [["PC-Tools.exe", "PC-Tools"]],
    "persist": "Daten",
    "checkver": {"github": "https://github.com/rhedv42-sudo/pc-tools"},
    "autoupdate": {"url": "https://github.com/rhedv42-sudo/pc-tools/releases/download/v$version/PC-Tools-$version-portabel.zip"}
}
os.makedirs(os.path.join(root, 'bucket'), exist_ok=True)
open(os.path.join(root, 'bucket', 'pc-tools.json'), 'w', encoding='utf-8', newline='\n').write(json.dumps(scoop, ensure_ascii=False, indent=4) + '\n')
os.makedirs(os.path.join(root, 'packaging', 'scoop'), exist_ok=True)
shutil.copy(os.path.join(root, 'bucket', 'pc-tools.json'), os.path.join(root, 'packaging', 'scoop', 'pc-tools.json'))

# ---- Chocolatey (Hochladen macht der Paket-Betreuer mit seinem eigenen API-Schlüssel)
cdir = os.path.join(root, 'packaging', 'chocolatey')
os.makedirs(os.path.join(cdir, 'tools'), exist_ok=True)
nuspec = f'''<?xml version="1.0" encoding="utf-8"?>
<package xmlns="http://schemas.microsoft.com/packaging/2015/06/nuspec.xsd">
  <metadata>
    <id>pc-tools</id>
    <version>{ver}</version>
    <title>PC-Tools</title>
    <authors>René Hütt</authors>
    <owners>rhedv42-sudo</owners>
    <projectUrl>https://rhedv42-sudo.github.io/pc-tools/</projectUrl>
    <projectSourceUrl>https://github.com/rhedv42-sudo/pc-tools</projectSourceUrl>
    <packageSourceUrl>https://github.com/rhedv42-sudo/pc-tools/tree/main/packaging/chocolatey</packageSourceUrl>
    <docsUrl>https://github.com/rhedv42-sudo/pc-tools#readme</docsUrl>
    <bugTrackerUrl>https://github.com/rhedv42-sudo/pc-tools/issues</bugTrackerUrl>
    <licenseUrl>https://github.com/rhedv42-sudo/pc-tools/blob/main/LICENSE</licenseUrl>
    <requireLicenseAcceptance>false</requireLicenseAcceptance>
    <iconUrl>https://rhedv42-sudo.github.io/pc-tools/img/icon-256.png</iconUrl>
    <releaseNotes>https://github.com/rhedv42-sudo/pc-tools/releases/tag/v{ver}</releaseNotes>
    <tags>pc-tools wartung updates treiber aufraeumen reparatur open-source admin</tags>
    <summary>Kostenloser Open-Source-Werkzeugkasten für Windows.</summary>
    <description>PC-Tools hält Windows gepflegt, sicher und schnell: Windows-, Programm-, Treiber- und BIOS-Updates, Aufräumen, Reparatur, Sicherheitsprüfung, Datensicherung, Fernhilfe. Keine Telemetrie, keine Werbung. 12 Sprachen.</description>
  </metadata>
  <files>
    <file src="tools\\**" target="tools" />
  </files>
</package>
'''
open(os.path.join(cdir, 'pc-tools.nuspec'), 'w', encoding='utf-8', newline='\n').write(nuspec)
inst = f'''$ErrorActionPreference = 'Stop'
$packageArgs = @{{
  packageName    = $env:ChocolateyPackageName
  fileType       = 'exe'
  url64bit       = '{setup_url}'
  checksum64     = '{sha_setup}'
  checksumType64 = 'sha256'
  silentArgs     = '/VERYSILENT /SUPPRESSMSGBOXES /NORESTART /SP-'
  validExitCodes = @(0)
  softwareName   = 'PC-Tools*'
}}
Install-ChocolateyPackage @packageArgs
'''
open(os.path.join(cdir, 'tools', 'chocolateyinstall.ps1'), 'w', encoding='utf-8-sig', newline='\r\n').write(inst)
print('Paket-Beschreibungen für', ver, 'geschrieben')
