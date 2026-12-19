$ErrorActionPreference = 'Stop'
$packageArgs = @{
  packageName    = $env:ChocolateyPackageName
  fileType       = 'exe'
  url64bit       = 'https://github.com/rhedv42-sudo/pc-tools/releases/download/v16.2.2/PC-Tools-Setup-16.2.2.exe'
  checksum64     = '11BA7B80A3CEF1873E70E73760EE3D74EE2DC956B813B2625670ECB0B1CAF5EF'
  checksumType64 = 'sha256'
  silentArgs     = '/VERYSILENT /SUPPRESSMSGBOXES /NORESTART /SP-'
  validExitCodes = @(0)
  softwareName   = 'PC-Tools*'
}
Install-ChocolateyPackage @packageArgs
