$ErrorActionPreference = 'Stop'
$packageArgs = @{
  packageName    = $env:ChocolateyPackageName
  fileType       = 'exe'
  url64bit       = 'https://github.com/rhedv42-sudo/pc-tools/releases/download/v16.1.3/PC-Tools-Setup-16.1.3.exe'
  checksum64     = 'FE52A103BC9A7A54376C0E6C0B2F880FEFFD4C369FEC1D24BE9E90538F15AC9D'
  checksumType64 = 'sha256'
  silentArgs     = '/VERYSILENT /SUPPRESSMSGBOXES /NORESTART /SP-'
  validExitCodes = @(0)
  softwareName   = 'PC-Tools*'
}
Install-ChocolateyPackage @packageArgs
