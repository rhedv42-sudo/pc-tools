$ErrorActionPreference = 'Stop'
$packageArgs = @{
  packageName    = $env:ChocolateyPackageName
  fileType       = 'exe'
  url64bit       = 'https://github.com/rhedv42-sudo/pc-tools/releases/download/v16.2.1/PC-Tools-Setup-16.2.1.exe'
  checksum64     = '8B971DCCEF584A9C140622A4FAA906C2703DB577F8D2D87A1A87BDE76B92E05A'
  checksumType64 = 'sha256'
  silentArgs     = '/VERYSILENT /SUPPRESSMSGBOXES /NORESTART /SP-'
  validExitCodes = @(0)
  softwareName   = 'PC-Tools*'
}
Install-ChocolateyPackage @packageArgs
